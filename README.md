# shot.svx.gg

**Shot** ist eine Screenshot-App für macOS: Bereich, Fenster oder Bildschirm aufnehmen, im
Editor markieren, kopieren und sichern, alles über Tastenkürzel und ein Symbol in der
Menüleiste. Wer einen eigenen Upload-Server hat, lädt Aufnahmen, Dateien und Text hoch und
bekommt den Link in die Zwischenablage. Die App ist das Screenshot-Modul aus Control als
eigenständige App, gedacht zum Weitergeben an Freunde.

## Aufbau

```
shot.svx.gg/
  App/    Mac-App Shot (Swift, SwiftUI, Xcode-Projekt), wird nicht deployed, siehe App/README.md
  Web/    Seite unter shot.svx.gg (PHP, Docroot Web/public/), noch leer
```

## Einrichtung

1. `App/Shot.xcodeproj` in Xcode (16 oder neuer) am Mac öffnen, unter Signing das eigene
   Team wählen, bauen und starten. Die App braucht macOS 15 oder neuer.
2. Beim ersten Aufnehmen fragt macOS nach der Erlaubnis für Bildschirmaufnahmen. Danach
   Shot einmal neu starten.
3. Optional in den Einstellungen einen Upload-Server eintragen (Adresse und Token). Ohne
   Server bleibt alles auf dem Mac. Die Schnittstelle des Servers steht in `App/README.md`.

## Deployment

- App: in Xcode archivieren (Product, Archive) und die signierte App weitergeben, siehe
  `App/README.md`.
- Web: `Web/` wird per SFTP auf den Webserver von `shot.svx.gg` geladen.

## Repository

`https://github.com/siveax/shot.svx.gg` (öffentlich)
