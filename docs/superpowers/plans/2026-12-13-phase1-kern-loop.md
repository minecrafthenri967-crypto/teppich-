# Phase 1 – Kern-Loop Map 1 (Wohnung) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ein spielbarer Lauf der Wohnung im Runden-Place, solo, direkt in Studio: Teppich per Finger/Maus sauber wischen (90 %), Geld bekommen, Werkzeuge/Upgrades/Saugroboter kaufen, Zähler bis 1.000.000, Haufen wächst.

**Architecture:** Rojo spiegelt Code aus `src/` in den Place „Teppich-Test“. Reine Logik (Config, Economy, WipeGrid, RunState) liegt in ModuleScripts mit Unit-Tests. Ein Server-Script besitzt den gesamten Lauf-Zustand und schickt Snapshots. Der Client zeigt nur an und meldet „Teppich fertig“. Halle und Platzhalter-Modelle liegen im Place, nicht in Git.

**Tech Stack:** Roblox Studio, Rojo 7.5.1, Luau `--!strict`, eingebauter Unit-Test-Runner (rbx-unit-test-Skill), Roblox-Studio-MCP.

**Spec:** `docs/superpowers/specs/2026-12-13-teppich-spiel-design.md`

## Phasen-Übersicht (jede Phase bekommt ihren eigenen Plan, wenn die vorige fertig ist)

| Phase | Inhalt | Ergebnis |
|---|---|---|
| **1 (dieser Plan)** | Repo, Schnittstelle, Wirtschaft, Wischen, HUD/Shop, Helfer, Haufen | Wohnung solo in Studio spielbar |
| 2 | Speichern: Profile, 3 Spielstände pro Map, Session-Lock, Autosave | Lauf überlebt Verlassen |
| 3 | Lobby-Place, Startfelder, Gruppen 1–4, Teleport, Gruppenbremse, Leiter-Regeln | Mit Freunden spielbar (veröffentlicht) |
| 4 | Map 1 komplett: Zeitplan, seltene Teppiche, Schaum-Sturm, Dreck-Monster, Abschluss, Tutorial, Effekte, Sound, Blender-Modelle, Stoppuhr-Test | Wohnung release-fertig |
| 5 | Glitzer, Verbesserungen, Erfolge, Missionen, Bestenlisten, Zahnbürsten-Challenge | Meta-Fortschritt |
| 6 | Robux-Shop (Pässe, Products, Pakete, PolicyService, ProcessReceipt) | Monetarisierung |
| 7 | Map 2 Hotel (Schaum + Abzieher) | zweite Map |
| 8 | Release: neues Spiel anlegen, IDs eintragen, Handy-Test, Performance | Veröffentlichung |

## Wer macht was (Spec §9)

- **Manager (Claude, diese Session):** Task 1, Task 10, Abnahme jedes Tasks in Studio.
- **Backend – Claude Opus, mittel (Subagent):** Tasks 2–5.
- **Frontend – GPT-6.2 Astra, mittel (`delegate_task`, provider `codex`):** Tasks 6–9, 11.
- **Feinschliff – GPT-6.1 Terra:** kleine visuelle Fixes, die bei Task 10 auffallen.

**Referenzbilder:** Der Nutzer erstellt für jede visuelle GPT-Aufgabe Referenzbilder. Der Manager fragt vor Tasks 6–9 und 11 konkret danach (Task 6: Halle/Stationen/Haufen; Task 7: Teppich dreckig/sauber, Blitz-Effekt; Task 8: HUD, Shop-Fenster, Abschluss-Bildschirm; Task 9: Saugroboter, Haufen-Stufen) und gibt sie im Brief mit.

Frontend startet erst, wenn Task 2 (Schnittstelle) abgenommen ist. Tasks 3–5 und 6 können parallel laufen.

## Global Constraints

- Alle Luau-Dateien beginnen mit `--!strict`. Code, Namen und Kommentare auf Englisch; alle Spielertexte nur in `src/shared/Texts.luau`, auf Deutsch.
- Alle Spielwerte (Preise, Tempo, Schwellen) nur in `src/shared/Config/Global.luau` und `src/shared/Config/Map1.luau`.
- Backend schreibt nur in `src/shared`, `src/round/server`, `src/tests`. Frontend schreibt nur in `src/round/client` und in den Place (Workspace).
- Fertig-Schwelle: **90 %** (`Global.cleanThreshold = 0.9`). Ziel: **1.000.000** (`Map1.goal`).
- Gruppenbremse: `Global.groupSpeed = {1, 1.6, 2.1, 2.5}` (Gesamttempo bei 1–4 Spielern).
- Server besitzt alle Werte. Der Client sendet nur: `CarpetDone()`, `BuyTool(toolId)`, `BuyUpgrade(target, stat)`, `BuyHelper(helperId)`.
- Werkzeuge der Wohnung in dieser Reihenfolge: Zahnbürste → Schwamm → Premium-Schwamm → Bürste → Teppichreiniger. Helfer: Saugroboter (weitere darf der Bauende ergänzen).
- Leitplanke Spec §11: erstes Upgrade nach < 30 s Wischen bezahlbar.
- Handy zuerst: alles per Touch bedienbar, Buttons mindestens 48 px hoch.
- **Entscheidung des Managers:** Werkzeug und Werkzeug-Stufen gehören in Phase 1 der ganzen Gruppe (gemeinsamer Zustand). Gekaufte Start-Werkzeuge (Phase 6) setzen das Start-Werkzeug der Gruppe auf das beste der Mitglieder, analog zur Multiplikator-Regel in §10b.
- **Entscheidung des Managers:** In der Runde steht der Spieler fest an seinem Platz, die Kamera zeigt schräg von oben auf seinen Teppich. Shops öffnen über HUD-Buttons, man muss nicht laufen.

## Review Focus

1. **Spam von `CarpetDone`** (Exploiter feuert 100×/s): Nur Meldungen nach der Mindestzeit des aktuellen Werkzeugs zählen; Geld darf nicht schneller steigen als beim echten Wischen → Test in Task 5.
2. **Kauf ohne genug Geld, unbekannte IDs, falsche Typen, Doppelklick:** wird abgelehnt, Geld nie negativ, kein Fehler im Server-Log → Tests in Task 5.
3. **`CreateEditableImage` liefert `nil`** (schwaches Handy): Ersatz-Raster erscheint, Wischen funktioniert gleich → Debug-Schalter-Prüfung in Task 7.
4. **Ziel wird überschritten** (Helfer bringen 50 Teppiche, es fehlen 3): Zähler bleibt exakt 1.000.000, Abschluss feuert genau einmal, danach zählt nichts mehr → Test in Task 5.
5. **Riesige Zahlen im HUD** (Geld 12.345.678.901): kurze, deutsche Anzeige ohne `e+10` → Test in Task 2.

---

### Task 1: Repo, Rojo-Projekt, Test-Runner (Manager)

**Files:**
- Create: `.gitignore`, `round.project.json`, `src/tests/RunUnitTest.luau`, `src/tests/Cases/Smoke_Test.luau`, `README.md` (3 Zeilen: wie man `rojo serve` startet und Tests laufen lässt)

**Interfaces:**
- Produces: DataModel-Mapping, auf das sich alle Tasks verlassen:
  - `src/shared` → `ReplicatedStorage.Shared`
  - `src/round/server` → `ServerScriptService.Round`
  - `src/round/client` → `StarterPlayer.StarterPlayerScripts.Round`
  - `src/tests` → `ServerStorage.UnitTest` (`RunUnitTest` ModuleScript, `Cases` Folder)
- Produces: Test-Befehl (in Play, `execute_luau` mit `datamodel_type="Server"`): `return require(game.ServerStorage.UnitTest.RunUnitTest)(filter, 5)`; Ergebnis in `get_console_output`, bestanden = `[SUMMARY] … 0 failed`.

- [ ] **Step 1:** Eigenes Repo im Projektordner (nicht das des Benutzerordners), verbunden mit `https://github.com/minecrafthenri967-crypto/teppich-` (hat schon einen Commit auf `main`: erst holen, dann darauf aufbauen). `.gitignore`: `*.rbxl*`, `*.lock`, `sourcemap.json`, `.vscode/`.
- [ ] **Step 2:** `round.project.json` mit obigem Mapping, `$ignoreUnknownInstances: true` für Workspace und alle Services, damit Rojo die Halle im Place nie löscht.
- [ ] **Step 3:** `RunUnitTest.luau` = Runner aus dem rbx-unit-test-Skill (unverändert). `Smoke_Test.luau`: ein Test `"runner works"` mit `expect.equal(1 + 1, 2)`.
- [ ] **Step 4:** `rojo serve round.project.json` im Hintergrund, Rojo-Plugin in Studio verbinden (falls nicht installiert: `rojo plugin install`). Prüfen per `execute_luau`: `ReplicatedStorage.Shared`, `ServerStorage.UnitTest.RunUnitTest` existieren.
- [ ] **Step 5:** Play starten, Test-Befehl ausführen. Erwartet: `[SUMMARY] 1 run, 1 passed, 0 failed`.
- [ ] **Step 6:** Spec und Plan mit ins Repo, Commit `chore: rojo project, unit test runner`.

---

### Task 2: Schnittstelle – Types, Net, Texts, Format, Config (Backend/Opus)

**Files:**
- Create: `src/shared/Types.luau`, `src/shared/Net.luau`, `src/shared/Texts.luau`, `src/shared/Format.luau`, `src/shared/Config/Global.luau`, `src/shared/Config/Map1.luau`
- Test: `src/tests/Cases/Format_Test.luau`, `src/tests/Cases/Config_Test.luau`

**Interfaces:**
- Produces `Types` (exakt so, alle späteren Tasks nutzen diese Namen):
```lua
export type ToolDef = { id: string, price: number, brushRadius: number, payout: number, amount: number }
-- brushRadius in grid cells at width level 0; payout = money per carpet; amount = carpets per finished wipe
export type HelperDef = { id: string, price: number, priceGrowth: number, maxCount: number,
	cycleSeconds: number, payout: number, amount: number }
export type UpgradeDef = { basePrice: number, growth: number, maxLevel: number, step: number }
export type ToolStat = "width" | "payout" | "amount"
export type HelperStat = "speed" | "payout" | "amount"
export type MapConfig = { id: string, goal: number, startMoney: number, tools: { ToolDef },
	helpers: { HelperDef }, toolUpgrades: { [ToolStat]: UpgradeDef }, helperUpgrades: { [HelperStat]: UpgradeDef } }
export type HelperState = { count: number, speed: number, payout: number, amount: number }
export type RunSnapshot = { money: number, carpets: number, goal: number, toolId: string,
	toolLevels: { width: number, payout: number, amount: number }, helpers: { [string]: HelperState },
	moneyPerSecond: number, carpetsPerSecond: number, finished: boolean, elapsed: number,
	minWipeSeconds: number, brushRadius: number }
```
- Produces `Net`: `Net.names = { "CarpetDone", "BuyTool", "BuyUpgrade", "BuyHelper", "State", "Reward", "RunFinished" }`; `Net.create(): ()` (Server legt `ReplicatedStorage.Remotes` mit je einem RemoteEvent an); `Net.get(name: string): RemoteEvent` (Client, wartet per `WaitForChild`).
  - Client → Server: `CarpetDone()`, `BuyTool(toolId: string)`, `BuyUpgrade(target: string, stat: string)` (`target` = `"tool"` oder eine Helfer-ID), `BuyHelper(helperId: string)`.
  - Server → Client: `State(snapshot: RunSnapshot)`, `Reward(money: number, carpets: number)` (nur an den Wischer), `RunFinished(elapsed: number)` (an alle).
- Produces `Global`: `cleanThreshold = 0.9`, `gridSize = 128`, `handCellsPerSecond` (Wischtempo einer Hand in Zellen/s, vom Bauenden geschätzt), `minWipeFactor = 0.5`, `groupSpeed = {1, 1.6, 2.1, 2.5}`, `snapshotRate = 10`, `buyRateLimit = 10` (pro Sekunde und Spieler), `debugForceGridFallback = false`.
- Produces `Map1: MapConfig` mit `id = "Map1"`, `goal = 1_000_000`, Tool-IDs `"toothbrush"`, `"sponge"`, `"premiumSponge"`, `"brush"`, `"carpetCleaner"`, Helfer-ID `"vacuumRobot"`. Werte wählt der Bauende (Leitplanken siehe Global Constraints und Task 3).
- Produces `Texts`: flache Tabelle `Texts.<Key>`, mindestens Namen aller Tool-/Helfer-IDs (`Texts.tool_toothbrush = "Zahnbürste"` …), Upgrade-Namen, HUD-Labels („Geld“, „Teppiche“, „Kaufen“, „Zu teuer“, „Max“, „Geschafft!“).
- Produces `Format.money(n: number): string` und `Format.count(n: number): string`.

- [ ] **Step 1: Failing tests schreiben**
```lua
-- Format_Test
expect.equal(Format.count(0), "0")
expect.equal(Format.count(1_000_000), "1.000.000")
expect.equal(Format.money(999), "999")
expect.equal(Format.money(1234), "1.234")
expect.equal(Format.money(1_234_567), "1,23 Mio.")
expect.equal(Format.money(12_345_678_901), "12,35 Mrd.")
expect.equal(Format.money(2.5e12), "2,50 Bio.")
expect.equal(Format.money(12.7), "12")   -- floors, no decimals below 1.000.000
-- Config_Test
-- tools sorted by strictly increasing price and brushRadius; first tool price == 0 (Zahnbürste ist gratis)
-- every Map1 tool/helper id has a Texts entry
-- all UpgradeDef: basePrice > 0, growth > 1, maxLevel >= 1
-- #Global.groupSpeed == 4 and groupSpeed[1] == 1
```
- [ ] **Step 2:** Tests laufen lassen (Filter `"Format"`, `"Config"`). Erwartet: FAIL (Module fehlen).
- [ ] **Step 3:** Module implementieren.
- [ ] **Step 4:** Tests laufen lassen. Erwartet: alle PASS.
- [ ] **Step 5:** Commit `feat(shared): interface types, net, texts, format, config`.

---

### Task 3: Economy – reine Formeln (Backend/Opus)

**Files:**
- Create: `src/shared/Economy.luau`
- Test: `src/tests/Cases/Economy_Test.luau`

**Interfaces:**
- Consumes: `Types`, `Global`, `Map1` (Task 2)
- Produces:
  - `Economy.upgradePrice(def: UpgradeDef, level: number): number` = `math.floor(def.basePrice * def.growth ^ level)`
  - `Economy.helperPrice(def: HelperDef, owned: number): number` = `math.floor(def.price * def.priceGrowth ^ owned)`
  - `Economy.brushRadius(tool: ToolDef, widthLevel: number, def: UpgradeDef): number` = `tool.brushRadius * (1 + def.step * widthLevel)`
  - `Economy.expectedWipeSeconds(radius: number): number` = `Global.cleanThreshold * Global.gridSize^2 / (2 * radius * Global.handCellsPerSecond)`
  - `Economy.minWipeSeconds(radius: number): number` = `expectedWipeSeconds(radius) * Global.minWipeFactor`
  - `Economy.carpetReward(tool: ToolDef, levels: {payout: number, amount: number}, map: MapConfig, moneyMult: number): (number, number)` → `(money, carpets)`; `carpets = tool.amount * (1 + step_amount * amountLvl)` (abgerundet, mind. 1), `money = carpets * tool.payout * (1 + step_payout * payoutLvl) * moneyMult`
  - `Economy.helperRates(def: HelperDef, state: HelperState, map: MapConfig, moneyMult: number): (number, number)` → `(moneyPerSecond, carpetsPerSecond)` aller Helfer dieses Typs; Tempo-Stufe verkürzt `cycleSeconds` um `step_speed` pro Stufe (Faktor `1 / (1 + step * level)`).
  - `Economy.groupMultiplier(playerCount: number): number` = `Global.groupSpeed[n] / n`, `n` auf 1–4 begrenzt.

- [ ] **Step 1: Failing tests schreiben**
```lua
expect.equal(Economy.upgradePrice({basePrice=10, growth=2, maxLevel=5, step=0.1}, 3), 80)
expect.near(Economy.groupMultiplier(1), 1)
expect.near(Economy.groupMultiplier(2), 0.8)
expect.near(Economy.groupMultiplier(4), 0.625)
expect.near(Economy.groupMultiplier(0), 1)      -- clamped
expect.near(Economy.groupMultiplier(9), 0.625)  -- clamped
-- payout level raises money only, not carpets
-- amount level raises carpets and money proportionally
-- wider brush => strictly smaller minWipeSeconds
-- guardrail §11: with Map1 toothbrush at level 0, money earned in 30 s of hand wiping
--   (30 / expectedWipeSeconds * carpetReward money) >= cheapest purchasable item in Map1
-- guardrail: every next tool is affordable within 5 minutes of income from the previous tool (no dead phase)
```
- [ ] **Step 2:** Tests laufen lassen, FAIL erwartet.
- [ ] **Step 3:** `Economy` implementieren, Map1-Werte justieren, bis die Leitplanken-Tests grün sind.
- [ ] **Step 4:** Tests laufen lassen, alle PASS.
- [ ] **Step 5:** Commit `feat(shared): economy formulas with map1 guardrail tests`.

---

### Task 4: WipeGrid – Dreck-Maske als Logik (Backend/Opus)

**Files:**
- Create: `src/shared/WipeGrid.luau`
- Test: `src/tests/Cases/WipeGrid_Test.luau`

**Interfaces:**
- Produces (Client-Renderer in Task 7 baut darauf):
  - `WipeGrid.new(size: number): WipeGrid` – alle Zellen dreckig
  - `grid:paintStroke(u0: number, v0: number, u1: number, v1: number, radius: number): { number }` – säubert eine Kapsel zwischen zwei Punkten (u, v in 0..1, radius in Zellen) und gibt die **neu** gesäuberten Zell-Indizes zurück (Index = `y * size + x`, 0-basiert); Punkte außerhalb 0..1 werden geklemmt
  - `grid:coverage(): number` – Anteil sauberer Zellen 0..1, O(1) (Zähler mitführen)
  - `grid:clearAll(): { number }` – Rest-10-%-Blitz: säubert alles, gibt neu gesäuberte Indizes zurück
  - `grid:reset()`

- [ ] **Step 1: Failing tests schreiben**
```lua
-- new grid has coverage 0
-- single point stroke (u0==u1) with radius 4 cleans between 40 and 60 cells (≈ π·4²)
-- horizontal stroke from u=0 to u=1 at v=0.5, radius 2, leaves no dirty cell on row y=size/2
--   (fast swipe must not leave gaps)
-- repainting the same stroke returns an empty list and coverage is unchanged
-- stroke with coordinates (-1, 2) does not error and only cleans in-bounds cells
-- clearAll makes coverage exactly 1 and returns exactly the previously dirty cells
-- reset makes coverage 0 again
```
- [ ] **Step 2:** FAIL erwartet.
- [ ] **Step 3:** Implementieren (`buffer` oder Array aus Booleans, freie Wahl).
- [ ] **Step 4:** Alle PASS. Zusätzlich: 1000 Strokes mit Radius 10 auf 128er-Grid laufen in < 50 ms (`os.clock`-Messung im Test, als PASS/FAIL).
- [ ] **Step 5:** Commit `feat(shared): wipe grid with stroke painting`.

---

### Task 5: RunState + Round-Server (Backend/Opus)

**Files:**
- Create: `src/round/server/RunState.luau`, `src/round/server/RateLimit.luau`, `src/round/server/Round.server.luau`
- Test: `src/tests/Cases/RunState_Test.luau`, `src/tests/Cases/RateLimit_Test.luau`

**Interfaces:**
- Consumes: `Types`, `Net`, `Global`, `Map1`, `Economy`
- Produces `RunState` (reiner Zustand, Uhr injiziert, kein Roblox-Service drin):
  - `RunState.new(map: MapConfig, now: () -> number): RunState`
  - `state:addPlayer(key: number)` / `state:removePlayer(key: number)` – `key` = UserId; setzt den Wisch-Startzeitpunkt
  - `state:completeCarpet(key: number): (boolean, number, number)` → `(accepted, money, carpets)`; abgelehnt, wenn `now() - lastDone[key] < Economy.minWipeSeconds(aktueller Radius)`, wenn `key` unbekannt ist oder der Lauf fertig ist
  - `state:buyTool(toolId: string): boolean` – nur das **nächste** Werkzeug der Reihe, rüstet es aus
  - `state:buyUpgrade(target: string, stat: string): boolean` – `target` `"tool"` oder Helfer-ID mit `count >= 1`; respektiert `maxLevel`
  - `state:buyHelper(helperId: string): boolean` – respektiert `maxCount`
  - `state:tick(dt: number)` – Helfer-Ertrag (Bruchteile von Teppichen werden mitgeführt, nicht verloren)
  - `state:snapshot(): RunSnapshot`
  - `state:isFinished(): boolean`
  - Gruppenbremse: Hand- und Helferertrag mal `Economy.groupMultiplier(Anzahl Spieler)`; `moneyMult` in Phase 1 = 1
- Produces `RateLimit.new(perSecond: number, now: () -> number)`, `limiter:allow(key: number): boolean`
- `Round.server.luau`: `Net.create()`, ein `RunState` mit `Map1` und `os.clock`, verbindet die vier Client-Events (Typprüfung `typeof(arg) == "string"`, Rate-Limit für die Kauf-Events), weist jedem Spieler beim Join einen freien Platz `Workspace.Hall.Stations.StationN` zu (Attribut `OwnerUserId` am Station-Model), `Heartbeat` → `tick(dt)`, schickt `State` mit höchstens `Global.snapshotRate` pro Sekunde, wenn sich etwas geändert hat, `Reward` an den Wischer, `RunFinished` einmal an alle.

- [ ] **Step 1: Failing tests schreiben** (Fake-Uhr: `local t = 0; local now = function() return t end`)
```lua
-- new run: money == Map1.startMoney, carpets == 0, toolId == "toothbrush"
-- completeCarpet before minWipeSeconds is rejected and pays nothing      (Review Focus 1)
-- 100 calls within one minWipeSeconds window pay at most once           (Review Focus 1)
-- completeCarpet after minWipeSeconds pays Economy.carpetReward values
-- completeCarpet for unknown key is rejected
-- buyTool with too little money returns false and money is unchanged     (Review Focus 2)
-- buyTool("carpetCleaner") while holding toothbrush returns false (only next tool)
-- buyTool("doesNotExist") / buyUpgrade("tool", "nonsense") / buyHelper("") return false, no error
-- buyUpgrade beyond maxLevel returns false
-- buyUpgrade("vacuumRobot", "speed") with 0 robots returns false
-- two buys of the same item with money for only one: second returns false, money >= 0
-- tick with robots adds carpets; 10 × tick(0.1) == 1 × tick(1.0) (fractions kept)
-- goal overshoot: carpets clamp to goal exactly, isFinished true,             (Review Focus 4)
--   further completeCarpet/tick change nothing
-- elapsed in snapshot freezes at the finishing moment
-- group brake: with 2 players, one carpet pays 0.8× of solo
-- RateLimit: 10/s allows 10, rejects the 11th within the same second, allows again after 1 s
```
- [ ] **Step 2:** FAIL erwartet.
- [ ] **Step 3:** `RunState`, `RateLimit` implementieren.
- [ ] **Step 4:** Alle PASS.
- [ ] **Step 5:** `Round.server.luau` schreiben. Prüfung in Play per `execute_luau` (Server): `ReplicatedStorage.Remotes` hat 7 RemoteEvents; Spieler hat eine Station mit `OwnerUserId`; Konsole ohne Fehler. (Braucht die Platzhalter-Halle aus Task 6; bis dahin legt der Manager per MCP eine Minimal-Station an.)
- [ ] **Step 6:** Commit `feat(round): server-authoritative run state`.

---

### Task 6: Platzhalter-Halle im Place (Frontend/Astra)

**Files:** keine Code-Dateien; Änderungen im Place „Teppich-Test“ (Workspace).

**Interfaces:**
- Produces (exakte Namen, Server und Client suchen danach):
  - `Workspace.Hall.Stations.Station1..Station4` (Model), je mit Part `Carpet` (flach, Oberseite = Wischfläche, Größe ca. 8×0,2×6 Studs), Part `Stand` (wo der Spieler steht) und Part `CameraPoint` (Kamera-Position, schaut auf `Carpet`)
  - `Workspace.Hall.HelperSpots.Spot1..Spot12` (Model mit Part `Carpet`) – billige Darstellung für Helfer
  - `Workspace.Hall.Pile.Stage1..Stage5` (Model) – Haufen-Stufen von klein bis riesig wie in `docs/references/map1/haufen.jpg`, alle anfangs unsichtbar
- Referenzbilder: `docs/references/map1/halle.jpg` (Gesamtlook), `wischplatz.jpg` (Station: Teppich + türkise Fußmatte = `Stand`), `haufen.jpg` (5 Stufen). Die Sprüh-Maschinen aus `halle.jpg` werden **nicht** gebaut: der Spieler wischt selbst, an der Station liegen nur Teppich und Fußmatte.
  - `Workspace.Hall.PileDrop` (Part) – wo gerollte Teppiche hinfliegen
- Freundlicher, einfacher Look nach Spec §3 (Grow-a-Garden-Richtung), nur Platzhalter aus Parts; Blender kommt in Phase 4.

- [ ] **Step 1:** Halle bauen, alle Namen exakt wie oben.
- [ ] **Step 2:** Prüfen per `execute_luau`: alle Pfade existieren, `Carpet`-Parts sind `Anchored`, gesamte Halle < 500 Parts.
- [ ] **Step 3:** Screenshot von oben + aus Sicht von `Station1.CameraPoint`; Place speichern.

---

### Task 7: Wischen auf dem Client (Frontend/Astra)

**Files:**
- Create: `src/round/client/Wipe/WipeController.luau`, `src/round/client/Wipe/MaskRenderer.luau`, `src/round/client/Wipe/GridRenderer.luau`, `src/round/client/Round.client.luau`

**Interfaces:**
- Consumes: `WipeGrid` (Task 4), `Net` und `RunSnapshot` (Task 2), `Global.gridSize`, `Global.cleanThreshold`, `Global.debugForceGridFallback`, Station-Namen (Task 6)
- Renderer-Vertrag (beide gleich): `Renderer.new(carpetPart: BasePart, gridSize: number)`, `renderer:apply(cleanedIndices: {number})`, `renderer:resetDirty()`, `renderer:destroy()`
- `MaskRenderer` nutzt `AssetService:CreateEditableImage`; liefert es `nil` (oder ist `debugForceGridFallback` an), wird `GridRenderer` benutzt (grobes Raster aus Frames auf einer SurfaceGui). **Genau ein EditableImage pro Gerät**, wiederverwendet für jeden neuen Teppich.

- [ ] **Step 1:** Eigene Station über `OwnerUserId` finden, Kamera auf `CameraPoint` fixieren (Scriptable), Charakter an `Stand`.
- [ ] **Step 2:** Eingabe: Zeiger-/Touch-Position → `Camera:ViewportPointToRay` → Raycast nur gegen den eigenen `Carpet` → lokale u/v. Zwischen zwei Eingabe-Events `grid:paintStroke` mit `snapshot.brushRadius`. Funktioniert mit Maus (gedrückt halten) und Touch (ziehen).
- [ ] **Step 3:** Ab `coverage() >= Global.cleanThreshold`: `clearAll()` + Blitz-Effekt, `CarpetDone` feuern, Teppich-Roll-Animation zu `PileDrop` (Tween reicht), `grid:reset()`, neuer dreckiger Teppich ohne Pause.
- [ ] **Step 4:** `Reward` → schwebende „+Geld“-Zahl über dem Teppich.
- [ ] **Step 5:** Prüfen in Play: 3 Teppiche wischen, Konsole zeigt keine Fehler, Server-Geld steigt (per `execute_luau` den Snapshot lesen). Dann `debugForceGridFallback = true`, gleicher Test mit Raster (Review Focus 3), danach zurück auf `false`.
- [ ] **Step 6:** Prüfen im Device-Simulator (Handy-Profil): Wischen per Touch läuft flüssig, keine Lücken bei schnellem Wischen. Screenshot.
- [ ] **Step 7:** Commit `feat(round/client): wiping with editable image and grid fallback`.

---

### Task 7b: Laufen + Wisch-Modus auf der Matte (Claude)

Spec §10c. `WipeController`: Charakter nicht mehr verankert. Steht der eigene Charakter auf `Stand` (Abstand der HumanoidRootPart-Projektion zur Matte, pro Frame geprüft) → Wisch-Modus: Kamera auf `CameraPoint`, `GuiService.TouchControlsEnabled = false`, Eingaben wischen, Charakter unsichtbar. Button „Aufstehen“ (Texts) oder Verlassen der Matte → normale Kamera, Touch-Steuerung an, Werkzeug-Cursor aus. Wischen außerhalb des Modus ist unmöglich.

### Task 8b: Wand-Shop (Claude Code + Astra Modelle)

Spec §10c. Modelle (Astra, Blender, low): Schwamm, Premium-Schwamm, Bürste, Teppichreiniger, Preisschild-Halter, Roboter-Podest — Referenzbilder vom Nutzer. Code (Claude): `Workspace.Hall.Shop.Tools.<toolId>` und `Shop.Helpers.<helperId>` mit ProximityPrompt „Kaufen“ (ActionText aus Texts), Preisschild als SurfaceGui im HUD-Stil (`docs/references/ui`), bezahlbares nächstes Teil leuchtet (Highlight). Server: ProximityPrompt.Triggered → `RunState:buyTool/buyHelper` (Abstand prüft die Engine). Upgrades bleiben im HUD-Fenster (Task 8).

### Task 8: HUD und Upgrade-Fenster (Frontend/Astra)

Referenzbilder: `docs/references/ui/` (Fortschrittsbalken, Geld-Anzeige, runde Buttons, Effekt-Bogen). Shop-Tabs „Werkzeuge“ und „Helfer“ entfallen (→ Wand-Shop, Task 8b); das Fenster zeigt nur Upgrades.

**Files:**
- Create: `src/round/client/Hud/Hud.luau`, `src/round/client/Hud/ShopPanel.luau`, `src/round/client/Hud/Popups.luau`

**Interfaces:**
- Consumes: `State` (`RunSnapshot`), `Reward`, `RunFinished`, `Map1`, `Economy` (Preise anzeigen), `Format`, `Texts`; sendet `BuyTool`, `BuyUpgrade`, `BuyHelper`.
- Der Client rechnet Preise nur zur Anzeige; ob gekauft wird, entscheidet der Server (Button nach Klick bis zum nächsten Snapshot kurz sperren).

- [ ] **Step 1:** Oben: Geld (`Format.money`), Zähler `Format.count(carpets) / Format.count(goal)` mit Fortschrittsbalken, Ertrag/s.
- [ ] **Step 2:** Shop-Button → Panel mit drei Tabs: Werkzeuge (nur das nächste kaufbar, Vorschau des übernächsten), Upgrades (Werkzeug: Breite/Auszahlung/Menge; je Helfer-Typ: Tempo/Auszahlung/Menge), Helfer. Unbezahlbar = grau mit „Zu teuer“, max = „Max“.
- [ ] **Step 3:** `RunFinished` → großes „Geschafft!“ mit Zeit.
- [ ] **Step 4:** Layout passt auf Handy quer und hoch (Device-Simulator), auf PC. `UserInputService.PreferredInput` für Touch-/Maus-Layout. Buttons ≥ 48 px.
- [ ] **Step 5:** Prüfen in Play: Zahnbürste wischen → Upgrade kaufen → Schwamm kaufen → Saugroboter kaufen; alle Zahlen im HUD stimmen mit dem Server-Snapshot überein. Screenshots Handy + PC.
- [ ] **Step 6:** Commit `feat(round/client): hud and shop`.

---

### Task 9: Helfer-Plätze und Haufen (Frontend/Astra)

**Files:**
- Create: `src/round/client/World/HelperView.luau`, `src/round/client/World/PileView.luau`

**Interfaces:**
- Consumes: `RunSnapshot.helpers`, `RunSnapshot.carpets`, `RunSnapshot.goal`, `Map1.helpers[i].cycleSeconds`, Hall-Namen (Task 6)
- Billige Darstellung (Spec §8.2): kein EditableImage, kein Raster pro Spot – z. B. ein sauberer Streifen, der per Tween in `cycleSeconds` über den Teppich wächst, plus ein Platzhalter-Roboter.

- [ ] **Step 1:** Pro gekauftem Helfer wird ein `HelperSpot` aktiv (Reihenfolge Spot1, Spot2 …), Tempo-Upgrade verkürzt die Animation.
- [ ] **Step 2:** Haufen: Stufe = Anteil `carpets/goal` (Grenzen frei wählbar, erste Stufe bei kleinem Fortschritt sichtbar), Stufenwechsel mit Pop-Effekt; ab und zu eine physikalische Teppich-Rolle auf den Haufen fallen lassen (höchstens 10 gleichzeitig, danach alte entfernen).
- [ ] **Step 3:** Prüfen in Play: 12 Roboter per `execute_luau` geben (Server-State manipulieren), Bildrate im MicroProfiler/Stats stabil; Haufen-Stufen durch Setzen von `carpets` durchschalten. Screenshots.
- [ ] **Step 4:** Commit `feat(round/client): helper spots and pile`.

---

### Task 10: Abnahme-Playtest (Manager)

- [ ] **Step 1:** Alle Unit-Tests: `[SUMMARY] … 0 failed`.
- [ ] **Step 2:** 10 Minuten echtes Spielen (PC) mit Stoppuhr: Zeit bis zum ersten Kauf (< 30 s), bis Schwamm, bis erster Roboter. Ergebnis in `docs/playtests/2026-xx-xx-phase1.md`.
- [ ] **Step 3:** Device-Simulator Handy: Wischen flüssig, HUD lesbar.
- [ ] **Step 4:** Exploit-Check per `execute_luau` (Client): `CarpetDone` 100× feuern → Server-Geld steigt höchstens um einen Teppich.
- [ ] **Step 5:** Visuelle Kleinigkeiten als Liste an Terra; größere Probleme zurück an den zuständigen Task.
- [ ] **Step 6:** Nutzer zeigt/spielt selbst, dann Plan für Phase 2.

---

### Task 11: Prototyp Hotel-Wischen (Frontend/Astra, Spike)

Spec §8.2: Zwei Schritte (Schaum drauf, dann Bahn für Bahn abziehen) früh testen. Kein Produktionscode.

- [ ] **Step 1:** Separate Test-LocalScript (nicht in `src/`): zweites `WipeGrid` als Schaum-Ebene auf demselben EditableImage; Schritt 1 Schaum malen, Schritt 2 Abzieher räumt nur geschäumte Zellen.
- [ ] **Step 2:** Im Device-Simulator Handy testen; Bildrate und Gefühl notieren.
- [ ] **Step 3:** Ergebnis (geht / geht nicht / was ändern) in `docs/spikes/hotel-zwei-schritte.md`, Commit nur dieser Datei.
