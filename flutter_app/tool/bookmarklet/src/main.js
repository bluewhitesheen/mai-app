// 匯出書籤的主程式：依序抓 maimai DX NET 的 8 頁，壓縮成一個檔案，交給 Web Share。
// 只抓不解析，解析在 app 裡。頁面清單、間隔、登入判斷要跟 lib/data/net/ 一致。
//
// 建置時只會去掉整行註解和行首空白，所以每個敘述都要有分號，註解要自己一行。
// 書籤總長有上限（見 build.mjs），加功能前先看 README.md。
'use strict';
const D = document, N = navigator, ID = 'mai-app-export';
const HOST = location.host;
if (!/^https:\/\/maimaidx(-eng\.com|\.jp)$/.test(location.origin)) return alert('請先用 Chrome 打開 maimai DX NET 官網並登入，再執行這個書籤。');
if (!N.share) return alert('這個瀏覽器不能分享檔案，請改用手機的 Chrome。');

// 已經有面板就沿用，不會有兩個面板或兩個流程。
const old = D.getElementById(ID);
if (old) return old.go();

const EXPIRED = '登入已過期，請回首頁重新登入後再執行一次書籤。如果還是不行，官網可能在維護。';
const BASE = '/maimai-mobile/';
const PAGES = [
  ['home/', '玩家資料'],
  ...['BASIC', 'ADVANCED', 'EXPERT', 'MASTER', 'Re:MASTER', '宴'].map((d, i) => ['record/musicGenre/search/?genre=99&diff=' + (i === 5 ? 10 : i), d + ' 成績']),
  ['record/', '最近遊玩紀錄'],
];

const host = D.createElement('div');
host.id = ID;
// inline 的 !important 才壓得過頁面自己的 !important。
host.style = 'all:initial!important;display:block!important;position:fixed!important;transform:translateY(-100%)!important;overflow:auto!important;z-index:2147483647!important';
const root = host.attachShadow({ mode: 'open' });
// 固定內容，沒有任何外部資料。
root.innerHTML = '<style>div{background:#fff;color:#1a1a1a;font:16px/1.5 sans-serif;border-top:4px solid #0a58ca;padding:12px 16px;overflow-wrap:anywhere}b{font-size:18px}p{margin:8px 0;white-space:pre-line}progress{width:100%}button{font:700 18px sans-serif;width:100%;min-height:52px;margin-top:8px;border:0;border-radius:8px;background:#0a58ca;color:#fff}button+button{background:#e4e7eb;color:#1a1a1a}:disabled{opacity:.5}</style>' +
  '<div><b>匯出成績到 mai-app</b><p role=status></p><progress max=8></progress><button></button><button></button></div>';
const [box, status, bar, main, side] = root.querySelectorAll('div,p,progress,button');

// run：進行中的那一次（AbortController），沒有在抓就是 null。file：做好的檔案。
// closable：「取消」剛變成「關閉」時，過半秒才能按，免得想取消卻關掉做好的檔案。
let run, file, fileText, closable;
const show = (text, value, label) => {
  if (label && main.hidden) closable = performance.now() + 500;
  status.textContent = text;
  bar.value = value;
  main.hidden = !label;
  main.textContent = label;
  side.textContent = label ? '關閉' : '取消';
};
const stop = (text) => {
  run?.abort();
  run = null;
  show(text, 0, '重新開始');
};

const start = async () => {
  if (run) return;
  // 檔案還在就不重抓，但要讓人看到是什麼時候抓的。
  if (file) return show(fileText, 8, '傳到 mai-app');
  const me = run = new AbortController();
  const pages = [];
  // 抓取時不讓螢幕自己關掉。不支援或被拒絕就算了。
  const lock = N.wakeLock?.request('screen').catch(() => {});
  try {
    for (const [name, label] of PAGES) {
      show(`第 ${pages.length + 1} 頁／共 8 頁：${label}\n抓取時請停在這一頁，不要切換 app 或關螢幕。`, pages.length);
      // 上一個請求結束後至少等 2 秒。時間記在 document 上，關掉面板再重開也算在內。
      await new Promise((r) => setTimeout(r, D.maiAppLast ? D.maiAppLast + 2050 - performance.now() : 0));
      if (run !== me) return;
      const timer = setTimeout(() => stop('官網太久沒有回應，請確認網路後再試。'), 60000);
      let html;
      try {
        // 不跟隨轉址：這幾頁登入中都直接回 200，會轉址就是登入失效。
        const res = await fetch(BASE + name, { cache: 'no-store', redirect: 'manual', signal: me.signal });
        if (res.type === 'opaqueredirect') throw EXPIRED;
        if (res.status !== 200) throw `官網回應異常（HTTP ${res.status}），可能在維護，請晚點再試。`;
        html = await res.text();
      } finally {
        clearTimeout(timer);
        D.maiAppLast = performance.now();
      }
      if (/action=["'][^"']*maimai-mobile\/submit|ERROR CODE\s*[:：]?\s*\d/i.test(html)) throw EXPIRED;
      // 傳到一半斷掉，瀏覽器不一定會報錯。
      if (!/<\/html>/i.test(html)) throw '頁面沒有收完整，請再試一次。';
      // 表單的 token 和很長的值（成績頁加密過的 idx）可能跟登入有關，app 也用不到，清空再放進檔案。
      // 遊玩紀錄的 idx 是短的，app 要用，不能清。
      html = html.replace(/<input\b("[^"]*"|'[^']*'|[^"'>])*>/gi, (tag) => /\bname\s*=\s*["']?[^"'\s>]*token|\bvalue\s*=\s*["']?[^"'\s>]{41}/i.test(tag) ? tag.replace(/(\bvalue\s*=\s*)("[^"]*"|'[^']*'|[^\s>]*)/gi, '$1""') : tag);
      pages.push({ path: BASE + name, html });
    }
    show('正在壓縮…', 8);
    const now = new Date();
    const json = JSON.stringify({ format: 'mai-app-export', version: 1, host: HOST, exportedAt: now.toISOString(), pages });
    const blob = await new Response(new Blob([json]).stream().pipeThrough(new CompressionStream('gzip'))).blob();
    if (run !== me) return;
    // 檔名用玩家當地的時間。
    const local = new Date(now - now.getTimezoneOffset() * 60000).toISOString().slice(0, 19).replace(/\D/g, '-');
    file = new File([blob], `mai-app-${local}.txt`, { type: 'text/plain' });
    run = null;
    fileText = `抓好了！按下面的按鈕，再選 mai-app。\n這是 ${now.toLocaleString('zh-TW')} 的成績。要抓新的，請先按「關閉」再執行一次書籤。`;
    show(fileText, 8, '傳到 mai-app');
  } catch (e) {
    // 取消和逾時已經在 stop() 顯示過了。
    if (run === me) stop(typeof e === 'string' ? e : e.name === 'TypeError' ? '連不上官網，請確認網路後再試。' : `發生錯誤，請再試一次（${e.name}）。`);
  } finally {
    lock?.then((l) => l?.release());
  }
};

let last;
main.onclick = () => {
  if (!file) return start();
  // share() 要在點擊當下直接呼叫，前面不能有 await。
  const p = last = N.share({ files: [file] });
  const done = (text) => {
    if (last !== p) return;
    main.disabled = false;
    status.textContent = text;
  };
  main.disabled = true;
  // Android 有時不會回報結果，3 秒後讓人可以再按。
  setTimeout(() => { if (last === p) main.disabled = false; }, 3000);
  p.then(() => done('已經交給你選的 app。沒收到的話可以再按一次。'), (e) => done(e.name === 'AbortError' ? '沒有傳出去，可以再按一次。' : `分享失敗，請再按一次（${e.name}）。`));
};
side.onclick = () => {
  if (run) return stop('已取消。');
  if (performance.now() > closable) host.remove();
};

// 官網的版面比手機寬，會整頁縮小；也可能被玩家用手指放大。
// 所以面板跟著「看得到的範圍」貼底，字的大小也換算回來。
const V = visualViewport;
const fit = () => {
  box.style.zoom = Math.max(1 / V.scale, V.width / screen.width);
  for (const [k, v] of [['left', V.offsetLeft], ['top', V.offsetTop + V.height], ['width', V.width], ['max-height', V.height]]) host.style.setProperty(k, v + 'px', 'important');
};
V.onresize = V.onscroll = fit;
fit();
host.go = start;
D.documentElement.append(host);
start();
