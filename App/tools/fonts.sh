#!/bin/sh
# Schriften fuer die App: Lexend (SIL Open Font License 1.1) und die Linien-Symbole von Lucide (ISC). Sie liegen
# nie im Repo: Xcode laedt sie beim Bauen einmal nach App/.cache/fonts (mit fester Pruefsumme) und legt sie samt
# ihren Lizenztexten ins App-Paket (Fonts/). Ohne Netz baut die App trotzdem, dann mit Systemschrift und SF Symbols.
set -u

ROOT="${PROJECT_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"
CACHE="$ROOT/.cache/fonts"
LEXEND="https://raw.githubusercontent.com/googlefonts/lexend/7894f02b2e7eabc48595f1d4eff3b17b48c6e651"
LUCIDE="https://cdn.jsdelivr.net/npm/lucide-static@0.469.0"
mkdir -p "$CACHE"

sha() { shasum -a 256 "$1" | cut -d' ' -f1; }

# fetch <Adresse> <Dateiname> <SHA-256>
fetch() {
  f="$CACHE/$2"
  if [ -f "$f" ] && [ "$(sha "$f")" = "$3" ]; then return 0; fi
  if ! curl -fsSL --max-time 60 -o "$f.part" "$1"; then
    echo "warning: $2 nicht geladen (kein Netz?), die App nimmt die Systemschrift"
    rm -f "$f.part"
    return 1
  fi
  if [ "$(sha "$f.part")" != "$3" ]; then
    echo "warning: Pruefsumme von $2 stimmt nicht, Datei verworfen"
    rm -f "$f.part"
    return 1
  fi
  mv "$f.part" "$f"
}

fetch "$LEXEND/fonts/lexend/ttf/Lexend-Regular.ttf" Lexend-Regular.ttf e2082c28389e9871d5d77ae9163d5c0c1c259fe39bdac91f73d56a600b61f60f
fetch "$LEXEND/fonts/lexend/ttf/Lexend-Medium.ttf" Lexend-Medium.ttf ac109d3848ff23f1dda6cdb2f5e5bdb335811967fc4fb60b5f7b9df5a301c5ba
fetch "$LEXEND/fonts/lexend/ttf/Lexend-SemiBold.ttf" Lexend-SemiBold.ttf 204875848cc7981290a75f8be0e64b335b6d8f6ec6cc3ea05d907a37adab8b7b
fetch "$LEXEND/fonts/lexend/ttf/Lexend-Bold.ttf" Lexend-Bold.ttf 4509838acc21f2c066e9874c9c5eb52b9b8cdac1771a9c1fe9e7e2cda41ce082
fetch "$LEXEND/OFL.txt" Lexend-OFL.txt 5da8505887d0fa7fe963445fd58852707fda34adfeb65af25c99d152bab285bd
fetch "$LUCIDE/font/lucide.ttf" lucide.ttf b2fe660e3490519f9095abcbd3e3f1b0de4cf7e1139072b25eeaf4648ee8f073
fetch "$LUCIDE/LICENSE" Lucide-LICENSE.txt 1e7290b35280a048667bbf0ebabac1c7fd52a75300e8b2946ac165715997f2bc

# Beim Bauen in Xcode: ins App-Paket
if [ -n "${TARGET_BUILD_DIR:-}" ] && [ -n "${UNLOCALIZED_RESOURCES_FOLDER_PATH:-}" ]; then
  DEST="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/Fonts"
  mkdir -p "$DEST"
  for n in Lexend-Regular.ttf Lexend-Medium.ttf Lexend-SemiBold.ttf Lexend-Bold.ttf lucide.ttf Lexend-OFL.txt Lucide-LICENSE.txt; do
    if [ -f "$CACHE/$n" ]; then cp "$CACHE/$n" "$DEST/$n"; fi
  done
fi
exit 0
