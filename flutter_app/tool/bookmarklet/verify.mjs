// 用電腦版 Chrome（headless）跑真的書籤，官網是假的：
//   node tool/bookmarklet/verify.mjs [--shots <資料夾>] [情境名稱…]
//
// 不會連到任何網站：請求全部由 CDP 攔下來回假頁面，另外也擋掉 DNS 和代理伺服器。
// Chrome 的位置可以用環境變數 CHROME_PATH 指定。說明見 README.md。
import { spawn } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { gunzipSync } from 'node:zlib';

const args = process.argv.slice(2);
const flag = (name) => { const i = args.indexOf(name); if (i >= 0) args.splice(i, 1); return i; };
const shotsAt = flag('--shots');
const shots = shotsAt >= 0 ? args.splice(shotsAt, 1)[0] : null;
if (shots) mkdirSync(shots, { recursive: true });
const chromePath = process.env.CHROME_PATH ?? {
  win32: 'C:/Program Files/Google/Chrome/Application/chrome.exe',
  darwin: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
}[process.platform] ?? 'google-chrome';

const app = new URL('../../', import.meta.url);
const bookmarklet = readFileSync(new URL('assets/bookmarklet.txt', app), 'utf8');
const fixture = (name) => readFileSync(new URL(`test/fixtures/${name}.html`, app), 'utf8');
const exportFile = new URL('test/fixtures/export_intl.txt', app);

const ORIGIN = 'https://maimaidx-eng.com';
const HOME = `${ORIGIN}/maimai-mobile/home/`;
// 書籤要抓的頁面，照順序；內容是去個資的 fixture（BASIC～MASTER 只有日版的）。
const PAGES = [
  ['/maimai-mobile/home/', fixture('player_intl')],
  ...['jp_basic', 'jp_advanced', 'jp_expert', 'jp_master', 'intl_remaster', 'intl_utage']
    .map((n, i) => [`/maimai-mobile/record/musicGenre/search/?genre=99&diff=${i === 5 ? 10 : i}`, fixture(`record_${n}`)]),
  ['/maimai-mobile/record/', fixture('playlog_intl')],
];

let failed = 0, passed = 0;
const check = (name, ok, detail = '') => {
  ok ? passed++ : failed++;
  if (!ok) console.log(`FAIL ${name}  | ${typeof detail === 'string' ? detail : JSON.stringify(detail)}`);
  else console.log(`PASS ${name}`);
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ---- Chrome ----
const profiles = [];
let chrome, ws, lastId = 0;
const pending = new Map(), sessions = new Map();
const finish = async (code) => {
  if (ws) await Promise.race([send('Browser.close').catch(() => {}), sleep(2000)]);
  if (chrome.exitCode === null) await Promise.race([new Promise((r) => chrome.on('exit', r)), sleep(3000)]);
  chrome.kill();
  for (const dir of profiles) {
    try { rmSync(dir, { recursive: true, force: true, maxRetries: 10, retryDelay: 200 }); } catch { console.log(`暫存資料夾沒刪掉：${dir}`); }
  }
  process.exit(code);
};
setTimeout(() => { console.log(`FAIL 整體超過 90 秒，停止。Chrome 還沒回的指令：${[...pending.values()].map((p) => p[2]).join('、') || '沒有'}`); finish(2); }, 90000).unref();
// 腳本自己出錯也要關掉 Chrome、刪掉暫存資料夾。
for (const type of ['unhandledRejection', 'uncaughtException']) process.on(type, (e) => { console.log(`FAIL 檢查腳本出錯：${e?.stack ?? e}`); finish(2); });

/// 開 Chrome，回它的 CDP 網址；10 秒內沒有就關掉它，回 null。
async function launch() {
  const profile = mkdtempSync(join(tmpdir(), 'mai-bookmarklet-'));
  profiles.push(profile);
  chrome = spawn(chromePath, [
    // 受限環境的 Headless Shell 無法另開 GPU 和渲染程序。
    ...(/headless_shell(\.exe)?$/i.test(chromePath) ? ['--disable-gpu', '--single-process'] : []),
    '--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`, '--no-first-run',
    '--disable-background-networking', '--disable-component-update', '--disable-sync',
    '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--disable-backgrounding-occluded-windows',
    '--disable-features=HttpsUpgrades,HttpsFirstBalancedModeAutoEnable',
    '--no-proxy-server', '--host-resolver-rules=MAP * ~NOTFOUND , EXCLUDE 127.0.0.1', 'about:blank',
  ], { stdio: ['ignore', 'ignore', 'pipe'] });
  chrome.on('error', (e) => { console.log(`Chrome 開不起來：${e.message}`); process.exit(2); });
  let out = '';
  const url = new Promise((r) => { chrome.stderr.on('data', (d) => { out += d; const m = /ws:\/\/\S+(?=\s)/.exec(out); if (m) r(m[0]); }); });
  const found = await Promise.race([url, sleep(10000)]);
  if (!found) chrome.kill();
  return found ?? null;
}
// 同時開好幾個 Chrome 時，偶爾有一個啟動後完全沒反應（實測 60 次有 1 次），重開就好。
let cdp = null;
for (let i = 0; !cdp && i < 3; i++) {
  if (i) console.log('Chrome 啟動沒反應，重開一次');
  cdp = await launch();
}
if (!cdp) { console.log('FAIL Chrome 開了 3 次都連不上'); await finish(2); }
ws = new WebSocket(cdp);
await new Promise((r) => { ws.onopen = r; });
ws.onmessage = ({ data }) => {
  const d = JSON.parse(data);
  if (!d.id) return sessions.get(d.sessionId)?.(d);
  const [ok, fail] = pending.get(d.id);
  pending.delete(d.id);
  d.error ? fail(new Error(JSON.stringify(d.error))) : ok(d.result);
};
function send(method, params = {}, sessionId) {
  return new Promise((ok, fail) => { pending.set(++lastId, [ok, fail, method]); ws.send(JSON.stringify({ id: lastId, method, params, sessionId })); });
}

// ---- 假官網 ----
const HOSTILE = '<style>div,p,button{display:none!important}*{color:red!important;font-size:60px!important}div{zoom:.3!important}#mark{display:block!important}</style>';
const documentHtml = ({ viewport = 'width=device-width,initial-scale=1.0,user-scalable=yes', extra = '' } = {}) => `<!DOCTYPE html><html><head>${viewport ? `<meta name="viewport" content="${viewport}">` : ''}<link rel="icon" href="data:,">${extra}</head><body><p id="mark">MARK</p></body></html>`;

// 頁面載入前先換掉：navigator.share 和 wakeLock 換成替身，並記下有沒有人碰 cookie。
const STUBS = `
  window.shares = []; window.cookieUse = 0; window.locks = [];
  Object.defineProperty(navigator, 'wakeLock', { configurable: true, value: { request: async (type) => { const l = { type, held: true }; locks.push(l); return { release: async () => { l.held = false; } }; } } });
  Object.defineProperty(navigator, 'share', { configurable: true, value: (data) => new Promise((ok, fail) => {
    shares.push({ ok, fail, data, active: navigator.userActivation.isActive });
  }) });
  Object.defineProperty(Document.prototype, 'cookie', { get() { cookieUse++; return ''; }, set() { cookieUse++; } });`;

/// 開一個分頁並停在 [url]，跑完 [body] 就關掉。[answer] 決定第幾個請求（0 起算）
/// 怎麼回，沒給就照 PAGES 回。同時最多開 [MAX_TABS] 個，免得電腦太忙、時間不準。
const MAX_TABS = 9;
let tabs = 0;
const queue = [];
async function withTab(options, body) {
  if (tabs >= MAX_TABS) await new Promise((r) => queue.push(r));
  else tabs++;
  const t = await open(options);
  try { await body(t); } finally {
    await send('Target.closeTarget', { targetId: t.targetId }).catch(() => {});
    queue.length ? queue.shift()() : tabs--;
  }
}

async function open({ url = HOME, doc = documentHtml(), answer = () => undefined, width = 360, height = 740, stubs = '' } = {}) {
  const { targetId } = await send('Target.createTarget', { url: 'about:blank' });
  const { sessionId } = await send('Target.attachToTarget', { targetId, flatten: true });
  const s = (method, params) => send(method, params, sessionId);
  const t = { s, targetId, requests: [], alerts: [] };
  let loaded, ready = false;
  sessions.set(sessionId, async ({ method, params }) => {
    if (method === 'Page.loadEventFired') loaded?.();
    if (method === 'Page.javascriptDialogOpening') { t.alerts.push(params.message); s('Page.handleJavaScriptDialog', { accept: true }); }
    if (method !== 'Fetch.requestPaused') return;
    const { requestId, request } = params;
    const reply = ({ status = 200, body = '', headers = [] }) => s('Fetch.fulfillRequest', {
      requestId, responseCode: status, body: Buffer.from(body).toString('base64'),
      responseHeaders: [{ name: 'content-type', value: 'text/html; charset=utf-8' }, ...headers],
    });
    if (!ready) return reply({ body: doc });
    const r = { url: request.url, method: request.method, start: performance.now() };
    const index = t.requests.push(r) - 1;
    const page = PAGES.find(([path]) => request.url.endsWith(`.com${path}`) || request.url.endsWith(`.jp${path}`));
    if (!page) {
      check('不能有清單以外的請求', false, `${request.method} ${request.url}`);
      return reply({ status: 404 }).catch(() => {});
    }
    const a = answer(index, page[1]) ?? { body: page[1] };
    if (a.hang) return;
    // 拖一點時間再回，才分得出間隔是從「收完」還是「送出」開始算。
    await sleep(a.delay ?? 150);
    r.end = performance.now();
    await (a.fail ? s('Fetch.failRequest', { requestId, errorReason: a.fail }) : reply(a)).catch(() => {});
  });
  await Promise.all([
    s('Page.enable'), s('Runtime.enable'), s('Fetch.enable', { patterns: [{ urlPattern: '*' }] }),
    s('Page.addScriptToEvaluateOnNewDocument', { source: STUBS + stubs }),
    s('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 2, mobile: true, screenWidth: width, screenHeight: height }),
  ]);
  const wait = new Promise((r) => { loaded = r; });
  await s('Page.navigate', { url });
  await wait;
  ready = true;

  t.eval = async (expression) => {
    const r = await s('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
    if (r.exceptionDetails) throw new Error(JSON.stringify(r.exceptionDetails));
    return r.result.value;
  };
  // 走瀏覽器端的導覽，跟從網址列點書籤同一條路。
  t.run = async (text = bookmarklet) => {
    await Promise.race([s('Page.navigate', { url: text }).catch(() => {}), sleep(1000)]);
    await sleep(200);
  };
  t.panel = () => t.eval(`(() => {
    const h = document.querySelectorAll('#mai-app-export'), r = h[0]?.shadowRoot;
    if (!r) return null;
    const [main, side] = [...r.querySelectorAll('button')];
    return { count: h.length, text: r.querySelector('p').textContent, main: main.hidden ? null : main.textContent, disabled: main.disabled, side: side.textContent, value: r.querySelector('progress').value };
  })()`);
  t.until = async (what, test, ms = 25000) => {
    for (const end = Date.now() + ms; Date.now() < end; await sleep(50)) if (await test()) return true;
    throw new Error(`等不到：${what}；面板是 ${JSON.stringify(await t.panel())}`);
  };
  t.says = (text, ms) => t.until(text, async () => (await t.panel())?.text.includes(text), ms);
  // 0 是主要按鈕，1 是取消／關閉。用滑鼠事件點，才有使用者啟動。
  t.click = async (i) => {
    const p = await t.eval(`(() => { const b = document.querySelector('#mai-app-export').shadowRoot.querySelectorAll('button')[${i}].getBoundingClientRect(); return { x: b.x + b.width / 2, y: b.y + b.height / 2 }; })()`);
    for (const type of ['mousePressed', 'mouseReleased']) await s('Input.dispatchMouseEvent', { type, ...p, button: 'left', clickCount: 1 });
    await sleep(100);
  };
  t.intact = () => t.eval(`location.href === ${JSON.stringify(url)} && document.querySelector('#mark')?.textContent === 'MARK'`);
  t.shot = async (name) => {
    if (!shots) return;
    await s('Page.bringToFront');
    const png = await Promise.race([s('Page.captureScreenshot').catch(() => null), sleep(3000)]);
    if (png) writeFileSync(join(shots, `${name}.png`), Buffer.from(png.data, 'base64'));
    else console.log(`截圖沒拍到：${name}`);
  };
  t.sharedFile = async (i) => {
    const f = await t.eval(`(async () => { const { data } = shares[${i}], f = data.files[0]; const u = await new Promise((r) => { const x = new FileReader(); x.onload = () => r(x.result); x.readAsDataURL(f); }); return { keys: Object.keys(data).join(), count: data.files.length, name: f.name, type: f.type, body: u.split(',')[1] }; })()`);
    return { ...f, body: Buffer.from(f.body, 'base64') };
  };
  return t;
}
const gaps = (t) => t.requests.slice(1).map((r, i) => r.start - t.requests[i].end);
const slowEnough = (t) => gaps(t).every((g) => g >= 2000);
const paths = (t) => t.requests.map((r) => r.url.slice(ORIGIN.length));
const redirect = (location) => ({ status: 302, headers: [{ name: 'location', value: location }] });

// ---- 情境 ----
const scenarios = {
  async 成功() {
    await withTab({ doc: documentHtml({ extra: HOSTILE }), answer: (i, html) => (i === 0 ? { body: html, delay: 1500 } : undefined) }, async (t) => {
      await t.run();
      let p = await t.panel();
      check('成功：進度顯示第幾頁、抓什麼、提醒停在這頁', p.text.includes('第 1 頁／共 8 頁：玩家資料') && p.text.includes('抓取時請停在這一頁') && p.main === null && p.side === '取消', p);
      check('抓取時不讓螢幕關掉', await t.eval('JSON.stringify(locks)') === '[{"type":"screen","held":true}]', await t.eval('locks'));
      await t.says('第 3 頁／共 8 頁：ADVANCED 成績');
      await t.shot('running');
      await t.run();
      p = await t.panel();
      check('抓到一半再執行：還是同一個面板、同一個流程', p.count === 1 && p.text.includes('第 3 頁'), p);
      await t.says('抓好了');
      p = await t.panel();
      check('成功：出現「傳到 mai-app」，寫出抓取時間', p.main === '傳到 mai-app' && !p.disabled && p.side === '關閉' && /這是 20\d\d\/\d+\/\d+ .+ 的成績/.test(p.text), p);
      check('成功：做完就放開螢幕', await t.eval('locks.length === 1 && !locks[0].held'), await t.eval('locks'));
      check('成功：只發 8 個請求，順序正確，都是 GET，沒有第三方', JSON.stringify(t.requests.map((r) => `${r.method} ${r.url}`)) === JSON.stringify(PAGES.map(([path]) => `GET ${ORIGIN}${path}`)), paths(t));
      check('成功：上一頁收完到下一個請求至少 2 秒', gaps(t).length === 7 && slowEnough(t), gaps(t));
      await t.shot('done');
      const box = await t.eval(`(() => { const r = document.querySelector('#mai-app-export').shadowRoot, d = r.querySelector('div').getBoundingClientRect(), b = [...r.querySelectorAll('button')].map((x) => x.getBoundingClientRect().height); return { left: d.left, right: d.right, top: d.top, bottom: d.bottom, buttons: b, page: document.documentElement.scrollWidth, font: getComputedStyle(r.querySelector('p')).fontSize, color: getComputedStyle(r.querySelector('p')).color }; })()`);
      check('360px 寬：不溢出、按鈕至少 48px、不受頁面 CSS 影響', box.left >= 0 && box.right <= 360 && box.top >= 0 && box.bottom <= 740 && box.page <= 360 && box.buttons.every((h) => h >= 48) && box.font === '16px' && box.color === 'rgb(26, 26, 26)', box);

      // 分享：取消、沒回報、成功、失敗
      await t.click(0);
      const first = await t.eval('({ n: shares.length, active: shares[0]?.active })');
      check('分享：點擊當下就呼叫 share（還有使用者啟動）', first.n === 1 && first.active, first);
      const f = await t.sharedFile(0);
      check('分享：只有一個 .txt、text/plain', f.keys === 'files' && f.count === 1 && f.type === 'text/plain' && /^mai-app-\d{4}(-\d\d){5}\.txt$/.test(f.name), [f.keys, f.count, f.type, f.name]);
      check('分享：等待中按鈕先鎖住', (await t.panel()).disabled);
      await t.eval(`shares[0].fail(new DOMException('Share canceled', 'AbortError'))`);
      await sleep(100);
      p = await t.panel();
      check('分享取消：有說明，可以再按', p.text.includes('沒有傳出去') && !p.disabled && p.main === '傳到 mai-app', p);
      // 上一次的 3 秒從第一次按下算起，不能提早放開這一次的按鈕。
      await sleep(1500);
      await t.click(0);
      const lockedFor = await t.eval(`new Promise((r) => { const b = document.querySelector('#mai-app-export').shadowRoot.querySelector('button'), at = performance.now(), i = setInterval(() => { if (!b.disabled || performance.now() - at > 6000) { clearInterval(i); r(performance.now() - at); } }, 20); })`);
      check('分享沒有回報結果：鎖滿 3 秒才能再按', lockedFor > 2500 && lockedFor < 4500, lockedFor);
      await t.click(0);
      await t.eval(`shares[1].fail(new DOMException('Share canceled', 'AbortError')); shares[2].ok()`);
      await sleep(100);
      p = await t.panel();
      check('分享成功：以最後一次為準', p.text.includes('已經交給') && !p.disabled, p);
      await t.click(0);
      await t.eval(`shares[3].fail(new DOMException('x', 'NotAllowedError'))`);
      await sleep(100);
      check('分享失敗：顯示原因，可以再按', (await t.panel()).text.includes('NotAllowedError') && !(await t.panel()).disabled);
      await t.run();
      p = await t.panel();
      check('完成後再執行：檔案還在，不重抓，看得到抓取時間和怎麼重抓', p.count === 1 && p.main === '傳到 mai-app' && t.requests.length === 8 && p.text.includes('的成績。要抓新的，請先按「關閉」'), p);
      check('沒碰 cookie 和網站儲存空間、頁面沒被取代、沒有 alert', await t.eval('cookieUse + localStorage.length + sessionStorage.length') === 0 && await t.intact() && !t.alerts.length, t.alerts);

      // 檔案格式
      const text = gunzipSync(f.body).toString('utf8'), data = JSON.parse(text);
      check('檔案：欄位和順序', Object.keys(data).join() === 'format,version,host,exportedAt,pages' && data.format === 'mai-app-export' && data.version === 1 && data.host === 'maimaidx-eng.com' && new Date(data.exportedAt).toISOString() === data.exportedAt, Object.keys(data));
      check('檔案：8 頁，內容跟官網回的一字不差', JSON.stringify(data.pages) === JSON.stringify(PAGES.map(([path, html]) => ({ path, html }))));
      const saved = JSON.parse(gunzipSync(readFileSync(exportFile)));
      const legacy = data.pages.filter((p) => !p.path.endsWith('diff=10'));
      check('舊版 7 頁的內容不變', JSON.stringify({ ...saved, exportedAt: '' }) === JSON.stringify({ ...data, pages: legacy, exportedAt: '' }));
    });
  },
  async 日版與token() {
    // 各種寫法的 token、很長的 idx，加上不能動到的欄位。
    const long = 'SECRET5+/'.repeat(19) + '=';
    const dirty = `<input type="hidden" name="idx" value="${long}"><input value='${long}' name='idx'><input name=idx value=${long}>` + '<input type="hidden" name="token" value="SECRET1" /><input value=\'SECRET2\' name=\'token\'><INPUT NAME=token VALUE=SECRET3><input type="hidden"\n name="_csrf_token"\n value = "SECRET4>x"><input name="idx" value="KEEP,1"><p>token value="KEEP2"</p>';
    const clean = '<input type="hidden" name="idx" value=""><input value="" name=\'idx\'><input name=idx value="">' + '<input type="hidden" name="token" value="" /><input value="" name=\'token\'><INPUT NAME=token VALUE=""><input type="hidden"\n name="_csrf_token"\n value = ""><input name="idx" value="KEEP,1"><p>token value="KEEP2"</p>';
    await withTab({ url: 'https://maimaidx.jp/maimai-mobile/record/', answer: (i, html) => ({ body: html.replace('</body>', `${dirty}</body>`) }) }, async (t) => {
      await t.run();
      await t.says('抓好了');
      await t.click(0);
      const text = gunzipSync((await t.sharedFile(0)).body).toString('utf8'), data = JSON.parse(text);
      check('日版：host 正確、8 頁都抓日版網址', data.host === 'maimaidx.jp' && t.requests.length === 8 && t.requests.every((r) => r.url.startsWith('https://maimaidx.jp/maimai-mobile/')), t.requests.map((r) => r.url));
      check('token 和長的 idx：值全部清空，其他內容不變', !text.includes('SECRET') && data.pages.every((p, i) => p.html === PAGES[i][1].replace('</body>', `${clean}</body>`)));
    });
  },
  async 登入失效() {
    const cases = {
      '轉到錯誤頁': redirect('/maimai-mobile/error/'),
      '轉到別的網域': redirect('https://login.example/'),
      '直接回錯誤頁': { body: '<div>ERROR CODE：200002</div>' },
      '直接回登入頁': { body: `<form action="${ORIGIN}/maimai-mobile/submit/" method="post"></form>` },
    };
    await Promise.all(Object.entries(cases).map(([name, reply]) => withTab({ answer: (i) => (i === 1 ? reply : undefined) }, async (t) => {
      await t.run();
      await t.says('登入已過期');
      await sleep(2500);
      const p = await t.panel();
      check(`登入失效（${name}）：提示重新登入、停在第 2 頁、不跟轉址、沒有檔案`, p.text.includes('請回首頁重新登入後再執行一次') && p.main === '重新開始' && t.requests.length === 2 && await t.eval('shares.length') === 0, [p, paths(t)]);
      if (name === '轉到錯誤頁') await t.shot('expired');
    })));
  },
  async 官網異常() {
    await withTab({ answer: () => ({ status: 503, body: 'x' }) }, async (t) => {
      await t.run();
      await t.says('HTTP 503');
      check('官網回 503：顯示狀態碼，可以重新開始', (await t.panel()).main === '重新開始');
    });
  },
  async 頁面不完整() {
    const cases = { '空白頁': () => '', '截斷一半': (html) => html.slice(0, html.length / 2) };
    await Promise.all(Object.entries(cases).map(([name, cut]) => withTab({ answer: (i, html) => (i === 1 ? { body: cut(html) } : undefined) }, async (t) => {
      await t.run();
      await t.says('沒有收完整');
      check(`頁面不完整（${name}）：停在第 2 頁，可以重新開始`, (await t.panel()).main === '重新開始' && t.requests.length === 2, paths(t));
    })));
  },
  async 壓縮中取消() {
    // 壓縮拖到叫它繼續為止。
    const stubs = `{ const Real = CompressionStream; window.CompressionStream = class { constructor(f) { const real = new Real(f), slow = new TransformStream({ transform: async (c, o) => { await new Promise((r) => { window.goOn = r; }); o.enqueue(c); } }); this.writable = slow.writable; this.readable = slow.readable.pipeThrough(real); } }; }`;
    await withTab({ stubs }, async (t) => {
      await t.run();
      await t.until('開始壓縮', () => t.eval('!!window.goOn'));
      await t.click(1);
      // 之後每一塊都直接放行。
      await t.eval('setInterval(() => goOn(), 1), 0');
      await sleep(1000);
      const p = await t.panel();
      check('壓縮中取消：不會又冒出檔案', p.text === '已取消。' && p.main === '重新開始', p);
    });
  },
  async 離線後重新開始() {
    let offline = true;
    await withTab({ answer: (i) => (i === 1 && offline ? { fail: 'InternetDisconnected' } : undefined) }, async (t) => {
      await t.run();
      await t.says('連不上官網');
      offline = false;
      check('離線：有說明，可以重新開始', (await t.panel()).main === '重新開始');
      await t.click(0);
      await t.says('抓好了');
      check('重新開始：從第 1 頁抓起，間隔也守住', t.requests.length === PAGES.length + 2 && paths(t)[2] === PAGES[0][0] && slowEnough(t), [paths(t), gaps(t)]);
    });
  },
  async 逾時() {
    // 不真的等 60 秒：60 秒的計時器改成 1.5 秒，其他不變。
    await withTab({ answer: () => ({ hang: true }), stubs: `{ const real = setTimeout; window.limits = 0; window.setTimeout = (f, ms) => real(f, ms === 60000 ? (limits++, 1500) : ms); }` }, async (t) => {
      await t.run();
      await sleep(500);
      check('逾時：時間到之前還在等', (await t.panel()).text.includes('第 1 頁'));
      await t.says('太久沒有回應', 5000);
      await sleep(2500);
      const p = await t.panel();
      check('逾時：每頁上限 60 秒，停下來、不自動重試', p.main === '重新開始' && p.text.includes('太久沒有回應') && t.requests.length === 1 && await t.eval('limits') === 1, [p, paths(t)]);
    });
  },
  async 等待中取消() {
    await withTab({}, async (t) => {
      await t.run();
      await t.says('第 2 頁');
      await t.click(1);
      const p = await t.panel();
      check('等待中取消：立刻顯示已取消', p.text === '已取消。' && p.main === '重新開始' && p.side === '關閉', p);
      await sleep(2600);
      check('等待中取消：不再送請求', t.requests.length === 1 && (await t.panel()).text === '已取消。', paths(t));
    });
  },
  async 連點取消() {
    await withTab({ answer: () => ({ hang: true }) }, async (t) => {
      await t.run();
      await t.eval(`{ const b = document.querySelector('#mai-app-export').shadowRoot.querySelectorAll('button')[1]; b.click(); b.click(); }`);
      const p = await t.panel();
      check('連點兩下「取消」：不會順便關掉面板', p?.text === '已取消。', p);
    });
  },
  async 關閉後重開() {
    await withTab({ answer: (i) => (i === 0 ? { hang: true } : undefined) }, async (t) => {
      await t.run();
      const at = performance.now();
      await t.click(1);
      check('抓取中取消：立刻顯示已取消', (await t.panel()).text === '已取消。');
      await sleep(600);
      await t.click(1);
      check('關閉：面板消失', await t.panel() === null);
      // 馬上再執行：舊的請求已中斷，新的流程也要從取消那時起等 2 秒。
      await t.run();
      await t.says('抓好了');
      const p = await t.panel();
      check('關閉後重開：只有一個面板、重抓 8 頁、第一個請求也等 2 秒', p.count === 1 && t.requests.length === PAGES.length + 1 && t.requests[1].start - at >= 2000 && gaps(t).slice(1).every((g) => g >= 2000), [p, paths(t), t.requests[1].start - at]);
    });
  },
  async 其他網站() {
    await Promise.all(['https://example.com/', 'https://maimaidx-eng.com.example.com/', 'http://maimaidx-eng.com/', 'https://maimaidx-eng.com:8443/'].map((url) => withTab({ url }, async (t) => {
      await t.run();
      check(`其他網站 ${url}：只提示，不發請求`, t.alerts.length === 1 && t.alerts[0].includes('請先用 Chrome 打開') && !t.requests.length && await t.panel() === null && await t.intact(), t.alerts);
    })));
    await withTab({ stubs: `Object.defineProperty(navigator, 'share', { value: undefined });` }, async (t) => {
      await t.run();
      check('不能分享的瀏覽器：先提示，不發請求', t.alerts[0]?.includes('不能分享檔案') && !t.requests.length, t.alerts);
    });
  },
  async 縮小版面() {
    const docs = {
      // 官網平常就是這樣：版面固定 480px，再縮小到手機寬。
      '官網的 480px 版面': documentHtml({ viewport: 'width=480,initial-scale=0.75,user-scalable=yes,shrink-to-fit=no' }),
      '沒有 viewport，版面 980px': documentHtml({ viewport: null }),
      '內容比手機寬，但沒縮小': documentHtml({ extra: '<style>body{width:720px}</style>' }),
      '玩家用手指放大': documentHtml(),
    };
    await Promise.all(Object.entries(docs).map(([name, doc], i) => withTab({ doc, answer: () => ({ hang: true }) }, async (t) => {
      await t.run();
      if (i === 3) await t.s('Emulation.setPageScaleFactor', { pageScaleFactor: 2 });
      // 換算成螢幕上看到的大小和位置。電腦忙的時候 resize 會晚到，最多等 5 秒。
      const near = (a, b) => Math.abs(a - b) < 3;
      const measure = () => t.eval(`(() => { const r = document.querySelector('#mai-app-export').shadowRoot, v = visualViewport, k = v.scale, d = r.querySelector('div').getBoundingClientRect(), b = r.querySelectorAll('button')[1].getBoundingClientRect(); return { scale: k, client: document.documentElement.clientWidth, inner: innerWidth, button: b.height * k, left: (d.left - v.offsetLeft) * k, right: (d.right - v.offsetLeft) * k, top: (d.top - v.offsetTop) * k, bottom: (d.bottom - v.offsetTop) * k }; })()`);
      const good = (m) => near(m.scale, [0.75, 360 / 980, 1, 2][i]) && near(m.button, 52) && near(m.left, 0) && near(m.right, 360) && near(m.bottom, 740) && m.top > 400;
      let m = await measure();
      for (const end = Date.now() + 5000; !good(m) && Date.now() < end; m = await measure()) await sleep(100);
      check(`縮小版面（${name}）：看起來跟平常一樣大，貼著畫面底部`, good(m), m);
      await t.shot(`layout-${i}`);
    })));
  },
  async 書籤壞掉() {
    // 載入程式的長度：最後一個「.」後面就是主程式。
    const head = bookmarklet.lastIndexOf('.') + 2;
    const cut = (n) => bookmarklet.slice(0, n);
    const middle = head + 1500;
    const cases = {
      '只剩一點主程式': cut(head + 1), '切在前段': cut(1000), '切在中段': cut(2500), '少 1 字': cut(bookmarklet.length - 1), '少 4 字': cut(bookmarklet.length - 4),
      '中間錯 1 字': cut(middle) + (bookmarklet[middle] === 'A' ? 'B' : 'A') + bookmarklet.slice(middle + 1),
    };
    await Promise.all(Object.entries(cases).map(([name, text]) => withTab({}, async (t) => {
      await t.run(text);
      check(`書籤壞掉（${name}）：跳出提示，不發請求`, t.alerts.length === 1 && t.alerts[0].includes('書籤不完整，請重新複製') && !t.requests.length && await t.panel() === null && await t.intact(), t.alerts);
    })));
    await withTab({}, async (t) => {
      await t.run(cut(300));
      check('切在載入程式裡：沒有提示（已知限制），頁面不變', !t.alerts.length && !t.requests.length && await t.intact(), t.alerts);
      check('網址正規化後一字不變', await t.eval(`new URL(${JSON.stringify(bookmarklet)}).href`) === bookmarklet);
    });
  },
};

const names = args.length ? args : Object.keys(scenarios);
await Promise.all(names.map(async (name) => {
  try { await scenarios[name](); } catch (e) { check(`${name}：執行錯誤`, false, e.stack); }
}));
console.log(`${passed}/${passed + failed} 通過，${(performance.now() / 1000).toFixed(0)} 秒`);
await finish(failed ? 1 : 0);
