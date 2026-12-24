# 1 Million Teppiche – Design

Stand: 2026-12-13 · Status: v2 (Runden-Modell), vom Nutzer freigegeben am 2026-12-13

## 1. Worum es geht und warum

Ein Roblox-Incremental-Spiel rund um das befriedigende Gefühl aus Teppich-Reinigungs-Videos (Referenz: TikTok @soclean.yt): ein dreckiger Teppich wird mit Schaum und Wischen Bahn für Bahn sauber, die scharfe Kante zwischen „dreckig“ und „sauber“ wandert über den Teppich.

**Form:** kurz und knackig, ähnlich wie die Gattung „1 Million X“ (Referenzen, die der Nutzer gespielt hat: *Hammer Million Nails*, *Eine Million Kartoffeln schälen*). Eine Map ist ein abgeschlossener Lauf: 1.000.000 Teppiche putzen, vom Wischen per Hand bis zur vollen Automatisierung, dann ist die Map geschafft. Der Nutzer fand genau dieses „nach gut einer Stunde fertig“ gut. Nichts aus diesen Spielen wird kopiert (Namen, Assets, Look). Übernommen werden nur Gattungs-Mechaniken.

**Ziel des Projekts:** möglichst viele Robux verdienen. Kaufen soll sich stark lohnen und verlockend sein (vor allem: schneller fertig werden), aber jede Map ist auch ohne Bezahlen schaffbar.

**Qualität vor Tempo:** Zum Release sind ca. 70–80 % fertig. Danach folgen Feinschliff, Bugfixes und neue Maps per Update.

## 2. Zielgruppe, Sprache, Plattform

- **Alter (korrigiert vom Nutzer, 2026-12-14):** Zielgruppe sind **Jugendliche** – die Gruppe, die am meisten Robux ausgibt. Kein Kleinkinder-Look und keine Kinder-Gags (keine Kaugummis, Glupschaugen o. ä.): Stil eher „satisfying“ und cool wie die Putz-Videos, kräftige Farben und starke Effekte, aber erwachsener Humor. Große Buttons und wenig Text bleiben (Handy).
- **Sprache:** Alle Texte auf **Deutsch**. Roblox übersetzt automatisch. Alle Texte liegen in **einem** Modul (`Texts`), damit ein späterer Wechsel auf eine englische Basis leicht ist.
- **Plattform:** **Handy zuerst**, PC läuft mit und wird angepasst. Alles per Touch bedienbar.

## 3. Look

- **Effekte, Feedback, Menüs:** in Richtung *Pet Simulator 99*: viele Farben, poppende Zahlen, Glitzer, Animation bei jeder Belohnung.
- **Maps:** einfach und freundlich wie *Grow a Garden*: leicht zu bauen, läuft auf dem Handy.
- Das Folk-Stud-UI-Paket ist nicht die Basis.
- **3D-Modelle** baut das Frontend in **Blender** und importiert sie in Roblox.

## 4. Aufbau: Lobby → Runde

### 4.1 Lobby (eigener Place)
- Platz mit mehreren **Startfeldern**. Über jedem Feld stehen Map, Bestzeit und Rang des Spielers, der dort steht.
- Ablauf: **aufs Feld stellen → Spielerzahl 1–4 wählen → Map wählen → Spielstand wählen → Start**. Freunde stellen sich dazu, bis die Gruppe voll ist (Anzeige „2/4“).
- **Maps** werden nacheinander freigeschaltet: Map 2 erst, wenn Map 1 geschafft ist, usw. Kommende Maps stehen als „Bald“ drin.
- **3 Spielstände pro Map** mit Zeit und Fortschritt in %. Das Spiel speichert automatisch. Ein neuer Spielstand ist kostenlos, ein Spielstand ist löschbar.
- **Lobby-Menüs:** Laden, Tägliche Missionen, Erfolge, Verbesserungen (dauerhafte Upgrades mit Glitzer, siehe 6), Bestenlisten, Update-Protokoll.
- **Freund-Boost:** Bonus auf Geld für jeden Freund in der Gruppe (Startwert +10 % pro Freund), sichtbar in der Lobby.

### 4.2 Runde (eigener Place, eigener Server pro Gruppe)
- Die Gruppe wird per Teleport auf einen **reservierten Server** nur für sie geschickt. Keine Fremden, faire Bestzeit.
- Eine gemeinsame Halle pro Map. **Jeder Spieler hat seinen eigenen Wisch-Platz.** Geld, Roboter, Upgrades und der Fortschritt zur Million gehören der **ganzen Gruppe**.
- Der Spielstand gehört dem **Gruppen-Leiter** (der die Runde erstellt hat). Mitspieler bekommen Glitzer, Erfolge und Gesamtzähler gutgeschrieben.
- Wenn die Million erreicht ist: großer Abschluss-Moment, Zeit wird gewertet, nächste Map wird freigeschaltet, zurück in die Lobby.
- **Studio-Test:** Teleport geht nur im veröffentlichten Spiel. Deshalb muss die Runde auch direkt in Studio startbar sein (Test-Schalter mit Standard-Map und Standard-Spielstand).

### 4.3 Der Haufen
In der Halle wächst ein **Haufen** aus geputzten, zusammengerollten Teppichen, der den Fortschritt zur Million zeigt (wie der Kartoffelberg in *Eine Million Kartoffeln schälen*). Er wächst stufenweise (vorgefertigte Haufen-Modelle in mehreren Größen). Darauf fallen ein paar echte Teppich-Rollen mit Physik, damit es lebendig aussieht. Pro Teppich gibt es **kein** eigenes Objekt.

## 5. Spielablauf in der Runde

### 5.1 Selbst wischen (Kern)
- Der Spieler wischt mit Finger oder Maus über den Teppich. Wo das Werkzeug drüberfährt, wird es sichtbar sauber (freie Spur wie im Video).
- Bei **90 % sauber** ist der Teppich fertig. Die letzten 10 % verschwinden mit einem Blitz-Effekt. Es gibt **sofort Geld**, der Teppich rollt sich zusammen und fliegt auf den Haufen, und der **nächste dreckige Teppich** kommt ohne Pause.
- Ein besseres Werkzeug heißt eine **breitere Spur** und mehr Wirkung pro Wisch. Werkzeuge haben Upgrades (Breite, Tempo, Auszahlung).

### 5.2 Automatisierung
- Weitere **Teppich-Plätze** werden freigeschaltet und von **Robotern / Helfern** geputzt (sichtbar, billige Darstellung, siehe 8.2).
- Helfer haben Upgrades (Tempo, Breite, Auszahlung) und es gibt bessere Modelle. Am Ende putzt die Halle fast von selbst. Der Weg dahin ist das Spiel.

### 5.3 Abwechslung: alle 3–5 Minuten passiert etwas Neues
Neues Werkzeug, neuer Helfer, neues Upgrade, **seltener Teppich** (Gold, Perser … viel mehr Geld), **Schaum-Sturm** (Event: viele Teppiche auf einmal halb sauber), **Dreck-Monster** (machen saubere Teppiche wieder dreckig, wegklatschen gibt Geld), **Fundstücke** im Teppich (Münzen, Ringe, Spielzeug → Sammel-Liste) und kleine **Quests**. Jede Map bekommt einen **Zeitplan**, der festlegt, was wann freigeschaltet wird. Er wird mit der Stoppuhr getestet.

## 6. Maps

Jede Map bringt eine neue **Umgebung**, eine neue **Putz-Mechanik** und eine neue **Automatisierungs-Stufe**. Sie ist ein eigener Lauf mit eigenem Werkzeug von vorne.

| Map | Dauer (Gratis-Spieler, solo) | Neue Mechanik | Werkzeuge (Beispiel) | Automatisierung |
|---|---|---|---|---|
| 1 Wohnung | 1–1,5 h | Wischen (lernt jeder) | Zahnbürste → Schwamm → Premium-Schwamm → Bürste → Teppichreiniger | Saugroboter |
| 2 Hotel | ca. 2 h | **Zwei Schritte wie im Video:** Schaum drauf, dann mit dem Abzieher Bahn für Bahn abziehen | Schaum-Kanister → Abzieher → Hochdruckreiniger | Putzwagen / Hotel-Personal |
| 3 Palast (Update) | ca. 3 h | Fundstücke, riesige Muster-Teppiche | Bodenmaschine → Aufsitz-Maschine | Schaum-Drohnen |
| 4+ (Updates) | länger | z. B. Schlamm-Festival, Raumstation | – | – |

**Zum Release: Map 1 und Map 2**, beide richtig gut. Map 3 ist das erste große Update.

**Was über Läufe und Maps hinweg bleibt:** geschaffte Maps, Bestzeiten, Gesamtzähler aller Teppiche, **Glitzer** (zweite Währung), dauerhafte Glitzer-Upgrades, Fundstücke und Sammel-Liste, Erfolge, Titel, alle Robux-Käufe.
**Was pro Lauf neu startet:** Geld, Werkzeuge, Helfer und ihre Upgrades.

**Glitzer:** wird in jedem Lauf verdient (Fortschritt, seltene Teppiche, Map geschafft, Bestzeit, Tägliche Missionen). In der Lobby kauft man damit kleine **dauerhafte Boni** („Verbesserungen“, z. B. +5 % Geld, mehr Startgeld, höhere Glückschance).

## 6b. Lobby-Systeme im Detail

- **Zahnbürsten-Challenge** (dem Nutzer besonders wichtig): eigenes Startfeld in der Lobby. Die Wohnung muss **nur mit der Zahnbürste** geschafft werden: keine anderen Werkzeuge, keine Helfer. Glitzer-Upgrades und Werkzeug-Upgrades der Zahnbürste zählen weiter. Solo oder mit Freunden, der Fortschritt wird gespeichert. Eine **Tafel in der Lobby** zeigt, wie weit alle gekommen sind (%). Belohnung: ein besonderer Titel (z. B. „Zahnbürsten-Legende“) **plus die Wirkung aller Gamepasses für immer**. Später bekommt jede Map ihre eigene Challenge (z. B. Hotel nur mit dem Schwamm).
- **Erfolge:** pro Map ein Tab, ca. 15–20 Erfolge pro Map mit 1–3 Sternen (z. B. „Erster Teppich“, „Erster Roboter“, „100.000 Teppiche“, „Seltenen Teppich gefunden“). Jeder Erfolg gibt Glitzer und muss mit „Abholen“ eingesammelt werden. Ein rotes Ausrufezeichen am Lobby-Button zeigt, dass etwas bereitliegt.
- **Tägliche Missionen:** 3 Aufgaben pro Tag mit Zurücksetz-Timer (z. B. „Putze 5.000 Teppiche“, „Klatsche 25 Dreck-Monster weg“, „Finde einen seltenen Teppich“), Belohnung Glitzer, steigend mit der Schwierigkeit.
- **Verbesserungen (mit Glitzer):** je 10 Stufen: Startgeld, Geld-Boost (+% auf alles), Glitzer-Boost (+% Glitzer), Glück (seltene Teppiche öfter). Daneben Glitzer-Pakete für Robux.

## 7. Robux-Shop

Prinzip: **„Für immer, bei jedem Lauf“**, weil man Maps neu startet, damit sich Käufe immer wieder lohnen.

- **Pakete:** Starter (sehr billig, nur für neue Spieler, mit Timer und durchgestrichenem Preis) · „Beliebt“ · „Bester Wert“, jeweils mit Glitzer, Startgeld und einem dauerhaften Item.
- **Pässe (für immer):** 2× Geld · 2× Glitzer · Auto-Wischen (eigener Platz putzt sich mit ca. 70 % Hand-Tempo, solange man in der Runde ist) · VIP (Kosmetik + kleiner Bonus) · Glücks-Pass (seltene Teppiche öfter).
- **Werkzeuge „Beginne jeden Lauf damit“:** z. B. jeden Lauf direkt mit dem Premium-Schwamm starten.
- **Helfer „bei jedem Lauf“:** z. B. jeden Lauf mit einem Saugroboter starten.
- **Developer Products (wiederholbar):** Startgeld „für deinen nächsten Lauf“ · „X Minuten deines Einkommens sofort“ (in der Runde, skaliert mit dem Einkommen) · Booster (15–30 Min ×3) · Glitzer-Pakete.
- **Verkaufs-Tricks:** Schilder „Neuer Spieler“, „Beliebt“, „Bester Wert“, „1,5× Wert“ · Shop-Hinweis, wenn knapp Geld fürs nächste Werkzeug fehlt.
- Robux-Käufe gelten für den Käufer. In der Gruppe profitiert die Gruppe von „für die Runde“-Effekten des Käufers (z. B. sein Startwerkzeug, sein 2× Geld auf seinen Ertrag).

**Regeln (Pflicht):**
- Glücks-Pass = bezahltes Glück: Wahrscheinlichkeiten in % vor dem Kauf anzeigen, über `PolicyService:GetPolicyInfoForPlayerAsync` → `ArePaidRandomItemsRestricted` für betroffene Spieler verstecken und serverseitig sperren.
- Keine Lootboxen gegen Robux.
- Jeder Kauf läuft serverseitig über `ProcessReceipt`, sicher gegen Doppel-Gutschrift und Verlust. Käufe in der Lobby und in der Runde werden beide unterstützt.

## 8. Technik

### 8.1 Gewählter Weg: alles selbst gebaut, Code als Dateien (Weg A)
- **Rojo** spiegelt den Code aus dem Projektordner in Roblox Studio. **Zwei Places** (Lobby, Runde) in einem Spiel mit gemeinsamem Code (`shared`).
- Eigenes **Git-Repository** im Projektordner (bisher hängt er im Git des Benutzerordners).
- Alles **selbst gebaut**, keine LihFolk-Bausteine.
- Luau `--!strict`. Tests für reine Logik (Wirtschaft, Formeln, Zeitplan).
- Map, Modelle und Effekt-Objekte leben in den Place-Dateien. Code lebt nur in Dateien.

**Verworfen:** B – direkt in Studio (KIs überschreiben sich, keine Versionen). C – fertige LihFolk-Bausteine (der Nutzer will alles selbst und richtig bauen).

### 8.2 Wisch-Technik
- Eigener Wisch-Platz: **`EditableImage`** als Dreck-Maske, live bemalt. **Genau eines pro Gerät.**
- `AssetService:CreateEditableImage` kann auf schwachen Geräten `nil` liefern. Dann greift eine **Ersatzdarstellung** (Raster aus Feldern), gleich gut spielbar. Ein **Debug-Schalter** erzwingt die Ersatzdarstellung zum Testen.
- Map 2 (Schaum + Abzieher) braucht zwei Schritte auf derselben Maske. Das wird **früh als Prototyp getestet**.
- **Mitspieler-Plätze und Helfer-Plätze** nutzen die billige Darstellung (Fortschritt in Stufen bzw. wachsende saubere Fläche), keine Live-Bildbearbeitung.

### 8.3 Server entscheidet, Client zeigt
- Der Server besitzt alle Werte (Geld, Fortschritt, Werkzeuge, Helfer, Glitzer, Käufe, Zeit).
- Der Client meldet „Teppich fertig“. Der Server prüft die **Mindestzeit für das aktuelle Werkzeug**. Zu schnelle Meldungen werden ignoriert. Die Bestzeit wird vom Server gemessen.
- Helfer- und Auto-Wisch-Ertrag rechnet nur der Server.
- Alle Remotes werden serverseitig geprüft und gedrosselt.
- **Kein Offline-Putzen** (passt nicht zu Läufen mit Bestzeit). Die Zeit läuft nur, solange die Runde läuft.

### 8.4 Speichern
- Spieler-Daten (Glitzer, Upgrades, Freischaltungen, Bestzeiten, Erfolge, Käufe) und **Spielstände** (pro Map 3 Slots, gehören dem Gruppen-Leiter) in DataStores mit Schlüsseln nach dem Muster `User_{UserId}` (RTBF), `userIds` immer mitgeben.
- Session-Lock, Autosave, Speichern beim Verlassen und bei `BindToClose`, Wiederholung bei Fehlern, Versionsfeld für Migrationen.
- Teleport-Übergabe Lobby → Runde: Map, Slot und Gruppe als TeleportData plus Server-Prüfung (der Rundenserver lädt den Slot selbst aus dem DataStore und vertraut den Client-Daten nicht).

### 8.5 Aktuelle Roblox-Systeme
- Eingabe über das **Input Action System**. UI-Umschaltung über `UserInputService.PreferredInput`.
- Bestenlisten über `OrderedDataStore` (Bestzeit pro Map Solo/Team, Gesamt-Teppiche). Registrierung in Creator Hub durch den Nutzer.
- Sound über die neue Audio-API (`AudioPlayer` usw.).
- Reservierte Server über `TeleportService` (`ReserveServer`/`TeleportAsync`).

## 9. Aufgabenverteilung

| Wer | Was |
|---|---|
| **Claude (Manager)** | Plan, Aufgaben verteilen, Schnittstellen festlegen, Ergebnisse in Studio prüfen, Brainstorming mit dem Nutzer |
| **Claude Opus, mittel (Backend)** | Server-Logik, Wirtschaft und Zeitplan, Speichern und Spielstände, Lobby-Gruppen und Teleport, Käufe/Receipts, Glitzer-Upgrades, Helfer-Logik, Events (Sturm, Monster), Remotes inkl. Prüfung, Bestenlisten, Tests |
| **GPT-6.2 Astra, mittel (Frontend, große Aufgaben)** | UI (HUD, Lobby-Menüs, Shop, Spielstände, Abschluss), Wisch-Darstellung und Effekte, Animationen, Sounds einbinden, Maps bauen, 3D-Modelle in Blender inkl. Import, Haufen |
| **GPT-6.1 Terra (Frontend, Feinschliff)** | kleine UI-Bugs, Pixel/Farben, kleine visuelle Fixes |

**Arbeitsregeln:**
- Ein Test am 2026-12-13 hat bestätigt, dass GPT aus T3 über die Roblox-Studio-Verbindung arbeiten kann. Ob GPT Blender steuern kann, wird vor der ersten Modell-Aufgabe getestet. Falls nicht, baut der Nutzer die Modelle mit ChatGPT außerhalb.
- Alle arbeiten im selben Git-Repo: Backend in `src/*/server` und `src/shared`, Frontend in `src/*/client` sowie Maps und Modelle in den Place-Dateien.
- Das Backend legt **zuerst die Schnittstelle** fest (Remotes, Datenformat, Konfig-Tabellen). Das Frontend baut dagegen.
- Alle Spielwerte (Preise, Tempo, Zeitplan, Schwellen) stehen in **Konfig-Dateien**, eine pro Map plus eine globale.
- **Blender-Import-Checkliste** pro Modell: Farben/Materialien, Ausrichtung, Maßstab, Pivot, Kollision, Dreiecks-Budget.
- Nach jedem Block testet der Manager in Studio (Play-Test, Konsole, Screenshot), bevor der nächste startet.

## 10. Umfang

**Release (Version 1):** Lobby mit Startfeldern, Gruppen 1–4, Map-Auswahl, 3 Spielstände pro Map · Map 1 Wohnung + Map 2 Hotel komplett (Wischen, Werkzeuge, Helfer, Upgrades, Haufen, seltene Teppiche, Schaum-Sturm, Dreck-Monster, Abschluss) · Glitzer und dauerhafte Verbesserungen · Freund-Boost · Bestenlisten (Bestzeit Solo/Team pro Map, Gesamt-Teppiche) · kompletter Shop · Tägliche Missionen · Erfolge · Zahnbürsten-Challenge mit Lobby-Tafel · Tutorial für die erste Minute · sicheres Speichern.

**Nach Release:** Map 3 Palast mit Fundstücken und Sammel-Liste, weitere Maps, Events (z. B. Weihnachten), Codes, Challenges.

**Kürzungs-Reihenfolge, falls die Zeit knapp wird** (zuerst gekürzt): Erfolge → Tägliche Missionen → Dreck-Monster → Schaum-Sturm → Map 2 (dann Release nur mit Map 1, Map 2 als erstes Update). Nie gekürzt: Wischen, Werkzeuge, Helfer, Haufen, Lobby/Gruppen, Shop, Speichern, Tutorial.

**Nicht-Ziele:** Offline-Putzen, Handel, Kämpfe oder Stehlen, Lootboxen gegen Robux, Fremde in der eigenen Runde.

**Anti-Ziele (Fehlschlag, auch wenn es läuft):**
- Die erste Minute ist langweilig, oder es passiert 5+ Minuten nichts Neues.
- Das Wischen ruckelt auf dem Handy.
- Map 1 ohne Bezahlen ist deutlich länger als 1,5 h oder fühlt sich unmöglich an.
- Ein Kauf geht verloren oder ein Spielstand verschwindet.

## 10b. Entscheidungen des Managers (nach Prüfung, vom Nutzer gegenzuchecken)

- **Wer darf auf ein Startfeld:** Jeder in der Lobby darf dazukommen (hilft, Gruppen zu füllen). Der Leiter kann das Feld auf „nur Freunde“ stellen. Der **Freund-Boost** zählt nur echte Roblox-Freunde. „Keine Fremden in der Runde“ heißt: Nach dem Start kann niemand mehr in den reservierten Server.
- **Was Mitspieler behalten:** Wer beim Abschluss dabei ist, bekommt die **nächste Map freigeschaltet**, eine **Team-Bestzeit**, Glitzer, Erfolge und den Gesamtzähler. Den Spielstand behält nur der Leiter.
- **Leiter verlässt die Runde:** Die Runde wird sofort gespeichert. Die anderen bekommen einen 30-Sekunden-Hinweis und kehren in die Lobby zurück (Glitzer usw. behalten sie). Es gibt keinen Leiter-Wechsel, das hält Speichern und Session-Lock einfach und sicher.
- **Was „1 Million Teppiche“ zählt:** ein abstrakter Zähler. Werkzeug- und Helfer-Upgrades erhöhen die **Teppiche pro Aktion** (ein Helfer der höchsten Stufe schafft z. B. 50 Teppiche pro Durchgang). Das Upgrade „Auszahlung“ erhöht nur das Geld, das Upgrade „Menge“ die Teppiche. Spät im Lauf kommen so hunderte pro Sekunde zusammen.
- **Käufe in der Gruppe:** Das Geld ist gemeinsam. **Geld-Multiplikatoren gelten für die ganze Gruppe, und zwar der beste in der Gruppe** (hat einer 2× Geld, bekommt das Team 2×). Das ist ein Kaufargument („dein Team profitiert“) und braucht keine Einzel-Buchhaltung. Gekaufte Start-Werkzeuge gelten für den Käufer. Gekaufte Start-Helfer jedes Spielers werden alle aufgestellt. „X Minuten Einkommen“ nimmt das Gruppen-Einkommen. Booster stapeln sich nicht (der stärkste gilt, die Laufzeit addiert sich).
- **Bestenliste und Bezahlen:** eine gemeinsame Bestenliste pro Map und Modus (Solo/Team). Schneller sein durch Kaufen ist Teil des Angebots.
- **Solo/Team-Wertung:** Ein Spielstand zählt als „Team“, sobald jemals mehr als ein Spieler darin war.
- **Veröffentlichung:** Für das echte Spiel wird ein **neues Spiel** (Experience) im Konto des Nutzers angelegt, mit zwei Places (Lobby, Runde). Der Place „12132026_1“ bleibt Testplatz. Gamepasses und Products werden dort angelegt, und ihre IDs kommen in die Konfig.
- **Gruppengröße und Tempo (entschieden: leichte Bremse):** Das Ziel bleibt 1.000.000. Jeder Spieler wischt an seinem eigenen Platz, aber das Gruppeneinkommen wird gedämpft: zu zweit ca. 1,6×, zu dritt ca. 2,1×, zu viert ca. 2,5× so schnell wie solo. Die Wohnung dauert zu viert also gut 30–40 Minuten statt 1–1,5 h. Die genauen Faktoren stehen in der globalen Config und werden mit der Stoppuhr getestet.

## 10c. Entscheidungen nach dem ersten Spieltest (Nutzer, 2026-12-13)

- **Frei laufen, Wischen auf der Matte:** Der Spieler läuft frei durch die Halle. Betritt er die Fußmatte seines Platzes, zoomt die Kamera auf den Teppich und das Wischen startet (am Handy verschwindet der Lauf-Joystick). „Aufstehen“-Button oder Weglaufen beendet es.
- **Wand-Shop wie bei der Gattung üblich:** Werkzeuge hängen an der Wand, Roboter stehen auf einem Podest, jeweils mit Preisschild. Hingehen und „Kaufen“ (ProximityPrompt, PC-Taste E). Das nächste bezahlbare Teil leuchtet. Upgrades (Breite, Auszahlung, Menge, Roboter-Tempo usw.) bleiben ein Fenster über einen HUD-Button, weil man sie oft kauft.
- **Werkzeug in der Hand:** Beim Wischen schwebt das aktuelle Werkzeug unter Finger/Maus, ein Ring zeigt die Putzfläche.
- **Account:** Das Spiel läuft auf dem verifizierten Account 10580142461 (Place 95250976097809), damit EditableImage erlaubt ist. Der alte Place „Teppich-Test“ bleibt Testplatz.

## 10d. Entscheidungen nach dem Zeittest im Vorbild-Spiel (Nutzer, 2026-12-14)

- **Messung im Vorbild (erste 15 min):** etwas Neues alle 1–3 min (Werkzeug, Upgrade-Paket, Sturm ab min 5, Such-Quest min 6–11, Maulwürfe min 13); Fortschritt 0,1 % / 0,5 % / 2 % nach 5 / 10 / 15 min. Unsere Simulation (`tools/balance_sim.py`): 0 % / 0,06 % / 3,5 % – Gesamttempo passt, Dichte nicht.
- **Reihenfolge:** zuerst das Wischen „saftig“ machen (Flecken zum Wegplatzen, Sound, Schaum/Dreck-Effekte, starker Fertig-Moment, goldener Teppich) – das Wischen ist die Kernhandlung der ganzen Stunde und fühlt sich bisher schwächer an als das Hämmern im Vorbild.
- **Inhalt wie das Vorbild aufgebaut:** **4 Werkzeuge + 5 Maschinen/Helfer** (Team-Helfer), getragen von einem **Upgrade-Baum**: ein Zentrum „Verbesserungen“, je Werkzeug/Maschine/Spieler ein Knoten, der einen eigenen Ast mit vielen kleinen Stufen öffnet (z. B. Breite 1–4, Tempo 1–3, Wert 1–4, Glück, Kombination, Laufgeschwindigkeit). Gesperrte Knoten erscheinen als „?“ und werden nacheinander sichtbar – so entsteht alle 1–2 Minuten etwas Neues. Eigener Look, keine Kopie der Vorbild-Grafik.

- **Putzen in Schritten (ersetzt die Map-2-Zeile in §6):** Wohnung = **2 Schritte**: (1) Schaum per Klick auf den Eimer – der Teppich wird auf einmal eingeschäumt, (2) Schaum + Dreck wegwischen (wie bisher, Werkzeug in der Hand). Ohne Schaum kein Wischen. Hotel = **3 Schritte**: Schaum, wegwischen, dann mit dem **Hochdruckreiniger** absprühen, bis er glänzt (neue Mechanik von Map 2). Der Schaum-Schritt bekommt eigene Upgrades im Baum (z. B. schnellerer Eimer, später Auto-Schaum).
- **Saftiges Wischen (nächster Bau-Block):** Flecken in der Dreck-Schicht, die beim vollständigen Wegwischen mit Glitzer + „Pling“ ploppen; Schaum- und Dreckpartikel an der Bürste; starker Fertig-Moment (Münz-Explosion, kurzes Kamerawackeln, Einroll-Animation). Sounds: einfache aus dem Roblox Creator Store, alles was dort nicht gut ist und alle besonderen Sounds über ElevenLabs.

## 10e. Neuer Putz-Ablauf nach Analyse zweier Teppich-Spiele (Nutzer, 2026-12-14)

Ersetzt die Schritt-Regel der Wohnung aus §10d und die Fun-Test-Modi (Klopfen/Sprühen). Grundlage: `docs/research/2026-12-14-teppich-spiele-analyse.md`.

- **Handarbeit = Premium-Putzen, Maschinen = Masse.** Ein Teppich von Hand ist ein kurzes, befriedigendes Ritual mit mehreren Schritten und bringt viel; die Million schaffen Roboter und Maschinen.
- **Ablauf pro Teppich (Wohnung):** Ausrollen → (1) **Sprühen** (gedrückt halten, Wasserstrahl, Dreck wird nass) → (2) **Schrubben** (gekauftes Werkzeug, Dreck wird zu Schaum) → (3) **Abziehen** (Abzieher, Schaum weg, das Muster knallt raus) → Aufrollen, Münzen, Teppich fliegt auf den Haufen. Jeder Schritt hat eigenes Werkzeug in der Hand, eigene Bewegung, eigenen Sound, eigenes Bild.
- **Dauer:** Start (Zahnbürste, keine Upgrades) ≈ 10 s pro Teppich inklusive Ausrollen/Aufrollen, bestes Werkzeug ≈ 5–6 s.
- **Anzeige:** Schritt-Leiste oben mit 3 Symbolen, große „% sauber“-Zahl, 3 Sterne. Schritte 1 und 2 sind bei 80 % / 75 % automatisch fertig (Rest füllt sich mit kurzem Blitz). In Schritt 3 erscheint ab 90 % „Aufrollen“; bei 99 % rollt er automatisch auf.
- **Sterne:** 90 % = 1 Stern (×1 Geld), 95 % = 2 Sterne (×1,5), 99 % = 3 Sterne (×2). Jede Sternschwelle macht „Ding“ mit steigender Tonhöhe.
- **Verpasste Stellen:** In Schritt 3 erscheinen ab 85 % nach kurzer Pause orange Ringe auf den schmutzigsten Stellen.
- **Später (nicht in diesem Bau-Block):** eigene Upgrade-Äste pro Schritt im Upgrade-Baum, Maschinen übernehmen einzelne Schritte, Events (Goldene Stunde, Schaum-Sturm), Form-Teppiche, Hotel-Neuheit (z. B. Extraktor).

## 10f. Echtes Putzen statt Ausmalen (Nutzer, 2026-12-14, ersetzt Kamera/Cursor/Schritte aus §10c und §10e)

Nach dem ersten Spieltest von §10e: „immer noch einfach nur Ausmalen“. Vorbild ist das Gameplay-Video des Nutzers (Bilder: `docs/references/gameplay/`). Am wichtigsten: **Teppich-Physik und Putzen, bei dem sich Material verhält** – nicht eine Fläche einfärben.

- **Steuerung (Ego-Perspektive wie im Vorbild-Video, Nutzer 2026-12-15):** Kein Wisch-Modus von oben. Am eigenen Teppich schaltet die Kamera auf **Ego-Perspektive** in Augenhöhe, der eigene Körper ist ausgeblendet; mit WASD läuft der Spieler über und um den Teppich (normales Tempo). Der **Mauszeiger ist in der Bildmitte gesperrt**: Gezielt wird mit dem Blick, der Arbeitspunkt liegt dort, wo die Bildmitte auf den Teppich trifft (Reichweite begrenzt). Linke Maustaste gedrückt halten = arbeiten. **Alt** gibt den Mauszeiger für UI frei und sperrt ihn wieder (Hinweis „Alt: Mauszeiger“ unten rechts); **E** rollt den fertigen Teppich auf. Das Werkzeug ist ein View-Model: Spritzpistole (Schlauch, Shampoo) und Bürsten-Stiel kommen von unten rechts, der Abzieher-Stiel von unten Mitte; der Kopf liegt auf dem Teppich am Arbeitspunkt, die Abzieher-Lippe quer zur Blickrichtung. Der grüne Schlauch führt vom Stutzen der Pistole nach hinten aus dem Bild zur Schlauchtrommel. Weg vom Teppich gilt wieder die normale Kamera. Handy: Ego-Perspektive mit Wischen zum Umschauen, Halten = arbeiten, Joystick = laufen.
- **Teppich ist ein Objekt:** groß (12 × 9 Studs), unregelmäßige Form, Dicke mit Florkante, als verformbares 3D-Netz. Er **rollt sich wirklich aus und auf** (das Netz biegt sich um die Rolle), gibt unter der Maschine leicht nach und zittert, wenn der Wasserstrahl trifft.
- **Dreck hat Menge statt Ein/Aus:** jede Stelle hat Dreckmenge, Härte (verkrustete Flecken) und Nässe. Ein Durchgang nimmt nur einen Teil weg, die Stelle wird allmählich heller. Trockener Dreck lässt sich kaum schrubben; Wasser läuft etwas in die Nachbarschaft.
- **Alles in 3D (Zusage an den Nutzer):** Der Dreck ist eine **echte 3D-Kruste** mit Höhe (dicke Stellen stehen sichtbar ab und schrumpfen beim Schrubben), dazu lose 3D-Dreckbrocken, die der Wasserstrahl wegschleudert. Teppich mit Dicke/Florkante, Schaum als 3D-Batzen.
- **Muster unter dem Dreck erkennbar** (wie im Video): dünner Schmutzfilm lässt das Teppichmuster durchscheinen, nur dicke Krusten decken es ganz ab. Texturen: `assets/carpet/carpet_clean.png` (sauber), `assets/carpet/dirt_crust.png` (Dreck).
- **Vier Schritte wie im Vorbild:**
  1. **Schlauch:** echter Wasserstrahl, macht nass (dunkel, glänzend), spült losen Dreck an.
  2. **Shampoo:** Schaumkanone legt **3D-Schaumbatzen** ab.
  3. **Bürste (Bodenmaschine):** löst Dreck nur dort, wo nass + Schaum ist, schlägt den Schaum auf (Batzen wachsen, werden dreckig-grau) und zieht **Kreis-Muster**. Meist braucht es zwei Durchgänge.
  4. **Abzieher:** Gerade Lippe am langen Stiel. Was sie überfährt, sammelt sich als **wachsende Schaumwelle** vor der Lippe; die Welle muss **über den Rand** geschoben werden (fällt runter, läuft in den Bodenabfluss). Loslassen mitten auf dem Teppich lässt einen Schaumhaufen liegen. Darunter kommt der **knallbunte** saubere Teppich raus – nur wo genug geschrubbt wurde, sonst bleibt Restdreck sichtbar.
- **Sauber-%, Sterne, Aufrollen, verpasste Stellen** bleiben wie §10e (Sterne aus dem End-Sauber-%).
- **Shop-Werkzeuge werden Schrubb-Maschinen:** Schrubber am Stiel → kleine Bodenmaschine → große Rotationsmaschine → Doppelscheibe → Industrie-Maschine (größer, mehr Dreck pro Durchgang). Später: bessere Schläuche, breitere Abzieher.
- **Vorgehen:** erst ein **spielbarer Prototyp mit einem Teppich**, den der Nutzer anspielt; erst danach Wirtschaft, Maschinen-Modelle und Feinschliff.

## 10g. Fertige erste Version (Nutzer, 2026-12-21, ersetzt Lobby, Gruppen und Map 2 für den Release)

- **Umfang:** eine Map (Opas Wäscherei mit Schrottplatz), keine Lobby, man startet direkt im Spiel. Place: „Teppich v3“ (103673474541187).
- **Zielgruppe:** kleine Kinder; ersetzt die Angabe „Jugendliche“ aus §2.
- **Story:** Opas alte Wäscherei, 19 Aufgaben (`Config/Story.luau`), am Ende liegt unter dem Berg Omas Hochzeitsteppich.
- **Lauf pro Spieler:** Jeder hat eigenes Geld, eigene Maschinen und einen eigenen Spielstand (`PlayerData.luau`), nicht mehr die Gruppe. Maximal 4 Spieler pro Server (4 Waschplätze).
- **Maschinen:** Saugroboter, Waschmaschine, Schaum-Drohne, Gabelstapler, Mega-Kran.
- **Danach:** Neuer Berg mit +50 % Geld, dauerhafte Glitzer-Verbesserungen, tägliche Missionen, Events (Staubmäuse, Goldene Minute, Schaum-Party).
- **Robux:** Shop und Kauf-Logik sind fertig, aber unsichtbar, solange die IDs in `Config/Extras.luau` auf 0 stehen.
- **Tempo:** ein perfekter Spieler braucht rund 48 Minuten (`Pacing_Test`), Kinder deutlich länger.

## 10h. Anfangsfilm, Tutorial und Oma-Story (Nutzer, 2026-12-22, ersetzt Intro und Tutorial aus §10g)

Vom Nutzer als Drehbuch freigegeben („Ja, genau so bauen“). Vorbilder: *Hammer Million Nails* (44 s, Ich-Perspektive, kein Dialog), *Thirsty Grandpa* (23 s, Opa redet in die Kamera), *Peel Potatoes* (49 s, Berg wird ausgekippt).

- **Warum:** Kinder sollen in einer halben Minute verstehen, warum sie eine Million Teppiche putzen, auch wenn sie noch nicht lesen können. Das alte Intro erzählte alles nur im Text.
- **Film „Der verschwundene Hochzeitsteppich“, ca. 34 s, jederzeit überspringbar, nur beim ersten Mal:**
  1. Opa hält Omas roten Hochzeitsteppich hoch, kein Berg weit und breit.
  2. Ein Laster kippt ab, daraus wird eine Teppich-Lawine, ein Zähler rattert bis 1.000.000, der rote Teppich ist weg.
  3. Oma fragt nach dem Teppich, Opa steckt bis zur Mütze im Berg: „Äääh … gleich fertig!“
  4. Opa flüstert in die Kamera: „Psst! Ich brauche mein Enkelkind!“
  5. Ab hier Ich-Perspektive: mit dem Roller durchs Dorf, das Tor geht auf, Titel. Als Vorschau fährt Robi neben uns her, der Gabelstapler kreuzt vor dem Berg, die Drohne fliegt über uns weg, der Mega-Kran dreht sich. Oma winkt.
  6. Opa gibt die Zahnbürste, die Kamera steht genau auf dem Startblick.
- **Stimme:** lustiges Gebrabbel mit Untertiteln, keine echte Sprachausgabe.
- **Oma lebt** und darf nichts merken (Dauergag in den Aufgaben). Der Spieler ist das Enkelkind. Im Finale hat Oma es längst gewusst, beide tanzen auf dem Teppich, und die Wäscherei gehört dem Spieler.
- **Tutorial nur beim ersten Teppich:** holen, auslegen, putzen, verkaufen. Ein Satz, ein Pfeil, beim Putzen macht ein bewegtes Bild die Bewegung vor. Liegt das Ziel hinter dem Spieler, zeigt ein rundes Schild am Bildrand, wohin man sich drehen muss. Der erste Teppich ist nicht leichter als die anderen.
- **Knöpfe nach und nach:** am Anfang nur Geld und Ziel. Verbesserungen ab Aufgabe 2, Laden ab 3, Sammlung ab 4, Missionen ab 5, Glitzer-Laden ab 6 (`Story.unlocks`). Nur auf den neuesten Knopf zeigt ein Pfeil, am PC mit der Taste („Drück Q“).
- **Ansätze:** (a) nur Ich-Perspektive, (b) Opa redet in die Kamera, (c) Mischung. Gewählt: (c), weil die Oma-Geschichte Bilder von außen braucht und der Übergang ins Spiel aus der Ich-Perspektive ohne Schnitt klappt.
- **Entscheidungen des Bauenden:** Der Film läuft nur auf dem eigenen Gerät (Freunde können weiterspielen). Szenen liegen auf den Taktgrenzen der Filmmusik. Alle Texte und Zeiten stehen in `Config/Film.luau`, Figuren und Requisiten in `ReplicatedStorage.FilmModels` (`tools/map/Film.luau`). Die Gesichter lächeln, erschrecken oder schimpfen passend zur Stimmung der Aufnahme (`World/Puppet.luau`), auch in den normalen Dialogen.
- **Testen im Studio:** Workspace-Attribut `FilmStart` = Sekunde, bei der Film oder Finale beginnen (99 = kein Film, negativ = Vorlauf für eine Aufnahme). Vor dem Speichern löschen.

## 10i. Sounds, Musik und Stimmen (Nutzer, 2026-12-22)

- **Auftrag:** Sounds und Effekte mit ElevenLabs machen, das Abo endet am 23.12.2026. Deshalb liegen alle Takes dauerhaft im Repo (`assets/sfx/takes`).
- **Aufbau:** `Wipe/Sfx.luau` spielt alles (einmal, Schleife, an einem Ort, Maschinen-Summen, Stimme, Musik). `World/Sounds.client.luau` reagiert auf Käufe, Verkäufe, Aufgaben, Events, seltene Teppiche und Zeitaufträge. Werkzeuge, Knöpfe und Maschinen spielen ihre Klänge selbst.
- **Musik:** sechs ruhige Stücke im Wechsel, eigene Stücke für Staubmäuse, Goldene Minute, Schaum-Party und Zeitauftrag. Vorrang: Film und Finale > Zeitauftrag > Event > ruhige Musik. Wenn jemand spricht, wird die Musik leiser.
- **Stimmen:** Gebrabbel mit Stimmungen (z. B. hello, laugh, whisper) für Opa, Oma, Bürgermeisterin und Reporter. Opas Stimme ist etwas höher gestimmt, weil sie sonst für kleine Kinder zu tief wirkt.
- **Auswahl der Takes:** nach Messwerten und einer Hörprobe durch ein KI-Modell, nicht durch einen Menschen. Der Nutzer sollte einmal alles anhören.

## 10j. Umbau für Jugendliche (Nutzer, 2026-12-22, ersetzt Zielgruppe aus §10g und das Gebrabbel aus §10h und §10i)

- **Zielgruppe:** Jugendliche. Keine Gesichter auf Geräten und Teppichen, keine Babywörter, trockener Humor.
- **Ton:** keine Stimmen, nur Untertitel, Soundeffekte und Musik.
- **Look:** Abendlicht, dunkler Boden, dunkle kantige Menüs (Farben und Schrift stehen in Hud/Ui.luau).
- **Combo:** Wer innerhalb von 60 Sekunden den nächsten Teppich verkauft, bekommt 10 % mehr, höchstens x1,4. Mehr macht den Lauf im Pacing_Test kürzer als 40 Minuten.
- **Bestzeit:** schnellster Teppich mit 3 Sternen, in der Spielerliste. Eine weltweite Liste gibt es noch nicht.
- **Neon-Teppich:** 0,2 % Chance, 100x Geld, alle anderen auf dem Server bekommen eine Meldung.

## 10k. Mitarbeiter und neue Musik (Nutzer, 2026-12-22)

- **Mitarbeiter:** kaufbar im Shop und am Stand „Team“ (höchstens 6). Sie bringen Teppiche vom Berg zur Waschmaschine und zu den Saugrobotern, holen die sauberen ab und verkaufen sie an der Theke. Ohne sie stehen diese Maschinen still. Ein Mitarbeiter versorgt am Anfang 2 Maschinen, die Waschmaschine zuerst (Economy.fed).
- **Unverändert:** Drohne, Gabelstapler und Kran holen ihre Teppiche selbst. Einen Teppich von Hand in die Waschmaschine legen geht weiter.
- **Film:** keine Maschinen mehr.
- **Musik:** Hip-Hop-Beat im Film, fünf ruhige Songs (Lo-Fi, House, Jazz-Hop, Synthwave, Trap) im Spiel. Das Finale behält den Walzer.

## 11. Bewusst dem Bauenden überlassen
- Genaue Preise, Kurven und der konkrete Zeitplan pro Map (Leitplanken: erstes Upgrade < 30 s, alle 3–5 Min etwas Neues, Map-Dauern aus Abschnitt 6).
- Robux-Preise (Orientierung an der Gattung: 29–699).
- Anzahl und Namen von Werkzeugen, Helfern und Teppich-Sorten pro Map.
- Map-Layouts, Lobby-Layout, Haufen-Stufen.
- Aufteilung des Codes in Module.
