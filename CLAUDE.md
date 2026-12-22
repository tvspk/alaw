# Pravidla pro práci na Alaw (repozitář je VEŘEJNÝ)

Odpovídej česky. Uživatel není programátor: kroky na GitHubu mu dávej po jednom a čekej na „hotovo“.
**Stav projektu, rozhodnutí a další kroky: `HANDOFF.md` (přečti jako první).** Jak jednotlivé části fungují
(Bangor, přehrávač, zpěvník, učení…), je tam v oddílu „Technické podrobnosti částí“; tady jsou jen pravidla.

## Nikdy
- **Žádné osobní údaje** (skutečná jména, věk, vztahy). V ukázkách a testech obecná jména (Jana, Rozárka).
- Žádné tokeny, klíče ani párovací kódy. Klíče služeb (Gemini `alaw-ai`, Groq `alaw-groq`) jen v `localStorage` zařízení,
  nikdy v repozitáři ani záloze. Workflow odmítne commit s něčím jako token; zkušební tokeny v testech rozděl na dvě části.
- **Žádné texty písní chráněné autorským právem** (ani v testech, tam jen lidové písně). Písně dodává uživatel sám.
  Claude texty písní nepřepisuje ani nevypisuje (dělá to aplikace u zadavatele).
- Do soukromé schránky `tvspk/alaw-sync` Claude přístup nemá a mít nemá. Nikdy netestovat proti skutečnému GitHubu.

## Sestavení a vydání
- Bez sestavování: `index.html`, `css/`, `js/` (ES moduly). Po změně se přegeneruje `sw.js`: `python3 scripts/build_sw.py`
  (spouští ho sám hook `.claude/hooks/build.sh` po každé odpovědi; workflow kontroluje `--check`).
- Nová verze APK: zvyš `android/verze.txt` (versionCode +1) **a** `APP_VERSION` v `js/app.js`. Klíč jen v Secrets
  `ALAW_KEYSTORE`, `ALAW_KEYSTORE_PASSWORD` (alias `alaw`); jiný klíč = aktualizace nejde nainstalovat.
  Stránka v APK se servíruje z `https://appassets.androidplatform.net/` (kvůli YouTube a IndexedDB), neměnit.
  APK se tu nedá spustit – ověřuje se na telefonu.
  Záloha Androidu na Google je vypnutá (`allowBackup="false"`, uživatel, 22. 12. 2026): přenášela token a na novém telefonu vznikla druhá kopie téhož zařízení. Nezapínat.
  Nástroje z npm se ověřují podle otisků SHA-256 (`android/pripravit_nastroje.sh`, `android/build.sh`); měnit jen po kontrole nové verze.

## Testy (Playwright; spouštěj s `-u` a výstup do souboru, přes rouru se dlouhé testy zasekávaly)
- Jedna oblast: `python3 -u testy/test_<oblast>.py > /tmp/t.log` – `zaklad`, `sync`, `verze`, `hledani`, `hromadne`, `prepis`,
  `preklady`, `anglictina`, `prehravac`, `novinky`; prostředník `node testy/test_worker.mjs`.
- Všechny: `for t in testy/test_*.py; do python3 -u "$t" > /tmp/t.log 2>&1 || { echo "$t"; tail -20 /tmp/t.log; break; }; done`
- CSP nemá `'unsafe-eval'`: v testech nepoužívat `page.wait_for_function`, čekat smyčkou přes `page.evaluate` (funkce `wait`).
- Změna struktury cizího webu: `python3 testy/zdroje_naostro.py` (skutečná síť) a uprav napodobené stránky v `testy/test_hledani.py`.

## Data
- Formát písně v `js/model.js` (`v:1`, píseň → verze → verše). Nekompatibilní změna = zvýšit verzi a přidat převod.
  Data z cizích zdrojů (záloha, synchronizace) vždy přes `normalizeSong`.
- Ukládat jen přes `store`: písně `saveSong`/`deleteSong`, pokrok `saveProgress`/`resetProgress`/`moveProgress`
  (razítko času + náhrobek + naplánování synchronizace); nahrávku před písní jen `putAudioBlob`.
- Jen v zařízení, nesynchronizuje se: `alaw-prefs` (písmo, režim, rychlost, `prefs.bangor`…), `alaw-ai`, `alaw-groq`.
- Synchronizace (`js/sync.js`, UI `js/syncui.js`; protokol podle skillu „synchronizace-pres-github“): větev `al-<12 hex>`,
  `state` + kousky zvuku `a/<klíč>/<i>` (≤ 8 MiB), HKDF salt `Alaw sync v1`, QR (`js/qr.js`) `ALAW:` + 8 slov bez tokenu.
  Píseň = položka, novější `updatedAt` vyhrává (`stamp()` = hodiny GitHubu), smazání = náhrobek (`meta.tombs`),
  pokrok `prog[]` po záznamech. Formát `v:1`; nekompatibilní změna = zvýšit.

## Pravidla funkcí
- Most Androidu: Java `AlawNative`, každá funkce má první parametr `key` (most vidí i vložené video YouTube); stránka používá obal
  `window.AlawAndroid` z `js/bridge.js` (první import v `app.js`). Test: `testy/test_most.py`.
- Stahování jen přes `js/net.js` (Android most `AlawAndroid.fetch`; prohlížeč přímo jen weby v `CORS_OK` a CSP `connect-src`,
  jinak prostředník `worker/`). Zdroje textů v `js/sources.js`.
- Verze textu: učí se vždy hlavní verze (`song.primary`), nejvýš 3 verze; sporná místa (`line.vars`) jen u hlavní verze.
- Texty z hledání a nahrávek se ukládají jen po potvrzení uživatelem; časy z LRCLIB jen při shodné délce nahrávky.
- Gemini (`js/ai.js`): model se vybírá automaticky (nejnovější `gemini-X-flash`), nezadávat pevně.
- Přepis z nahrávky nikdy nepřepíše hlavní text: přidá se jako další verze (výjimka: „Znovu přepsat“ nahrazuje starý přepis Bangoru).
- Bangor (`bangor/`, `js/stt.js`): server jen `127.0.0.1:8765`, CORS jen `tvspk.github.io` a localhost. Změna závislostí
  ve spouštěči = zvýšit značku `pripraveno-N.txt`; podstatné zlepšení programu = zvýšit `stt.BANGOR_GOOD`.
  Čekání mezi dotazy přes `stt.sleep` (`js/timer-worker.js`), ne `setTimeout` (Chrome brzdí časovače skryté stránky).
- Přehrávač: hrát smí jen jeden `Player`; prvky u spodního okraje posunout pro `body.mini-on`.
- **Jazyk rozhraní CZ / EN (britská angličtina):** každý text pro uživatele jako `t('český text', { proměnné })`, množné číslo
  `pl(n, '{n} píseň', '{n} písně', '{n} písní')`, vždy v jednoduchých uvozovkách (test z nich sestavuje seznam). Nový text →
  anglický překlad do `js/i18n-en.js` (verš = line, sloka = verse, text písně = lyrics, nahrávka = recording, procvičit = practise).
  Data písní se nepřekládají. Proměnnou ani parametr nepojmenovávej `t`. Test: `testy/test_anglictina.py`.
- Překlad verše číst a zapisovat jen přes `model.trOf`/`setTr` (český v poli verše, anglický v `line.en`).
- Nová služba/přístup v Nastavení → téma nápovědy v `TOPICS` (`js/help.js`); postupy cizích webů ověřit webovým hledáním.
