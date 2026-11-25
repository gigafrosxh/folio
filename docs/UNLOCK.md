# Freischalt-Keys für Zusatzfunktionen (#395)

Ab 1.12 sind die Zusatzfunktionen (IDE, Office, Zusammenarbeit, Investment-Tracker) nur mit einem persönlichen Key
nutzbar. Ohne Key bleibt Folio wie bisher voll nutzbar.

## Aufbau
- Ein Key ist 100 Zeichen Z85-Text (Ziffern, Buchstaben, 23 Sonderzeichen) und kodiert 80 Bytes: Version,
  Person-ID (8 Bytes), Ausstell- und Ablauftag, Funktionen, Zufallswert und eine Ed25519-Signatur darüber.
- Folio enthält nur den **öffentlichen** Schlüssel (`UnlockKey.publicKey`) und prüft jeden Key offline. Ein neuer Key
  braucht deshalb kein neues Release.
- Der private Schlüssel liegt nur in der lokalen Key-Verwaltung des Inhabers (eine HTML-Datei außerhalb dieses
  Repositorys). Er gehört nie in Code, Commits, Issues oder Release-Notes.
- Ein Key gilt bis zum Ende seines Ablauftags (UTC). Danach zeigt Folio „Abgelaufen – bitte einen neuen Key anfragen“.
- Gesperrte Personen: Ihre ID kommt in `UnlockKey.revokedPeople`; das wirkt ab dem nächsten Release. Bis dahin endet
  ein Key spätestens mit seinem Ablaufdatum.

## Speicherung
Der eingegebene Key liegt in `~/Library/Application Support/Folio/Freischaltung.key` (nur für den Benutzer lesbar),
außerhalb der Bibliothek, damit Sicherungen und synchronisierte Bibliotheken ihn nicht mitnehmen. Updates ersetzen nur
die App und lassen die Datei stehen. Tests und Selbsttests nutzen `FOLIO_UNLOCK_FILE` oder den Datenordner der
Wegwerf-Bibliothek. Mit der Signierung in 2.0 zieht der Key in den Schlüsselbund um.

## In Code verwenden
Jede Zusatzfunktion fragt `ProAccess.shared.isUnlocked` ab und zeigt sonst einen Hinweis auf
Einstellungen → Zusatzfunktionen.

## Grenzen
Der Quelltext ist öffentlich: Wer Folio selbst baut, kann die Prüfung entfernen. Der Key hält die offiziellen Builds
für normale Nutzer geschlossen, nicht für Entwickler. Echten Schutz bringen erst Signierung (2.0) und eine
Abo-Prüfung (2.1, #343).
