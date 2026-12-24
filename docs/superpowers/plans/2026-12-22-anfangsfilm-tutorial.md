# Anfangsfilm, Tutorial und Oma-Story – Bauplan

> **For agentic workers:** Ausführung nativ in einer Sitzung (superpowers:executing-plans). Schritte mit `- [ ]` abhaken.

**Goal:** Ein 34-s-Film erklärt Kindern ohne Lesen, warum sie Teppiche putzen, danach führen 4 winzige Schritte durch den ersten Teppich.

**Architecture:** Ein kleiner Film-Abspieler (`World/Film.luau`) besitzt Kamera, Balken, Untertitel, Überspringen und das Aufräumen. Intro und Finale sind nur Listen von Szenen für ihn. Alles läuft lokal auf dem Client; der Server kennt weiter nur `introSeen`.

**Tech Stack:** Luau `--!strict`, Rojo, Audio API über `Wipe/Sfx` (Haupt-Agent), Modelle aus Parts über `tools/map`.

**Spec:** `docs/superpowers/specs/2026-12-13-teppich-spiel-design.md` §10h (plus §10g).

## Global Constraints

- Spielertexte Deutsch, kurz, für kleine Kinder; Code und Kommentare Englisch.
- Film- und Story-Texte nur in `Config/Film.luau` und `Config/Story.luau`.
- `Global.sounds` und `Wipe/Sfx.luau` gehören dem Haupt-Agenten. Sounds nur spielen, wenn der Key existiert.
- Nichts darf die Kamera, das HUD oder die Bewegung behalten: Jeder Ausgang (Ende, Überspringen, Fehler, Tod) räumt auf.
- `GuiService.ReducedMotionEnabled`: kein Wackeln.
- Der Film verändert nur lokale Kopien oder stellt Berg, Tor, Kran und Opa exakt zurück.

## Review Focus

- Überspringen in jeder Szene: Berg voll da, Tor zu, Opa an seinem Platz, HUD sichtbar, Figur beweglich.
- Tod oder Respawn während des Films: Film endet sauber.
- Langsames Laden oder Werbevideo vor dem Spiel (`Player.Presence`): Film startet erst, wenn man ihn sieht.
- Wiederkehrende Spieler: kein Film, alle schon verdienten Knöpfe sofort da.
- Handy quer und hoch: Untertitel, Überspringen und Tutorial-Banner liegen nicht unter Roblox-Knöpfen.

## Tasks

### Task 1: Figuren und Requisiten
**Files:** Create `tools/map/Film.luau`; Modify `tools/map/Figures.luau`, `tools/map/Hall.luau` (Bühne)
**Produces:** `ReplicatedStorage.FilmModels.{Truck, Scooter, WeddingRug}`, `workspace.Oma`; `Truck` hat Untermodell `Bed` mit Pivot am hinteren Gelenk; `Scooter` hat Pivot an der Augenposition des Fahrers.
- [x] Oma, Laster, Rollerlenker, Hochzeitsteppich bauen, in Studio ausführen, Screenshots prüfen.
- [x] Omas Teppich in `Stage6` flach auf die Bühne legen, `Hall.luau` gleich ziehen.

### Task 2: Texte, Zeiten, Freischaltungen
**Files:** Create `src/shared/Config/Film.luau`, `src/tests/Cases/Story_Test.luau`; Modify `src/shared/Config/Story.luau`
**Produces:** `Story.speakers: {[who]: {model, color}}`, `Story.unlocks: {[key]: questIndex}`, `Film.intro`/`Film.finale` mit `at`/`seconds`/`who`/`mood`/`text`.
- [x] Tests: jede Zeile hat eine bekannte Figur, höchstens 60 Zeichen im Film, Untertitel stehen mindestens 1,6 s, Intro dauert 32 bis 36 s, `unlocks` steigen und zeigen auf echte Aufgaben, kein Text nennt Oma in der Vergangenheit („wäre so stolz“).
- [x] Tests rot, umsetzen, Tests grün.

### Task 3: Film-Abspieler
**Files:** Create `src/round/client/World/Film.luau`
**Produces:** `Film.cover(): () -> ()`, `Film.play(shots: { Shot }, options: Options): boolean` (true = zu Ende gesehen); `Shot = { seconds: number, start: ((Stage) -> ())?, frame: (Stage, number, number) -> (CFrame, number?) }`; `Stage` bietet `folder, say, title, counter, shake, sound, cleanup`.
- [x] Umsetzen, mit zwei Dummy-Szenen in Studio testen: Ende, Überspringen, Fehler in einer Szene.

### Task 4: Intro
**Files:** Create `src/round/client/World/FilmIntro.luau`
**Consumes:** Task 1 bis 3. **Produces:** `FilmIntro.play(opa: Model)`.
- [x] Sechs Szenen bauen, jede einzeln per Screenshot prüfen, dann als Video am Stück.

### Task 5: StoryView, Dialoge, Finale
**Files:** Create `src/round/client/World/FilmFinale.luau`; Modify `World/StoryView.client.luau`, `World/Dialogue.luau`
- [x] Vorhang ab Start, Film nur bei `introSeen == false`, 5-s-Hänger weg, Stimmen in Dialogen, `startMusic`/`fanfare`/Maus-Sounds raus (macht `Sounds.client`).
- [x] Finale: Oma kommt dazu, Walzer, beide tanzen bis zum neuen Berg weiter.

### Task 6: Tutorial und Knöpfe
**Files:** Create `src/round/client/World/HandHint.luau`; Modify `World/Guide.client.luau`, `Hud/Hud.luau`, `Hud/StepHud.luau`, `Hud/QuestCard.luau`
- [x] Banner mit 4 Schritten nur in Aufgabe 1, großer Pfeil am Ziel, Vormach-Bild beim Putzen, danach Hilfe nur noch bei Stillstand.
- [x] Menüknöpfe, Glitzer-Anzeige und Tastenkürzel hängen an `Story.unlocks`.

### Task 7: Abnahme
- [x] Neuer Spieler am PC: Film, erster Teppich, Verkauf, erster Knopf. Überspringen. Tod im Film. Handy quer und hoch. Finale per Testcode. Alle Unit-Tests grün.
- [ ] Place speichern, DEVLOG-Eintrag.
