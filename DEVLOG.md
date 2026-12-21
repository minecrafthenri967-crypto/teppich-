# Devlog

### 2026-12-16 – Devlog-Pflicht eingerichtet
- Start: 2026-12-16T21:54:19+01:00
- Ende: 2026-12-16T21:54:28+01:00
- Agent und Modell: Claude Code / claude-sonnet-5-5
- Aufgabe: Dauerhaftes Devlog für das Repo einrichten, mit Regel für Codex und Claude.
- Ergebnis: DEVLOG.md, AGENTS.md und CLAUDE.md im Repo-Root angelegt (Devlog-Pflicht-Regel in beiden Regeldateien).
- Status: fertig
- Offen: nichts

### 2026-12-21 – Spiel komplett spielbar (Map, Story, Tutorial, Spielmechanik)
- Start: 2026-12-21T20:59:48+01:00
- Ende: 2026-12-21T21:34:00+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Das Spiel komplett fertig bauen: Map, Story, Spielmechanik und ein Tutorial für kleine Kinder. Vorher Fragen stellen.
- Ergebnis: In „Teppich v3“ Schrottplatz, Dorf, eingerichtete Halle mit 4 Waschplätzen, Opa und Story-Deko gebaut (tools/map). Neu: Spielstand pro Spieler, 19 Story-Aufgaben, 5 Maschinen, Glitzer-Laden, Missionen, Events, seltene Teppiche, Finale mit neuem Berg, vorbereitete Robux-Käufe (src/round/server, src/shared/Config). Intro, Dialoge, Wegweiser, Aufgabenkarte, Tastenkürzel und Handy-Layout (src/round/client). Putzen schneller gemacht. 90 von 90 Tests grün, Place gespeichert.
- Status: teilweise
- Offen: In den Experience Settings Mesh-/Bild-APIs und Studio-API-Zugriff einschalten, danach echte Teppich-Optik und echtes Speichern testen; Servergröße auf 4 stellen; Mehrspieler und echtes Handy testen; Code ist noch nicht committet.
