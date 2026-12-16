## Devlog-Pflicht
- Ermittle zu Beginn jeder Aufgabe die echte Startzeit mit einem Shell-Befehl (z. B. `date -Iseconds` oder in PowerShell `Get-Date -Format o`) und merke sie dir. Schätze Zeiten nie.
- Nach jeder abgeschlossenen Aufgabe ermittelst du die Endzeit genauso und hängst unten an DEVLOG.md einen Eintrag in genau diesem Format an:

### <Datum JJJJ-MM-TT> – <kurzer Aufgabentitel>
- Start: <ISO-Zeitstempel>
- Ende: <ISO-Zeitstempel>
- Agent und Modell: <z. B. Claude Code / claude-opus-4 oder Codex / gpt-5.5, so genau wie dir bekannt; sonst "unbekannt">
- Aufgabe: <1–2 Sätze, was verlangt war>
- Ergebnis: <was konkret erledigt wurde, geänderte Dateien>
- Status: <fertig / teilweise / blockiert>
- Offen: <was noch fehlt oder nächster Schritt, sonst "nichts">

- Danach committest du NUR DEVLOG.md (`git add DEVLOG.md`, keine anderen Dateien) mit der Nachricht "devlog: <Aufgabentitel>" und pushst auf den aktuellen Branch.
- Schlägt der Push fehl, führe `git pull --rebase` aus und versuche es einmal erneut. Klappt es dann immer noch nicht, sag mir Bescheid.
- Bestehende Einträge änderst oder löschst du nie, du hängst nur neue an.
