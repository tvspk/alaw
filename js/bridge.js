// Android (APK): window.AlawAndroid = obal nativního mostu AlawNative. Most vidí i vložené rámy (video YouTube), proto chce
// u každého volání klíč; MainActivity.java ho vloží jen do vlastní stránky. V prohlížeči most není a nic se neděje.
// Musí být první import v app.js. Nová funkce mostu = přidat sem i do MainActivity.java (první parametr key).
const N = window.AlawNative, meta = document.querySelector('meta[name="alaw-key"]');
if (N && meta) {
  const key = meta.content;
  meta.remove();
  window.AlawAndroid = {
    fetch: (id, json) => N.fetch(key, id, json),
    version: () => N.version(key),
    open: url => N.open(key, url),
    saveFile: (name, mime, base64) => N.saveFile(key, name, mime, base64),
    media: json => N.media(key, json),
    print: title => N.print(key, title),
    setBars: (color, light) => N.setBars(key, color, light),
  };
}
