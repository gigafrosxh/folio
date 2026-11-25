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

## Lizenzserver (Supabase-Projekt `folio-keys`)
- Welche Keys gelten, bis wann und ob sie gesperrt sind, steht in Supabase (`public.persons`, `public.licenses`).
  Gespeichert ist nur der Fingerabdruck jedes Keys: SHA-256 über `FolioKey1:` + Key ohne Leerzeichen und
  Zeilenumbrüche, als Hex in Kleinbuchstaben (`LicenseServer.hash`; die Verwaltungsseite rechnet genauso).
- Folio ruft nur `rpc/check_license` mit dem publishable key auf (`LicenseServer`). Die Tabellen sind per Row Level
  Security geschlossen; schreiben dürfen nur angemeldete Admins über die Verwaltungsseite. Ein service-role key wird
  nirgends gebraucht.
- Eingabe: Folio prüft zuerst die Signatur, dann online. Nur ein vom Server bestätigter Key wird gespeichert; ohne
  Verbindung lässt sich ein Key nicht neu eingeben.
- Danach prüft Folio beim Start und alle sechs Stunden. `revoked`, `expired` und `unknown` sperren sofort. Offline gilt
  die letzte Bestätigung bis zum Ablaufdatum, das der Server genannt hat (unbegrenzt bei Lifetime).
- Sperren: In der Verwaltungsseite „Sperren“ (setzt `revoked_at`). `UnlockKey.revokedPeople` bleibt als Notbremse
  für Keys, die offline weiterlaufen würden.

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
