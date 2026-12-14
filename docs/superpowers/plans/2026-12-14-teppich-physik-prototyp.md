# Teppich-Physik-Prototyp Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ein spielbarer Teppich, bei dem Putzen sich wie Material anfühlt statt wie Ausmalen. Dazu gehören:
- freies Laufen mit dem Werkzeug in der Hand
- ein großer Teppich als biegsames 3D-Netz
- Dreck mit Menge, Härte und Nässe
- 3D-Schaumbatzen
- eine Abzieher-Welle, die über den Rand muss

**Architecture:**
- **Simulation (`src/shared/CarpetSim.luau`):** rein und getestet. Felder pro Zelle auf einem 128×96-Raster: Dreck, Härte, Nässe, Schaum, Schaumdreck. Die Simulation kennt keine Instanzen.
- **Darstellung im Client, auf drei Module verteilt:**
  - `CarpetMesh`: EditableMesh-Teppich mit Form, Kante, Rollen und Einsinken
  - `CarpetPaint`: EditableImage mit pixelweise weich gemischten Feldern
  - `FoamProps`: Schaumbatzen und Welle
- **Steuerung (`ToolRig`):** Werkzeug an der Hand, Kopf am Zeiger.
- **Ablauf (`CarpetFlow`):** verbindet Simulation, Darstellung, Steuerung, HUD und Server. Er ersetzt den Wisch-Modus in `WipeController`.

Server und Remotes bleiben, wie sie sind (`CarpetDone(stars)`).

**Tech Stack:** Luau `--!strict`, AssetService EditableMesh/EditableImage (im Place freigeschaltet, `CreateEditableMesh` + `CreateMeshPartAsync` im Edit getestet), Audio API, Rojo 7.7.1, Unit-Tests über `require(game.ServerStorage.UnitTest.RunUnitTest)(nil,5)` im Server-Play.

**Spec:** `docs/superpowers/specs/2026-12-13-teppich-spiel-design.md` §10f, dazu §10e (Sterne, HUD). Vorbild-Bilder: `docs/references/gameplay/ref_*.jpg`:
- 05 s, 10 s: Schlauch
- 13 s: Shampoo
- 16–19 s: Bürste mit Kreis-Muster
- 23–28 s: Abzieher-Welle, orange Ringe
- 31 s: sauber

## Wer macht was

| Task | Wer |
|---|---|
| 0 Halle umbauen (4 Plätze für 12×9-Teppiche) | Manager |
| 1 CarpetSim | Claude Opus, mittel |
| 2 CarpetMesh + CarpetPaint | Claude Opus, mittel |
| 3 ToolRig + FoamProps + CarpetFlow | Claude Opus, mittel |
| 4 Optik-Pass nach den Vorbild-Bildern | GPT-6.2 Astra, gering |
| 5 Anspielen | Nutzer (Manager misst und stellt nach) |

## Global Constraints

- `--!strict`, Englisch im Code. Spielertexte nur in `Texts.luau` (Deutsch, Teen-Ton). Werte nur in `Global.luau`.
- UI nur aus den Nutzer-Bildern (Kit + `assets/ui/steps`). Neue Grafiken nur nach Referenzbild des Nutzers.
- **Ausmal-Verbot:** Keine Zelle springt in einem Frame von dreckig auf sauber. Jede Wirkung ist eine Rate pro Sekunde, gewichtet mit Nässe, Schaum, Härte und Werkzeugstärke. Die Darstellung mischt weich zwischen Zellen (bilinear), es gibt keine sichtbaren Kacheln oder Kreise.
- Neue Werte in `Global` (Startwerte, Task 5 stellt nach):
  ```lua
  carpet = { width = 12, depth = 9, thickness = 0.12, simW = 128, simH = 96, imageW = 512, imageH = 384, meshCols = 49, meshRows = 37 },
  work = { reach = 9, equipDistance = 6 },
  hose = { radius = 6, wetRate = 2.5, rinse = 0.15, spread = 0.25 },
  shampoo = { radius = 5, foamRate = 3 },
  brush = { power = 1.6, whip = 0.8 }, -- radius = bought machine
  squeegee = { halfWidth = 10, strip = 0.35 },
  levels = { scrubbed = 0.25, clean = 0.12 }, -- dirt at or below: scrubbed / clean
  steps = {
  	{ id = "hose", metric = "wet", doneAt = 0.85 },
  	{ id = "shampoo", metric = "foam", doneAt = 0.85 },
  	{ id = "brush", metric = "scrubbed", doneAt = 0.8 },
  	{ id = "squeegee", metric = "clean" }, -- final: stars/roll-up from rollUpAt/autoRollAt/starThresholds
  },
  ```
  Radien und Breiten zählen in Sim-Zellen (128 pro Teppichbreite).
- **Handy:** Gedrückt halten auf den Teppich bedeutet Arbeiten, der Joystick bleibt für das Laufen. Zielwert 60 fps auf dem Handy:
  - `CarpetPaint` schreibt pro Frame nur das geänderte Rechteck.
  - Höchstens 150 Schaumbatzen aus einem Pool.
  - Pro Frame entstehen keine neuen Instanzen.
- Server-Schutz bleibt: Sterne werden geprüft, es gibt eine Mindestzeit. `Economy.expectedCarpetSeconds` liest im Prototyp `Global.prototypeCarpetSeconds = 20` (`-- shortcut: prototype, retune with the economy after the play-test`), weil die neue Formel erst nach dem Anspielen feststeht. Die Tests werden entsprechend angepasst.

## Review Focus

1. **Loslassen mit voller Welle mitten auf dem Teppich:** Ein Schaumhaufen bleibt genau dort liegen (Schaum und Schaumdreck kommen zurück in die Simulation), und die Zellen zählen nicht als sauber. → Test in Task 1, Prüfpunkt in Task 3.
2. **Zeiger außerhalb der Reichweite oder neben dem Teppich:** Der Werkzeugkopf bleibt am Reichweiten-Rand auf dem Teppich. Neben dem Teppich passiert keine Wirkung, und die Welle wird über den Rand abgeladen statt zu verschwinden. → Task 3.
3. **Schritt mit „trockenem“ Teppich:** Bürsten ohne Nässe oder Schaum löst fast nichts. Trotzdem muss jeder Schritt erreichbar bleiben, auch wenn Bereiche schwer erreichbar sind. Die Kante zählt nur innerhalb der Form. → Tests in Task 1.
4. **Spieler läuft weg, stirbt oder spawnt neu mitten im Schritt:** Der Zustand bleibt, Schleifen-Sounds stoppen, das Werkzeug wird abgelegt. Beim Zurückkommen geht es weiter, ohne doppelte Teppiche. → Task 3.
5. **EditableMesh oder EditableImage schlägt fehl** (schwaches Handy, Speicher): Es greift ein Ersatz mit flachem Part und Kachel-Raster, der Ablauf funktioniert weiter, nur ohne Biegen. → Task 2.

---

### Task 0: Halle umbauen (Manager)

- [ ] Die 4 Stationen als Teppich-Plätze bei x = −21, −7, 7, 21 und z = 7 anlegen:
  - `Carpet`-Part 12 × 0.05 × 9, unsichtbar (Transparency 1), CanQuery an. Das ist der Anker und die Raycast-Fläche, falls kein Mesh da ist.
  - `MatMesh`, `Stand`, `CameraPoint` und `RugMesh` entfernen. Prüfen, dass Server und Client sie nicht mehr brauchen (Task 3 entfernt die Client-Nutzung).
  - Kollisionen mit Shop-Wand (x = 31), Haufen (21, −13) und Helfer-Plätzen prüfen.
- [ ] Place speichern, commit `map: four 12x9 carpet stations for the physics prototype`.

### Task 1: CarpetSim – Material-Simulation

**Files:** Create `src/shared/CarpetSim.luau`, `src/shared/CarpetShape.luau`; Test `src/tests/Cases/CarpetSim_Test.luau`. `CarpetSteps.luau` und seine Tests werden entfernt, sobald nichts mehr sie nutzt (Task 3).

**Interfaces (Produces):**
- **`CarpetShape.inside(u: number, v: number, seed: number): boolean`**
  - Abgerundetes Rechteck mit leicht welligem Rand (Rand-Wackeln bis 4 % der Breite, aus `seed` deterministisch).
  - Dieselbe Funktion nutzen Sim und Mesh.
- **`CarpetSim.new(w: number, h: number, seed: number): CarpetSim`**
  - Dreck = 1 überall innen.
  - Härte aus deterministischem Rauschen: einige Krusten-Flecken mit 0.6–0.9, sonst 0–0.2.
  - `:setHardness(i, h)` überschreibt einzelne Zellen, für Tests und für die Härte aus der Dreck-Textur.
- **Wirkungen** (u, v in 0..1; Radius in Zellen mit weichem Abfall zum Rand; `dt` in Sekunden):
  - `:hose(u, v, dt)`: Nässe += `wetRate·dt`. Loser Dreck: Dreck −= `rinse·dt·(1−Härte)`, aber nie unter 0.7.
  - `:shampoo(u, v, dt)`: Schaum += `foamRate·dt`, höchstens 1.5.
  - `:brush(u, v, radius, dt)`:
    - Gelöst wird `power·dt·Nässe·min(Schaum, 1)·(1 − 0.7·Härte)`.
    - Das Gelöste geht von Dreck in Schaumdreck.
    - Schaum += `whip·dt`, höchstens 1.5.
  - `:squeegee(u0, v0, u1, v1): number`:
    - Kapsel mit `halfWidth`.
    - Sammelt Schaum + Schaumdreck ein, setzt beides auf 0 und senkt die Nässe auf 30 %.
    - Dreck −= `strip·(1−Härte)`.
    - Gibt das eingesammelte Volumen zurück (Summe der Schaumwerte).
  - `:dropFoam(u, v, volume)`: verteilt `volume` als Schaum (und anteilig Schaumdreck) kreisförmig um u, v.
  - `:tick(dt)`: Nässe läuft mit `spread·dt` in die vier Nachbarn, nur im zuletzt geänderten Rechteck plus 2 Zellen.
- **Messwerte**, jeweils als Anteil der Zellen innerhalb der Form:
  - `:share(metric)` mit `"wet"` (Nässe ≥ 0.5), `"foam"` (Schaum ≥ 0.5), `"scrubbed"` (Dreck ≤ `levels.scrubbed`), `"clean"` (Dreck ≤ `levels.clean` und Schaum = 0)
  - `:missedSpots(block, max, minDirty): {Vector2}`
  - `:takeDirtyRect(): (number, number, number, number)?`
- **Zustand pro Zelle** für die Darstellung: `:cell(i): (dirt, hard, wet, foam, grime)`. Die Puffer sind `buffer` mit f32.

- [ ] **Tests zuerst:**
  - `"a single hose frame never cleans a cell"`: Nach `hose(dt=1/60)` ist Dreck > 0.99.
  - `"dry brushing barely removes dirt"`: 1 s Bürste ohne Nässe/Schaum entfernt weniger als 0.05.
  - `"wet + foam brushing removes dirt over time, hard spots slower"`: 1 s weich gegen hart (Härte 0.9), weich verliert mindestens das Dreifache.
  - `"brushing moves dirt into grime and keeps total"`: Dreck + Schaumdreck bleibt gleich (±1e-6).
  - `"squeegee collects foam and returns its volume"`: Volumen = Schaumsumme vorher im Pfad. Danach Schaum = 0 im Pfad.
  - `"dropFoam puts the volume back and cells are not clean"`
  - `"share counts only cells inside the shape"`: Zellen außerhalb ändern nichts.
  - `"full sequence reaches 3 stars"`: Ein Skript fährt alle Zellen mit realistischem `dt` in Bahnen ab, und zwar hose → shampoo → brush (zwei Durchgänge) → squeegee. Danach ist `share("clean") ≥ 0.99`.
  - `"tick spreads wetness but never above the source"`
  - `"dirty rect covers every changed cell"`
- [ ] Rot sehen → implementieren → alles grün (bisherige Tests eingeschlossen) → commit `feat(sim): carpet material simulation (dirt, hardness, wetness, foam, grime)`.

### Task 2: CarpetMesh + CarpetPaint

**Files:** Create `src/round/client/Carpet/CarpetMesh.luau`, `src/round/client/Carpet/CarpetPaint.luau`.

**Interfaces (Produces):**
- **`CarpetMesh.new(anchor: BasePart, seed: number): CarpetMesh`**
  - Das Raster `meshCols × meshRows` liegt über `anchor`. Vertices außerhalb von `CarpetShape` entfallen.
  - Florkante: Entlang des Randes geht eine Schürze `thickness` nach unten, mit dunklerem UV-Streifen.
  - Die MeshPart heißt `CarpetSurface` (CanQuery an, CanCollide aus) und ist der Raycast-Treffer für die Steuerung.
  - Methoden:
    - `:setTexture(image: EditableImage)`
    - `:setRoll(fraction: number)`: 0 = ganz eingerollt, 1 = flach. Vertices vor der Rollfront liegen auf einer Spirale, deren Radius mit der Lagenzahl wächst (`thickness` pro Umdrehung). Die Rolle sitzt an der Front, entlang der Teppichbreite (X).
    - `:dent(u: number, v: number, radiusStuds: number, depth: number)`: weiche Mulde unter der Maschine, wird jeden Frame neu gesetzt. `:dent(nil)` setzt sie zurück.
    - `:ripple(u, v)`: kurze gedämpfte Welle, nach 0.4 s vorbei.
    - `:uvAt(worldPos: Vector3): Vector2?`
    - `:destroy()`
  - Höchstens ein `SetPosition`-Durchlauf pro Frame, nur wenn sich etwas bewegt.
- **Ersatz-Netz:** Wenn `CreateEditableMesh` oder `CreateMeshPartAsync` scheitert, gilt der `anchor`-Part selbst (sichtbar gemacht) als Fläche. `setRoll` blendet dann wie das alte `setReveal`, `dent` und `ripple` tun nichts.
- **`CarpetPaint.new(sim: CarpetSim, cleanImageId: string, dirtImageId: string, foamImageId: string): CarpetPaint`**
  - Liest die drei Bilder einmal als Puffer ein und erzeugt eine EditableImage `imageW × imageH`.
  - `:flush()` zeichnet das `takeDirtyRect`-Rechteck neu, pro Pixel mit bilinear gemischten Zellwerten:
    - Grund = Mischung aus sauber und Dreck-Textur nach `smoothstep(dirt)`.
    - Nässe dunkelt den Dreck ab (×(1 − 0.35·wet)) und gibt einen leichten Glanz (+ Weiß · 0.08 · wet).
    - Schaum = Schaum-Textur mit Deckkraft `min(foam, 1)`, eingefärbt von Weiß nach Grau-Braun je nach `grime / (foam + grime)`.
    - Kreis-Muster: `:swirl(u, v, radiusCells)` stempelt konzentrische Bögen in einen eigenen u8-Puffer (Pixelauflösung), der die Schaum-Helligkeit moduliert. Ein Reset kommt mit dem nächsten Shampoo-Auftrag.
  - Weitere Methoden: `:image(): EditableImage`, `:reset()`, `:destroy()`.
  - Wenn die EditableImage scheitert, kommt ein Kachel-Ersatz wie im heutigen `GridRenderer`, eine Kachel pro 4×4 Zellen, Farbe nach Mittelwerten.
  - Härte aus der Dreck-Textur: `sim:setHardness` nach Helligkeit, dunkler bedeutet härter, von 0 bis 0.9.

- **Zusatz (Nutzer-Zusage, Pflicht):**
  - **3D-Kruste:**
    - Die Oberseite des Teppich-Netzes wird um `crustHeight(u, v) · smoothstep(dirt)` angehoben.
    - `crustHeight` wird einmal aus `dirt_crust.png` abgeleitet, höchstens `Global.carpet.crustMax = 0.1` Studs. Die erhabenen Brocken der Textur werden hoch, der flache Film nahe 0.
    - Damit Brocken als Form sichtbar sind, wird das Netz auf `meshCols = 97`, `meshRows = 73` verfeinert.
    - Beim Schrubben sinkt die Kruste sichtbar.
    - Pro Frame werden nur Vertices im geänderten Rechteck aktualisiert.
    - Die Kruste ist zusätzlich die Härte: hohe Kruste bedeutet hart.
  - **Muster scheint durch:**
    - Deckkraft des Drecks = `lerp(0.45, 0.95, crustMask) · smoothstep(dirt)`, wobei `crustMask` aus derselben Ableitung kommt.
    - Bei vollem Dreck muss das Teppichmuster auf mindestens der halben Fläche erkennbar bleiben (Kanten der Musterflächen sichtbar). Die Prüfung ist ein Pixel-Readback: Kontrast zwischen Musterflächen ≥ 15 % im Film-Bereich.
  - **Texturen:**
    - sauber: `rbxassetid://132423120594220` (`assets/carpet/carpet_clean.png`)
    - Dreck: `rbxassetid://99560252233915` (`assets/carpet/dirt_crust.png`)
    - Shampoo-Symbol: `rbxassetid://135929894727816`
    - Sie kommen nach `Global.images.carpetClean`, `.dirtCrust` und `Global.uiImages.stepShampoo`.
- [ ] Implementieren. Prüfen in Studio-Play per `execute_luau` (Client) mit dem Teppich an der eigenen Station:
  - Sim-Wirkungen von Hand aufrufen und `flush()` messen. Mit `os.clock` muss ein voller Pinselstrich über die Breite unter 4 ms bleiben.
  - Pixelwerte zurücklesen:
    - Nässe dunkelt.
    - Schaum ist hell.
    - Sauber ergibt die saubere Textur.
    - Ein Übergang zwischen Zellen ist weich, ohne Sprung größer als 25 % pro Pixel.
  - `setRoll(0 → 1)` über 0.8 s: Vertex-Positionen lesen und prüfen, dass die Spirale entsteht und am Ende alles flach ist.
  - Den Ersatz erzwingen (Debug-Schalter `Global.debugForceFlatCarpet`).
- [ ] commit `feat(carpet): bendable carpet mesh and soft material paint`.

### Task 3: ToolRig, FoamProps, CarpetFlow

**Files:**
- Create `src/round/client/Carpet/ToolRig.luau`, `src/round/client/Carpet/FoamProps.luau`, `src/round/client/Carpet/CarpetFlow.luau`.
- Modify `src/round/client/Round.client.luau` (startet `CarpetFlow` statt `WipeController`), `StepHud.luau` (4 Schritte; das Shampoo-Symbol ist `Global.uiImages.stepShampoo` und fällt auf `stepScrub` zurück, solange es fehlt), `Texts.luau`.
- Delete: `WipeController`, `MaskRenderer`, `GridRenderer`, `ToolCursor`, `CarpetSteps` und ihre Tests, sobald nichts mehr sie nutzt. Vorher alle Verweise mit grep prüfen. `StepFx`, `Rituals` und `Sfx` werden umgebaut oder wiederverwendet.

**Interfaces (Produces):**
- **`ToolRig.new(player: Player): ToolRig`**
  - Kennt die Werkzeug-Modelle (`ReplicatedStorage.Tools`): `sprayGun` für Schlauch und Shampoo, die gekaufte Maschine für Bürste (bis die Maschinen-Modelle da sind: das gekaufte Werkzeug-Modell, auf den Boden gestellt und als Scheibe drehend), `squeegee` am Stiel.
  - Methoden:
    - `:equip(stepId: string, machineId: string?)` und `:unequip()`
    - `:aim(worldHit: Vector3?)`: Der Kopf geht auf den Treffer, höchstens `work.reach` Studs vom HumanoidRootPart entfernt, auf der Teppichfläche. `nil` blendet den Kopf aus.
    - `:headPosition(): Vector3?`
    - `:bladeDirection(): Vector3?`: Abzieher-Lippe quer zur geglätteten Zugrichtung.
  - Schlauch/Stiel: Bei Schlauch/Shampoo ein Beam von `RightHand` zur Düse. Bürste und Abzieher bekommen einen dünnen Stiel-Part zwischen Hand und Kopf, die Länge wird jeden Frame gesetzt.
  - Beim Arbeiten gilt `Humanoid.AutoRotate = false` und die Wurzel dreht sich in der Waagerechten zum Kopf. Beim Loslassen oder Weglaufen kommt das zurück.
- **`FoamProps.new(mesh: CarpetMesh): FoamProps`** (Pool mit 150 Kugeln, gestauchte Bälle mit Schaum-Look)
  - `:spawnAt(worldPos, size)` für den Shampoo-Auftrag (gedrosselt).
  - `:grow(worldPos, radius, amount, grime01)`: Batzen unter der Maschine wachsen und vergrauen.
  - `:absorb(worldPos, bladeDir, halfWidthStuds): number`: Batzen auf der Lippe verschwinden in die Welle.
  - `:wave(worldPos, bladeDir, volume)`: zeigt die Welle (Länge = Lippenbreite, Höhe aus dem Volumen).
  - `:dump(worldPos, volume)`: Die Welle fällt über die Kante, rutscht zum nächsten Bodengitter und verschwindet, mit Platschen.
  - `:pile(worldPos, volume)`: Die Welle bleibt als großer Batzen liegen.
  - `:clear()`
- **3D-Dreckbrocken (in `FoamProps`, Nutzer-Zusage):**
  - 30–40 kleine Brocken liegen gepoolt auf den höchsten Krusten-Stellen.
  - Trifft sie der Wasserstrahl, lösen sie sich (unverankert, Schwung weg vom Strahl), rollen bzw. fliegen vom Teppich und verblassen nach 2 s.
  - Methoden: `:spawnClumps(mesh, sim)`, `:blast(worldPos, dir)`.
- **`CarpetFlow.start()`**: der ganze Ablauf pro Spieler.
  - Findet die eigene Station und baut Sim, Mesh, Paint und Props.
  - Ausrollen: `setRoll` 0 → 1 über 0.8 s mit dem Sound `unroll`.
  - Pro Frame beim Halten: Zeiger-Raycast auf `CarpetSurface` (Maus oder gehaltener Touch, der nicht `gameProcessed` ist). Dann `rig:aim`, die Sim-Wirkung des Schritts, `mesh:dent` bzw. `ripple`, die Props, `paint:flush()` und `sim:tick`.
  - Schritt fertig, wenn `share(metric) ≥ doneAt`. Dann kommt `fx:stepDone`, und der Rest des Schritts wird **nicht** gefüllt: Was fehlt, bleibt sichtbar und wird in späteren Schritten mitgenommen.
  - Abzieher-Welle:
    - Die eingesammelte Menge wird mitgetragen.
    - Verlässt der Kopf die Form, landet die Welle mit `dump` am Rand.
    - Bei Loslassen auf dem Teppich: `pile` + `sim:dropFoam`.
  - Letzter Schritt:
    - Sterne aus `share("clean")`.
    - Aufrollen per Knopf ab `rollUpAt` oder automatisch ab `autoRollAt`: `CarpetDone(stars)` (Mindestzeit wie bisher), danach `setRoll` 1 → 0 mit `rollUp`. Die Rolle fliegt zum Haufen, Sim und Bild werden zurückgesetzt, und der nächste Teppich rollt aus.
  - Verpasste Stellen ab `missedShowAt` nach `missedIdleSeconds`, wie bisher über `fx:showMissed`.
  - HUD: `StepHud` zeigt 4 Schritte, `setCoverage(share)` und Sterne.
  - Weglaufen weiter als `equipDistance` vom Teppich, Tod oder Respawn: `rig:unequip`, `fx:release`, Zustand bleibt.

- [ ] Implementieren (Opus). Dann Studio-Play mit echten Maus-Eingaben (`user_mouse_input`) und Laufen (`character_navigation`):
  - Ein ganzer Teppich mit allen 4 Schritten.
  - Review Focus 1, 2 und 4 von Hand durchspielen.
  - Geld kommt an.
  - Konsole fehlerfrei.
  - Zeiten pro Schritt notieren.
- [ ] Unit-Tests grün → commit `feat(carpet): walk-around tools, foam props and the 4-step physical cleaning flow`.

### Task 4: Optik-Pass (Astra, gering)

- [ ] Brief mit `docs/references/gameplay/ref_*.jpg`, Spec §10f und der Interface-Liste aus Task 3. Astra macht nur den Look, ohne die Mechanik zu ändern:
  - Wasserstrahl mit Bogen und Spritzern
  - Schaumbatzen-Look
  - Wellen-Look mit Platschen am Abfluss
  - Kreis-Muster-Stärke
  - Rollen-Optik
  - Florkante

  Astra prüft nur, dass alles fehlerfrei lädt. Commit `feat(fx): reference look for water, foam, wave and roll`.

### Task 5: Anspielen und Nachstellen

- [ ] Der Manager misst in Studio mit der Stoppuhr einen Teppich mit dem Start-Werkzeug. Ziel sind 20–30 s für den ganzen Teppich mit 2–3 Sternen.
- [ ] Der Nutzer spielt. Seine Rückmeldung kommt in die Spec §10f, danach stellt der Manager in `Global` nach.
- [ ] Erst bei „fühlt sich richtig an“ folgen die Folge-Pläne:
  - Wirtschaft neu: Teppich-Zeit, Maschinen-Preise
  - Maschinen-Modelle nach Nutzer-Referenzen
  - Gruppen-Fähigkeit des neuen Ablaufs
