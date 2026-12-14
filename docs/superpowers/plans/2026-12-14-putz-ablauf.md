# Putz-Ablauf (Sprühen → Schrubben → Abziehen) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ein Teppich von Hand ist ein kurzes, saftiges Ritual: Ausrollen → Sprühen → Schrubben → Abziehen → Aufrollen, mit Schritt-Leiste, „% sauber“, Sternen und verpassten Stellen. Das ersetzt den bisherigen Schaum-Tipp + Wischen und die Fun-Test-Modi.

**Architecture:** Die Schritt-Logik liegt rein und testbar in `src/shared/CarpetSteps.luau`. Sie nutzt pro Schritt dieselbe `WipeGrid`, die zwischen den Schritten zurückgesetzt wird. Zeit, Sterne und Geld rechnet `Economy`. Der Server nimmt `CarpetDone(stars)` an und prüft Sterne und Mindestzeit. Der Client zeichnet jeden Schritt als eigene Bild-Schicht (nass → Schaum → sauber) in dieselbe EditableImage. Effekte, HUD und Rituale stecken in drei neuen Client-Modulen, damit `WipeController` nur noch Eingabe, Kamera und Ablauf steuert.

**Tech Stack:** Roblox Studio, Rojo 7.7.1 (`& "$HOME\.aftman\bin\rojo.exe" serve round.project.json`), Luau `--!strict`, EditableImage, Audio API (AudioPlayer/Wire), Unit-Tests über `require(game.ServerStorage.UnitTest.RunUnitTest)(nil,5)` im Server-Play, Blender für Werkzeug-Modelle.

**Spec:** `docs/superpowers/specs/2026-12-13-teppich-spiel-design.md` §10e (plus §10c für Wisch-Modus/Matte). Analyse: `docs/research/2026-12-14-teppich-spiele-analyse.md`.

## Wer macht was

| Task | Wer | Warum |
|---|---|---|
| 1–3 | Backend: Claude Opus, mittel (Subagent) | reine Logik + Tests |
| 4 | Manager + Nutzer (Bilder) + GPT-6.2 Astra, gering (Blender) | Assets nur nach Referenzbildern des Nutzers |
| 5–6 | Claude Opus, mittel | Client-Ablauf und Renderer, Logik-lastig |
| 7 | GPT-6.2 Astra, gering | Effekte/HUD-Look, mit Referenzbildern |
| 8 | GPT-6.1 Terra (Spieltest) + Manager (Feintuning) | Stoppuhr- und Gefühlstest |

Der Manager nimmt jeden Task in Studio ab, bevor der nächste startet. Tasks 1–3 können parallel zu Task 4 laufen.

## Global Constraints

- Alle Luau-Dateien `--!strict`. Code/Kommentare Englisch. Spielertexte nur in `src/shared/Texts.luau`, Deutsch, Ton für Jugendliche (keine Kinder-Gags).
- Spielwerte nur in `src/shared/Config/Global.luau` / `Map1.luau`.
- **UI nur aus den Bildern des Nutzers** (ausgeschnitten mit `tools/cutout.py`, hochgeladen, als ImageLabel/9-Slice). Keine nachgebauten Frames/Gradients als Ersatz.
- Neue Werte in `Global` (genau so):
  ```lua
  steps = {
  	{ id = "spray", layer = "wet", radius = 24, doneAt = 0.8 },
  	{ id = "scrub", layer = "foam", radius = nil, doneAt = 0.75 }, -- nil: the bought tool's brushRadius
  	{ id = "squeegee", layer = "clean", radius = 24, doneAt = 0.95 }, -- final: doneAt is the planned coverage (2 stars), used by Economy only
  },
  rollUpAt = 0.9, autoRollAt = 0.99,
  starThresholds = { 0.9, 0.95, 0.99 }, starMoneyMult = { 1, 1.5, 2 },
  missedShowAt = 0.85, missedIdleSeconds = 1.5, missedMax = 3, missedBlock = 16,
  ritualSeconds = 1.2, -- unroll 0.6 + roll-up 0.6
  minWipeFactor = 0.5,
  ```
- Entfernen: `coreMode`, `beatRadius`, `sprayRadius`, Sounds `beatWhump`/`beatThump`, der Studio-„Modus“-Button, `Texts.wipe_foamHint`, `cleanThreshold` (ersetzt durch `rollUpAt`).
- Ziel-Dauer (Spec §10e): Zahnbürste ohne Upgrades `Economy.expectedCarpetSeconds ≤ 10`, Teppichreiniger ohne Upgrades `4 ≤ … ≤ 6.5`.
- Handy zuerst: alles per Touch, Buttons ≥ 48 px, 60 fps auf dem Handy (pro Frame höchstens ein `WritePixelsBuffer` je Zeilen-Lauf, keine neuen Instanzen pro Sample außer gedrosselten Partikeln).
- Client → Server ändert sich nur bei `CarpetDone(stars: number)`. Alle anderen Remotes bleiben gleich.

## Review Focus

1. **Schrittwechsel mitten im Wischen:** Der Finger bleibt unten, während Schritt 1 fertig wird. Der nächste Schritt darf nicht mit dem alten Startpunkt eine Linie quer über den Teppich malen. → Test in Task 1 (`advance` setzt Abdeckung 0), `previous = nil` beim Wechsel in Task 6.
2. **Falsche Sterne vom Client** (`3.5`, `99`, `"3"`, `0/0`, `nil`, Spam): Das wird abgelehnt. Es gibt nie mehr als ×2 Geld, und die Mindestzeit gilt weiter. → Tests in Task 2.
3. **Matte verlassen / Respawn mitten im Teppich:** Der Fortschritt bleibt, Schleifen-Sounds (Sprühen, Schrubben) verstummen sofort, und beim Zurückkommen geht es im gleichen Schritt weiter. → Prüfpunkt in Task 6/8.
4. **EditableImage fällt mitten im Teppich aus:** Der Ersatz-Renderer zeigt sofort den richtigen Stand (vorige Schicht ganz, aktuelle Schicht da, wo schon geputzt). → `cleaned()` aus Task 1, Wiederaufbau in Task 6.
5. **„Aufrollen“ doppelt getippt oder vor der Mindestzeit:** Es wird genau ein `CarpetDone` gesendet. Ist es zu früh, wird es verzögert und geht nicht verloren. Der Tipp auf den Button malt nicht auf den Teppich. → Prüfpunkte in Task 6/8.

---

### Task 1: CarpetSteps – reine Schritt-Logik

**Files:**
- Create: `src/shared/CarpetSteps.luau`
- Modify: `src/shared/WipeGrid.luau` (zwei neue Methoden)
- Modify: `src/shared/Types.luau` (`StepDef`)
- Test: `src/tests/Cases/CarpetSteps_Test.luau`, `src/tests/Cases/WipeGrid_Test.luau`

**Interfaces:**
- Produces:
  - `Types.StepDef = { id: string, layer: "wet" | "foam" | "clean", radius: number?, doneAt: number }`
  - `WipeGrid.cleanedIndices(self): {number}`: alle sauberen Indizes, aufsteigend.
  - `WipeGrid.dirtiestBlocks(self, block: number, max: number, minDirty: number): {Vector2}`: UV-Mitten (0..1) der bis zu `max` Blöcke (`block`×`block` Zellen) mit den meisten schmutzigen Zellen, absteigend sortiert. Nur Blöcke mit `≥ minDirty` schmutzigen Zellen.
  - `CarpetSteps.new(steps: {StepDef}, size: number): CarpetSteps` mit `:index(): number`, `:step(): StepDef`, `:isFinal(): boolean`, `:coverage(): number`, `:paint(u0, v0, u1, v1, radius): {number}`, `:shouldAdvance(): boolean` (nicht letzter Schritt und `coverage ≥ doneAt`), `:advance(): {number}` (gibt die restlichen Zellen des Schritts zurück, damit der Renderer sie füllt; danach nächster Schritt mit Abdeckung 0), `:cleaned(): {number}`, `:missedSpots(block, max, minDirty): {Vector2}`, `:reset()`.

- [ ] **Step 1: Write the failing tests**
  - `WipeGrid_Test`: `"cleanedIndices returns exactly the painted cells"` (paint, dann `#cleanedIndices() == coverage()*size²`, aufsteigend). `"dirtiestBlocks finds the one dirty block"`: Grid 128, alle Zellen außer dem Block x 32–47 / y 64–79 per Einzelpunkt-`paintStroke` (Radius 0.5) säubern. Erwartet genau 1 Ergebnis, nahe UV `(40/128, 72/128)` ±`1/128`. `"dirtiestBlocks ignores blocks below minDirty"` → `{}`.
  - `CarpetSteps_Test` (Größe 64, Global-Werte):
    - `"starts at step 1 with coverage 0"`
    - `"shouldAdvance only after doneAt"`: Abdeckung knapp darunter → false. Darüber → true.
    - `"advance returns the remaining cells and resets coverage"`: `#advance() == 64² - cleanedBefore`, danach `index() == 2`, `coverage() == 0`.
    - `"final step never asks to advance"`: auf Schritt 3, voll geputzt → `shouldAdvance() == false`, `isFinal() == true`.
    - `"paint after advance does not reuse the old stroke"`: `paint(0,0.5,0.5,0.5,2)` vor `advance`, danach `paint(0.9,0.9,0.9,0.9,2)` säubert nur ≈π·2² Zellen.
    - `"reset goes back to step 1"`.

- [ ] **Step 2: Run tests, expect FAIL** (`CarpetSteps` nicht gefunden)

  Run in Studio Server-Play via MCP `execute_luau`: `require(game.ServerStorage.UnitTest.RunUnitTest)(nil,5)`

- [ ] **Step 3: Implement** `WipeGrid` methods + `CarpetSteps`. Ein `WipeGrid` wird für alle Schritte benutzt. `advance` = `grid:clearAll()` merken, `grid:reset()`, Index +1.

- [ ] **Step 4: Run tests, expect all PASS** (bisherige 47 + neue)

- [ ] **Step 5: Commit** `feat(steps): pure carpet step state machine with missed-spot search`

---

### Task 2: Economy, RunState, Server – Zeit pro Teppich und Sterne

**Files:**
- Modify: `src/shared/Economy.luau`, `src/shared/Config/Global.luau` (Werte aus Global Constraints, Entfernungen), `src/round/server/RunState.luau`, `src/round/server/Round.server.luau`, `src/shared/Net.luau` (Kommentar)
- Test: `src/tests/Cases/Economy_Test.luau`, `src/tests/Cases/RunState_Test.luau`, `src/tests/Cases/Config_Test.luau`

**Interfaces:**
- Consumes: `Global.steps` (Task 1-Form).
- Produces:
  - `Economy.expectedCarpetSeconds(scrubRadius: number): number` = Σ über `Global.steps` von `doneAt · gridSize² / (2 · r · handCellsPerSecond)` (`r = step.radius or scrubRadius`) + `Global.ritualSeconds`. Ersetzt `expectedWipeSeconds`.
  - `Economy.minWipeSeconds(scrubRadius)` = `expectedCarpetSeconds · minWipeFactor`.
  - `Economy.starsFor(coverage: number): number` (0..3 über `starThresholds`).
  - `Economy.starMultiplier(stars: number): number` (`starMoneyMult[stars]`).
  - `RunState.completeCarpet(self, key: number, stars: any): (boolean, number, number)`: lehnt ab, wenn `stars` keine ganze Zahl in 1..3 ist (inkl. NaN, String, nil). Geld × `starMultiplier`, Teppiche unverändert.
  - Server: `CarpetDone.OnServerEvent(player, stars)` reicht `stars` ungeprüft an `completeCarpet` weiter. Die Prüfung liegt in RunState, weil dort getestet.

- [ ] **Step 1: Write the failing tests**
  - Economy: `starsFor(0.89)==0`, `(0.9)==1`, `(0.95)==2`, `(0.99)==3`, `(1)==3`. `starMultiplier(1/2/3) == 1/1.5/2`. `"expectedCarpetSeconds matches the step sum"` (mit r=8 aus Global nachgerechnet). `"wider scrub radius => strictly shorter carpet"`. Guardrail `"toothbrush carpet <= 10 s, carpetCleaner 4..6.5 s"` (stufe 0). Alte `expectedWipeSeconds`-Tests auf die neue Funktion umstellen.
  - RunState: `"3 stars pay exactly twice 1 star"`. `"invalid stars are rejected and pay nothing"` für `0, 4, 2.5, 0/0, "3", nil`. `"stars do not bypass minWipeSeconds"` (gültige 3 Sterne vor Mindestzeit → false). Bestehende `completeCarpet(1)`-Aufrufe auf `completeCarpet(1, 1)` umstellen.
  - Config: `Global.steps` hat 3 Einträge, letzter `layer == "clean"`, `starThresholds` aufsteigend, `#starMoneyMult == 3`.

- [ ] **Step 2: Run tests, expect FAIL**
- [ ] **Step 3: Implement** (Werte aus Global Constraints eintragen, Entfernungen machen, `grep -rn "cleanThreshold\|expectedWipeSeconds\|coreMode\|beatRadius\|sprayRadius" src` muss danach nur noch Client-Treffer zeigen, die Task 6 entfernt)
- [ ] **Step 4: Run tests, expect PASS.** Der Guardrail darf noch rot sein, er wird in Task 3 grün.
- [ ] **Step 5: Commit** `feat(economy): per-step carpet time, star multiplier, validated CarpetDone(stars)`

---

### Task 3: Balance neu – Werkzeug-Radien und Preise

**Files:**
- Modify: `tools/balance_sim.py`, `src/shared/Config/Map1.luau`

**Interfaces:**
- Consumes: `Global.steps`, `ritualSeconds`, `starMoneyMult` (die Sim liest Global wie bisher per Regex).

- [ ] **Step 1:** In `rates()` die Wischzeit durch die Schritt-Summe ersetzen (gleiche Formel wie `Economy.expectedCarpetSeconds`, `× slow`). Hand-Geld × `starMoneyMult[2]` (Annahme: 2 Sterne im Schnitt).
- [ ] **Step 2:** Run `python tools/balance_sim.py` und `python tools/balance_sim.py --kid`. Notieren: Zeit bis 1.000.000 und erster Kauf.
- [ ] **Step 3:** `brushRadius` der Werkzeuge (Startwert-Idee: Zahnbürste 8) und notfalls Preise in `Map1` anpassen, bis gilt:
  - Guardrail aus Task 2 grün
  - greedy 58–72 min
  - kid ≤ 90 min
  - erster Kauf < 30 s
  - in den ersten 15 min mindestens alle 3 min ein Kauf von Werkzeug oder Roboter (Log)
- [ ] **Step 4:** Unit-Tests komplett grün.
- [ ] **Step 5: Commit** `balance: retune tools for the 3-step carpet` (mit Sim-Ausgabe in der Commit-Nachricht)

---

### Task 4: Assets – Modelle, UI-Bilder, Sounds

**Ablauf:** Der Manager fragt den Nutzer nach Referenzbildern. Ohne die startet nichts Visuelles.

**Files:**
- Create: `assets/blender/tools/spray_gun.fbx`, `assets/blender/tools/squeegee.fbx` (+ Atlas/Preview), Einträge in `assets/asset_ids_live.md`
- Create: `assets/ui/steps/*.png` (ausgeschnitten)
- Modify: `src/shared/Config/Global.luau` (`uiImages`, `sounds`)
- Place: `ReplicatedStorage.Tools.sprayGun`, `ReplicatedStorage.Tools.squeegee`

**Interfaces:**
- Produces:
  - Modelle `sprayGun` und `squeegee` mit Attribut `FootprintLength` (Studs bei Scale 1, Breite des Strahl-Flecks bzw. der Abzieh-Lippe). Pivot = Kontaktpunkt (Lippe bzw. Düse). `sprayGun` hat zusätzlich das Attribut `HoverHeight` (Studs über dem Teppich) und eine `Attachment` namens `Nozzle` an der Düse.
  - `Global.uiImages`: `stepSpray`, `stepScrub`, `stepSqueegee`, `starFull`, `starEmpty`, `missRing`
  - `Global.sounds`: `scrubLoop`, `squeegee`, `unroll`, `rollUp`, `stepDone`, `star` (`spray`, `coin` bleiben)

- [ ] **Step 1:** Referenzbilder beim Nutzer anfordern:
  - (a) Sprühpistole/Schlauch-Düse
  - (b) Abzieher
  - (c) ein Bild-Bogen auf weißem Grund mit 3 Schritt-Symbolen, Stern voll, Stern leer und orangem Ring
- [ ] **Step 2:** Astra (gering) baut (a) und (b) in Blender nach den Bildern, im Stil der vorhandenen Werkzeuge (`assets/blender/tools/scripts`), mit Atlas-Farben. Abnahme per Preview-PNG durch den Nutzer.
- [ ] **Step 3:** Import über den 3D-Importer bzw. Open Cloud, Attribute setzen, unter `ReplicatedStorage.Tools` ablegen. Prüfen: `ToolCursor` zeigt beide in passender Größe.
- [ ] **Step 4:** Bild-Bogen mit `python tools/cutout.py` ausschneiden, nach `assets/ui/steps/` legen, hochladen, IDs in `Global.uiImages` eintragen.
- [ ] **Step 5:** Sounds im Creator Store (`search_asset`) suchen: Bürsten-Schrubben (Loop), Gummi-Quietschen/Wischen, Stoff-Ausrollen (Whoosh), Aufrollen, kurzes „Pling“, heller „Ding“. Was nicht überzeugt, kommt über ElevenLabs (Sound-Effekt, nach Rückfrage wegen Credits). IDs in `Global.sounds` eintragen.
- [ ] **Step 6: Commit** `assets: spray gun, squeegee, step icons, stars, sounds`

---

### Task 5: Renderer – Schichten statt nur Wegwischen

**Files:**
- Modify: `src/round/client/Wipe/MaskRenderer.luau`, `src/round/client/Wipe/GridRenderer.luau`

**Interfaces:**
- Produces (beide Renderer, gleiche Form):
  - `renderer:apply(indices: {number}, layer: "wet" | "foam" | "clean")`: die Zellen zeigen die Schicht.
  - `renderer:fill(layer)`: der ganze Teppich zeigt die Schicht.
  - `renderer:reset()`: wieder trockener Dreck (ersetzt `resetDirty`).
  - `renderer:setReveal(fraction: number)`: sichtbarer Anteil 0..1 entlang der GUI-X-Achse, fürs Aus- und Aufrollen.
  - `renderer:destroy()`
  - `GridRenderer.surface(carpet)` liefert zusätzlich einen `clip`-Frame (`ClipsDescendants`), in dem `base` liegt. `setReveal(f)`: `clip.Size = (f, 1)`, `base.Size = (1/f, 1)`, bei `f == 0` ist `clip.Visible = false`.
- MaskRenderer-Schichten, einmal beim Start gebaut:
  - `wet` = Dreck-RGB × 0,6, Blau + 12 (gekappt)
  - `foam` = Schaum-Textur über `wet`, Alpha × 0,85 (wie bisher, nur über `wet` statt über dem Original)
  - `clean` = transparent (bisheriges `DrawRectangle`)
  - Für `wet`/`foam` kopiert `apply` je Zeilen-Lauf die Pixelzeilen aus dem Schicht-Puffer in einen Lauf-Puffer und schreibt ihn mit einem `WritePixelsBuffer`.
- GridRenderer: Eine Kachel nimmt die Schicht an, sobald die Hälfte ihrer Zellen sie hat:
  - `wet`: `ImageColor3` 0,6 grau
  - `foam`: heutiger Schaum-Look
  - `clean`: unsichtbar
  - Zähler werden bei `fill`/`reset` auf 0 gesetzt.

- [ ] **Step 1:** Implementieren. Test-Szene in Studio-Play per `execute_luau` (Client): Renderer auf dem eigenen Teppich, dann
  - `apply(Streifen, "wet")`
  - `fill("wet")`
  - `apply(Streifen, "foam")`
  - `fill("foam")`
  - `apply(Streifen, "clean")`
  - `setReveal(0.5)`

  Nach jedem Schritt ein `screen_capture`. Erwartet sind sichtbar nasse/schaumige/saubere Streifen und ein halb ausgerollter Teppich ohne Verzerrung.
- [ ] **Step 2:** Dieselbe Folge mit `Global.debugForceGridFallback = true` (danach zurück auf false).
- [ ] **Step 3:** Performance: Ein voller Strich quer über den Teppich (Radius 24) darf im MicroProfiler keinen Frame über 8 ms bringen.
- [ ] **Step 4: Commit** `feat(render): wet/foam/clean layers and roll reveal`

---

### Task 6: WipeController – der neue Ablauf

**Files:**
- Modify: `src/round/client/Wipe/WipeController.luau`, `src/round/client/Wipe/ToolCursor.luau`, `src/shared/Texts.luau`
- Create: `src/round/client/Wipe/Rituals.luau`

**Interfaces:**
- Consumes: `CarpetSteps` (Task 1), `Economy.starsFor` (Task 2), Renderer (Task 5), Modelle (Task 4), `StepFx`/`StepHud` (Task 7; bis dahin Stub-Module mit denselben Funktionen ohne Wirkung, damit Task 6 allein testbar ist).
- Produces:
  - `ToolCursor.show(self, hit, radiusCells, modelId, moving, yaw: number?)`: `yaw` ersetzt Handle-Yaw und Wackeln (für den Abzieher); `HoverHeight` hebt das Modell an. Neu: `ToolCursor.nozzle(self): Attachment?`.
  - `Rituals.unroll(carpet: BasePart, renderer, seconds: number)` und `Rituals.rollUp(carpet, renderer, drop: BasePart, seconds: number)`, beide yielden. Ein Rollen-Zylinder läuft synchron zu `setReveal` über den Teppich, wobei GUI-X der Welt-Achse −Z des Teppichs entspricht (siehe `uvOf`). `rollUp` lässt die Rolle danach auf `drop` fliegen (bisherige Tween-Logik umziehen).
  - Texte: `wipe_spray = "Halten zum Sprühen!"`, `wipe_scrub = "Schrubb den Schaum rein!"`, `wipe_squeegee = "Zieh den Dreck ab!"`, `wipe_rollUp = "Aufrollen"`, `wipe_percent = "%d %% sauber"`.
- Ablauf im Controller (Phasen `unrolling` | `working` | `rolling`):
  - Eingaben gelten nur in `working`.
  - Jedes Sample: `steps:paint(...)` → `renderer:apply(..., step.layer)`. Radius = `step.radius or snapshot.brushRadius`.
  - Modell je Schritt: `spray` → `sprayGun`, `scrub` → `snapshot.toolId`, `squeegee` → `squeegee` mit Yaw aus der Zugrichtung (nur bei Bewegung > 2 Zellen aktualisieren).
  - `shouldAdvance` → `renderer:apply(steps:advance(), layer)` → `previous = nil` → `fx:stepDone` → HUD nächster Schritt.
  - Im letzten Schritt:
    - Sterne live über `Economy.starsFor`, bei neuem Stern `fx:star(n)`.
    - Ab `rollUpAt` ist der Button sichtbar.
    - Ab `autoRollAt` oder bei Button-Tipp → `finish()`.
  - `finish()` läuft genau einmal pro Teppich:
    1. Sterne festhalten.
    2. Restliche Zellen `clean` füllen.
    3. Warten bis `os.clock() - started ≥ snapshot.minWipeSeconds`.
    4. `CarpetDone:FireServer(stars)`.
    5. `Rituals.rollUp`.
    6. `steps:reset()` und `renderer:reset()`.
    7. `Rituals.unroll`, dann wieder `working`.
  - Verpasste Stellen: letzter Schritt, Abdeckung ≥ `missedShowAt`, seit `missedIdleSeconds` keine neue Zelle → `fx:showMissed(steps:missedSpots(missedBlock, missedMax, missedBlock²/4))`, bei neuer Zelle `fx:showMissed({})`.
  - Renderer-Ausfall: neuer GridRenderer → `fill(vorige Schicht)` (falls Schritt > 1) → `apply(steps:cleaned(), aktuelle Schicht)`.
  - Matte verlassen: `fx:release()`. Fortschritt bleibt.
  - Entfernen: Fun-Test-Code (beat/spray-Modi, Modus-Button, `foam`/`foamed`/Schaum-Hinweis).

- [ ] **Step 1:** Implementieren (mit Stub-`StepFx`/`StepHud`, falls Task 7 noch nicht fertig).
- [ ] **Step 2:** Studio-Play-Check (Manager per MCP, Ergebnisse notieren):
  - Teppich rollt aus.
  - Sprühen → nass, Auto-Wechsel bei 80 %.
  - Schrubben → Schaum, Auto-Wechsel bei 75 %.
  - Abziehen → sauber.
  - Button ab 90 %, Auto-Rollen bei 99 %.
  - Geld = Basis × Stern-Multiplikator.
  - Nächster Teppich rollt aus.
  - Keine Fehler in `get_console_output`.
- [ ] **Step 3:** Review-Focus-Punkte 1, 3, 4, 5 von Hand prüfen:
  - Finger halten über den Schrittwechsel
  - Matte verlassen mitten im Schritt 2
  - `debugForceGridFallback` mitten im Teppich umschalten (per execute_luau den Renderer-Fehler simulieren)
  - „Aufrollen“ doppelt tippen
- [ ] **Step 4:** Unit-Tests weiter grün.
- [ ] **Step 5: Commit** `feat(wipe): spray, scrub, squeegee flow with unroll and roll-up rituals`

---

### Task 7: Saftig – StepFx und StepHud (Astra, mit Referenzbildern)

**Files:**
- Create: `src/round/client/Wipe/StepFx.luau`, `src/round/client/Hud/StepHud.luau`

**Interfaces:**
- Produces (Task 6 ruft genau diese auf):
  - `StepFx.new(carpet: BasePart): StepFx` mit:
    - `:press(stepId: string)`: startet die Schleife. `spray` = Sound `spray`; `scrub` = `scrubLoop`, nur bei Bewegung hörbar.
    - `:release()`
    - `:stroke(stepId: string, hit: Vector3, moving: boolean, nozzle: Attachment?)`:
      - `spray`: Wasserstrahl-Beam von `nozzle` zum Treffer, Sprühnebel
      - `scrub`: Schaumflocken am Werkzeug
      - `squeegee`: schmutzige Schaumwelle an der Lippe, braune Tropfen, `squeegee`-Sound bei Strich-Beginn
      - alles auf höchstens 20 Partikel-Ausstöße pro Sekunde gedrosselt
    - `:stepDone(stepId)`: weißer Blitz über den Teppich + `stepDone`
    - `:star(n: number)`: `star`-Sound mit Tonhöhe `1 + 0.12 n`, Glitzer
    - `:showMissed(uvs: {Vector2})`: pulsierende `missRing`-Bilder auf der Teppich-SurfaceGui; eine leere Liste entfernt sie
    - `:destroy()`
  - `StepHud.new(parent: ScreenGui): StepHud` mit:
    - `:setStep(index: number)`: aktives Symbol groß, erledigte mit Haken, Hinweistext
    - `:setCoverage(c: number)`: große Zahl `wipe_percent` + Balken aus `barFrame`/`barFill`
    - `:setStars(n: number)`
    - `:showRollUp(visible: boolean)`
    - `.rollUp: GuiButton`: `btnGreen` + Text `wipe_rollUp`, pulsiert
    - `:setVisible(on: boolean)`
    - Liegt oben mittig und verdeckt die Teppichfläche nicht (Kamera-Ausschnitt prüfen).

- [ ] **Step 1:** Brief an Astra (gering) mit:
  - den Referenzbildern aus Task 4
  - den Videos/Frames der Analyse (Spiel B: Wasserstrahl, Schaumflocken, Abzieher-Welle)
  - der UI-Regel „nur Nutzer-Bilder“
  - der Teen-Stil-Regel
  - genau dieser Interface-Liste
- [ ] **Step 2:** Astra prüft nur, dass der Code ohne Fehler lädt. Danach Manager-Abnahme mit `screen_capture` in jedem Schritt und auf Handy-Größe (Device Simulator).
- [ ] **Step 3: Commit** `feat(fx): juicy step effects and step HUD from the user's kit`

---

### Task 8: Spieltest und Feintuning

- [ ] **Step 1:** Terra spielt 10 Teppiche mit Zahnbürste und 10 mit dem Teppichreiniger (Test-Code) und misst mit der Stoppuhr die Sekunden pro Teppich. Erwartet: ≈ 10 s bzw. ≈ 5–6 s, ±20 %. Dazu die Review-Focus-Liste 1–5 und eine Liste der Stellen, wo Feedback fehlt oder Effekte stören.
- [ ] **Step 2:** Der Manager stellt Radien, `doneAt` und `minWipeFactor` in Global nach. Danach `balance_sim.py` noch einmal laufen lassen, die Unit-Tests grün halten.
- [ ] **Step 3:** Der Nutzer spielt selbst. Erst sein „macht Spaß“ schließt den Plan ab, die Notizen kommen in die Spec §10e.
- [ ] **Step 4: Commit** `tune: carpet flow after play-test`
