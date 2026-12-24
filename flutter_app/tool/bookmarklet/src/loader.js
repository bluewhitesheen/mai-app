// 書籤最前面的載入程式。後面接 `Z<base64>`，也就是把整份主程式當成屬性名稱來讀。
// 書籤從 base64 中間被切斷時語法仍然正確，gzip 檢查碼會對不上，才有機會跳出提示。
// 建置時會去掉註解和換行，所以每個敘述都要有分號，字串只能用雙引號。
void new Proxy({}, { async get(o, k) {
try {
Function(await new Response(new Blob([Uint8Array.from(atob(k.slice(1).replace(/[$]/g, "+").replace(/_/g, "/")), c => c.charCodeAt())]).stream().pipeThrough(new DecompressionStream("gzip"))).text())();
} catch (e) {
alert("書籤不完整，請重新複製；還是不行請更新 Chrome (" + e + ")");
}
} }).
