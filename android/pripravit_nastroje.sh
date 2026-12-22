#!/bin/sh
# Stáhne nástroje pro stavbu APK z npm (Google Maven není potřeba). Spustit jednou.
set -e
cd "$(dirname "$0")"
mkdir -p tools && cd tools
for p in @drxiaozhi/minapk@0.4.0 aaptjs3@2.0.2; do npm pack "$p" >/dev/null 2>&1; done
# Balíčky jsou od třetích stran a apksigner dostává podpisový klíč: rozbalí se jen přesně ty, které byly ověřené
# 22. 12. 2026 (otisky SHA-256). Při změně verze otisky aktualizovat až po kontrole nového balíčku.
sha256sum -c --quiet - <<'OTISKY' || { echo "CHYBA: stažené nástroje se liší od ověřených. Nestavím." >&2; rm -f *.tgz; exit 1; }
26031bd1acb577edce91675ae92daf63cf85795d4e2399333edeb994dd9197e9  aaptjs3-2.0.2.tgz
d22fccaba9a909cf02f196c91ca1e45ac9cb4b32c6e16cf0493182d26c071417  drxiaozhi-minapk-0.4.0.tgz
OTISKY
for f in *.tgz; do d=${f%.tgz}; mkdir -p "$d" && tar xzf "$f" -C "$d"; done
chmod +x aaptjs3-2.0.2/package/bin/x64/linux/aapt2
echo "Nástroje připravené v tools/"
