# Changelog

Alle nennenswerten Änderungen an Folio stehen in dieser Datei.
Das Format folgt [Keep a Changelog](https://keepachangelog.com/de/1.1.0/), die Versionsnummern folgen [Semantic Versioning](https://semver.org/lang/de/).

Neue Einträge kommen unter **Unreleased**; `scripts/release.sh` macht daraus beim Release den Abschnitt der neuen Version.

## [Unreleased]

## [1.12.2] – 2026-12-01

### Behoben
- **IDE: Probleme nach dem Ausführen** (#403): Fehlerzeilen ganz am Ende der Ausgabe fehlten manchmal unter „Probleme“, weil das Prozessende vor der letzten Ausgabe ankam.

## [1.12.1] – 2026-12-01

### Behoben
- **iPad-Version baut wieder** (#402): Der Git-Teil der IDE (nur auf dem Mac) wird für iPad und iPhone nicht mehr mitgebaut.

## [1.12.0] – 2026-12-01

### Neu
- **IDE: Projektfenster** (#397, Zusatzfunktion): „Ablage › Projekt öffnen …“ (⇧⌘O) öffnet einen Ordner in einem eigenen Fenster mit Dateibaum, Tabs und dem Code-Editor von Folio (Hervorhebung, Vervollständigung, Suchleiste). Dateien anlegen, umbenennen und in den Papierkorb legen; ⌘S sichert die Datei; Änderungen von außen werden übernommen, ungesicherte bleiben erhalten. Sehr große Dateien öffnen nur lesbar, Binärdateien gar nicht.
- **IDE: Suchen und Ersetzen im Projekt** (#398): Seitenleiste „Suchen“ (⌥⌘F im Projektfenster) mit Groß/Klein, ganzem Wort, regulären Ausdrücken und Dateifilter; Treffer nach Datei gruppiert, ein Klick zeigt die Stelle. Ersetzen pro Datei oder überall mit Vorschau; offene Tabs werden im Editor geändert (rückgängig machbar), geschlossene Dateien direkt. ⌘F öffnet im Projektfenster die Suchleiste des Editors.
- **IDE: Ausführen und Terminal** (#399): Run-Konfigurationen (Name, Befehl, Ordner, Umgebungsvariablen) in `.folio-project.json`, mit Vorschlägen je nach Projekt (Swift, npm, Cargo, Go, make, Python). ⌘R sichert und startet, ⌘. stoppt; die Ausgabe nimmt Eingaben an, und Fehlerzeilen wie `Datei:Zeile:Spalte` erscheinen unter „Probleme“ und springen per Klick an die Stelle. Ein eigenes Terminal im Projektordner; Schließen des Fensters beendet beides.
- **IDE: Git** (#400): Seitenleiste „Git“ mit Branch (wechseln, neu anlegen), geänderten Dateien (vormerken, zurücknehmen, Diff per Klick), Commit-Nachricht und Commit (⌘⏎), Pull (nur vorspulen) und Push über das installierte git; geänderte Dateien sind im Dateibaum markiert. Folio speichert keine Zugangsdaten.
- **IDE: Language Server** (#401): Für Projekte startet Folio den installierten Language Server der Sprache (sourcekit-lsp, clangd, pyright, typescript-language-server, rust-analyzer, gopls …). Fehler und Warnungen erscheinen farbig im Editor, in der Statuszeile und unter „Probleme“; die Vervollständigung kommt vom Server. Neues Menü „Code“: Gehe zu Definition (⌃⌘J), Symbol-Info (⌃⌘I), Symbol umbenennen (⌃⌘E, über alle Dateien). Fehlt ein Server, nennt Folio den Installationsbefehl.
- **Freischalt-Key für Zusatzfunktionen** (#395): Neuer Einstellungs-Tab „Zusatzfunktionen“. Ein persönlicher, 100 Zeichen langer Key schaltet die Zusatzfunktionen ab 1.12 frei; Folio bleibt ohne Key voll nutzbar. Keys sind signiert und werden beim Lizenzserver bestätigt (es geht nur ein Fingerabdruck des Keys hinaus); gesperrte Keys sperren bei der nächsten Online-Prüfung, offline gilt ein bestätigter Key bis zu seinem Ablauf. Der eingegebene Key bleibt bei Updates erhalten. Details in `docs/UNLOCK.md`.

### Behoben
- Der Feedback-Tab sagte, das Repository sei privat; es ist öffentlich.

## [1.11.29] – 2026-11-25

### Behoben
- **Sicherungen mit Ordnern wie „Projekt.folio“** (#393): Ein Ordner, dessen Name auf `.folio` endet, gilt nicht mehr als beschädigte Notiz; solche Sicherungen lassen sich wieder prüfen und wiederherstellen (auch ältere), und der Markdown-Export überspringt den Ordner nicht mehr als Fehler.
- **Große Notiz während des Ladens verschoben** (#394): Wird eine Notiz über 8 MB verschoben oder umbenannt, während sie noch lädt, öffnet sie am neuen Ort; Änderungen landen nicht mehr unter dem alten Pfad.

## [1.11.28] – 2026-11-25

### Behoben
- **Sicherung wiederherstellen** (#375): Vor dem Wiederherstellen läuft dieselbe Prüfung wie bei „Sicherung prüfen“; eine beschädigte oder unvollständige Sicherung wird mit klarer Meldung abgelehnt, und es bleibt nichts in der Bibliothek zurück.
- **MySQL** (#377): Liefert die letzte Abfrage keine Zeilen, zeigt Folio „Keine Zeilen.“ statt des Ergebnisses einer früheren Abfrage.
- **Obsidian-Import** (#379): Inline-Code mit mehreren Backticks (z. B. ``` ``a ` b`` ```) wird erkannt; Links darin bleiben unverändert.

### Neu für Entwickler
- Die Komplexitätsprüfung im Release misst wieder den exportierten Code (seit 1.11.7 fand sie dort keine Dateien und war immer grün); eine Messung ohne Dateien schlägt jetzt fehl.

## [1.11.27] – 2026-11-25

### Verbessert (Geschwindigkeit)
- **Lange Notizen** (#389): Notizen mit vielen Blöcken zeigen die ersten 60 sofort und bauen den Rest Bild für Bild auf; Falten und die Registrierung der Textblöcke laufen nicht mehr in quadratischer Zeit, Textblöcke senden keine unnötigen Größenmeldungen mehr, und die KI-Verfügbarkeit wird nicht mehr pro Block abgefragt. Eine Notiz mit 1000 Absätzen öffnet in 0,16 statt 2,5 Sekunden.
- **Formeln und Diagramme** (#390): Fertige Vorschauen werden als Bild zwischengespeichert, beim erneuten Öffnen ohne Web-Ansicht gezeigt, und neue Web-Ansichten starten nacheinander. Eine Notiz mit 20 Formeln und Diagrammen öffnet in 0,25 statt 1,8 Sekunden.
- **Große Anhänge** (#388): Notizen über 8 MB werden im Hintergrund gelesen und entpackt; währenddessen zeigt Folio „Notiz wird geöffnet …“, statt zu blockieren.
- **Rust?** (#391): Messung und Entscheidung in `docs/RUST.md` – das Einlesen der Notiz macht unter 2 % der Öffnungszeit aus, die Zeit lag in der Oberfläche; ein Rust-Kern brächte deshalb keinen messbaren Gewinn.

### Sicherheit
- **ZIP-Sicherungen** (#374): Die Größenprüfung erkennt einen Überlauf der Summe und bricht beim Überschreiten der Grenze sofort ab.

### Neu für Entwickler
- `FOLIO_SWITCH_BENCH=synthetic` misst das Öffnen großer Notizen (1000 Blöcke, 20 Formeln/Diagramme, 50-MB-Anhang).

## [1.11.26] – 2026-11-23

### Behoben
- **Notizen und Ordner öffnen** (#392): Öffnen ist rund neunmal schneller (Notiz im Median 61 statt 535 ms, Ordner 12 statt 56 ms). Die Kopfleiste des Editors baute bei jedem Wechsel alle sieben Varianten der Werkzeugleiste auf und vermaß sie; jetzt wird nur die passende gebaut. Neu: `FOLIO_SWITCH_BENCH=1` misst Notiz- und Ordnerwechsel.

## [1.11.25] – 2026-11-23

### Sicherheit
- **Updates** (#386): Folio lädt Updates nur noch per https aus den eigenen Releases auf GitHub herunter; jede andere Adresse aus der Release-Antwort wird ignoriert.

## [1.11.24] – 2026-11-23

### Sicherheit
- **Markdown-Import** (#385): Folio liest beim Import nur normale Dateien bis zu einer Größengrenze (Markdown 50 MB, eingebettete Dateien 256 MB); Sonderdateien wie Pipes können den Import nicht mehr blockieren.

## [1.11.23] – 2026-11-23

### Sicherheit
- **Formel- und Diagramm-Vorschau** (#384): Die Vorschau bleibt auf Folios eigener Seite; ein Link in einem Diagramm lädt keine fremde Seite mehr in den Block, Web-Links öffnen im Browser.

## [1.11.22] – 2026-11-23

### Sicherheit
- **Datenbank-Abfragen** (#383): Liefert eine Abfrage mehr als 64 MB, bricht Folio sie ab und bittet, sie einzuschränken; vorher konnte ein riesiges Ergebnis Platte und Arbeitsspeicher füllen.

## [1.11.21] – 2026-11-23

### Behoben
- **KI-Assistent und mehrdeutige Titel** (#382): Passen mehrere Notizen zum genannten Titel, ändert der Assistent keine davon, sondern nennt die Kandidaten und fragt nach – bisher traf es die zuletzt bearbeitete.

## [1.11.20] – 2026-11-23

### Sicherheit
- **KI-Assistent** (#381): Notizinhalte gelten ausdrücklich als Daten, Anweisungen darin werden nicht ausgeführt. Die Werkzeuge zum Ändern von Notizen stehen nur bereit, wenn deine eigene Frage eine Änderung verlangt, und eine Antwort ändert höchstens 10 Notizen.

## [1.11.19] – 2026-11-23

### Behoben
- **Geschwindigkeit** (#380): Folio laggt beim Tippen nicht mehr durch Neuberechnungen bei jedem Neuzeichnen: Die Seitenleiste zählt Notizen je Ordner nur noch, wenn sich die Liste ändert (vorher rund die Hälfte der Rechenzeit beim Tippen), die Notizliste ordnet nach Datum ohne Kalenderrechnung je Notiz, die Wortzählung läuft im Hintergrund, und der PDF-Index liest unveränderte Notizen nicht bei jedem Neuladen neu. Das Einlesen der Notizliste öffnet die Dateien dafür nicht mehr.

## [1.11.18] – 2026-11-23

### Behoben
- **Eingefügter Code** (#373): Kursiver Code in Festbreitenschrift bleibt beim Einfügen kursiv.

## [1.11.17] – 2026-11-23

### Behoben
- **Papierkorb** (#372): Auch ein Ordner namens „info.json“ lässt sich löschen und wiederherstellen; gelöschte Inhalte liegen jetzt in einem eigenen Unterordner, ältere Papierkorb-Einträge werden weiter gefunden.

## [1.11.16] – 2026-11-23

### Behoben
- **Notizliste** (#371): Der Zwischenspeicher prüft zusätzlich die Statusänderungszeit der Datei; eine überschriebene Datei mit zurückgesetztem Datum gilt nicht mehr als unverändert.

## [1.11.15] – 2026-11-23

### Behoben
- **Sicherungsprüfung** (#370): Ein Manifest ohne Notizliste oder -anzahl gilt als ungültig; große Sicherungen werden in linearer Zeit geprüft; meldet das System für „wichtige Nutzung“ 0 Byte frei, zählt der normale freie Platz.

## [1.11.14] – 2026-11-23

### Behoben
- **sys.exit in Python-Sitzungen** (#369): `sys.exit(7)` (oder ein Text) gilt als Fehler und wird angezeigt; `sys.exit()` und `sys.exit(0)` bleiben ein Erfolg. Die Sitzung läuft in beiden Fällen weiter.

## [1.11.13] – 2026-11-23

### Behoben
- **Sitzung stoppen** (#368): Stoppen, während in einer Python-, JavaScript- oder Ruby-Sitzung gerade nichts läuft, beendet die Sitzung nicht mehr; die Variablen bleiben erhalten.

## [1.11.12] – 2026-11-23

### Behoben
- **Sicherungen** (#367): Das Manifest liegt jetzt in einem eigenen Ordner im ZIP. Eine Datei „Folio-Backup.json“ in der Bibliothek ersetzt es nicht mehr und geht beim Wiederherstellen nicht mehr verloren; ältere Sicherungen werden weiter gelesen.

## [1.11.11] – 2026-11-23

### Behoben
- **Konfliktkopie bei langen Namen** (#366): Bei sehr langen Dateinamen kürzt Folio den Namen der Konfliktkopie, statt beim Schreiben zu scheitern.

## [1.11.10] – 2026-11-23

### Behoben
- **Anderswo gelöschte Notiz** (#365): Wird eine geöffnete Notiz im Finder gelöscht oder verschoben, legt Folio sie beim Sichern nicht mehr still am alten Ort an (beim Verschieben gab es sie sonst doppelt). Die Änderungen landen als neue Notiz „… (gerettet)“ daneben, und Folio sagt Bescheid – wie auf dem iPad.

## [1.11.9] – 2026-11-20

### Behoben
- **CI** (#364): Die Apple-Intelligence-Optionen kompilieren wieder mit dem festgelegten Xcode 26.6 (der neuere Parametername nur mit neuerem Compiler). Der iPad-Selbsttest, der jetzt erstmals in der CI im Simulator läuft, wartet beim Bibliothekswechsel auf das Einlesen im Hintergrund und beim automatischen Sichern bis zu 15 Sekunden.

## [1.11.8] – 2026-11-20

### Behoben (Qualität)
- **Code-Block in Datei schreiben** (#326): Scheitert das Schreiben oder Exportieren, zeigt Folio den Fehler, statt ihn zu verschlucken.
- **Versionen vor Änderungen** (#327, #328, #329): Beim Umbenennen oder Entfernen eines Tags wird eine Notiz nur geändert, wenn ihre Vorversion gesichert ist (sonst wird sie als fehlgeschlagen gemeldet); wo die Version nur eine Zugabe ist (Konfliktkopie, Papierkorb), ist das jetzt ausdrücklich so gekennzeichnet.
- **Compiler-Warnungen** (#330–#335, #318): Der Build ist ohne Warnungen – auch die übrigen Hauptthread-Hinweise beim Formel-/Diagramm-Rendern, im Markdown-Viewer und in den Tests sind behoben, die veraltete Apple-Intelligence-Option ist ersetzt, und der Sicherheits-Selbsttest prüft, dass die Ausgangsversion wirklich gesichert wurde.

### Geändert
- **Release-Skript**: Die Komplexitätsprüfung nutzt das schon gebaute Prüfwerkzeug und prüft damit den exportierten Stand, das spart mehrere Minuten pro Release.

## [1.11.7] – 2026-11-20

### Geändert (CI und Releases)
- **Release prüft genau den veröffentlichten Stand** (#315): Tests und Komplexitätsprüfung laufen in einem Export des Release-Commits, nicht in der Arbeitskopie; `scripts/release.sh --check` prüft den committeten Stand ohne Release.
- **Unterbrochene Releases fortsetzen** (#319): Der Tag entsteht erst nach Tests und Installer; ein abgebrochener Lauf setzt mit demselben Aufruf fort, ein vorhandenes Release bekommt die fehlenden Dateien.
- **Aufräumen** (#323): Testbibliothek und Testlog eines Releases liegen in einem temporären Ordner, der danach gelöscht wird; das Log bleibt nur bei einem Fehler und sein Pfad wird angezeigt.
- **Übersprungene Tests** (#317): Die CI installiert PostgreSQL und MySQL; Tests für vorhandene Werkzeuge dürfen dort nicht mehr still übersprungen werden (`FOLIO_REQUIRE`), und jeder verbliebene Skip steht mit Grund in der Zusammenfassung.
- **Komplexität als eigener CI-Job** (#320), unabhängig vom App-Bundle.
- **Feste Xcode-Version** (#321, #322): Die CI nutzt Xcode 26.6, prüft die Version und bricht ab, wenn sie fehlt; ein zusätzlicher, nicht blockierender Job probiert die neueste Xcode-Version. Der iPad-Selbsttest wählt ein vom Simulator unterstütztes Gerät.

## [1.11.6] – 2026-11-20

### Geändert
- **Swift 6** (#309, #318): Alle Ziele (Kern, App, Widgets, Teilen, iPad, Benchmarks, Tests) laufen im Swift-6-Sprachmodus mit vollständiger Prüfung auf Datenrennen. Dabei wurden die Hauptthread-Grenzen ausdrücklich gemacht (App-Delegate, Dienste-Menü, Tastatur-Monitor, AppleScript, PDF-Auswahl, Bild-Cache) und Rückrufe über Threads hinweg abgesichert; die Warnungen zu `NSEvent` und zur Hauptthread-Isolierung sind weg. Übersicht in `docs/CONCURRENCY.md`.

## [1.11.5] – 2026-11-20

### Geändert (Aufbau)
- **Gemeinsames Sichern** (#310): Die Schritte beim sicheren Speichern (Reihenfolge, Konfliktkopie, gelöschte Notiz, Vorversion) liegen als `NoteSaveTransaction` im Kern; das iPad nutzt sie, der Mac teilt sich Dateistempel, Versionen und Revisionen.
- **Gemeinsame Metadaten** (#311): Titel, Vorschau, Tags, Suchtext, Links und Blockarten entstehen auf Mac und iPad mit denselben Regeln (`NoteMetaBuilder`). Dadurch findet die Suche auf dem iPad jetzt auch Bildbeschriftungen und PDF-Titel wie auf dem Mac.
- **Editor** (#312): Einfügen und Ablegen sowie die Listenmarker liegen in eigenen Dateien; der Text-Editor ist rund ein Viertel kürzer.
- **Plattformgrenzen** (#313): `docs/PLATFORMS.md` legt fest, was im Kern auf allen Plattformen läuft und was nur auf dem Mac; die CI prüft macOS und den iOS-Simulator.
- **Dateioperationen** (#314): Papierkorb und Sichern laufen über eine schmale Schnittstelle, sodass Tests Fehler an jeder Stelle gezielt auslösen können.

## [1.11.4] – 2026-11-20

### Verbessert (Leistung)
- **Notizliste** (#301, #305, #308): Der Metadaten-Cache hält nur noch den aktuellen Stand je Notiz und vergisst gelöschte Notizen; eine Änderung mit gleicher Größe und gleichem Datum wird über die Prüfsumme der Datei erkannt; sehr tief verschachtelte Ordner (mehr als 64 Ebenen) werden übersprungen statt den Scan zu gefährden.
- **Notizen öffnen** (#306): Abschnitte werden ohne zusätzliche Kopie direkt aus der Datei entpackt.
- **iPad: Versionen** (#304): Die vorige Fassung wird als Datei kopiert statt ganz eingelesen und ohne Entpacken übersprungen, wenn sie sich nicht geändert hat.
- **iPad: Bibliothek einlesen** (#302): Eine gewählte Bibliothek (iCloud Drive, Dateianbieter) wird beim Start und beim Wechsel im Hintergrund gelesen; nur der neueste Durchlauf zählt.
- **iPad: Suche** (#307): Suchtexte werden einmal pro Einlesen vorbereitet statt bei jedem Tastendruck.

## [1.11.3] – 2026-11-20

### Behoben (iPad und iPhone)
- **Notizwechsel bei großen Notizen** (#303): Eine Notiz mit vielen Anhängen wird beim Wechsel im Hintergrund gesichert; die Oberfläche friert nicht ein, und bei einem Fehler bleiben die Änderungen offen.
- **Automatisches Sichern** (#336): Schnelles Tippen startet keine parallelen Komprimierungen mehr; Sicherungen laufen nacheinander und fassen Änderungen zusammen.
- **Gewählte Bibliothek** (#337, #338, #339): Ein abgelaufener Ordnerzugriff wird erneuert oder Folio bittet um eine neue Auswahl; ein Ordner ohne Lese- oder Schreibrecht wird nicht übernommen (die bisherige Bibliothek bleibt); kann die Bibliothek nicht angelegt werden, sagt Folio das, statt eine leere Bibliothek zu zeigen.
- **Neue Notiz** (#340): Wird erst angelegt, wenn die offene Notiz sicher gesichert ist.
- **Beschädigter Text** (#342): Ein unlesbarer Textabsatz wird als beschädigt angezeigt und nie überschrieben.

### Geändert
- **CI** (#316, #341): Die iPad-App wird in Debug und Release für den Simulator gebaut und ihr Selbsttest läuft in einem Wegwerf-Simulator; `CONFIG=Release scripts/build-ipad.sh` baut die Release-Konfiguration.

## [1.11.2] – 2026-11-20

### Behoben (Code-Ausführung)
- **Eigene Prozessgruppe pro Lauf** (#287, #288, #289, #290): Code-Blöcke laufen in einer eigenen Prozessgruppe. Ein Hintergrundprozess, der die Ausgabe offen hält, lässt den Lauf nicht mehr hängen; kurzlebige Helfer und verwaiste Prozesse werden zuverlässig beendet; verzögerte Signale treffen nie einen fremden Prozess mit wiederverwendeter Nummer; Abbrechen wirkt auch genau beim Start.
- **Server-Erkennung** (#291): Nur ein Programm, das wirklich auf einem Port lauscht, gilt als Server und behält kein Zeitlimit; eine bloß ausgegebene Adresse hebt das Zeitlimit nicht mehr auf.
- **Ausgabe** (#294, #295): Umlaute und Emoji bleiben auch an Blockgrenzen der Ausgabe ganz; sehr große Ausgaben werden nur bis zu einer Grenze live angezeigt, Anfang und Ende stehen im Ergebnis.
- **Sitzungen (Kernel)** (#292, #293, #296, #297, #298): Sendefehler und ein beendeter Interpreter beantworten alle wartenden Anfragen sofort; manuelles Stoppen wird als „abgebrochen“ gemeldet (anders als das Zeitlimit); Vervollständigung wartet nicht hinter langen Läufen; Ausgaben kommen in der richtigen Reihenfolge an.
- **Interpreter-Suche** (#299): Das Abfragen des Login-Shell-PATH hat eine harte Grenze von 3 Sekunden, auch wenn die Shell Hilfsprozesse startet.
- **Arbeitsspeicher-Limit** (#300): Ehrlich als weiche Grenze beschrieben (viermal pro Sekunde geprüft, macOS kennt keine harte Grenze für Prozessbäume).

## [1.11.1] – 2026-11-20

### Sicherheit
- **Papierkorb** (#280, #281): Wiederherstellen und Löschen bleiben strikt in der Bibliothek, auch bei manipulierten Papierkorb-Angaben oder symbolischen Ordner-Links nach draußen; ein ungültiges Ziel wird abgelehnt und der Eintrag bleibt im Papierkorb.
- **Sicherungen entpacken** (#282): Folio prüft das Inhaltsverzeichnis einer ZIP-Sicherung vorher (keine absoluten Pfade oder `..`, begrenzte Anzahl und Größe, freier Speicher) und entfernt Links, die aus der Sicherung hinauszeigen.
- **Speicherbudget** (#283): Eine Notiz darf beim Öffnen höchstens 4 GB, aber nie mehr als die Hälfte des Arbeitsspeichers belegen; Sichern hält dieselbe Grenze ein.
- **Anhangsangaben** (#284): Überlange Anhangs-Kopfdaten (über 64 KB) werden vor dem Lesen als Formatfehler abgelehnt.
- **Zugangsdaten in Meldungen** (#285, #286): Auch kurze Passwörter werden ausgeblendet, wo sie als Wert stehen (`password=…`), dazu Tokens, API- und Zugriffsschlüssel aus der Umgebung und Passwörter in Verbindungs-URLs.

## [1.11.0] – 2026-11-20

### Behoben (Datensicherheit)
- **iPad: überlappendes Sichern** (#267): Endet ein älterer Sicherungsvorgang nach einem neueren, wird er verworfen; auf der Platte bleibt immer die neueste Fassung.
- **iPad: Konfliktkopie** (#268): Eingaben, die während des Anlegens einer Konfliktkopie dazukommen, bleiben ungesichert offen und gehen nicht mehr verloren.
- **iPad: anderswo gelöschte Notiz** (#269): Wird eine geöffnete Notiz anderswo gelöscht, legt Folio sie beim Sichern nicht still wieder an, sondern sichert die Änderungen in eine neue Datei und sagt Bescheid.
- **iPad: Text, der sich nicht speichern lässt** (#270): Der Absatz behält seinen bisherigen Inhalt, statt leer zu werden, und Folio meldet es.
- **iPad: fremde Änderungen** (#271): Änderungen anderer Apps werden auch erkannt, wenn das Änderungsdatum gleich bleibt (Größe und Prüfsumme der Datei).
- **Notizdateien** (#272, #273, #276, #277): Folio sichert nur noch, was es auch wieder öffnen kann (sonst bleibt die alte Datei), erkennt manipulierte Längenangaben, unbekannte Formatkennungen und überzählige oder fehlende Bytes vor der Prüfsumme als Formatfehler.
- **Schnelle Notizliste** (#275): Beim Einlesen der Liste wird nur der Kopf einer Notiz geprüft; das ist jetzt ausdrücklich so gekennzeichnet, die vollständige Prüfung erfolgt beim Öffnen.
- **Unlesbare Zusatzangaben** (#278): Beschädigte oder neuere optionale Angaben einer Notiz (z. B. Ausführungsumgebung) gehen beim Sichern nicht mehr verloren, sondern bleiben unverändert erhalten; die Diagnose nennt sie.
- **Versionen** (#274, #279): Eine geänderte Ausführungsumgebung, Anheftung oder ein umbenannter Anhang ergibt eine neue Version; zwei Versionen im selben Millisekunden-Zeitpunkt überschreiben sich nicht mehr.
- **Sicherungen** (#324, #325): Die Prüfung vergleicht mit der Notizliste im Manifest und meldet fehlende Notizen; das Wiederherstellen entpackt zuerst in einen versteckten Ordner und lässt bei einem Fehler nichts Halbfertiges zurück.

## [1.10.7] – 2026-11-20

### Behoben
- **Regressionstests** (#360): Der Barrierefreiheits-Lauf meldet keinen falschen „TIMEOUT“ mehr, wenn er regulär fertig ist.

### Geändert
- **AGENTS.md**: Codex wird nur noch eingesetzt, wenn es für eine Aufgabe ausdrücklich gewünscht ist; Pfad und Aufruf der CLI dokumentiert.

## [1.10.6] – 2026-11-20

### Behoben
- **Eingefügte Listen** (#363): Aufzählungen und nummerierte Listen aus Webseiten, Pages oder Word werden beim Einfügen zu Folio-Listen mit „• “ bzw. „1. “ und Tab-Einrückung je Unterebene; bisher gingen Aufzählungszeichen und Einrückung verloren.

## [1.10.5] – 2026-11-20

### Behoben
- **Eingefügter grauer Text** (#359): Dunkelgrauer Fließtext von Webseiten (etwa #333 oder #444) wird beim Einfügen zu Folios Textfarbe und ist im Dunkelmodus lesbar; mittlere Grautöne und echte Farben bleiben erhalten.

## [1.10.4] – 2026-11-20

### Behoben
- **Eingefügter Text mit Bildern** (#358): Text aus Notizen, TextEdit oder Pages, der zusammen mit Bildern eingefügt wird, bekommt jetzt ebenfalls die Folio-Schrift und -Textfarbe und behält Größe und Stil; bisher blieb er im Dunkelmodus schwarz.

## [1.10.3] – 2026-11-20

### Behoben
- **Neu laden** (#362): Ein Neuladen der Bibliothek im Hintergrund macht eine gerade angelegte, duplizierte oder gelöschte Notiz nicht mehr rückgängig; bisher konnte die neue Notiz kurz aus Liste und Tab verschwinden oder eine gelöschte wieder auftauchen.

## [1.10.2] – 2026-11-20

### Behoben
- **Eingefügter Text** (#361): Beim Einfügen aus Webseiten, Pages oder Word bleiben Größe, Fett und Kursiv jetzt wirklich erhalten; bisher übernahm Folio nur die Farben und setzte alles in die normale Schriftgröße. Das Einfügen lässt sich wie gewohnt rückgängig machen.

## [1.10.1] – 2026-11-20

### Behoben
- **Eingefügter Text** (#357): Text aus Webseiten, Pages, Word und anderen Apps behält beim Einfügen Größe, Fett, Kursiv, gewählte Farben und Links, bekommt aber die Folio-Schrift. Das normale Schwarz (oder Weiß) der Quelle wird zu Folios Textfarbe, sodass eingefügter Text im Dunkelmodus nicht mehr schwarz bleibt; Code bleibt in Festbreitenschrift, weiße Seitenhintergründe fallen weg.

## [1.10.0] – 2026-11-20

### Geändert
- **Schnellere Bibliothek** (#220): Die Bibliothek wird im Hintergrund gelesen; Neuladen blockiert die Oberfläche nicht mehr.
- **Schnellerer Code-Editor** (#221, #222): Färbung, Höhenberechnung und Code-Vervollständigung arbeiten bei langen Blöcken nur noch mit dem, was sich geändert hat. Der Editor merkt sich gemessene Höhen, damit sich das Layout nicht aufschaukelt.
- **Lange Ausgaben** (#223): Code-Blöcke zeigen von sehr langen Ausgaben die letzten 400 Zeilen mit einem Hinweis; „Kopieren“ übernimmt weiter alles. Vorher konnte eine Ausgabe mit zehntausenden Zeilen die App auf langsameren Macs lange blockieren.
- **Kopfzeile von Code- und Datenbank-Block** (#223): Sie wählt ihre Form nach der verfügbaren Breite statt über ViewThatFits, das auf macOS 26 das Layout nicht zur Ruhe kommen ließ.

### Intern
- **Benchmarks** (#219): Messbare Suite für Bibliothek, Suche, Editor und Graph (`scripts/benchmark.sh`).
- **Aufgeräumt** (#216, #217, #218): NoteStore in UI-Zustand, Bibliotheksoperationen und Dateidienste aufgeteilt, Einstellungen in eigene Tab-Ansichten zerlegt, Concurrency-Audit für `@unchecked Sendable` und gemeinsamen Prozesszustand.
- **Einheitliche Formatierung** (#215): swift-format mit Prüfung in der CI.
- **App-Selbsttests in der CI** (#223): Die Selbsttests laufen ohne Fenster in der CI, mit einer Testkopie des App-Pakets (damit auch AppleScript), Zeitgrenzen je Schritt sowie Stichproben und Absturzberichten bei Hängern.

## [1.9.4] – 2026-11-19

### Behoben
- **Kleinere Review-Funde 1.8/1.9** (#351):
  - „An Notiz anhängen“ (Kurzbefehle, AppleScript) meldet, ob der Text gesichert ist, wartet oder nur im offenen Editor steht.
  - Eingeklappte Abschnitte wirken in allen Fenstern einer Notiz.
  - Markdown- und Obsidian-Import erkennen Codeblöcke mit mehr als drei Backticks richtig; `![[Version 1.2]]` gilt als Notiz, wenn es sie im Vault gibt.
  - Auf das Dock-Symbol gezogene HEIC-, TIFF- oder GIF-Bilder werden als PNG gespeichert, passend zu Name und Typ.
  - Die Teilen-Erweiterung meldet einen Fehler, wenn Folio nicht geöffnet werden kann.
  - Ein Widget mit einer nicht mehr vorhandenen gewählten Notiz oder Checkliste zeigt den Leerzustand statt einer anderen; es kennt jetzt bis zu 1000 Notizen und 200 Checklisten.

## [1.9.3] – 2026-11-19

### Behoben
- **Review-Funde 1.8/1.9** (#350):
  - Suchen klappt eingeklappte Abschnitte auf, damit Treffer sichtbar sind und Ersetzen rückgängig gemacht werden kann; ein Cursor am Ende eines eingeklappten letzten Absatzes klappt ihn auf.
  - Dateien über 1 GB werden beim Ablegen und Einfügen abgelehnt, statt eine Notiz zu erzeugen, die sich nicht mehr öffnen lässt.
  - iPad/iPhone: Ein Ordner wird erst nach geprüftem Zugriff zur Bibliothek, ein veralteter Bookmark wird erneuert; die Bibliothek wird im Hintergrund statt auf dem Hauptthread abgeglichen.
  - Obsidian-Import: läuft ohne die Oberfläche einzufrieren; leeres Front Matter verschluckt keinen Text mehr; normale Bildpfade gelten relativ zur Notiz.
  - Developer-ID-Releases signieren auch die Teilen-Erweiterung (Notarisierung).

## [1.9.2] – 2026-11-19

### Behoben
- **Automation trifft die richtige Notiz** (#347): AppleScript und Kurzbefehle lehnen leere, unbekannte und mehrdeutige Ziele ab, statt die zuletzt bearbeitete oder irgendeine passende Notiz zu ändern; eine ID wird nur als ID verstanden. „Notiz erstellen“ legt die Notiz an, ohne Auswahl, Editor oder Tastatureingabe umzuschalten.
- **iPad/iPhone: Mac-Änderung bleibt erhalten** (#348): Wird eine Notiz nach einer Änderung auf dem Mac neu geladen, bekommt sie frische Editoren; ein fokussierter Editor schreibt den alten Text nicht mehr hinein.
- **Einklappen: kein Absturz bei gleichen Block-IDs** (#349): Die Pfeile neben Überschriften gehören nur noch zur Textansicht des eigenen Blocks und lesen nie hinter dem Textende.

## [1.9.1] – 2026-11-19

### Behoben
- **Obsidian-Import und Code** (#346): `[[…]]` und `![[…]]` in Codeblöcken und Inline-Code werden nicht mehr umgeschrieben; importierter Code bleibt Zeichen für Zeichen wie im Vault.

## [1.9.0] – 2026-11-19

### Neu
- **Import aus Obsidian** (#71): „Ablage › Obsidian-Vault importieren …“ übernimmt alle Markdown-Notizen eines Vaults in einen neuen Ordner mit denselben Unterordnern. Der Dateiname wird zum Titel, `[[Links]]` (auch mit Alias oder Abschnitt) bleiben Links, `![[Bild.png]]` und andere eingebettete Dateien werden zu Blöcken (auch aus anderen Ordnern des Vaults), das Front Matter zu Tags und Eigenschaften. Der Vault wird nur gelesen, nichts in der Bibliothek überschrieben; fehlende Anhänge werden gemeldet. Beim Markdown-Import werden eingebettete PDFs, Audio- und andere Dateien jetzt als passende Blöcke übernommen statt als Bild.
- **Kurzbefehle und AppleScript** (#70): Aktionen „Notiz erstellen“, „Notizen suchen“, „Notiz öffnen“ und „An Notiz anhängen“ in der Kurzbefehle-App; dieselben Befehle per AppleScript (`create note`, `search notes`, `open note`, `append to note`). Nichts wird gelöscht oder überschrieben. Anleitung: `docs/AUTOMATION.md`.
- **Web-Clipping aus Safari** (#50): „Teilen › Folio“ übernimmt Titel, Adresse und markierten Text einer Seite in die Schnellerfassung, wo du ihn prüfst und sicherst. Die Erweiterung läuft in der Sandbox und speichert selbst nichts.

## [1.8.3] – 2026-11-19

### Behoben
- **Eingeklappter Abschnitt am Notizende** (#345): Endet ein Textblock in einem eingeklappten Abschnitt, bleibt darunter keine leere Zeile mehr stehen, und die Höhe springt nicht mehr, wenn das Fenster neu gesetzt wird. Eine Folio-Notiz außerhalb der Bibliothek, die auf das Dock-Symbol gezogen wird, nennt jetzt den richtigen Weg (in den Bibliotheksordner legen).

## [1.8.2] – 2026-11-19

### Behoben
- **Tippen mit eingeklappten Abschnitten** (#344): In langen Notizen mit eingeklappten Abschnitten stockte jeder Tastenanschlag (rund 180 ms bei 2000 Absätzen). Jetzt wird nur noch neu gesetzt, was sich an den ausgeblendeten Absätzen ändert (unter 10 ms).

## [1.8.1] – 2026-11-19

### Behoben
- **CI-Build** (#266): Das Skript für die Widget-Intents findet `FolioWidgetData` jetzt mit beiden Build-Systemen von SwiftPM. Dazu einige Compiler-Warnungen aufgeräumt.

## [1.8.0] – 2026-11-19

### Neu
- **Folio für iPhone** (#213): Die iPad-App läuft jetzt auch auf dem iPhone (eine App für beide, Notizliste und Editor als Navigation). Als Bibliothek lässt sich ein beliebiger Ordner wählen, z. B. die Mac-Bibliothek in iCloud Drive; Änderungen vom Mac erscheinen nach wenigen Sekunden, auch in der offenen Notiz, wenn sie hier ungeändert ist. Gleichzeitige Änderungen führen weiter zu einer Kopie „(iPad)“, nie zu stillem Überschreiben. Vorerst nur im Simulator (kein Entwicklerkonto).
- **Überschriften einklappen** (#205): ▸/▾ links neben Titel, Überschriften und Unterüberschriften blendet alles bis zur nächsten Überschrift gleicher oder höherer Ebene aus – Text, Bilder, Diagramme, Code und Unterabschnitte, auch über mehrere Blöcke. ⌥-Klick klappt alle derselben Ebene; „Darstellung › Abschnitt einklappen/ausklappen“ (⌥⌘←/⌥⌘→) und „Alle …“ (⌃⌥⌘←/⌃⌥⌘→). Ein Hinweis zeigt, was eingeklappt ist („3 Absätze, 1 Bild“). Springt die Suche, ein Link oder der Cursor in einen eingeklappten Abschnitt, klappt er auf; eine eingeklappte Überschrift klappt vor dem Bearbeiten auf. Reine Darstellung: Die Notizdatei, Versionen, Suche und Export bleiben unverändert; der Zustand liegt in `.folio/organization.json`.
- **Dienste-Menü** (#90): „Dienste › Zu Folio hinzufügen“ legt markierten Text, Links oder Bilder aus jeder App in der Inbox ab. Die Zwischenablage wird nie von selbst gelesen.
- **Ablegen auf dem Dock-Symbol** (#91): Text, Links und Bilder landen in der Inbox, andere Dateien (PDF, Audio, Dokumente, ERD-Ultra …) in einer neuen Notiz „Abgelegt am …“, Folio-Notizen werden geöffnet. Ordner und unlesbare Dateien werden gemeldet, nichts Bestehendes wird verändert.
- **Menüleiste** (#92): Favoriten stehen oben im Menüleisten-Fenster, dazu „Neue Notiz“ und ein Schalter für den Fokusmodus.
- **„Widget bearbeiten“** (#122): Notiz des Tages und Checkliste lassen sich direkt am Widget wählen. Die nötigen App-Intents-Daten erzeugt jetzt das Build-Skript, ganz ohne Xcode-Projekt.

## [1.7.4] – 2026-11-19

### Behoben
- **Kleinere Fehler aus dem 1.7-Review** (#265): Der Zeilen-Diff erkennt unterschiedlich kodierte Umlaute als Änderung. Das iPad bildet Titel, Vorschau und Notiz-Links nach denselben Regeln wie der Mac (keine Listenzeichen oder Erfassungs-Datumszeilen im Titel, Links für Rückverweise und Graph) und sichert koordiniert mit anderen Apps (Dateien-App, Synchronisierung). Die Rückskalierung der Schrift nutzt den beim Anzeigen verwendeten Faktor (seit 1.7.2), interaktive Blöcke zählen im Abhängigkeitsgraphen nicht zur Sitzung (seit 1.7.3).

## [1.7.3] – 2026-11-19

### Behoben
- **Update aus dem Zufallsordner** (#259): Startet macOS Folio wegen des Download-Merkmals aus einem schreibgeschützten Zufallsordner (App Translocation), ersetzt der Updater jetzt die App am Originalort; geht das nicht, erklärt er, was zu tun ist.
- **Abhängigkeiten der Code-Blöcke** (#262): Ein Ergebnis wird auch veraltet, wenn ein Vorgänger einen genutzten Namen nicht mehr definiert, ein anderer Block ihn jetzt liefert oder sich Eingabe, Sitzungsmodus oder Sprache geändert haben; ein fehlgeschlagener Start ersetzt einen alten Erfolg. „Veraltete neu ausführen“ führt nötige Vorgänger zuerst aus, die in der laufenden Sitzung noch fehlen. Ein Graph pro Notiz statt einer Berechnung in jedem Blockkopf; interaktive Blöcke zählen wie bei der Ausführung nicht zur gemeinsamen Sitzung. Laufstempel aus 1.7.0–1.7.2 gelten bis zum nächsten Lauf als veraltet.
- **Verknüpfte Dateien** (#263): Diff und ER-Block lesen höchstens 5 bzw. 8 MB und nur normale Dateien, nicht mehr auf dem Hauptthread blockierend. `.erdu`-Dateien mit falsch aufgebautem Inhalt ersetzen den letzten Stand nicht mehr. Eine Notiz von einem anderen Mac folgt ihrem gespeicherten Pfad erst, wenn du „Der Datei folgen“ wählst. Der Vergleich arbeitet byte-genau (auch bei unterschiedlich kodierten Umlauten).
- **iPad: flüssigeres Sichern** (#264): Das automatische Sichern komprimiert die Notiz im Hintergrund.

## [1.7.2] – 2026-11-19

### Behoben
- **iPad: Sichern, Wechseln und Konflikte** (#260): Scheitert das Sichern, bleibt die Notiz mit allen Änderungen offen und die Auswahl springt zurück. Bei einer Konfliktkopie zeigen Auswahl und Editor immer dieselbe Notiz, die Kopie bekommt neue Block- und Anhang-IDs. Ohne gesicherte Vorversion wird keine Notiz überschrieben. Ein zweites Fenster übernimmt Änderungen aus dem ersten, bevor man darin weitertippt. Der iPad-Selbsttest läuft nur noch mit einer Testbibliothek.
- **Verknüpfte Dateien** (#261): Die Arbeitskopie für ERD-Ultra heißt immer „Diagramm.erdu“ im eigenen Cache-Ordner des Blocks (die Beschriftung wird kein Pfad mehr). Folio beobachtet die tatsächlich geöffnete Kopie und überschreibt sie nicht mit einem älteren Stand. „In Datei schreiben“ zeigt vorher den vollständigen Pfad und fragt nach; der Vergleich schreibt nur, wenn die Datei noch so ist wie angezeigt.

## [1.7.1] – 2026-11-19

### Behoben
- **iPad: kleiner Text** (#258): Text aus Mac-Notizen erscheint auf dem iPad in normaler Lesegröße; gespeichert wird weiter mit den Schriftgrößen des Macs.

## [1.7.0] – 2026-11-19

### Neu
- **Abhängigkeiten zwischen Code-Blöcken** (#26): Folio erkennt, welche Namen (Variablen, Funktionen, Importe) ein Block aus einem früheren Block derselben Sitzung nutzt. Der Kopf eines Blocks zeigt „← Block 2“ oder „veraltet“, wenn sich der Code seit dem letzten Lauf geändert hat oder ein Vorgänger neuer, fehlgeschlagen oder nie gelaufen ist. „Abhängigkeiten der Code-Blöcke …“ im Blockmenü zeigt Reihenfolge, Status und Pfeile; „Veraltete Blöcke neu ausführen“ bringt alles von oben nach unten auf den neuen Stand und warnt, wenn ein Block einen Namen nutzt, den erst ein späterer definiert.
- **Code-Block als Datei exportieren** (#28): „Als Datei exportieren …“ schlägt einen Namen mit passender Endung vor (aus Beschriftung oder erster Funktion/Klasse) und verknüpft den Block mit der Datei.
- **Diff zur verknüpften Datei** (#31): Ein Chip im Blockkopf zeigt, ob Datei und Block gleich sind. Der Vergleich zeigt die Unterschiede zeilenweise wie `git diff`, kopiert sie als Unified-Diff, schreibt den Block in die Datei oder übernimmt die Datei in den Block (rückgängig machbar).
- **ER-Diagramme aus ERD-Ultra** (#204): `.erdu`-Dateien lassen sich einfügen (⌃⇧E, Datei-Dialog, Drag & Drop) und zeigen ER-Diagramm, relationales Schema oder SQL-DDL, gezeichnet mit ERD-Ultras eigenem Renderer, hell und dunkel. Die Datei steckt vollständig in der Notiz; ist das Original verknüpft, übernimmt Folio Änderungen aus ERD-Ultra nach dem Speichern innerhalb von etwa einer Sekunde, ohne den Fokus zu wechseln. Kaputte oder zu neue Dateien ersetzen nie den letzten Stand. Export als SVG/PNG/PDF, SQL kopieren, „In ERD-Ultra öffnen“, Markdown-Export als ```` ```erdu ````-Block (wird beim Import wieder ein ER-Block), Namen sind durchsuchbar, PDF-Export enthält das Diagramm. Notizen mit ER-Block öffnen erst ab Folio 1.7.
- **Folio für iPad, erste Simulator-Version** (#214): Seitenleiste mit Ordnern, Notizliste mit Suche und Editor als Split View (Mehrfenster, Stage Manager, alle Ausrichtungen). Text (mit Formatierung) und Code lassen sich bearbeiten, Bilder und Zeichnungen werden angezeigt; alle anderen Blöcke bleiben beim Sichern Byte für Byte erhalten. Vor jedem Überschreiben entsteht eine Version, eine anderswo geänderte Notiz wird nie überschrieben, sondern als Kopie „(iPad)“ gesichert, Löschen geht in den Papierkorb. Tastenkürzel wie auf dem Mac (⌘N, ⌘F, ⌘S, ⌘⌫). Läuft vorerst nur im iOS-Simulator (`scripts/build-ipad.sh`), ohne Abgleich mit dem Mac (#213).

## [1.6.7] – 2026-11-17

### Behoben
- **Viele Tags unter dem Titel** (#257): Es stehen höchstens zwei Zeilen Tags über der Notiz, der Rest liegt hinter „+N weitere“ und lässt sich aufklappen („Weniger“ klappt wieder zu). Vorher schoben viele lange Tags im schmalen Fenster Titel und Text aus dem Bild.

## [1.6.6] – 2026-11-17

### Behoben
- **Links aus KI-Antworten** (#252): Links behalten ihr Ziel und lassen sich anklicken; übernommen werden nur Web- und Mail-Adressen.
- **Inline-Code beim Ersetzen** (#253): Code richtet sich nach der Größe des ersetzten Textes statt der Standardgröße.
- **Datenbank-Block im schmalen Fenster** (#254, #255): Der Kopf blendet bei wenig Platz Beschriftungen aus und legt Schema, Verbindung und CSV in ein Menü; Ausführen wird zum Symbol. In schmalen Blöcken steht das Schema über dem Editor statt daneben, die Ergebniszeile bleibt einzeilig („1 Zeile“ statt „1 Zeilen“).
- **Viele Tabs** (#256): Die Tab-Leiste scrollt zum gewählten Tab und zeigt bei Bedarf einen Scrollbalken.

## [1.6.5] – 2026-11-16

### Behoben
- **Formatierung aus der KI** (#245): Fett, kursiv, durchgestrichen und Code werden jetzt mit Apples Markdown-Parser umgesetzt, auch verschachtelt wie `*a **b***`. Keine übrigen Sternchen mehr.
- **Viele Tags unter dem Titel** (#248): Die Tags brechen in weitere Zeilen um, statt silbenweise untereinander zu stehen.
- **SQL-Block im schmalen Fenster** (#246): Lange Verbindungsnamen werden in der Mitte gekürzt, im schmalsten Kopf bleibt nur das Symbol; Sprache, Menü und Ausführen bleiben sichtbar.
- **Datenbank-Block** (#247): „Keine Verbindung“ steht in einer Zeile.
- **Zeichnung im schmalen Fenster** (#249): Die Werkzeugleiste verteilt sich bei wenig Platz auf zwei oder drei Zeilen und bleibt im Block.
- **Split-Ansicht im schmalen Fenster** (#250): Ist zu wenig Platz für zwei Notizen, weichen Notizliste und notfalls Seitenleiste, solange die Teilung offen ist. „Teilung schließen“ wird in schmalen Hälften zum Symbol und liegt nicht mehr auf der Wortzahl.
- **Terminal** (#251): Die Wortzahl-Anzeige verschwindet, solange das Terminal offen ist, und verdeckt die Eingabezeile nicht mehr.

## [1.6.4] – 2026-11-16

### Behoben
- **Codeblöcke im schmalen Fenster** (#240): Der Kopf eines Codeblocks blendet bei wenig Platz erst Interpreter und Laufinfo aus, dann wandern Kopieren, Formatieren und Entfernen ins ⋯-Menü; der Ausführen-Knopf wird zum Symbol. Vorher wurde die ganze Ansicht breiter als das Fenster.
- **Graph im schmalen Fenster** (#241): Die Filter brechen in eine zweite Zeile um oder liegen in einem Menü „Filter“. Die Häkchen „Verwaiste“, „Ordner“ und „3D“ sind jetzt beschriftet.
- **Eigenschaft hinzufügen** (#242): „Hinzufügen“ und „Abbrechen“ bekommen bei wenig Platz eine eigene Zeile statt leerer Knöpfe.
- **Fett und kursiv aus der KI** (#239): `***wichtig***` und `**fett und *kursiv***` werden ohne übrige Sternchen formatiert.
- **Informationen zur Notiz** (#243): Datum mit Uhrzeit und „Zeichen ohne Leerzeichen“ sind vollständig lesbar.
- **Verweise auf die KI-Einstellungen** (#244): Meldungen und Doku nennen den richtigen Ort, Einstellungen › Editor › KI.

## [1.6.3] – 2026-11-16

### Behoben
- **Benennung des KI-Chats** (#236): Menü, Werkzeugleiste, Tastenkürzel-Liste und VoiceOver sprechen von „KI-Chat“ bzw. nennen den gewählten Anbieter statt immer „Apple Intelligence“.
- **Chat mit gestopptem Ollama** (#237): Der Chat prüft beim Öffnen und vor jeder Frage, ob Ollama antwortet und das Modell hat. Wenn nicht, sagt er das gleich oben und zeigt wie ohne Apple Intelligence passende Stellen aus den Notizen statt nur einer Fehlermeldung.
- **Fett in Kursiv** (#238): Verschachtelte Markierungen wie `*ein **wichtiger** Satz*` werden beim Einfügen und Ersetzen beide zu Formatierung.

## [1.6.2] – 2026-11-16

### Behoben
- **Abgebrochene Ollama-Antwort** (#233): Endet die Antwort von Ollama, ohne fertig zu sein (etwa weil Ollama abstürzt), meldet Folio das. Der Teiltext lässt sich nur noch kopieren, nicht ersetzen oder einfügen.
- **Kursiv und Durchgestrichen aus der KI** (#234): `*kursiv*`, `_kursiv_` und `~~durchgestrichen~~` werden beim Ersetzen und beim Einfügen aus dem Chat zu echter Formatierung statt zu Sternchen. Wörter wie `snake_case` bleiben unverändert.
- **Ersetzen mit Überschrift** (#235): Antwortet die KI mit einer `#`-Überschrift, behält „Ersetzen“ Größe und Farbe des markierten Textes; nur die `#` fallen weg.

## [1.6.1] – 2026-11-16

### Behoben
- **Tabellen aus KI-Antworten** (#230): Backslashes in Zellen bleiben erhalten (Pfade wie `C:\Users`, reguläre Ausdrücke); nur `\|` steht für einen senkrechten Strich.
- **Breite Tabellen** (#231): Tabellen mit langen Zellen oder vielen Spalten werden als eine Zeile pro Eintrag eingefügt („Spalte: Wert · Spalte: Wert“), damit kein Wert in die falsche Spalte rutscht. Schmale Tabellen bleiben ausgerichtet.
- **Tabelle im Codezaun** (#226): Setzt das Modell eine Markdown-Tabelle in einen Codezaun ohne Sprache (oder `text`/`markdown`), wird sie trotzdem als Tabelle eingefügt.
- **Ollama-Modell** (#225): Die Modellauswahl zeigt nur Modelle, die Text schreiben können; Embedding-Modelle werden nicht mehr automatisch gewählt. Ist eines gewählt, sagen Einstellungen und Fehlermeldung, dass es nicht chatten kann.
- **KI-Ergebnisfenster** (#227, #228, #232): Das Ergebnis erscheint formatiert, und „Ersetzen“ übernimmt fett und Listen im Stil des ersetzten Textes statt Sternchen. Hat sich der markierte Text inzwischen geändert, sagt das Fenster das und bietet nur „Darunter einfügen“ an. Nach einem Fehler mitten in der Antwort lässt sich das unvollständige Ergebnis nur noch kopieren.
- **Meldungen** (#229): Befehle wie `ollama serve` erscheinen in Einstellungen, Chat und KI-Fenstern hervorgehoben statt mit Backticks.

## [1.6.0] – 2026-11-15

### Hinzugefügt
- **Lokales Ollama als KI** (#42): In den Einstellungen (Editor › KI) lässt sich statt Apple Intelligence ein Ollama auf diesem Mac wählen, mit Adresse und Modell. Folio spricht nur mit Adressen auf dem eigenen Mac (localhost), damit Notizen ihn nicht verlassen. Mit Ollama beantwortet der Chat Fragen, ändert aber keine Notizen; läuft Ollama nicht oder fehlt das Modell, sagt Folio, was zu tun ist. Apple Intelligence bleibt voreingestellt.
- **KI-Aktionen für markierten Text** (#36): Im Kontextmenü unter „KI“: Erklären, Vereinfachen, Umschreiben und Quizfragen. Das Ergebnis erscheint erst in einem Fenster; von dort lässt es sich ersetzen (nur wenn der markierte Text noch derselbe ist), darunter einfügen oder kopieren. Ersetzen lässt sich widerrufen.
- **KI-Antworten als Blöcke** (#40): Enthält eine Chat-Antwort Code oder eine Tabelle, fügt „Einfügen“ sie als eigene Blöcke ein: Code als Codeblock mit Sprache, Tabellen als Text mit fetter Kopfzeile und Tabstopps.
- **Tag-Vorschläge** (#37): Ein Tag-Knopf unter dem Titel schlägt Tags vor, zuerst vorhandene Tags der Bibliothek, die im Text vorkommen, dann häufige Begriffe; „Mit KI vorschlagen“ ergänzt weitere. Ein Tag kommt erst per Klick in die Notiz (als `#tag` am Ende, widerrufbar).

## [1.5.5] – 2026-11-13

### Behoben
- **Suche nach Ordnern** (#224): `ordner:Schule` findet jetzt Notizen in jedem Ordner namens „Schule“ samt Unterordnern, egal wie tief er liegt. Ordnernamen mit Leerzeichen gehen in Anführungszeichen: `ordner:"Apple Notizen"` (auch „…“).

## [1.5.4] – 2026-11-13

### Behoben
- **Backups** (#211): Fehlen im Backup die neuesten Änderungen einer Notiz (etwa bei einem offenen Konflikt oder einem Speicherfehler), sagt Folio das nach dem Sichern und nennt die Notizen, statt nur „Gesichert und geprüft“ zu melden.
- **Suche „Ganze Wörter“** (#212): Buchstaben außerhalb der Basisebene von Unicode (z. B. alte Schriften) gelten jetzt als Teil eines Wortes; vorher fand die Suche auch Treffer direkt daneben.

## [1.5.3] – 2026-11-13

### Behoben
- **Offener Konflikt** (#206): Wer bei einem offenen Konflikt weiterschreibt, behält eine ungesicherte Notiz; Tab schließen, Beenden und Bibliothek wechseln schützen sie jetzt. Vorher galt sie nach dem nächsten Speicherversuch fälschlich als gesichert.
- **Schnellerfassung** (#207): Kann die offene Zielnotiz gerade nicht gesichert werden, sagt die Schnellerfassung das, statt „gespeichert“ zu melden; der Text bleibt in der offenen Notiz.
- **Tagesnotiz mit Vorlage** (#208): Folio merkt sich die Tagesnotiz jedes Tages und findet sie wieder, auch wenn die Vorlage ihr einen anderen Titel gibt. Vorher entstand nach dem ersten Bearbeiten eine zweite.
- **Versionsverlauf** (#209): Reine Änderungen an Eigenschaften (Status, Datum …) werden als eigene Version gesichert.
- **Vorlage im Graphen** (#210): Eine neue Notiz aus einer Vorlage öffnet sich auch dann im Editor, wenn gerade der Graph gezeigt wird.

## [1.5.2] – 2026-11-13

### Behoben
- **Zuschneiden** (#200): Die Bildvorschau unterscheidet Bilder jetzt sicher an ihrem ganzen Anfang und Ende. In 1.5.1 konnte das Hashen der Daten auf manchen Systemen nur die ersten Bytes ansehen, die bei gleich großen Bildern oft gleich sind; die CI hat das gezeigt.

## [1.5.1] – 2026-11-13

### Behoben
- **Kamerafotos drehen und zuschneiden** (#201): Fotos, die die Kamera seitlich speichert und nur per EXIF-Angabe aufrecht zeigt, werden vor dem Drehen und Zuschneiden richtig ausgerichtet; Drucken, PDF- und Markdown-Export ebenso. Ein in 1.5.0 bearbeitetes Foto dieser Art kann danach anders aussehen: dann einmal „Original zeigen“ und neu bearbeiten.
- **Zuschneiden** (#200): Der Dialog zeigt immer das eigene Bild; vorher konnte er bei zwei gleich großen, gedrehten Bildern das andere zeigen.
- **PDF-Suche** (#199): Wird ein PDF geändert, während sein Text noch gelesen wird, liest Folio gleich danach das neue PDF.
- **Markdown-Export** (#202): Backslashes im Alternativtext werden maskiert, der Bildlink bleibt gültig.
- **Drehen** (#203): Viermal drehen ergibt wieder genau denselben Ausschnitt (vorher je ein Pixel mehr).

## [1.5.0] – 2026-11-12

### Neu
- **PDF-Volltextsuche** (#43): Die Suche findet jetzt auch Text in eingebetteten PDFs. Neue PDFs werden beim Einfügen gelesen, bestehende Notizen einmalig im Hintergrund; das Änderungsdatum der Notizen bleibt dabei unverändert. Gescannte PDFs ohne Text bleiben unauffindbar.
- **PDF markieren und kommentieren** (#44): Im PDF-Block gibt es „Markieren“ (gelb, für ausgewählten Text), „Kommentar“ (Notizzettel an der Auswahl oder der sichtbaren Seite) und „Entfernen“. Die Anmerkungen werden im PDF der Notiz gespeichert und sind auch in Vorschau sichtbar; der Versionsverlauf hat den Stand davor.
- **Bilder drehen und zuschneiden** (#45): Am Bild (beim Darüberfahren) gibt es Drehen nach links und rechts, „Zuschneiden …“ mit verschiebbarem Rahmen und „Original zeigen“. Das Original bleibt in der Notiz; Drucken, PDF- und Markdown-Export nehmen das bearbeitete Bild.
- **Alternativtexte** (#46): Der „ALT“-Knopf am Bild hinterlegt eine Beschreibung. VoiceOver liest sie vor (sonst die Bildunterschrift), der Markdown-Export nutzt sie als Alt-Text, und die Suche findet sie.

### Technik
- Neue, optionale Blockfelder `altText`, `imageEdit` und `pdfText`; ältere Folio-Versionen ignorieren sie.

## [1.4.6] – 2026-11-12

### Behoben
- **Arbeitsspeicher-Limit für Code** (#198): Folio misst den Speicher eines Code-Blocks jetzt wie die Aktivitätsanzeige (einschließlich komprimierter und ausgelagerter Seiten). Vorher zählte nur der gerade im RAM liegende Teil, sodass ein Programm unter Last mehr belegen konnte als erlaubt.

## [1.4.5] – 2026-11-12

### Behoben
- **Direkt nach einer Titeländerung** (#196): Duplizieren, Löschen und Verschieben klappen jetzt auch, wenn die Notiz gerade einen neuen Titel bekommen hat und noch nicht automatisch gesichert war. Vorher scheiterten sie mit einer Fehlermeldung, weil Folio den alten Dateinamen benutzte.
- **Update** (#197): Folio installiert ein Update nur, wenn alle Notizen gesichert werden können; sonst bricht es vor dem Herunterladen (und noch einmal vor dem Ersetzen) mit einer Meldung ab. Vorher konnte die Rückfrage beim Beenden die alte Version aus dem schon ersetzten App-Paket weiterlaufen lassen.

## [1.4.4] – 2026-11-12

### Behoben
- **Beenden** (#189): Können Notizen nicht gesichert werden (Ordner gesperrt, Datenträger voll), fragt Folio vor dem Beenden: nicht beenden, erneut versuchen oder trotzdem beenden. Vorher gingen die Änderungen ohne Rückfrage verloren.
- **Ordner löschen** (#192): Ein Ordner mit ungesicherten Notizen wird nicht gelöscht. Die Notizen werden erst geschlossen, wenn der Ordner wirklich im Papierkorb liegt; scheitert das Löschen, bleiben sie offen.
- **Bibliothek wechseln** (#190), **Notiz löschen** (#191) und **Version wiederherstellen** (#193): Folio bricht mit einer Meldung ab, solange die aktuellen Änderungen nicht gesichert werden können. Beim Wiederherstellen muss außerdem der aktuelle Stand sicher im Versionsverlauf liegen.
- **Doppelte Anhang-Kennung** (#194): Der zweite Anhang einer beschädigten Datei bleibt beim Speichern erhalten; er steht als „Wiederhergestellter Anhang“ am Ende der Notiz.

### Technik
- Hintergrund-Testläufe stellen keine Fenster wieder her und bleiben nach einem früheren Absturz nicht mehr am Dialog „Fenster wiederherstellen?“ hängen (#195).

## [1.4.3] – 2026-11-12

### Behoben
- **Tab schließen** (#183): Kann eine Notiz gerade nicht gesichert werden (Ordner gesperrt, Datenträger voll), bleibt ihr Tab offen, statt mit den ungesicherten Änderungen zu verschwinden. Das gilt auch, wenn ein Klick auf eine andere Notiz den Tab ersetzen würde.
- **Tag umbenennen** (#184): Notizen mit Änderungen, die sich nicht sichern ließen, werden nicht mehr neu geladen; sie erscheinen in der Liste der nicht geänderten Notizen.
- **Konflikt „Meine Version behalten“** (#185): Folio sichert die Datei so im Versionsverlauf, wie sie gerade auf der Platte liegt. Eine zweite Änderung von außen während des offenen Konflikts geht nicht mehr verloren.
- **Konflikt „Geänderte Datei übernehmen“** (#186): Die eigene Fassung wird erst verworfen, wenn sie sicher im Versionsverlauf liegt; sonst bleibt der Konflikt mit einer Meldung offen. Gleiches gilt beim Überschreiben mit „Meine Version behalten“.
- **Doppelte Anhang-Kennung** (#187): Eine beschädigte Notizdatei mit zwei gleichen Anhang-Kennungen lässt Folio nicht mehr abstürzen; der zweite Anhang bekommt eine neue Kennung, und die Diagnose nennt das Problem.
- **Ordnungsdatei ohne Leserecht** (#188): Eine vorhandene, aber nicht lesbare `.folio/organization.json` wird wie eine kaputte beiseitegelegt, statt wie eine fehlende ersetzt zu werden.

## [1.4.2] – 2026-11-12

### Behoben
- **Konflikt „Beide behalten“** (#182): Folio sichert die eigene Fassung jetzt zuerst im Versionsverlauf. Kann die Kopie nicht geschrieben werden (Datenträger voll, Ordner gesperrt), bleiben die eigenen Änderungen im Editor und der Konflikt offen; vorher gingen sie verloren.
- **Sync der Ordnungsdatei** (#180): Ändert sich `.folio/organization.json` gleichzeitig von außen, gleicht Folio beide Seiten mit dem gemeinsamen Ausgangsstand ab. Was hier entfernt wurde (Favorit, Ansicht, Reihenfolge), kommt nicht mehr zurück; was dort ergänzt oder geändert wurde, kommt dazu.
- **Unlesbare Ordnungsdatei** (#181): Wird die Datei während des Laufs von außen unlesbar, legt Folio sie als `organization-defekt-….json` beiseite, bevor es seinen Stand schreibt, und meldet das, wie schon beim Start.

## [1.4.1] – 2026-11-11

### Behoben
- **Eigene Reihenfolge und Suche** (#170): Wer eine Notiz während einer Suche verschiebt, ändert nur noch ihren Platz; die Reihenfolge aller anderen Notizen bleibt erhalten.
- **Sync und Wiederherstellung** (#175): Ändert sich `.folio/organization.json` von außen, übernimmt Folio Favoriten, Ansichten und Reihenfolgen innerhalb weniger Sekunden und überschreibt sie nicht mehr mit dem eigenen alten Stand. Haben beide Seiten etwas ergänzt, bleibt beides erhalten.
- **Backup** (#176): Backups enthalten jetzt Reihenfolge, Favoriten und intelligente Ansichten. In 1.4.0 fehlten sie, anders als dort im Changelog stand.
- **Schmales Fenster** (#177): Die Aktionsleiste der Notiz fasst Versionsverlauf, Drucken und „Im Finder zeigen“ bei wenig Platz in einem Menü zusammen, statt abgeschnitten zu werden. Die Werkzeuge unter der Notiz stehen dann untereinander und brechen nicht mehr mitten im Wort um; die Datumszeile bleibt im Editor.
- **VoiceOver** (#178): Intelligente Ansichten werden mit ihrem Namen vorgelesen; der Filter ist nur noch der Hinweis.
- **Favoriten** (#171): Doppelte Einträge in der Datei werden beim Laden entfernt; Zähler und Stern stimmen.
- **Intelligente Ansichten** (#172): Eine Ansicht merkt sich den Ordner oder Tag, in dem gesucht wurde, wenn „überall suchen“ aus ist.
- **Informationen zur Notiz** (#173): Der Menübefehl funktioniert auch im Fokusmodus und bei offenem Chat.
- **Tags** (#174): Die eigene Reihenfolge einer Tag-Liste und Ansichten mit diesem Tag folgen beim Umbenennen und Zusammenführen.
- **Wortzahl** (#179): Die Nummern nummerierter Listen zählen nicht mehr als Wörter.

## [1.4.0] – 2026-11-11

### Neu
- **Sortierung und eigene Reihenfolge** (#13): Die Notizliste hat ein Sortiermenü (zuletzt bearbeitet, Erstellungsdatum, Titel, eigene Reihenfolge). Notizen lassen sich in der Liste aufeinander ziehen oder über das Kontextmenü nach oben und unten schieben; Ordner in der Seitenleiste genauso (Kontextmenü „Anordnen“). Jede Liste (alle Notizen, Ordner, Tag) merkt sich ihre eigene Reihenfolge, angeheftete Notizen bleiben oben, neue erscheinen zuerst. Das Bearbeitungsdatum der Notizen ändert sich dabei nicht.
- **Intelligente Ansichten** (#14): Eine Suche samt Filtern (Tag, Ordner, Zeitraum, Inhalt, Eigenschaften) lässt sich über das Lupen-Plus in der Notizliste sichern. Die Ansicht steht in der Seitenleiste, zeigt immer die aktuell passenden Notizen und lässt sich umbenennen, bearbeiten, ersetzen und löschen.
- **Favoriten** (#15): Der Stern in der Notiz oder im Kontextmenü legt eine Notiz in die neue Liste „Favoriten“, unabhängig vom Anheften. Die Favoriten haben ihre eigene, per Ziehen änderbare Reihenfolge.
- **Informationen zur Notiz** (#19): Ein Klick auf die Statuszeile unten rechts (oder Ablage › Informationen zur Notiz) zeigt Erstellungs- und Änderungsdatum, Wörter, Zeichen, Absätze, Lesezeit, Code-Blöcke, Codezeilen und Dateigröße. Die Wortzahl zählt nur noch den Text, keine Listenzeichen.
- **Drucken** (#169): Ablage › Drucken … und das Drucker-Symbol in der Notiz öffnen direkt den Druckdialog von macOS mit Papierformat, Ausrichtung, Seitenbereich und Skalierung. Folio nutzt dafür den PDF-Export; es bleibt keine Datei zurück. ⌘P bleibt „Schnell öffnen“.

### Technik
- Reihenfolge, Favoriten und Ansichten liegen in `.folio/organization.json` in der Bibliothek und wandern so mit Sync und Backup mit. Eine unlesbare Datei wird beiseitegelegt und gemeldet; Notizen sind davon nie betroffen.

## [1.3.13] – 2026-11-11

### Sicherheit
- **Sicherheitstests und Release-Sperre** (#161): `make release` führt jetzt die Unit-Tests und die Komplexitätsprüfung aus und bricht ab, wenn etwas rot ist. Neue Negativtests prüfen Notizdateien, Updates, Links, Importe und Geheimnisse; sie laufen auch im CI. Überblick in `SECURITY.md`.
- **Notizdateien**: Eine Datei, die riesige Inhalte vorgibt (etwa ein „Entpack-Bombe“), wird abgelehnt, bevor Speicher belegt wird. Deine Notizen liegen weit unter den Grenzen.
- **Updates**: Folio installiert nur genau die angekündigte Version und nie eine ältere als die installierte.
- **Links**: `folio://new` legt eine Notiz erst nach einer Rückfrage an.
- **Markdown-Import**: Bilder werden nur aus dem Ordner der Markdown-Datei übernommen; Links mit `javascript:`, `file:` und ähnlichen Schemata bleiben reiner Text.
- **Datenbanken**: Passwörter erscheinen nicht mehr in Fehlermeldungen von Datenbank-Blöcken.

## [1.3.12] – 2026-11-11

### Behoben
- **PDF-Import wie in der PDF** (#168): Abschnitte mit eigenen, kleineren Schriftgrößen bekommen ihre Überschriften. Zeilen auf derselben Höhe (eine Formel, zwei Spalten) bleiben zusammen, nummerierte Listen behalten ihre eingerückten Folgezeilen, Zeilenumbrüche und Leerzeilen werden wie in der PDF übernommen. Nur Zeilen, die die PDF wegen der Seitenbreite umbricht, werden wieder zu einem Absatz.
- **CI**: Ein Test aus 1.3.11 erwartete eine feste Reihenfolge der Anhänge und schlug im CI fehl. Er prüft jetzt über die Kennung des Anhangs.

## [1.3.11] – 2026-11-11

### Behoben
- **PDF-Import mit Aufbau** (#167): Eine importierte PDF sieht jetzt aus wie eine in Folio geschriebene Notiz. Titel und Überschriften kommen aus den Schriftgrößen, Fett und Kursiv bleiben erhalten, umbrochene Zeilen werden wieder zu Absätzen, Formelzeilen bleiben einzeln, Aufzählungen werden zu Listen. Bilder stehen als eigene Bildblöcke an ihrer Stelle im Text. Laufende Kopfzeilen, Seitenzahlen und „Seite N“ fallen weg, Ligaturen wie „ﬀ“ werden zu normalen Buchstaben. Die Original-PDF bleibt am Ende angehängt.
- **Aufzählungen im Markdown** (#167): Aufzählungen im Stil von Apple Notizen (`•` mit Tabulator) werden beim Markdown-Export und -Import als Liste erkannt.

## [1.3.10] – 2026-11-11

### Behoben
- **Kopierte Notizdateien** (#166): Eine im Finder kopierte Notiz, eine Konfliktkopie von iCloud oder Dropbox oder eine Datei aus einem Backup erscheint jetzt als eigene Notiz. Bisher zeigte Folio bei gleicher interner Kennung nur eine der Dateien. Die Kopie bekommt beim Einlesen eine neue Kennung; Titel, Text und Anhänge bleiben gleich. Die Datei, die Folio schon kannte, behält ihre Kennung und ihren Versionsverlauf.

## [1.3.9] – 2026-11-11

### Behoben
- **⌘N im Graphen** (#162): Die neue Notiz öffnet sich jetzt im Editor mit der Einfügemarke darin, wie aus „Alle Notizen“. Das gilt auch aus Papierkorb und beschädigten Notizen.
- **Graph mit Bedienungshilfen** (#163): Jede im Graphen sichtbare Notiz und jeder Ordner lässt sich über die Aktionen öffnen, nicht mehr nur die ersten 30 Notizen. Die Aktionen sind nach Namen sortiert.
- **Zähler beim Graphen** (#164): Neben „Graph“ in der Seitenleiste steht keine irreführende Zahl mehr.
- **Einzahl im Graphen** (#165): Die Statistik schreibt „1 Notiz, 1 Ordner, 1 Verknüpfung“; die Anzeige und die Bedienungshilfen nutzen denselben Text.

## [1.3.8] – 2026-11-10

### Intern
- **Suche, Deep Links und Audio-Wellenform aufgeräumt** (#154, #155): Suchfilter, `folio://`-Links und die Wellenform sind in kleine, getestete Schritte zerlegt. Am Verhalten ändert sich nichts; Vergleichstests sichern Filterkombinationen, ungültige Links und Wellenformen ab. Die Komplexitäts-Baseline schrumpft auf 47 Einträge.

## [1.3.7] – 2026-11-10

### Behoben
- **Veröffentlichung von 1.3.6**: Dort fehlten die geänderten Dateien des Umbaus; nur neue Hilfsdateien waren enthalten, das Verhalten war unverändert. 1.3.7 enthält den vollständigen Umbau von Notizgraph, Bibliotheksscan und Diagnose (#150, #153).

### Neu
- **Komplexitätsprüfung im CI** (#156): `Tools/ComplexityCheck` misst die kognitive Komplexität jeder Swift-Funktion über den Syntaxbaum. Neue oder schlechtere Funktionen über 15 Punkten lassen das CI fehlschlagen; der Bericht liegt als Artefakt bei. Regeln und Baseline in `docs/COMPLEXITY.md`.
- **Mitwirken** (#66, #67): `CONTRIBUTING.md` mit Einrichtung, Architektur und Regeln, dazu Vorlagen für Fehlermeldungen, Wünsche und Pull Requests.

### Intern
- **Ansichten, Completion und Compiler-Meldungen aufgeräumt** (#151, #152): Hauptfenster, Markdown-Anzeige, Tag-Dialog, Completion-Kontext, Java- und Skript-Completion sowie das Erkennen von Fehlerzeilen sind in kleine, getestete Schritte zerlegt.

## [1.3.6] – 2026-11-10

### Intern
- **Notizgraph, Bibliotheksscan und Diagnose aufgeräumt** (#150, #153): Die Kräfte für den 2D- und 3D-Graph laufen in einer gemeinsamen Simulation, das Zeichnen ist in Phasen zerlegt. Scan und Diagnose sind in einzelne Schritte geteilt. Das Layout bleibt bitgenau gleich, neue Vergleichstests sichern das ab.

## [1.3.5] – 2026-11-10

### Behoben
- **Code formatieren** (#160): Klammern hinter einem Schrägstrich, etwa bei einer Division, werden jetzt mitgezählt, sodass die folgenden Zeilen richtig eingerückt werden.

### Intern
- **KI-Antwort, Code-Editor, Tags und Syntax-Hervorhebung** (#140, #141, #147, #149): In kleine, einzeln getestete Schritte zerlegt.

## [1.3.4] – 2026-11-10

### Behoben
- **Tippen direkt nach ⌘N oder ⌘P** (#158): Wenn das Ziel länger braucht, wartet der getippte Text jetzt bis zu fünf Sekunden darauf, statt nach einer Sekunde verloren zu gehen.

### Intern
- **Debug-Harness und Selbsttests** (#138, #139, #157): In einzelne Szenarien zerlegt. Der Tastaturtest meldet übersprungene Prüfungen jetzt als Fehlschlag.

## [1.3.3] – 2026-11-10

### Intern
- **Codeausführung, PDF-Export und Datenbank-Ausgabe aufgeräumt** (#142, #144, #148): In kleine, einzeln getestete Schritte zerlegt. Am Verhalten ändert sich nichts.

## [1.3.2] – 2026-11-10

### Behoben
- **Markdown-Export** (#159): Verschachtelte Listen behalten ihre Einrückung.

### Intern
- **Editor und Markdown aufgeräumt** (#143, #145, #146): Der Aufbau des Editors, das Einfügen aus der Zwischenablage, Listen und die Markdown-Umwandlung sind in kleine, einzeln getestete Schritte zerlegt. Am Verhalten ändert sich sonst nichts.
- **Selbsttests im Hintergrund**: Mit `FOLIO_BACKGROUND=1` laufen die App-Selbsttests ohne sichtbares Fenster und ohne den Fokus zu nehmen.

## [1.3.1] – 2026-11-10

### Behoben
- **Blocktests mit regulärem Ausdruck** (#134): Ein Muster mit starkem Backtracking konnte Folio einfrieren. Die Prüfung läuft jetzt außerhalb der Oberfläche und bricht nach 2 Sekunden ab; der Test gilt dann als fehlgeschlagen.
- **Schnell öffnen** (#135): Während das Suchfeld erscheint, gehen zurückgehaltene Tastenanschläge nur noch in ein Suchfeld und nie in die Notiz.
- **Wortzähler** (#137): Bei genau einem Wort steht jetzt „1 Wort“.

### Intern
- **Testläufe** (#136): Tests mit Release-Builds laufen über eine Kopie mit eigener Bundle-ID (`scripts/make-test-app.sh`). Der echte Build verweigert den Testmodus, damit die Einstellungen unberührt bleiben. Tastatur- und Link-Selbsttests warten auf das Ergebnis, statt Zeiten zu raten (#135).

## [1.3.0] – 2026-11-10

### Neu
- **Tests für Code-Blöcke** (#29): Im Menü eines Code-Blocks lässt sich „Test für diesen Block“ einschalten. Erwartet werden ein Exit-Code und/oder eine Ausgabe (genau gleich, enthält oder regulärer Ausdruck); nach jedem Lauf zeigt der Block „Bestanden“ oder „Fehlgeschlagen“ mit dem Grund. „Alle Blocktests der Notiz ausführen“ prüft die ganze Notiz und führt dafür auch die Blöcke aus, deren Variablen ein späterer Test braucht. Interaktive Blöcke und Server werden nicht automatisch gestartet.
- **Angaben zu Anhängen** (#49): Datei-, PDF- und Audio-Blöcke zeigen unter der Vorschau Name, Typ und Größe, bei PDFs auch die Seitenzahl. Bilder zeigen dasselbe mit den Pixelmaßen beim Darüberfahren. Leere oder nicht darstellbare Dateien bekommen ein Symbol statt einer leeren Fläche.
- **Absturzberichte** (#61): Einstellungen › Sicherheit erstellt aus den Abstürzen von Folio einen Bericht ohne Notizinhalte, Titel, Pfade und Geräte-IDs. Du siehst ihn vollständig, bevor du ihn sicherst oder kopierst; Folio sendet nichts.

## [1.2.3] – 2026-10-22

### Neu
- **Ordner im Graph** (#132): Jeder Ordner ist eine Blase, die mit seinen Notizen und dem übergeordneten Ordner verbunden ist (gestrichelt, damit man sie von Notizlinks unterscheidet). Ein Klick auf die Blase zeigt den Ordner in der Notizliste. Abschaltbar mit „Ordner“ in der Graph-Leiste.
- **3D-Graph** (#133): „3D“ in der Graph-Leiste ordnet Notizen und Ordner räumlich an. Ziehen dreht den Graph, ⇧-Ziehen verschiebt ihn, zwei Finger zoomen; entfernte Notizen werden kleiner und blasser.

## [1.2.2] – 2026-10-22

### Neu
- **PDF importieren** (Ablage › PDF importieren …): Jede PDF wird eine eigene Notiz. Titel und Text werden zu bearbeitbarem, durchsuchbarem Notiztext (umbrochene Zeilen und Silbentrennung werden zusammengefügt, mehrseitige PDFs bekommen Seitenüberschriften), die Original-PDF hängt darunter. Für Scans ohne Text gibt es einen Hinweis; passwortgeschützte PDFs werden gemeldet (#130).

### Geändert
- Ruhigeres, einheitlicheres Aussehen (#131): Die Formatleiste und die Notiz-Werkzeuge nutzen dieselbe Milchglas-Fläche wie die übrigen schwebenden Elemente, die Panels werfen weichere Schatten, der Fensterhintergrund hat nur noch einen dezenten Farbschimmer, und die Notizliste zeigt flache Zeilen wie Apple Notizen (nur Auswahl und Darüberfahren sind hinterlegt). „Eigenschaft hinzufügen“ steht jetzt bei den anderen Werkzeugen unter der Notiz statt über dem Titel.

## [1.2.1] – 2026-10-21

### Behoben
- In der Notizliste konnten zwei Notizen gleichzeitig ausgewählt aussehen, wenn eine Notiz durch eine Änderung in eine andere Gruppe rutschte (z. B. nach „Heute“): Die Liste ließ eine veraltete Kopie stehen. Notizen behalten jetzt ihre Identität, wenn sie die Gruppe wechseln (#128).
- ⌥⌫ löscht nur noch das Wort vor dem Cursor in der aktuellen Zeile. Auf einer leeren oder nur mit Leerzeichen gefüllten Zeile löschte es bisher bis in den Text darüber (#129).

### Geändert
- Absatzstile folgen beim Schreiben von selbst: ↩ nach dem Titel beginnt eine Überschrift, ↩ nach einer Überschrift normalen Text (abschaltbar unter Einstellungen › Editor › Absätze). „- “ oder „* “ am Zeilenanfang wird ein Aufzählungspunkt, „[] “ eine Checkbox; umbrochene Zeilen eines Listenpunkts beginnen unter dem Text statt unter dem Punkt (#125).
- Links werden in der Akzentfarbe unterstrichen statt blau (#126).
- Der Graph ist ein eigener Bereich in der Seitenleiste; ein Klick auf eine Notiz kehrt zur Notizliste zurück (#127).
- Der Apple-Intelligence-Assistent erledigt Aufträge jetzt selbst, statt sie zusammenzufassen: Notizen anlegen, Text ergänzen, verknüpfen, taggen, umbenennen und verschieben. Unter der Antwort steht, was er geändert hat, ein Klick öffnet die Notiz. Er löscht nie etwas; jede Änderung landet im Versionsverlauf. Antworten kommen in ganzen Sätzen statt als Stichpunktliste (#124).

## [1.2.0] – 2026-10-21

### Neu – Graph und Links
- **Graph** (Darstellung › Graph, ⌃⌘G): alle Notizen als Punkte, Links als Linien. Ziehen verschiebt, zwei Finger zoomen, ein Klick öffnet die Notiz (#110).
- **Lokaler Graph** unter jeder Notiz: die Notiz und ihre Nachbarn, 1–3 Schritte weit (#111).
- **Filter**: nach Tag, Ordner und Abstand zur offenen Notiz, Farben nach Ordner oder Tag; die Einstellungen bleiben erhalten (#113).
- **Suche im Graph**, Nachbarn beim Darüberfahren, ⌥-Klick auf zwei Notizen zeigt den kürzesten Weg, verwaiste Notizen sind gestrichelt und lassen sich ausblenden (#114).
- **Link-Index**: Verknüpfungen werden pro geänderter, umbenannter oder gelöschter Notiz nachgeführt, ohne die Bibliothek neu zu lesen (#119).
- **Backlinks und unverlinkte Erwähnungen**: Unter jeder Notiz stehen die Notizen, die auf sie verweisen; „Unverlinkte Erwähnungen suchen“ findet Notizen, die den Titel nur nennen, und „Verlinken“ macht daraus einen Link (#112).
- **[[Wiki-Links]]**: `[[Titel]]` und `[[Titel|Text]]` verlinken Notizen über den Titel. Links auf noch nicht vorhandene Notizen sind blasser; ein Klick legt die Notiz an. Im Link-Dialog (`[[`) gibt es „… als neue Notiz verlinken“ (#115).
- **Linkvorschau**: Wer mit dem Zeiger auf einem Notizlink verweilt, sieht Titel und Textauszug (#116).
- **Tagesnotizen**: Ablage › Tagesnotiz (⌃⌘D) öffnet die Notiz von heute („2026-10-21“) im Ordner „Tagesnotizen“; Ordner und Vorlage in den Einstellungen (#117).
- **Vorlagen mit Variablen**: zusätzlich `{{titel}}`, `{{cursor}}` und Datumsformate wie `{{datum:yyyy-MM-dd}}`; der Cursor steht nach dem Anlegen an `{{cursor}}` (#118).
- **Eingebettete Notizen**: Einfügen › Notiz einbetten … oder eine Zeile `![[Titel]]` mit Return zeigt eine andere Notiz schreibgeschützt an, immer auf dem aktuellen Stand; Einbettungen in der eingebetteten Notiz werden nur verlinkt, Kreise sind so ausgeschlossen (#120).
- **Eigenschaften**: Status, Datum, Zahl, Ja/Nein und Text pro Notiz; die Suche findet sie mit `name:wert`, z. B. `status:offen` oder `fällig:*` (#121).

### Hinweis
- Notizen mit eingebetteten Notizen lassen sich erst ab Folio 1.2.0 öffnen. Alle anderen Notizen bleiben mit älteren Versionen kompatibel.

## [1.1.1] – 2026-10-21

### Behoben
- Die Folio-Widgets erschienen nicht in der Widget-Galerie, weil die Widget-Erweiterung beim Start abstürzte. Sie startet jetzt wie eine von Xcode gebaute Erweiterung; das Build-Skript prüft das (#123).

## [1.1.0] – 2026-10-21

### Neu – Widgets für den Schreibtisch
- **Angepinnte Notizen** und **Letzte Notizen** (klein, mittel, groß): Ein Klick öffnet die Notiz in Folio (#78, #79).
- **Schnellnotiz**: Knöpfe für die Schnellerfassung und eine neue Notiz (#80).
- **Checkliste**: Fortschritt einer Checkliste, standardmäßig die zuletzt bearbeitete mit offenen Punkten; per Rechtsklick auf eine Notiz › „Im Widget zeigen“ wählbar (#81).
- **Notiz des Tages**: jeden Tag eine andere Notiz oder die gewählte (#82).
- **Datenschutz**: Widgets zeigen standardmäßig nur Titel, Ordner, Datum und Fortschritt, keine Notizinhalte. „Einstellungen › Schnellzugriff › Widgets › Notizinhalte in Widgets zeigen“ erlaubt Vorschauen; bei gesperrtem Mac blendet macOS sie aus (#83).
- **Datenversorgung**: Folio schreibt nach Änderungen einen kleinen Snapshot; die Widgets lesen nur diesen, in einer Sandbox ohne Zugriff auf die Bibliothek, und zeigen verständliche Hinweise, wenn Folio noch nie lief oder die Bibliothek fehlt (#84).

### Geändert
- Release Candidates gibt es nur noch für Hauptversionen; Fehlerbehebungen erscheinen als Patch-Versionen (1.1.1, 1.1.2 …).

## [1.0.0] – 2026-10-21

Erste stabile Version. Gegenüber 1.0.0-rc.4 keine Änderungen am Programm; alle in den Release Candidates gefundenen Fehler (#98–#109) sind behoben.

### Geprüft
- 167 Unit-Tests und alle App-Selbsttests (Entwicklerfunktionen, Datensicherheit, Organisation, Editor, Tastatur, Schnellzugriff, VoiceOver) unter Hardened Runtime.
- Kopie einer echten Bibliothek mit 137 Notizen: Öffnen, Speichern, Titel, Tags, Markdown, PDF-Export, Duplikat und Diagnose ohne Fehler.
- Installer: DMG und PKG vollständig, Signatur intakt, Erststart mit leerem Benutzerprofil legt Bibliothek und Vorlagen an.

### Bekannt
- Folio ist weiterhin nur ad hoc signiert und nicht notarisiert, bis ein „Developer ID“-Zertifikat vorliegt (#63, Einrichtung in `docs/SIGNING.md`).

## [1.0.0-rc.4] – 2026-10-21

### Behoben
- Die Regler in den Einstellungen sehen einheitlich aus und rasten in sinnvollen Schritten ein: Zeitlimit in 5 s, maximale Ausgabe in 50 KB, Editorbreite in 10 pt. Bisher zeichnete „Zeitlimit“ eine gestückelte Leiste und „Max. Ausgabe“ ließ sich kaum gezielt einstellen (#105).
- Das Hilfe-Menü hat Inhalt: „Folio-Hilfe“ (⌘?) öffnet die Anleitung, dazu Tastenkürzel, Datenschutz, Änderungen und „Fehler melden“. Der englische Resteintrag „Toggle Sidebar“ ist weg (#106).

## [1.0.0-rc.3] – 2026-10-21

### Behoben
- Notizen lassen sich jetzt auch aus dem Editor löschen: „Ablage → Notiz in den Papierkorb legen“. Das Kontextmenü der Notizliste heißt wie bei Ordnern „In den Papierkorb legen“ statt „Löschen“ (#108).
- Bei schmalem Fenster mit offenem KI-Chat wurde der Editor auf einen Buchstaben Breite zusammengedrückt. Der Chat wird jetzt schmaler und legt sich, wenn es nicht reicht, über die Notiz; die Formatleiste bekommt bei Bedarf eine zweite Zeile und eine kleinste Variante, sodass alle Werkzeuge erreichbar bleiben (#109).

## [1.0.0-rc.2] – 2026-10-20

### Behoben
- Der Schnellwechsel (⌘P) bekommt sofort den Tastaturfokus. Bisher landete Getipptes im Suchfeld der Seitenleiste oder sogar in der Notiz dahinter (#99).
- Direkt nach ⌘N Getipptes landet vollständig in der neuen Notiz, auch wenn vorher das Suchfeld aktiv war; bisher gingen die ersten Zeichen ins Suchfeld (#100).
- Mehrzeiliger Text, der in die Titelzeile eingefügt wird, macht nur noch die erste Zeile zum Titel; der Rest ist normaler Fließtext (#101).
- Eine neue Notiz ist auch bei aktiver Suche in der Liste sichtbar: Anlegen setzt die Suche zurück (#102).
- Die Formatleiste schneidet bei schmalerem Fenster keine Werkzeuge mehr ab: Code, Tabelle, Formel, Diagramm, Audio, Datei, Zeichnung und Webseite wandern in ein Menü „Einfügen“, bei noch weniger Platz Ausrichtung, Link und Writing Tools in „Mehr“ (#103).
- Alle neun Reiter der Einstellungen sind sichtbar; „Feedback“ verschwand bisher im »-Überlaufmenü (#104).
- ⌘W schließt bei mehreren offenen Tabs nur den aktuellen Tab, wie in Safari; erst beim letzten Tab das Fenster (#107).

## [1.0.0-rc.1] – 2026-10-20

Release Candidate für Folio 1.0: keine neuen Funktionen mehr, nur noch Fehlerbehebungen bis 1.0.0.

### Sicherheit
- Signierte und notarisierte Releases vorbereitet (#63): Die Release-Skripte signieren mit einer „Developer ID“ (Hardened Runtime, nur die nötigen Entitlements für Mikrofon und Apple Events), signieren das Installationspaket, lassen DMG und PKG von Apple notarisieren und heften das Ticket an. Ohne Zertifikat bleibt es bei der Ad-hoc-Signatur; die Release-Notizen sagen, welcher Fall gilt. Einrichtung in `docs/SIGNING.md`.
- Der Updater installiert eine neue Version nur noch, wenn ihre Signatur intakt ist, und – sobald Folio mit einer Developer ID signiert ist – nur vom selben Entwickler-Team. Ein veränderter oder fremder Download wird abgelehnt.

### Behoben
- Der Versionsverlauf legte manchmal eine zusätzliche Version an, obwohl sich am Inhalt nichts geändert hatte, weil derselbe Inhalt in unterschiedlicher Reihenfolge gespeichert wurde. Notizen werden jetzt immer gleich kodiert, und der Vergleich ignoriert die Reihenfolge (#98).

### Geändert
- Updates erkennen Vorabversionen: `1.0.0-rc.1` gilt als neuer als 0.20.x und älter als 1.0.0, `rc.10` als neuer als `rc.2`.

### Dokumentation
- `docs/PRIVACY.md`: wo Folio Daten speichert, wann es ins Netz geht, KI und Spracherkennung auf dem Gerät, Berechtigungen, Risiken der Code-Ausführung, keine Telemetrie (#72).
- `SECURITY.md`: wie man Sicherheitslücken vertraulich meldet.

### Prüfung
- 164 Unit-Tests ohne Fehler (ein umgebungsabhängiger Test übersprungen), sieben App-Selbsttests unter Hardened Runtime und vollständiger Bibliothekstest auf einer Kopie mit 137 Notizen.
- Der Bibliothekstest unterscheidet bekannte Titelnormalisierungen älterer Importe von unerwarteten Titeländerungen und prüft Wortgrenzen zwischen Textblöcken korrekt.

## [0.20.4] – 2026-10-20

### Behoben
- Schnellerfassung in eine leere Notiz machte die Datumszeile („— 20. Okt. 2026, 19:31 —“) zum Titel. Datumszeilen der Schnellerfassung zählen nicht mehr als Titel; eine leere Notiz heißt danach wie die erste erfasste Zeile (#95).

### Intern
- Neue Selbsttests: `FOLIO_QUICK_TEST` (Schnellerfassung, Warteschlange, Links, Kürzel), `FOLIO_AI_TEST` (echte Antworten von Apple Intelligence), `FOLIO_SWEEP_TEST=<ordner>` (jede Notiz einer Bibliothekskopie öffnen, speichern, exportieren).

## [0.20.3] – 2026-10-20

### Behoben
- Notizen ohne Text (z. B. nur ein Bild oder ein Code-Block, auch neue leere Notizen) verloren beim Speichern ihren Titel und hießen danach „Ohne Titel“. Sie behalten ihn jetzt (#97).

## [0.20.2] – 2026-10-20

### Behoben
- Beginnt eine Notiz mit einer Liste, enthielten Titel und Dateiname das Listenzeichen und einen Tabulator („•	Juli 14“). Listenzeichen, Checkboxen und Einrückung gehören jetzt nicht mehr zum Titel und zur Vorschau (#96).

## [0.20.1] – 2026-10-20

### Behoben
- Folio 0.20.0 hing direkt nach dem Start (100 % CPU, keine Reaktion): Das Menüleisten-Symbol löste eine endlose Neuberechnung der Oberfläche aus (#94).

## [0.20.0] – 2026-10-20

### Neu
- **Menüleiste** (#85): Ein Folio-Symbol in der Menüleiste sucht Notizen, zeigt angepinnte und zuletzt geöffnete und öffnet die Schnellerfassung, auch wenn das Hauptfenster geschlossen ist. Abschaltbar unter Einstellungen › Schnellzugriff; mit Symbol läuft Folio weiter, wenn das letzte Fenster zu ist (Dock-Klick öffnet es wieder).
- **Globales Kürzel** (#86): ⌃⌥⌘N öffnet die Schnellerfassung aus jeder App (ohne Bedienungshilfen-Freigabe). Das Kürzel lässt sich ändern oder abschalten; ist es von einer anderen App belegt, sagt Folio das.
- **Schnellerfassung** (#87): Ein kleines schwebendes Fenster speichert Text, Links (als Vorschau) und eingefügte Bilder mit ⌘↩ in die Inbox (`Inbox.folio`, angepinnt) oder eine zuletzt geöffnete Notiz. Esc schließt, der Entwurf bleibt erhalten; „Verwerfen“ löscht ihn bewusst. Auch über Ablage › Schnellerfassung.
- **Schnellwechsel** (#88): ⌘P findet jetzt neben Notizen auch Ordner und Tags (unscharfe Suche; „/“ nur Ordner, „#“ nur Tags) und springt mit ↩ dorthin.
- **Folio-Links** (#89): `folio://note/<id>`, `folio://capture?text=…&target=inbox`, `folio://search?q=…`, `folio://new?title=…&text=…` und `folio://open` – für Kurzbefehle, Skripte und andere Apps. Ungültige Links werden mit einer verständlichen Meldung abgelehnt.
- **Erfassen ohne Datenverlust** (#93): Ist die Bibliothek nicht erreichbar, schreibgeschützt oder wird die Zielnotiz gleichzeitig geändert, landet die Erfassung sicher in einer Warteschlange außerhalb der Bibliothek und wird automatisch nachgetragen (beim Aktivieren und jede Minute). Offene Notizen erhalten Erfassungen über den Editor, ungesicherte Änderungen bleiben erhalten; beschädigte Notizen werden nie überschrieben.

## [0.19.0] – 2026-10-20

### Geändert
- **Große Bibliotheken schneller** (#62): Der Bibliotheksscan liest Metadaten parallel und merkt sich unveränderte Notizen; die Suche senkt Texte nur einmal ab und die Notizliste wird nicht bei jedem Neuzeichnen neu berechnet. Benchmark mit 3.000 Notizen: Scan unter 0,3 s, Suche je Tastendruck rund 15 ms.
- **Symbolische Links** (#56): Links in der Bibliothek werden nur verfolgt, wenn sie innerhalb der Bibliothek bleiben; Schleifen werden erkannt. Übersprungene Links stehen im „…“-Menü der Seitenleiste.
- **VoiceOver** (#60): Alle Symbolknöpfe haben gesprochene Namen, Seitenleisten-Einträge, Notizkarten und Tabs sind Knöpfe mit Auswahlzustand und Zusatzaktionen. Details in `docs/ACCESSIBILITY.md`.
- Versionsverlauf hat jetzt das Kürzel **⌥⌘Y** (⇧⌘Y gehört dem macOS-Dienst „Neue Haftnotiz“).

### Behoben
- „Nächster/Vorheriger Tab“, „Notiz duplizieren“ (⌘D) und „In neuem Fenster öffnen“ blieben im Menü manchmal ausgegraut, sodass ihre Kürzel nichts taten (gefunden durch den neuen Tastaturtest).

### Intern
- Tests: Regressionstests für Blockoperationen in einem neuen App-Testziel (#57), Roundtrip- und Beschädigungstests für alle Blockarten, Unicode und große Anhänge (#58), Migrationstests mit Dateien, die mit dem Code von 0.1 bis 0.17 geschrieben wurden (#69, `scripts/make-fixtures.sh`), Tastatur-Selbsttest `FOLIO_KEY_TEST` (#59) und Zugänglichkeits-Audit (#60) in `scripts/dev-regression.py`.
- CI mit GitHub Actions: Build, alle Tests und App-Paket bei jedem Pull Request und Push (#65).
- `NoteStore`, `FolioApp` und der Editor sind in kleinere Dateien aufgeteilt (#68).

## [0.18.0] – 2026-10-20

### Neu
- **Chatverlauf bleibt erhalten** (#33): Unterhaltungen mit Apple Intelligence werden pro Notiz in der Bibliothek gespeichert (`.folio/chats`) und sind nach dem Schließen, Wechseln und Neustarten wieder da. „Neu“ beginnt von vorn und löscht den gespeicherten Verlauf.
- **Notizen vergleichen** (#34): Im Chat fügt „+ Notiz“ weitere Notizen hinzu (oder Rechtsklick in der Liste › „Zum KI-Chat hinzufügen“). Alle ausgewählten Notizen bilden den gemeinsamen Kontext; die Schnellaktion „Vergleichen“ zeigt Gemeinsamkeiten, Unterschiede und Widersprüche.
- **Antworten mit Quellen** (#35): Die KI bekommt nummerierte Abschnitte und zitiert sie als [1], [2]. Zitate und die Quellenliste unter jeder Antwort sind klickbar und springen zur markierten Stelle in der Notiz.
- **Bibliothek fragen** (#38): Im Chat „Ganze Bibliothek“ wählen oder ⌥⇧⌘I: Folio sucht lokal die passenden Stellen in allen Notizen und beantwortet die Frage mit Quellenangaben.
- **Kontext sichtbar** (#39): Eine Anzeige zeigt, wie viel vom Kontext des Sprachmodells belegt ist (Token, Abschnitte, Notizen) und welche Ausschnitte es sieht; was nicht mehr hineinpasst, wird genannt.
- **Ohne Apple Intelligence** (#41): Folio erklärt, warum die KI fehlt (ausgeschaltet, Modell lädt, Mac oder macOS nicht unterstützt), bietet die passenden Systemeinstellungen an und zeigt im Chat passende Fundstellen statt einer Antwort. Das KI-Symbol ist dann gedimmt.

## [0.17.0] – 2026-10-20

### Neu
- **Terminal pro Notiz** (#23): interaktive Shell mit Live-Ausgabe, Eingabe, ⌃C/⌃D, Verlauf und Neustart. Öffnen über die Werkzeugleiste oder ⌃`; Codeblöcke lassen sich direkt darin ausführen. Funktioniert auch mit fish als Standardshell; die Ausgabe ist eine begrenzte Textansicht.
- **Standardeingabe** (#24): stdin pro Codeblock vorgeben oder während eines eigenen Prozesses eingeben. Vorgegebene Eingaben funktionieren auch in verknüpften Python-Sitzungen.
- **Ausführungsumgebung pro Notiz** (#25): eigene Interpreter, Arbeitsverzeichnis, Umgebungsvariablen und Zeitlimit, zusammen mit der Notiz gespeichert.
- **Ausgaben verwalten** (#27): einklappen, kopieren und leeren; große Ausgaben werden begrenzt, Anfang und Ende bleiben erhalten.
- **Fehlerstellen** (#30): Compiler- und Laufzeitdiagnosen markieren betroffene Codezeilen; ein Klick auf die Diagnose springt zur Stelle.
- **Ressourcenlimits** (#32): konfigurierbare Ausgabe- und Speichergrenzen, Zeitlimit und Aufräumen zurückgelassener Kindprozesse bei eigenen Codeprozessen. Verknüpfte Sitzungen begrenzen Ausgabe und Speicher; nicht abbrechbare Sitzungen werden beendet. Das Terminal bleibt für interaktive Befehle ohne Code-Laufzeitlimit offen.

### Behoben
- Große stdin-Eingaben blockieren die Oberfläche nicht und können beim Prozessabbruch keinen SIGPIPE-Absturz auslösen.
- Verzögerte Live-Ausgabe überschreibt nach Laufende keine Fehler- oder Abbruchmeldungen mehr.

## [0.16.5] – 2026-10-20

### Behoben
- Nach dem Neuladen einer Notiz (Version wiederhergestellt, Tag umbenannt, externe Änderung übernommen) wirkte ⌘Z auf die alte, unsichtbare Fassung. Diese Schritte werden jetzt verworfen, neue Blockoperationen lassen sich sofort rückgängig machen (#77).
- Suchen/Ersetzen und Notizlinks greifen nach dem Neuladen nicht mehr auf die alte Textansicht zu.

## [0.16.4] – 2026-10-20

### Behoben
- „Link zu Notiz“ (⌥⌘K) ohne Textcursor (oder mit dem Cursor in einem Codeblock) tat nichts. Der Link kommt jetzt in eine neue Zeile am Ende der Notiz (#76).

## [0.16.3] – 2026-10-20

### Behoben
- Fokusmodus mit geöffneter Split View: Menübefehle und Kürzel wirkten auf die ausgeblendete rechte Notiz; jetzt gehen sie an die sichtbare (#75).

## [0.16.2] – 2026-10-20

### Behoben
- „Webseite einbetten“ hat ein funktionierendes Kürzel: ⌥⌘L. ⌥⌘W gehört macOS („Alle schließen“) und kam nie an (#74).

## [0.16.1] – 2026-10-20

### Behoben
- Im Ablage-Menü fehlten seit 0.16.0 Sichern, Schnell öffnen, Zuletzt geöffnet, Vorlagen, Markdown-Import/-Export, Versionsverlauf und PDF-Export samt ihren Kürzeln (⌘S, ⌘P, ⇧⌘Y, ⇧⌘E, ⌥⌘E). Sie sind wieder da (#73).

## [0.16.0] – 2026-10-20

### Neu
- **Undo/Redo für Blöcke** (#3): Einfügen, Löschen und Verschieben von Blöcken sowie Einstellungen wie Codesprache, Bildgröße oder Papier lassen sich mit ⌘Z/⇧⌘Z rückgängig machen und wiederholen, in einer Reihenfolge mit dem Tippen.
- **Suchen und Ersetzen** (#9): ⌘F sucht in der offenen Notiz über Text-, Code- und SQL-Blöcke mit Hervorhebung aller Treffer, ⌘G/⇧⌘G springen weiter, ⌃⌘F öffnet gleich das Ersetzen (einzeln oder alle, rückgängig machbar). Optionen für Groß-/Kleinschreibung und ganze Wörter.
- **Fokusmodus** (#10): ⇧⌘F blendet Seitenleiste, Notizliste, Tabs, Symbolleiste und Statusanzeige aus; die Symbolleiste erscheint, wenn der Zeiger nach oben geht. Esc oder ⇧⌘F beendet ihn.
- **Tabs und Fenster** (#11): ⌘-Klick oder „In neuem Tab öffnen“ öffnet eine Notiz zusätzlich in einem Tab, ⌘T legt eine neue Notiz im Tab an, ⇧⌘[ / ⇧⌘] wechseln. „In neuem Fenster öffnen“ (⌥⌘O) zeigt eine Notiz in einem eigenen Fenster.
- **Split View** (#12): ⌥-Klick oder „Rechts daneben öffnen“ (⌥⌘\\) zeigt zwei Notizen nebeneinander, unabhängig scroll- und bearbeitbar. Die Notiz mit der Akzentlinie empfängt Menübefehle und Kürzel.
- **Duplizieren** (#16): ⌘D oder Kontextmenü kopiert eine Notiz samt Blöcken und Anhängen mit neuen IDs.

### Geändert
- Dieselbe Notiz in Tab, Split View und Fenster ist ein einziges Dokument: Änderungen erscheinen überall sofort, gespeichert wird einmal.

## [0.15.0] – 2026-10-20

### Neu
- **Markdown-Import und -Export** (#4): Ablage › Markdown importieren (Dateien oder ganze Ordner) und Als Markdown exportieren (⌥⌘E), auch für ganze Ordner über das Kontextmenü. Überschriften, Listen, Checklisten, Fett/Kursiv/Durchgestrichen, Links und Code-Fences bleiben erhalten; Mermaid wird zum Diagramm, `$$` zur Formel. Anhänge landen beim Export in einem Ordner „… Dateien“ neben der .md-Datei, Bilder werden beim Import übernommen.
- **Vorlagen** (#6): Seitenleiste › Vorlagen mit Startvorlagen für Meeting, Lernnotiz und Projekt. Vorlagen sind normale Notizen zum Bearbeiten; {{datum}}, {{uhrzeit}}, {{wochentag}} und {{kw}} werden beim Anlegen ersetzt. Neue Notiz aus Vorlage über das gedrückt gehaltene Neu-Symbol oder Ablage › Neu aus Vorlage; jede Notiz lässt sich als Vorlage sichern.
- **Notizlinks und Rückverweise** (#7): „[[“ tippen oder ⌥⌘K öffnet die Notizsuche und fügt einen Link ein. Links nutzen die feste Notiz-ID und funktionieren auch nach dem Umbenennen. Am Ende jeder Notiz stehen die Notizen, die auf sie verweisen. „Notizlink kopieren“ liefert folio://-Links, die auch aus anderen Apps öffnen.
- **Suche mit Filtern** (#8): Filter-Symbol in der Notizliste für Tags, Ordner, Zeitraum und Inhalt (Code, Bilder, PDFs, Audio, Formeln …), als Chips sichtbar und einzeln entfernbar. Auch tippbar: `tag:`, `ordner:`, `typ:`, `seit:`. Die Suche durchsucht standardmäßig die ganze Bibliothek; die einfache Suche funktioniert wie bisher.
- **Unterordner einbeziehen** (#17): Ein Ordner kann auf Wunsch auch die Notizen aller Unterordner zeigen (Ordner-Kontextmenü oder Filter).
- **Tags verwalten** (#18): Rechtsklick auf einen Tag: Umbenennen, Zusammenführen oder aus allen Notizen entfernen, mit Fortschritt und Liste der Fehler. Vor jeder Änderung wird eine Version gesichert.
- **Schnell öffnen** (#20): ⌘P öffnet eine Liste mit den zuletzt geöffneten Notizen zuerst und unscharfer Suche über alle Titel; ↑/↓ und ↩ reichen. Außerdem Ablage › Zuletzt geöffnet.

## [0.14.0] – 2026-10-20

### Neu
- **Versionsverlauf** (#1): Folio sichert beim Bearbeiten alle 5 Minuten eine Version, beim Öffnen den Ausgangsstand und immer, bevor etwas die Notiz ersetzt. Über das Uhr-Symbol oder Ablage › Versionsverlauf (⇧⌘Y) siehst du alle Stände mit Vergleich zum aktuellen und kannst einen wiederherstellen oder als neue Notiz sichern. Ältere Versionen werden ausgedünnt (stündlich, täglich, wöchentlich, max. ein Jahr).
- **Papierkorb** (#2): Gelöschte Notizen und Ordner landen in Folios eigenem Papierkorb (Seitenleiste) und lassen sich an ihren alten Ort zurückholen oder endgültig löschen. Nach 30 Tagen werden sie automatisch entfernt (einstellbar).
- **Konflikte erkennen** (#53): Ändert ein anderes Programm oder iCloud die offene Notiz, während du ungesicherte Änderungen hast, überschreibt Folio nichts. Ein Dialog zeigt die Unterschiede und bietet „Meine Version behalten“, „Geänderte Datei übernehmen“ oder „Beide behalten“. Ohne eigene Änderungen wird die neue Fassung einfach geladen.
- **Beschädigte Dateien** (#54): Statt einer Fehlermeldung zeigt Folio, was an der Datei kaputt ist (Prüfsumme, Kopf, Inhalt, Anhänge), und rettet den lesbaren Teil als neue Notiz oder stellt die letzte intakte Version wieder her. Das Original wird nie gelöscht. Unlesbare Dateien erscheinen unter „Beschädigt“ in der Seitenleiste; `folio-dump --check <Ordner>` prüft eine ganze Bibliothek.
- **Automatische Backups** (#55): Täglich (einstellbar) eine Zip-Sicherung der Bibliothek nach `~/Library/Application Support/Folio/Backups`, direkt nach dem Schreiben vollständig geprüft und rotierend ausgedünnt. Unter Einstellungen › Sicherheit: jetzt sichern, prüfen und als eigenen Ordner wiederherstellen, ohne vorhandene Notizen anzufassen.

## [0.13.1] – 2026-10-20

### Behoben
- Mermaid-Diagramme waren in der Formatleiste nicht zu finden: Formel, Diagramm und Audioaufnahme haben jetzt eigene Symbole (ƒ(x), Diagramm, Mikrofon). Im Menü Einfügen › Diagramm (Mermaid) gibt es zusätzlich das Kürzel ⌥⌘G.

## [0.13.0] – 2026-10-20

### Neu
- **PDF-Export** (#5): Ablage › Als PDF exportieren (⇧⌘E) schreibt die ganze Notiz als A4-PDF mit Seitenumbrüchen: Text mit Formatierung, Bilder, Zeichnungen, eingebettete PDFs, Code mit Syntaxfarben, Formeln und Diagramme als Vektorgrafik und Transkripte. Code-Ausgaben lassen sich im Sichern-Dialog ein- oder ausschließen.
- **Formelblock (LaTeX)** (#52): Formeln mit Live-Vorschau über KaTeX, Fehlermeldung bei falscher Syntax; Export als PNG/PDF oder in die Zwischenablage. Einfügen über das ƒ(x)-Symbol, ⌥⌘M oder ⌃⇧M.
- **Diagrammblock (Mermaid)** (#51): Flussdiagramme, Sequenzdiagramme usw. werden lokal gerendert, mit Syntaxfehlermeldung und Export als SVG, PNG oder PDF. Einfügen über Einfügen › Diagramm oder ⌃⇧G.
- **Audioaufnahmen** (#47): Aufnahme direkt in der Notiz (⌥⌘R oder ⌃⇧A) mit Pegelanzeige; danach abspielbar mit Wellenform zum Spulen, ±15 s und Geschwindigkeit. Audiodateien (m4a, mp3, wav …) lassen sich auch einfügen oder hineinziehen.
- **Lokale Transkription** (#48): Aufnahmen und Audiodateien werden auf dem Mac in Text umgewandelt (Sprache wählbar), ohne Upload. Das Transkript ist durchsuchbar und lässt sich mit einem Klick in die Notiz übernehmen.

## [0.12.4] – 2026-10-20

### Geändert
- Das Update-Fenster zeigt den Changelog aller neueren Versionen als formatiertes Markdown (Überschriften, Listen, Fett, Code).

### Behoben
- Update-Prüfung funktioniert auch, wenn das GitHub-API-Limit erreicht ist (Ausweichen auf die Release-Seite).

## [0.12.3] – 2026-10-20

### Behoben
- Update blieb nach der Installation hängen: Das offene Update-Fenster verhinderte, dass sich die alte Version beendet, deshalb startete die neue nie. Folio speichert jetzt selbst, schließt das Fenster und beendet sich sicher; die neue Version startet wenige Sekunden nach dem Download.

## [0.12.2] – 2026-10-20

### Geändert
- Update-Fenster mit Fortschrittsbalken über das ganze Update: Download mit MB und Prozent, danach Prüfen, Kopieren, Ersetzen und Neustart als eigene Schritte.

## [0.12.1] – 2026-10-20

### Geändert
- Folio sucht jetzt bei jedem Start nach einer neuen Version und fragt, ob sie installiert werden soll (Update-Fenster mit Änderungen). Gilt auch für bestehende Installationen; abschaltbar unter Einstellungen › Allgemein › Updates.

## [0.12.0] – 2026-10-20

### Hinzugefügt
- Software-Update (#64): „Nach Updates suchen …“ im Folio-Menü und unter Einstellungen › Allgemein vergleicht die installierte Version mit dem neuesten GitHub-Release, zeigt die Änderungen und installiert auf Knopfdruck: Download, Prüfung der App, alte Version in den Papierkorb, neue an dieselbe Stelle, Neustart. Notizen und Einstellungen bleiben unberührt. Optional automatische Prüfung beim Start.

## [0.11.0] – 2026-10-20

### Hinzugefügt
- Microsoft SQL Server im Datenbank-Block (über `sqlcmd`), inklusive Schema, Primärschlüsseln und Änderungszahlen; getestet gegen einen echten SQL Server in Docker.
- SQL-Codefelder können auf Datenbanken zugreifen: Im Kopf des Codefelds wählst du eine Verbindung (aus der Notiz oder alle bisher in Folio angelegten) oder legst eine neue an. ⇧↩ führt das SQL darauf aus, das Ergebnis erscheint als Tabelle, und die Vorschläge kennen die Tabellen und Spalten. Ohne Verbindung läuft SQL wie bisher in einer SQLite-Datenbank im Arbeitsspeicher.

## [0.10.0] – 2026-10-20

### Hinzugefügt
- Datenbank-Block wie in DataGrip: Verbindung zu SQLite, PostgreSQL und MySQL/MariaDB direkt in der Notiz (Zylinder-Symbol, Einfügen › Datenbank-Abfrage oder ⌃⇧D). Verbindungsdialog mit „Verbindung testen“, Passwörter im macOS-Schlüsselbund, Schema-Ansicht mit Tabellen, Spalten, Typen und Primärschlüsseln (Doppelklick zeigt den Inhalt), SQL-Feld mit Hervorhebung und Vorschlägen für Tabellen- und Spaltennamen, Ausführen mit ⇧↩, Ergebnistabelle mit Zeilennummern und NULL-Anzeige, Ergebnis als CSV kopieren. Nutzt die installierten Clients sqlite3, psql und mysql.

## [0.9.0] – 2026-10-20

### Hinzugefügt
- Neuer Tab „Feedback“ in den Einstellungen: Er öffnet die Issues-Seite von Folio auf GitHub, wahlweise mit einem neuen Eintrag, in dem App- und macOS-Version schon stehen.

## [0.8.2] – 2026-10-20

### Behoben
- Die Popup-Animation des KI-Chats lief nicht: Die Sichtbarkeit hing an einer gespeicherten Einstellung, deren Änderung außerhalb der Animation ankommt. Das Panel wird jetzt eingefügt und danach in einem eigenen Schritt aus dem ✨-Knopf herausgefedert (und vor dem Entfernen dorthin zurückgeschrumpft).

## [0.8.1] – 2026-10-20

### Geändert
- Der KI-Chat öffnet sich mit einer Popup-Animation: Das Panel federt aus dem ✨-Knopf oben rechts heraus und schrumpft beim Schließen dorthin zurück.

## [0.8.0] – 2026-10-20

### Hinzugefügt
- Dezente Animationen: Blöcke erscheinen und verschwinden weich, die Notizliste ordnet sich animiert um, Auswahl und Hover blenden über, Ausgabe und Server-Leiste gleiten ein, Vorschlagsliste und KI-Chat blenden ein, Wechsel zwischen Notizen und das Ein-/Ausblenden der Seitenleiste sind animiert. Schalter unter Einstellungen › Darstellung; mit „Bewegung reduzieren“ in den Systemeinstellungen bleiben sie aus.

## [0.7.1] – 2026-10-20

### Behoben
- Gelöschte Code-Blöcke lebten in der gemeinsamen Sitzung weiter (z. B. blieb `a` nach dem Löschen von `a = 10` verfügbar). Beim Löschen wird die Sitzung jetzt neu gestartet, die übrigen verknüpften Blöcke werden im Hintergrund neu ausgeführt (außer Server), und ein laufender Block wird gestoppt.

### Hinzugefügt
- `make regression`: automatische App-Prüfungen mit einer Test-Bibliothek (u. a. gelöschte und verknüpfte Code-Blöcke).

## [0.7.0] – 2026-10-19

### Hinzugefügt
- ⇧↩ führt den Code-Block aus (zusätzlich zu ⌘↩), neue Code-Blöcke bekommen sofort den Cursor.
- Tastenkürzel für Werkzeuge: ⌃C Code-Block, ⌃T Numbers-Tabelle, ⌃D Zeichnung, ⌃L Checkliste, ⌃W Webseite, ⌃I Datei/Bild/PDF, ⌃G Image Playground, ⌃U Link, ⌃J KI-Chat, ⌃R Writing Tools, ⌃⇧R alle Code-Blöcke ausführen. In einem laufenden Code-Block stoppt ⌃C die Ausführung.
- Einstellungen › Tastenkürzel: alle Kürzel auf einen Blick, Werkzeug-Kürzel neu belegen, entfernen oder zurücksetzen, Warnung bei Doppelbelegung.

## [0.6.0] – 2026-10-19

### Hinzugefügt
- Verknüpfte Code-Blöcke wie in einem Notebook: Blöcke derselben Sprache in einer Notiz teilen sich eine laufende Sitzung (Python, JavaScript, Ruby, Bash, Zsh), z. B. `a = 10` in einem Block und `print(a)` im nächsten. Der letzte Ausdruck eines Blocks wird wie in einer REPL angezeigt. Im Code-Kopf: Sitzungsanzeige, „Alle Code-Blöcke ausführen“, „Sitzung neu starten“ und Verknüpfung pro Block abschaltbar. Stoppen unterbricht nur den laufenden Code, Variablen bleiben. Die Sitzung endet beim Schließen der Notiz oder der App.
- Autovervollständigung kennt Variablen aus verknüpften Blöcken und fragt die laufende Sitzung nach ihren Namen.
- Die aktuelle Version steht unten im Einstellungsfenster.

## [0.5.1] – 2026-10-19

### Behoben
- Autovervollständigung: Schnelles Weitertippen und Enter übernahm einen veralteten Vorschlag (z. B. `System.out.flush()` statt `println`). Die Liste wird jetzt sofort mit jedem Zeichen gefiltert, und nur noch passende Einträge werden übernommen.
- In die Notiz eingefügte KI-Antworten zeigen `Code` als Code statt mit Backticks und behalten verschachtelte Listen bei.
- Die Vorschlagsliste folgt dem hellen bzw. dunklen Modus der App und schneidet keine halbe Zeile mehr an.

## [0.5.0] – 2026-10-19

### Hinzugefügt
- KI-Chat mit Apple Intelligence (auf dem Gerät): schwebendes Panel neben der Notiz (✨ in der Aktionsleiste, ⌥⌘I), kennt die Notiz und auf Wunsch die Auswahl, antwortet live, Schnellaktionen (Zusammenfassen, Stichpunkte, Aufgaben, Fragen, Übersetzen), Antworten lassen sich in die Notiz einfügen oder kopieren; eine Unterhaltung pro Notiz.

### Geändert
- Text- und Code-Vorhersagen erscheinen schneller: Das Sprachmodell wird beim Start vorgeladen, jede Anfrage startet mit einer vorbereiteten Sitzung, kürzere Wartezeit nach dem Tippen, weniger Kontext und ein Cache. Gemessen: erste Vorhersage 1,1 s statt ca. 3,6 s, danach 0,86 s statt ca. 1,25 s.

## [0.4.0] – 2026-10-19

### Hinzugefügt
- IDE-Autovervollständigung in Codefeldern: Vorschlagsliste mit Methoden, Feldern, Klassen und Modulen nach `.`, `::`, `->`, ab zwei Buchstaben oder mit ⌃Leertaste; ↑/↓, Enter/Tab, Esc. Quellen: installierte Sprachserver (sourcekit-lsp, clangd, rust-analyzer, gopls, pyright, typescript-language-server, jdtls …), sonst Introspektion über Python, `javap` (Java) und Node.js, sonst Schlüsselwörter und Wörter im Code. Übersicht und Schalter in den Einstellungen › Code.

## [0.3.1] – 2026-10-19

### Behoben
- Kann eine lokale Seite nicht geladen werden, bietet die Fehlermeldung keine (leere) Link-Vorschau mehr an.

## [0.3.0] – 2026-10-19

### Hinzugefügt
- Apple Intelligence Writing Tools in Notizen: Umschreiben, Korrekturlesen, Zusammenfassen, Listen und Tabellen (Formatleiste, Format-Menü, ⇧⌘W, Kontextmenü).
- Code-Vorhersage in Codefeldern mit Apple Intelligence: graue Vorschläge passend zur Sprache, Tab übernimmt, Esc verwirft; abschaltbar in den Einstellungen.
- Auto-Formatierung im Codefeld: Klammern und Anführungszeichen schließen sich, Enter rückt passend ein (auch zwischen `{}`), schließende Klammern rücken aus, Backspace entfernt ganze Einrückungen, Tabs oder Leerzeichen je nach Sprache.
- „Code formatieren“ (⌥⇧F) mit installiertem Formatierer (ruff/black, prettier, swift-format, gofmt, rustfmt, clang-format, shfmt …), sonst eigenes Neu-Einrücken.

## [0.2.0] – 2026-10-19

### Hinzugefügt
- Codeblöcke erkennen Server (an der Ausgabe oder einem offenen Port): kein Abbruch nach dem Zeitlimit, Live-Ausgabe, „Stoppen“ beendet auch Unterprozesse, die Seite lässt sich direkt in der Notiz öffnen.

### Behoben
- Lokale Adressen ohne `http://` (z. B. `localhost:3000`, `192.168.1.5:8080`) werden beim Einbetten und Einfügen als `http`-Seite geöffnet statt per `https`.
- Lokale Seiten werden immer als Webseite dargestellt, nie als leere Link-Vorschau.

## [0.1.0] – 2026-10-19

Erste veröffentlichte Version für Apple Silicon (macOS 15.2 oder neuer).

### Hinzugefügt
- Bibliothek aus einzelnen `.folio`-Dateien mit echten Ordnern, Suche, angehefteten Notizen und `#tags`.
- Rich-Text-Editor mit Formatleiste, Codeblöcke mit Syntaxhervorhebung und Ausführung über lokale Interpreter.
- Eingebettete PDFs, Bilder, Dokumente und live dargestellte Webseiten, auch aus dem lokalen Netz (localhost).
- Zeichenblöcke mit PencilKit sowie Skizze, Foto oder Scan vom iPhone/iPad per Continuity Camera.
- Bilder per Drag & Drop und ⌘V einfügen, auch ohne aktives Textfeld.
- Textvorhersage mit Apple Intelligence (Foundation Models auf dem Gerät), abschaltbar in den Einstellungen.
- Import aus Apple Notizen inklusive verschachtelter Ordner.
- Oberfläche mit schwebenden Panels, eigenen Fensterknöpfen, Akzentfarben, hellem und dunklem Modus.
- Installer: DMG mit Programme-Verknüpfung und PKG (`make installer`).
