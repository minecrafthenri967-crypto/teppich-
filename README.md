# 1 Million Teppiche

Roblox-Spiel. Design: `docs/superpowers/specs/`, Bau-Pläne: `docs/superpowers/plans/`.

- Code-Sync nach Studio: `~/.aftman/bin/rojo.exe serve round.project.json`, dann im Rojo-Plugin (7.7.1) auf **Connect**. Nicht das globale `rojo` (7.5.1) nehmen.
- Tests: Play starten, im Server-Kontext `require(game.ServerStorage.UnitTest.RunUnitTest)(nil, 5)` ausführen; bestanden = `[SUMMARY] … 0 failed`.
