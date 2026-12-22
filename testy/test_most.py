# Most Androidu: vlastní stránka ho používá přes klíč (js/bridge.js), vložené video YouTube ne. APK tu spustit nejde,
# proto je nativní strana napodobená a v MainActivity.java se kontroluje, že klíč chce každá funkce mostu.
# Spuštění: python3 -u testy/test_most.py
import re, threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
KEY = 'zkusebniklic123'

def check(cond, msg):
    if not cond:
        raise AssertionError(msg)
    print('  ✓', msg)

def main():
    java = (ROOT / 'android/proj/src/cz/tvspk/alaw/MainActivity.java').read_text(encoding='utf-8')
    fns = re.findall(r'@JavascriptInterface\s+public \w+ (\w+)\(([^)]*)\) \{\s*([^\n]*)', java)
    check(len(fns) == java.count('@JavascriptInterface') and len(fns) >= 7, f'nalezeny všechny funkce mostu ({len(fns)})')
    for name, args, first in fns:
        check(args.startswith('String key') and first.startswith('if (!ok(key)) return'), f'{name}: bez klíče nic neudělá')
    js = (ROOT / 'js/bridge.js').read_text(encoding='utf-8')
    for name, args, _ in fns:
        m = re.search(rf'N\.{name}\(key((?:, \w+)*)\)', js)
        check(m and m.group(1).count(',') == args.count(','), f'{name}: obal má stejný počet parametrů')
    check('r.isForMainFrame()) in = withKey(in)' in java, 'klíč se vkládá jen do hlavního rámu')

    class Q(SimpleHTTPRequestHandler):
        def log_message(self, *a): pass
    srv = ThreadingHTTPServer(('127.0.0.1', 0), partial(Q, directory=str(ROOT)))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    url = f'http://127.0.0.1:{srv.server_address[1]}/'
    html = (ROOT / 'index.html').read_text(encoding='utf-8')
    check(html.count('<head>') == 1, 'index.html má místo pro klíč')
    with sync_playwright() as p:
        b = p.chromium.launch(); ctx = b.new_context(service_workers='block'); page = ctx.new_page()
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))
        page.add_init_script("""window.__calls = []; const rec = n => (...a) => { window.__calls.push([n, ...a]); return n === 'version' ? '9.9.9' : undefined; };
          window.AlawNative = Object.fromEntries(['fetch', 'version', 'open', 'saveFile', 'media', 'print', 'setBars'].map(n => [n, rec(n)]));""")
        page.route(url, lambda r: r.fulfill(body=html.replace('<head>', f'<head><meta name="alaw-key" content="{KEY}">'), content_type='text/html; charset=utf-8'))
        page.route('https://www.youtube.com/**', lambda r: r.fulfill(body='<p>video</p>', content_type='text/html'))
        page.route('https://api.github.com/**', lambda r: r.abort())
        page.goto(url); page.wait_for_selector('text=Croeso!')
        check(page.evaluate("typeof AlawAndroid.fetch") == 'function' and page.evaluate("AlawAndroid.version()") == '9.9.9', 'stránka most má')
        calls = page.evaluate('window.__calls')
        check(any(c[0] == 'setBars' for c in calls) and all(c[1] == KEY for c in calls), 'aplikace ho volá s klíčem')
        check(page.evaluate("(async () => (await import('./js/net.js')).isAndroid())()"), 'aplikace pozná Android')
        check(page.evaluate("document.querySelector('meta[name=\"alaw-key\"]') === null"), 'klíč po startu na stránce nezůstane')
        page.evaluate("() => { const f = document.createElement('iframe'); f.src = 'https://www.youtube.com/embed/x'; document.body.append(f); }")
        page.wait_for_timeout(500)
        fr = next(f for f in page.frames if 'youtube' in f.url)
        check(fr.evaluate("typeof window.AlawAndroid") == 'undefined', 'video nemá obal mostu')
        check(fr.evaluate("(() => { try { return parent.document.title; } catch (e) { return null; } })()") is None, 'video se ke stránce ani ke klíči nedostane')
        check(not errors, f'bez chyb skriptu {errors}')
        b.close()
    srv.shutdown()
    print('Most: všechny testy prošly.')

if __name__ == '__main__':
    main()
