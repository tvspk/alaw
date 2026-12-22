#!/bin/sh
# Stavba APK Alaw:  sh android/build.sh
# Verze je v android/verze.txt („versionCode versionName“). versionCode musí být u každé aktualizace vyšší.
# Podpisový klíč: v GitHub Actions z tajemství ALAW_KEYSTORE (base64 .jks) a ALAW_KEYSTORE_PASSWORD,
# místně ze souborů key/alaw.jks a key/heslo.txt (nejsou v repozitáři). Bez klíče se APK podepíše
# jednorázovým klíčem jen na zkoušku (release=no, nejde nainstalovat přes vydanou verzi).
set -e
cd "$(dirname "$0")"
read VC VN < verze.txt
[ -d tools ] || sh pripravit_nastroje.sh
T=tools; AJ=$T/drxiaozhi-minapk-0.4.0/package/tools; AAPT=$T/aaptjs3-2.0.2/package/bin/x64/linux/aapt2
# těsně před použitím ještě jednou (mezitím běžely testy): bez shody se podpisový klíč vůbec nevybalí
(cd $T && sha256sum -c --quiet - <<'OTISKY'
6cea1df3efb77103ac3e2beb9bf4718964b0e0869ab16d39d29d5cbae1c147ad  drxiaozhi-minapk-0.4.0/package/tools/android.jar
eefdd6aed9db9fb849e4c98a50d8741e19d1b674ba6547220bcb9c3ed152123a  drxiaozhi-minapk-0.4.0/package/tools/apksigner.jar
d43c8a94c9b1f1da1a7cc49c32b81e8cee1708b37ee8b530a81a0688222b42c0  drxiaozhi-minapk-0.4.0/package/tools/d8.jar
c8f5e66787ea6e4e0394ba3051c86a4edc50683ce9850f71739646529a99a2d7  drxiaozhi-minapk-0.4.0/package/tools/ecj-3.45.0.jar
e4dff6060827a3e401bce376e47916f2f93a89602af54973ffd3fdfc2528be3f  aaptjs3-2.0.2/package/bin/x64/linux/aapt2
OTISKY
) || { echo "CHYBA: nástroje v android/tools se liší od ověřených. Nestavím." >&2; exit 1; }
rm -rf build proj/assets && mkdir -p build/classes build/dex build/key out proj/assets/www
if [ -n "$ALAW_KEYSTORE" ] && [ -n "$ALAW_KEYSTORE_PASSWORD" ]; then
  printf %s "$ALAW_KEYSTORE" | tr -d ' \r\n' | base64 -d > build/key/ks.jks; PW="$ALAW_KEYSTORE_PASSWORD"; KS=build/key/ks.jks; REL=yes
elif [ -f key/alaw.jks ]; then
  PW=$(head -n1 key/heslo.txt | tr -d '\r'); KS=key/alaw.jks; REL=yes
else
  PW=zkusebni-heslo; KS=build/key/test.jks; REL=no
  keytool -genkeypair -keystore $KS -alias alaw -keyalg RSA -keysize 2048 -validity 30 -storepass $PW -keypass $PW -dname "CN=test" >/dev/null 2>&1
fi
# webová aplikace do assets (stejné soubory jako na GitHub Pages, bez service workeru)
cp -r ../index.html ../manifest.webmanifest ../css ../js ../icons proj/assets/www/
$AAPT compile --dir proj/res -o build/res.zip
$AAPT link -o build/base.apk -I $AJ/android.jar --manifest proj/AndroidManifest.xml -A proj/assets build/res.zip \
  --min-sdk-version 26 --target-sdk-version 34 --version-code "$VC" --version-name "$VN" --replace-version
java -jar $AJ/ecj-3.45.0.jar -8 -nowarn -encoding UTF-8 -cp $AJ/android.jar -d build/classes proj/src
java -cp $AJ/d8.jar com.android.tools.r8.D8 --lib $AJ/android.jar --min-api 26 --release --output build/dex $(find build/classes -name '*.class')
(cd build/dex && zip -q ../base.apk classes.dex)
python3 -I scripts/zipalign.py build/base.apk build/aligned.apk
java -jar $AJ/apksigner.jar sign --ks $KS --ks-key-alias alaw --ks-pass pass:"$PW" --key-pass pass:"$PW" \
  --min-sdk-version 26 --out out/alaw.apk build/aligned.apk
rm -rf build/key
java -jar $AJ/apksigner.jar verify -v --print-certs out/alaw.apk | grep -E "Verified|SHA-256|DN" | tee build/certs.txt
# vydávat se smí jen APK podepsané stálým klíčem (jinak by aktualizace nešla nainstalovat přes předchozí verzi)
CERT=c633f3c876b1591610982cec07a6fa1da1c1fec1da44c5dde5cc894bc5a46da7
if [ "$REL" = yes ] && ! grep -q "certificate SHA-256 digest: $CERT" build/certs.txt; then
  echo "CHYBA: APK je podepsané jiným klíčem, než má Alaw. Nevydávám."; exit 1
fi
echo "$VN" > build/version; echo "$REL" > build/release
echo "HOTOVO: android/out/alaw.apk (verze $VN, versionCode $VC, vydání: $REL)"
