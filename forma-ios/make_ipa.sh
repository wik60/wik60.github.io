#!/bin/bash
# Buduje Forma.ipa do wgrania przez SideStore. Uruchom na Macu: bash make_ipa.sh
set -e
cd "$(dirname "$0")"

# Najnowsza wersja strony z folderu forma/ (jeśli projekt leży w repo wik60.github.io)
if [ -f ../forma/index.html ]; then cp ../forma/index.html Forma/index.html; fi

rm -rf build Payload Forma.ipa
xcodebuild -project Forma.xcodeproj -target Forma -configuration Release -sdk iphoneos \
  SYMROOT="$PWD/build" CODE_SIGNING_ALLOWED=NO build | tail -n 3

APP="build/Release-iphoneos/Forma.app"
# Podpis "ad-hoc" z uprawnieniami, żeby SideStore widział HealthKit przy ponownym podpisaniu
codesign --force --sign - --entitlements Forma.entitlements "$APP"

mkdir Payload && cp -R "$APP" Payload/
zip -qry Forma.ipa Payload && rm -rf Payload
echo ""
echo "Gotowe: $PWD/Forma.ipa"
echo "Wyślij ten plik na iPhone'a (AirDrop albo iCloud Drive) i otwórz go w SideStore."
