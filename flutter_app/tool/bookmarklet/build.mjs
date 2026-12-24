// 產生匯出書籤：node tool/bookmarklet/build.mjs
//
// 輸出 assets/bookmarklet.txt，內容只有一行：
//   javascript:<編碼過的 src/loader.js>Z<gzip＋base64 的 src/main.js>
// 說明見 README.md。
import { readFileSync, writeFileSync } from 'node:fs';
import { Script } from 'node:vm';
import { gzipSync } from 'node:zlib';

// Android 的單行輸入欄最多 5000 字元，更長的會被無聲切掉。留 100 字元餘裕。
const MAX_LENGTH = 4900;

// 去掉整行註解、行首空白和空行。
const strip = (name, join) => readFileSync(new URL(`src/${name}`, import.meta.url), 'utf8')
  .split(/\r?\n/).map((l) => l.trim()).filter((l) => l && !l.startsWith('//')).join(join);

const loader = strip('loader.js', '');
let code = strip('main.js', '\n');
// 語法錯就在這裡停。
new Script(`(function(){${code}\n})`);

// memLevel 會影響大小，挑最小的。
const pack = (s) => [...Array(9)].map((_, i) => gzipSync(s, { level: 9, memLevel: i + 1 }))
  .reduce((a, b) => (b.length < a.length ? b : a));
let gz = pack(code);
// 補換行直到長度是 3 的倍數，base64 才不會出現 =。
while (gz.length % 3) gz = pack(code += '\n');
// gzip 檔頭的作業系統代碼固定成「不明」，各平台建置結果才會一樣。
gz[9] = 255;

const encode = (s) => encodeURI(s).replace(/#/g, '%23').replace(/'/g, '%27');
const payload = gz.toString('base64').replace(/\+/g, '$').replace(/\//g, '_');
const url = `javascript:${encode(loader)}Z${payload}`;

console.log(`書籤 ${url.length} 字元（上限 ${MAX_LENGTH}；載入程式 ${url.length - payload.length}、主程式 ${payload.length}）`);
if (url.length > MAX_LENGTH) throw new Error(`太長，超出 ${url.length - MAX_LENGTH} 字元，沒有寫檔`);
if (!/^[\x21-\x7e]+$/.test(url) || /[<>"'`#\\]/.test(url)) throw new Error('有不安全的字元，沒有寫檔');
new Script(decodeURIComponent(url.slice('javascript:'.length)));
writeFileSync(new URL('../../assets/bookmarklet.txt', import.meta.url), url);
