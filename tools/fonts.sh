#!/bin/sh
# Lexend (SIL Open Font License 1.1) fuer die Seite von Shot: feste Version und Pruefsumme, nie im Repo.
# Legt die Dateien samt Lizenztext nach Web/public/assets/fonts. Ohne sie zeigen die Seiten die Systemschrift.
#
#   sh tools/fonts.sh
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/Web/public/assets/fonts"
LEXEND="https://raw.githubusercontent.com/googlefonts/lexend/7894f02b2e7eabc48595f1d4eff3b17b48c6e651"
mkdir -p "$DEST"

sha() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

# fetch <Adresse> <Dateiname> <SHA-256>
fetch() {
  f="$DEST/$2"
  if [ -f "$f" ] && [ "$(sha "$f")" = "$3" ]; then return 0; fi
  if ! curl -fsSL --max-time 60 -o "$f.part" "$1"; then
    echo "Nicht geladen: $2"
    rm -f "$f.part"
    return 1
  fi
  if [ "$(sha "$f.part")" != "$3" ]; then
    echo "Pruefsumme falsch, verworfen: $2"
    rm -f "$f.part"
    return 1
  fi
  mv "$f.part" "$f"
  echo "Geladen: $2"
}

ok=0
fetch "$LEXEND/fonts/lexend/ttf/Lexend-Regular.ttf" Lexend-Regular.ttf e2082c28389e9871d5d77ae9163d5c0c1c259fe39bdac91f73d56a600b61f60f || ok=1
fetch "$LEXEND/fonts/lexend/ttf/Lexend-Medium.ttf" Lexend-Medium.ttf ac109d3848ff23f1dda6cdb2f5e5bdb335811967fc4fb60b5f7b9df5a301c5ba || ok=1
fetch "$LEXEND/fonts/lexend/ttf/Lexend-SemiBold.ttf" Lexend-SemiBold.ttf 204875848cc7981290a75f8be0e64b335b6d8f6ec6cc3ea05d907a37adab8b7b || ok=1
fetch "$LEXEND/fonts/lexend/ttf/Lexend-Bold.ttf" Lexend-Bold.ttf 4509838acc21f2c066e9874c9c5eb52b9b8cdac1771a9c1fe9e7e2cda41ce082 || ok=1
fetch "$LEXEND/OFL.txt" Lexend-OFL.txt 5da8505887d0fa7fe963445fd58852707fda34adfeb65af25c99d152bab285bd || ok=1

echo "Schriften liegen in $DEST"
exit $ok
