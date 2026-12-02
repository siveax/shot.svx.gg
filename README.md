# shot.svx.gg

**Shot** ist eine Screenshot-App für macOS: Bereich, Fenster oder Bildschirm aufnehmen, im
Editor markieren, kopieren und sichern, alles über Tastenkürzel und ein Symbol in der
Menüleiste. Mit einem eigenen Upload-Server lädt sie Aufnahmen, Dateien und Text hoch und
legt den Link in die Zwischenablage. Die App ist das Screenshot-Modul aus Control als
eigenständige App, gedacht zum Weitergeben an Freunde.

Die Seite `https://shot.svx.gg` stellt die App vor und bietet die Pakete zum Laden an: die
fertige App und den Upload-Server zum Selbsthosten. App und Server finden dort auch neue
Versionen.

## Aufbau

```
shot.svx.gg/
  App/      Mac-App Shot (Swift, SwiftUI, Xcode-Projekt), wird nicht deployed, siehe App/README.md
  Web/      Seite unter shot.svx.gg (PHP, Docroot Web/public/), siehe Web/README.md
  tools/    fonts.sh (Schrift der Seite laden), publish-app.ps1 (fertige App für die Seite bereitlegen)
```

Der Quelltext des Upload-Servers liegt nicht in diesem Repo. Das Paket gibt es auf der Seite.

## Einrichtung

1. `App/Shot.xcodeproj` in Xcode (16 oder neuer) am Mac öffnen, unter Signing das eigene
   Team wählen, bauen und starten. Die App braucht macOS 15 oder neuer.
2. Beim ersten Aufnehmen fragt macOS nach der Erlaubnis für Bildschirmaufnahmen. Danach
   Shot einmal neu starten.
3. Optional den Upload-Server einrichten (Paket und Anleitung unter
   `https://shot.svx.gg/server`) und in den Einstellungen der App Adresse und Token
   eintragen. Ohne Server bleibt alles auf dem Mac.

## Deployment

- App: in Xcode archivieren (Product, Archive) und die signierte App weitergeben, siehe
  `App/README.md`. Für die Seite mit `tools/publish-app.ps1` bereitlegen.
- Web: `Web/` wird per SFTP auf den Webserver von `shot.svx.gg` geladen, mitsamt `.env` und
  den Paketen in `Web/downloads/` (beides nicht im Repo), siehe `Web/README.md`.

## Repository

`https://github.com/siveax/shot.svx.gg` (öffentlich)
