# Shot für macOS

Screenshot-App für den Mac, ab macOS 15. Sie ist das Screenshot-Modul aus Control als eigenständige App: gleiche
Funktion, gleiches Design (dunkle Karten, Akzent `#5B8DEF`, Lexend und die Lucide-Symbole), aber ohne alles, was nur
Control betrifft.

## Was sie kann

- **Aufnehmen**: Bereich, Fenster oder Bildschirm (ScreenCaptureKit). Die Auswahl zeigt ein eingefrorenes Standbild,
  hebt das Fenster unter der Maus hervor, hat eine Lupe mit Farbwert (C kopiert die Farbe) und kann den Mauszeiger
  mit aufs Bild nehmen (M schaltet um).
- **Danach**: Das Bild liegt in der Zwischenablage und als PNG im Speicherordner (`Bilder/Shot`, nach Monaten
  sortiert). Eine Kurzinfo unten in der Mitte des Bildschirms führt in den Editor.
- **Editor**: Pfeil, Linie, Rechteck, Ellipse, Stift, Marker, Text, Nummern, Verpixeln, Zuschneiden, Zoom.
- **Verlauf**: alle Aufnahmen und Uploads als Karten mit Vorschau, Doppelklick bearbeitet, Rechtsklick zeigt das Menü.
- **Tastenkürzel** für das ganze System, frei belegbar. Ein Kürzel, das ein anderes Programm schon hält, zeigt die
  Seite rot.
- **Menüleiste**: Symbol mit Schnellzugriff. Das Fenster zu schließen beendet die App nicht.
- **Hochladen (optional)**: Mit einem eigenen Upload-Server (zum Selbsthosten, Paket und Anleitung unter
  `https://shot.svx.gg/server`) lädt Shot Aufnahmen, Dateien und Text hoch, kopiert den Link und kürzt Adressen.
  Dazu im Finder: Rechtsklick, Dienste, "Mit Shot hochladen". Ohne Server blendet die App alles aus, was hochladen
  würde.
- **Aktualisierung**: In den Einstellungen unter Info sucht Shot auf `https://shot.svx.gg` nach einer neuen
  Version und führt zum Download. Nichts installiert sich von selbst.

Vorgaben der Tastenkürzel:

| Aktion | Kürzel |
| --- | --- |
| Bereich aufnehmen | Umschalt+Befehl+2 |
| Bereich aufnehmen und bearbeiten | Control+Umschalt+Befehl+2 |
| Bildschirm aufnehmen | Umschalt+Befehl+1 |
| Aktives Fenster aufnehmen | Wahl+Umschalt+Befehl+1 |
| Bereich aufnehmen und hochladen | Wahl+Umschalt+Befehl+2 |
| Letzte Aufnahme hochladen | Wahl+Umschalt+Befehl+U |
| Zwischenablage hochladen | Control+Wahl+Befehl+U |
| Link aus der Zwischenablage kürzen | Control+Wahl+Befehl+K |

Umschalt+Befehl+3, 4 und 5 bleiben bei macOS.

## Aufbau

```
App/
  Shot.xcodeproj      Xcode-Projekt (Ordner synchronisiert: neue Dateien brauchen keine Projektänderung)
  Config/Info.plist   Finder-Dienst, Hinweis für das lokale Netz
  tools/fonts.sh      lädt Lexend und Lucide beim Bauen mit fester Prüfsumme (nie ins Repo)
  Shot/
    App/          Einstieg (Fenster, Menüleiste), AppModel, Kurzinfo (Hud.swift)
    Shell/        Hauptfenster mit Seitenleiste, Einstellungen, Schnellzugriff der Menüleiste, Suche nach Updates
    Design/       Farben, Schriften, Symbole, Bausteine der Seiten, Menüs, Bewegung
    Screenshots/  Aufnahme, Auswahl, Editor, Verlauf, Tastenkürzel, Upload
    Support/      Schlüsselbund, Datum und Text, Farbreihe der Menüs
```

Kein Paket von außen, SwiftUI mit Observation, Swift 5. Die App läuft nicht in der Sandbox (Tastenkürzel für das
ganze System, Aufnahme fremder Fenster).

## Einrichtung

1. `App/Shot.xcodeproj` in Xcode (16 oder neuer) am Mac öffnen und unter Signing das eigene Team wählen.
2. Bauen und starten (Product, Run). Die Schriften lädt der Build-Schritt "Schriften laden" einmal nach
   `App/.cache/fonts`; ohne Netz baut die App mit Systemschrift.
3. Beim ersten Aufnehmen fragt macOS nach der Erlaubnis für Bildschirmaufnahmen (Datenschutz und Sicherheit,
   Bildschirm- und Systemaudioaufnahme). Danach Shot einmal neu starten.

Läuft Control mit eingeschaltetem Modul Screenshots auf demselben Mac, belegen beide dieselben Kürzel. Dann das
Modul in Control ausschalten oder die Kürzel in einer der beiden Apps ändern.

## Weitergeben

In Xcode Product, Archive, dann Distribute App. Mit einer Developer-ID signiert und notarisiert startet die App bei
anderen ohne Rückfrage. Ohne Notarisierung muss der erste Start in den Systemeinstellungen unter Datenschutz und
Sicherheit erlaubt werden.

Versionsnummern (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`) werden in Xcode gesetzt.

Für die Seite: die exportierte `Shot.app` als ZIP packen und mit `tools/publish-app.ps1` bereitlegen (siehe
`Web/README.md`). Die Seite bietet sie dann zum Laden an, und Shot meldet die neue Version in den Einstellungen.

## Upload-Server

Den Server hostet jeder selbst. Das fertige Paket (PHP ab 8.1, keine Datenbank) und die Einrichtung gibt es unter
`https://shot.svx.gg/server`; der Quelltext des Servers liegt nicht in diesem Repo. Danach in Shot unter
Einstellungen, Upload-Server die Adresse und das Token eintragen. Das Token liegt im Schlüsselbund dieses Macs, nie
in einer Datei.

Wer lieber einen eigenen Server schreibt: Shot erwartet diese Schnittstelle, jede Anfrage trägt
`Authorization: Bearer <Token>` und bekommt JSON zurück:

| Anfrage | Zweck | Antwort |
| --- | --- | --- |
| `GET /api/ping` | Verbindung prüfen | `name`, `max_upload` (Bytes) |
| `POST /api/upload` | Datei hochladen, `multipart/form-data` mit `file`, dazu `source` (`mac`) und `device` (Name des Macs) | `id`, `url`, `raw`, `delete`, `type`, `name`, `size`, `width`, `height` |
| `DELETE /api/files/<id>` | Datei löschen | beliebiges JSON |
| `POST /api/shorten` | Adresse kürzen, Formularfelder `url` und optional `slug` | `id`, `url`, `target` |
| `DELETE /api/links/<id>` | Kurzlink löschen | beliebiges JSON |
| `POST /api/admin-link` | Einmal-Link in die Verwaltung im Browser | `url` |

`url` ist die Ansichtsseite, `raw` die Datei selbst. Fehler kommen mit passendem Status und `{"error": "Text"}`; den
Text zeigt Shot an. Unverschlüsselt (`http://`) spricht die App nur mit Servern im eigenen Netz.

## Wo was liegt

- Aufnahmen: `~/Pictures/Shot`, der Ordner lässt sich in den Einstellungen ändern.
- Verlauf: `~/Library/Application Support/Shot/history.json`, höchstens 1000 Einträge.
- Einstellungen: die Vorgaben der App (`defaults`, Schlüssel `shot.*`).
- Token des Upload-Servers: Schlüsselbund, Dienst `gg.svx.shot`.

## Stand

Aus dem Modul von Control herausgelöst, das am Mac gebaut und im Einsatz ist. In dieser eigenständigen Form ist die
App noch nicht in Xcode gebaut: Hülle (Fenster, Seitenleiste, Einstellungen, Menüleiste) und das Verhalten ohne
Upload-Server sind neu. Der erste Bau am Mac zeigt, was nachzuziehen ist.
