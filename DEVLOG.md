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

### 2026-12-21 – Grafik-Umbau: Teppichberg, Putz-Animationen, 3D-Modelle, neue UI
- Start: 2026-12-21T21:34:25+01:00
- Ende: 2026-12-21T22:10:38+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Alles, was vor dem Map-Umbau schon da war, an den Cartoon-Stil anpassen: Teppichberg, Putz-Animationen, alte 3D-Modelle; dazu die komplette UI neu planen und bauen.
- Ergebnis: Neue Blender-Modelle (Berg, 40 Teppiche, Werkzeuge, Robi; assets/blender/toon) hochgeladen und mit tools/map/Toon.luau eingebaut; Halle, Waschmaschine und Hof auf glatten Cartoon-Look umgestellt; Putzen neu dargestellt mit Matsch, Schaum und Schaumwelle (CarpetView, Splat, ToolRig, StepFx); UI komplett neu (Ui, Hud, Windows, StepHud, QuestCard, Dialogue, ShopView, PromptView); Reichweite der Teppich-Abgabe vergrößert, Galerie-Teppiche richtig herum. Unit-Tests 90/90 (danach nur noch Client-Optik und Map-Positionen geändert), am PC und in der iPhone-Simulation in Studio getestet, Place v3 gespeichert (Version 22).
- Status: fertig
- Offen: Studio-API-Zugriff einschalten und Speichern testen, maximale Spielerzahl auf 4 stellen, Mehrspieler und echtes Handy testen, Code committen (nur DEVLOG.md ist committet)

### 2026-12-22 – Tutorial-Agent eingerichtet
- Start: 2026-12-22T12:31:01.0851560+01:00
- Ende: 2026-12-22T12:33:57.2562820+01:00
- Agent und Modell: Codex / gpt-6.3-astra
- Aufgabe: Einen eigenen Sub-Agenten nur für das Tutorial und die Anfangsanimation einrichten. Der Nutzer möchte ihm selbst Anweisungen geben.
- Ergebnis: Den separaten Chat „Tutorial & Anfangsanimation“ angelegt und verlinkt. Der Agent hat seine Bereitschaft bestätigt. Für diese Aufgabe wurde nur DEVLOG.md geändert.
- Status: fertig
- Offen: nichts

### 2026-12-22 – Teppich v3 optisch überarbeitet
- Start: 2026-12-21T22:13:34.6939111+01:00
- Ende: 2026-12-22T12:58:25.2397819+01:00
- Agent und Modell: Codex / gpt-6.3-astra
- Aufgabe: Hof, Halle, Dorf und Spielablauf im kräftigen Roblox-Look mit Noppen aufwerten, Laufwege erhalten und die Darstellung für PC und Handy verbessern.
- Ergebnis: In tools/map/{Blocks,Village,Courtyard,Workshop,Finish}.luau die Umgebung, Beleuchtung, Galerie und Stoffoberflächen für den Berg und alle 40 Teppiche überarbeitet. In src/round/client/{Carpet/CarpetFlow,Carpet/CarpetView,Carpet/ToolRig,Wipe/StepFx,World/WorldView,World/PromptView.client,Hud/Hud,Hud/Ui,Hud/Windows,Hud/StepHud,Washer.client}.luau und src/round/server/Round.server.luau Reinigung, Aufrollen, Abholpunkt, Waschmaschine, Helfer, Menüs und Touch-Bedienung korrigiert. 90 von 90 Unit-Tests bestanden, danach letzte Darstellungsänderungen. Reinigung bis Verkauf auf Desktop und im iPhone-Simulator geprüft. Alle 40 Modelle und 40 Farbbilder geladen. Rojo-Build erfolgreich, 17 Skripte mit Studio abgeglichen, keine neuen Hindernisse durch die Dekoration. In Roblox Studio als Version 29 gespeichert, unveröffentlicht.
- Status: fertig
- Offen: Bildrate auf echten Mobilgeräten und Mehrspielerbetrieb prüfen. Einzelne Assetwarnungen in Studio nachverfolgen. Dauerhaftes Speichern von Spielerdaten war wegen deaktiviertem API-Zugriff im Studiotest nicht prüfbar.

### 2026-12-22 – Sounds, Musik und Stimmen aus ElevenLabs, Version 29 geprüft und repariert
- Start: 2026-12-22T13:11:43+01:00
- Ende: 2026-12-22T14:24:16+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Die von Codex überarbeitete Version 29 prüfen und restliche Fehler beheben. Dazu alle Sounds und Effekte mit ElevenLabs machen, weil das Abo am 23.12. ausläuft.
- Ergebnis: 250 Takes erzeugt und gesichert (assets/sfx/takes), 87 Klänge ausgewählt, gebaut (tools/sfx/build_sounds.py) und zu Roblox hochgeladen (assets/sfx/ids.json): Knöpfe, Putzen, Verkauf, Aufgaben, Events, Maschinen, Umgebung, Film, 12 Musikstücke und Gebrabbel für Opa, Oma, Bürgermeisterin und Reporter. Eingebaut mit Wipe/Sfx.luau, World/Sounds.client.luau, Config/Global.luau und Config/Voices.luau, dazu StepFx, CarpetView, CarpetFlow, WorldView, Washer.client, Ui, Windows. Behoben: Verkauf geht jetzt an jeder Stelle der Theke (PayoutStand, PayoutPrompts), gesperrte Knöpfe schließen das Fenster nicht mehr, F startet keinen Zeitauftrag, während Opa redet, Seife ist rosa statt grün, nasse Flecken sind klare Pfützen, große Geldbeträge sind kürzer (Format). Map: Wäscheleine mit echten Teppichen, Brunnen, TV-Wagen, Wimpel, Blockbäume, Gras und Blumen (tools/map). 96 von 96 Unit-Tests grün, kompletter Durchlauf mit Tonprotokoll am PC in Studio, als Version 38 gespeichert, nicht veröffentlicht.
- Status: teilweise
- Offen: Die Klänge hat noch kein Mensch angehört (Auswahl nach Messwerten und KI-Hörprobe). Gemeinsamer Schlusstest mit dem Tutorial-Agenten am PC und in der iPhone-Simulation, danach neu speichern. Mehrspieler und echtes Handy testen, Studio-API-Zugriff einschalten, Spielerzahl auf 4 stellen. Code ist noch nicht committet.

### 2026-12-22 – Klingelton für den Anfangsfilm
- Start: 2026-12-22T14:24:46+01:00
- Ende: 2026-12-22T14:27:29+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Der Tutorial-Agent brauchte für die Szene, in der Opa sein Enkelkind anruft, den Klang eines lustigen alten Handys.
- Ergebnis: phoneRing mit ElevenLabs erzeugt (4 Takes in assets/sfx/takes), etwas tiefer gestimmt, hochgeladen und in src/shared/Config/Global.luau, assets/sfx/ids.json und tools/sfx/build_sounds.py eingetragen. Lädt in Studio.
- Status: fertig
- Offen: Im Film noch nicht angehört. Der Place ist seit Version 38 nicht neu gespeichert, das kommt nach dem gemeinsamen Schlusstest.

### 2026-12-22 – Anfangsfilm, Tutorial und Oma-Story gebaut
- Start: 2026-12-22T12:34:17+01:00
- Ende: 2026-12-22T14:52:54+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Das Spiel und das alte Tutorial ansehen, sich an beliebten Spielen wie „Hammer Million Nails“ orientieren und einen kleinen Anfangsfilm mit Story und ein gutes Tutorial bauen. Der Nutzer hat 8 Fragen beantwortet und das Drehbuch freigegeben.
- Ergebnis: Film „Der verschwundene Hochzeitsteppich“ (34 s, 8 Szenen, überspringbar, Untertitel und Gebrabbel) in World/Film.luau, World/FilmIntro.luau und Config/Film.luau. Neues Finale mit Walzer in World/FilmFinale.luau. Figuren spielen und haben Gesichter (World/Puppet.luau), Oma ist neu (tools/map/Figures.luau, tools/map/Film.luau). Tutorial mit 4 Schritten, großem Pfeil, Umdreh-Schild und vorgemachter Handbewegung (World/Guide.client.luau, World/HandHint.luau). Menüknöpfe erscheinen einer nach dem anderen (Hud/Hud.luau, Config/Story.luau). Oma-Dauergag in den Aufgaben, StoryView, Dialogue, StepHud und QuestCard angepasst, tools/map/Hall.luau (Bühnenteppich), neue Tests in Story_Test.luau, Spec §10h und Bauplan. Behoben: Das alte Intro hing vorher und nachher je 5 Sekunden, und man konnte im Film weglaufen. In Studio getestet: PC, iPhone 13 quer und hochkant, Überspringen, Neustart der Figur im Film, wiederkehrender Spieler, erster Teppich bis zum ersten Kauf, Finale und neuer Berg. 96 von 96 Unit-Tests grün. Place als Version 45 gespeichert, nicht veröffentlicht. Videos: C:/Users/Henri/Videos/Teppich v3.
- Status: fertig
- Offen: Ton im Film einmal selbst anhören. Echtes Handy, Controller und mehrere Spieler testen. Ob der Film nur beim ersten Besuch kommt, erst mit eingeschaltetem Speichern prüfbar. Gemeinsamer Schlusstest durch den Haupt-Agenten läuft. Code ist noch nicht committet.

### 2026-12-22 – Gemeinsamer Schlusstest: Film, Tutorial, Sounds und Finale
- Start: 2026-12-22T14:51:04+01:00
- Ende: 2026-12-22T14:55:03+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Film, Tutorial und Finale des Tutorial-Agenten zusammen mit den neuen Sounds und der Map prüfen.
- Ergebnis: In Studio am PC komplett durchgespielt: Film (34 s), alle vier Tutorial-Schritte, ein Teppich mit allen Putzschritten, Verkauf, Finale, „Neuer Berg!“. Alle erwarteten Klänge starten laut Tonprotokoll an der richtigen Stelle, auch der neue Lastwagen-Klang beim neuen Berg. iPhone-Simulation quer und hochkant: Anzeige, Laden und Halle passen, 60 Bilder pro Sekunde (auf dem PC simuliert). Keine Skriptfehler. Nichts geändert, Place ist Version 45 ohne offene Änderungen. Korrektur zum Eintrag „Klingelton für den Anfangsfilm“: phoneRing ist danach gegen eine andere, ungestimmte Aufnahme getauscht worden.
- Status: fertig
- Offen: Klänge und Film mit Ton vom Nutzer anhören lassen. Speichern (und damit „Film nur beim ersten Mal“) ist ungetestet, solange der Studio-API-Zugriff aus ist. Mehrspieler, Controller und echtes Handy testen, Spielerzahl auf 4 stellen. Code ist noch nicht committet.

### 2026-12-22 – Deutsche Reserve-Aufnahmen und GitHub-Prüfung
- Start: 2026-12-22T15:57:11+01:00
- Ende: 2026-12-22T19:07:32+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Alle Sätze als Reserve in echtem Deutsch mit ElevenLabs aufnehmen und den Code auf GitHub hochladen.
- Ergebnis: 19 deutsche Aufnahmen (Opa, Oma, Bürgermeisterin, Reporter) erzeugt und in assets/sfx/takes gesichert. Der Code wurde nicht hochgeladen: Das GitHub-Repository ist öffentlich, das wusste der Nutzer bei seiner Zusage nicht.
- Status: teilweise
- Offen: Nutzer entscheidet, ob das Repository privat wird oder öffentlich bleibt. Die Aufnahmen sind nicht in einzelne Sätze geschnitten und nicht angehört.

### 2026-12-22 – Konzept: Spiel für Jugendliche statt Kleinkinder
- Start: 2026-12-22T19:04:20+01:00
- Ende: 2026-12-22T19:07:32+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Das Gebrabbel ersetzen (Deutsch und Englisch oder nur Untertitel) und überlegen, wie das Spiel weniger nach Kleinkind aussieht, z. B. ohne Augen auf Geräten.
- Ergebnis: Texte, Film, Figuren, Geräte und Teppiche durchgesehen, neuen Look in Teppich v3 kurz ausprobiert und wieder zurückgesetzt (nicht gespeichert), Vergleichsbild und Vorschlag für Ton, Look, Stimme und Spielreize erstellt. Am Spiel wurde nichts geändert.
- Status: teilweise
- Offen: Zustimmung des Nutzers, danach Umbau. Neue Stimmen vor dem Abo-Ende am 23.12. aufnehmen; ElevenLabs hatte am Abend eine Störung.

### 2026-12-22 – Umbau für Jugendliche, Stimmen entfernt
- Start: 2026-12-22T19:10:23+01:00
- Ende: 2026-12-22T19:36:09+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Alle Stimmen entfernen, nur Untertitel und Soundeffekte behalten. Dazu den vorgeschlagenen Umbau für Jugendliche bauen.
- Ergebnis: Gebrabbel komplett entfernt (Sfx, Dialogue, Film, Config/Voices gelöscht, build_sounds.py). Augen an Saugroboter, Drohne, Gabelstapler, Lastwagen und Schrubber entfernt, 13 Teppiche neu gezeichnet, neue Modelle und Bilder hochgeladen (assets/blender/toon). Abendlicht, dunkler Hof und dunkle Halle, Blumen, Ballons und Wimpel weg (tools/map). Menüs dunkel und kantig (Hud/Ui, Windows, Hud). Alle Story- und Filmtexte neu, „Glitzer“ heißt „Diamanten“. Neu: Combo, Bestzeit in der Spielerliste, Neon-Teppich (Extras, Round.server, Progress, PlayerData). Unit-Tests 99/99, am PC Film, Finale, Menüs, Verkauf und Combo geprüft, iPhone-Simulation quer und hochkant. Place als Version 50 gespeichert.
- Status: fertig
- Offen: Neon-Meldung an andere Spieler, Mehrspieler und echtes Handy sind nicht getestet. Weltweite Bestenliste und englische Texte fehlen. Studio-API-Zugriff einschalten, Spielerzahl auf 4 stellen. Code ist noch nicht committet, weil das GitHub-Repository öffentlich ist.

### 2026-12-22 – Mitarbeiter, neue Musik, Film ohne Maschinen
- Start: 2026-12-22T19:45:54+01:00
- Ende: 2026-12-22T19:59:51+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Drohne und Gabelstapler aus dem Anfangsfilm nehmen, die Hintergrundmusik ersetzen und Mitarbeiter einbauen, die Teppiche zu Waschmaschine und Saugrobotern bringen, abholen und verkaufen.
- Ergebnis: Film ohne Maschinen (FilmIntro). Mitarbeiter als kaufbarer Helfer mit eigener Aufgabe und Stand „Team“ (Map1, Economy, RunState, Story, Texts, Windows, tools/map/Hall, Figures, Workshop), sichtbare Laufwege, Rollen und Verkauf in World/Crew.luau; Roboter und Waschmaschine stehen ohne Teppiche still. 11 Songs mit ElevenLabs erzeugt, 6 hochgeladen (Film und 5 Hintergrund-Songs), Global und build_sounds.py angepasst. Unit-Tests 101/101, am PC Film, Laufwege, Verkauf, volles Team (54 Bilder pro Sekunde) und neuer Berg geprüft. Place als neue Version gespeichert.
- Status: fertig
- Offen: Die Songs hat noch kein Mensch angehört. Vier eigene Event-Songs liegen bereit, Roblox nimmt erst ab 2027-01-13 wieder Audio an; bis dahin nutzen die Events die neuen Songs mit. Echtes Handy und Mehrspieler nicht getestet. Code ist noch nicht committet, weil das GitHub-Repository öffentlich ist.

### 2026-12-22 – Feinschliff für Teppich v3
- Start: 2026-12-22T20:17:47.2738501+01:00
- Ende: 2026-12-22T20:33:06.5043333+01:00
- Agent und Modell: Codex / gpt-6.2-sol
- Aufgabe: Teppich v3 im vorhandenen Roblox-Stil vom Einstieg bis zum Finale überarbeiten. Werkzeuge, Deko, Hochdruckreiniger, den Kran und die Enthüllung des Teppichbergs priorisieren und Übergaben kurz halten.
- Ergebnis: tools/map/{Figures,Finish,Polish}.luau überarbeiten die Werkzeugmodelle, Garage und Hofdetails, Farbpalette und Kran. WorldView.luau animiert Ausleger und Hubseil getrennt, FilmIntro.luau räumt die Sicht auf den Berg frei und inszeniert die Enthüllung, Crew.luau vereinfacht Übergaben und Aufgabenverteilung. CarpetFlow, CarpetView, ToolRig, StepFx und Global verbinden einen sichtbaren Rundstrahl mit schnellerem Auswaschen, matterem Dreck und gerichtetem Spritzwasser. 101/101 Unit-Tests, Rojo-Build, PC-Reinigung bis Verkauf, Intro und Finale, iPhone-17-Pro-Ansicht und vollständiger Kranzyklus geprüft. Bei Stichproben blieb die Klaue über dem Berg, am Stand verschwand die Rolle aus der Hand des Mitarbeiters. Studio-Version 56 gespeichert.
- Status: fertig
- Offen: Leistung auf echtem Handy, Mehrspieler und dauerhafte Datenspeicherung in Roblox bleiben ungeprüft. Studio-API-Zugriff war deaktiviert. Version 56 ist unveröffentlicht.

### 2026-12-23 – Anfangsfilm: Zahnbürste und Teppichberg logisch erzählt
- Start: 2026-12-23T14:07:40+01:00
- Ende: 2026-12-23T14:18:23+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Die Geschichte mit der Zahnbürste und die Szene, in der die Teppiche ausgeschüttet werden, ergeben keinen Sinn und sollen überarbeitet werden.
- Ergebnis: FilmIntro.luau: Laster kippt auf Omas Teppich und Opas Werkzeugtisch, vier weitere Laster schütten dazu, der Berg wächst aus liegenbleibenden Teppichen bis zur Million, Opa rennt davor weg. Die Zahnbürste war als einziges Werkzeug noch im Bad. Film.luau (Musik kann später einsetzen), Config/Film.luau und Config/Story.luau (neue Texte, Film jetzt 35,7 Sekunden). Filmlicht gedimmt. 101/101 Unit-Tests, Film am PC aufgenommen und angesehen, Überspringen mitten in der Szene geprüft. Studio-Version 59 gespeichert.
- Status: fertig
- Offen: Hochformat und echtes Handy mit den neuen Szenen nicht geprüft, Ton nicht angehört. Version 59 ist unveröffentlicht. Code ist weiter nicht committet, weil das GitHub-Repository öffentlich ist.

### 2026-12-23 – Weniger Deko in Hof und Halle
- Start: 2026-12-23T14:18:43+01:00
- Ende: 2026-12-23T14:21:52+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Es ist zu viel Deko da, alles wirkt zu voll. Aufräumen.
- Ergebnis: Rund 1.200 von 6.100 Objekten entfernt: Gras, Steine, Pfützen, 14 von 16 Pflanzkästen, Autowracks, Reifen, Fässer, Paletten, alte Waschmaschinen, Bodenmarkierungen, Blumenbeete, zwei der vier Lichterketten, Lampen und Lüftungsgitter an der Hallenfront, Streifen an den Waschplätzen. Der Stapel sauberer Teppiche steht jetzt neben dem Weg statt darauf. Geändert im Place und in tools/map/{Yard,Courtyard,Hall,Workshop,Polish}.luau, dazu FilmIntro.luau (nicht mehr nötige Baum-Ausblendung entfernt). 101/101 Unit-Tests, Film ab der Teppichlawine und Spielstart am PC angesehen. Place gespeichert.
- Status: fertig
- Offen: Dorfstraße vor dem Tor ist unverändert. Die geänderten Bauskripte wurden nicht neu ausgeführt, der Place wurde direkt angepasst. Place ist unveröffentlicht.

### 2026-12-23 – Neue Werkzeug-Sets statt Zahnbürste
- Start: 2026-12-23T14:29:06+01:00
- Ende: 2026-12-23T14:57:55+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Werkzeuge komplett überarbeiten, weil sie und die Zahnbürste keinen Sinn ergeben. Vorher drei Fragen stellen.
- Ergebnis: Antworten des Nutzers: Zahnbürste ganz raus, echte Profi-Geräte, ein Kauf verbessert alle vier Schritte. Neu: Alte Handbürste, Schrubber, Akku-Bürste, Poliermaschine, Aufsitzmaschine, jeweils mit eigener Wasserpistole, Seifeneimer und Abzieher (tools/map/Tools.luau, ReplicatedStorage.CleanSets). Beim Schrubben ist jetzt das gekaufte Gerät in der Hand statt immer derselben Scheibe (ToolRig). Seife, Abzieherbreite und Mindestzeit pro Teppich werden mit jedem Set besser (Map1, Types, Economy, RunState, CarpetSim, CarpetFlow, CarpetView). Shop-Wand, Symbole (neues Icon-Blatt hochgeladen), Texte, Story und Film angepasst. 101/101 Unit-Tests. Am PC ganze Teppiche mit Handbürste und Aufsitzmaschine geputzt, einer davon verkauft, Poliermaschine bis zum Abziehen, Schrubber und Akku-Bürste beim Schrubben angesehen, Film und Shop geprüft. Studio-Version 62 gespeichert.
- Status: fertig
- Offen: Echtes Handy und Mehrspieler nicht geprüft. Alle Schrubbgeräte nutzen noch denselben Ton. Version 62 ist unveröffentlicht. Code ist weiter nicht committet, weil das GitHub-Repository öffentlich ist.

### 2026-12-23 – Kompletter Spieltest, Bugs behoben, Fundstücke
- Start: 2026-12-23T14:59:18+01:00
- Ende: 2026-12-23T15:14:23+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Das ganze Spiel auf Bugs testen, den Spielspaß beurteilen und wo nötig verbessern.
- Ergebnis: Bugs behoben: Nach dem Finale konnte man am neuen Berg keinen Teppich nehmen, wenn noch einer am Waschplatz lag (CarpetFlow); Mitarbeiter liefen durch Gabelstapler (WorldView, Crew); im Hochformat lag das Werkzeug außerhalb des Bildes (ToolRig); zwei von drei Tagesmissionen verlangten immer dasselbe (Extras). Neu: 12 Fundstücke unter dem Dreck mit Geld, Diamanten, Opas Kommentar und Platz in der Sammlung (Config/Finds, Progress, PlayerData, Round.server, Net, CarpetSim, StepFx, StoryView, Windows, icons.py, neues Icon-Blatt); nach der Story zeigt die Karte das nächste Ziel (QuestCard); jedes Schrubbgerät klingt anders hoch (StepFx). 104/104 Unit-Tests. Am PC geprüft: Putzen bis Verkauf, alle Menüs, Maschinen, Staubmäuse, Goldene Minute, Zeitauftrag starten, Waschmaschine, Tod beim Tragen, Finale, neuer Berg. iPhone-Simulator quer und hochkant angesehen.
- Status: fertig
- Offen: Mehrspieler, echtes Handy und dauerhaftes Speichern in Roblox nicht geprüft. Der Ton wurde nicht angehört. Place ist unveröffentlicht. Code ist weiter nicht committet, weil das GitHub-Repository öffentlich ist.

### 2026-12-23 – Balance, Spielzeit und ständig etwas Neues
- Start: 2026-12-23T15:30:17+01:00
- Ende: 2026-12-23T15:41:55+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Das Spiel ausbalancieren, die Spielzeit machbar machen und dafür sorgen, dass alle paar Minuten oder Sekunden etwas passiert.
- Ergebnis: Spieler-Simulation mit den echten Spielmodulen (src/tests/Pacing.luau, Pacing_Test). Spielzeit laut Simulation: Profi 38, normal 47, langsam 63 Minuten; längste Pause ohne etwas Neues 2,0 / 2,0 / 2,4 Minuten über je 15 Durchläufe. Preise und Verdienste neu (Map1), seltene Teppiche bringen 3x/8x/25x statt 5x/25x/100x, Combo hält 90 statt 60 Sekunden, Ereignisse alle 95 statt 200 Sekunden und ab Aufgabe 4 (Extras, Story). Neu: 9 zusätzliche Aufgaben und neue Reihenfolge, Eilaufträge, Pakete vom Himmel, Ereignis „Ladung verloren“, Belohnung alle 100.000 Teppiche (Surprises.luau, Progress, RunState, Round.server, Net, StoryView, Sounds, Hud). 108/108 Unit-Tests. Am PC geprüft: Eilauftrag bis Verkauf, Paket, Ladung verloren, Meilenstein. Place als Version gespeichert.
- Status: fertig
- Offen: Die Zeiten pro Teppich in der Simulation sind Annahmen, mit echten Spielern noch nicht gemessen. Handy-Ansicht der neuen Elemente, Mehrspieler und dauerhaftes Speichern nicht geprüft. Place ist unveröffentlicht. Code ist weiter nicht committet, weil das GitHub-Repository öffentlich ist.

### 2026-12-23 – Neue Oberfläche und Effekte im Simulator-Stil
- Start: 2026-12-23T15:51:46+01:00
- Ende: 2026-12-23T16:10:29+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Die komplette Oberfläche und alle Effekte überarbeiten, mit viel mehr Dopamin, so wie andere Roblox-Spiele.
- Ergebnis: Neuer Baukasten Hud/Ui.luau (kräftige Verläufe, Noppen, dicke schwarze Ränder, neue Schrift, Glanz, Knöpfe mit Feder und Funken) und neues Hud/Juice.luau (Münzflug in die Geldbörse, hochzählende Zahlen, Konfettikanonen, Lichtstrahlen, Randblitz, Kamera-Ruck). 48 Symbole neu als glänzende Sticker, vier Bildblätter und fünf Partikelbilder hochgeladen. Umgebaut: HUD, Putzanzeige, alle fünf Menüs, Aufgabenkarte, Großansagen (mit Warteschlange), Verkauf, Dialoge, Tasten-Hinweise, Preisschilder, Tutorial, Finale-Fenster. Putzeffekte stärker: Wasserstrahl, Schlamm, Funkeln, Schockring, Sternenregen. Shop schließt sich bei neuem Werkzeug oder neuer Maschine. Dateien: src/round/client/{Hud,World,Wipe,Carpet}, assets/blender/toon/icons.py und asset_ids.md. Place als Version 70 gespeichert. Geprüft: 108 von 108 Tests, 60 Bilder pro Sekunde am PC auch bei vollem Konfetti, PC sowie Handy quer und hochkant.
- Status: fertig
- Offen: Auf einem echten Handy testen (Bildrate, Lesbarkeit), Lautstärke der vielen kleinen Töne anhören, Mehrspieler.

### 2026-12-23 – Brunnen entfernt
- Start: 2026-12-23T21:34:55+01:00
- Ende: 2026-12-23T21:56:29+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Der Brunnen im Hof ist unnötig und soll weg.
- Ergebnis: Brunnen mit Wasserstrahlen aus Stufe 4 der Geschichte gelöscht, sein Wasserrauschen entfernt und den Satz der Bürgermeisterin angepasst, die Bürgermeisterin bleibt. Geändert: tools/map/Hall.luau, tools/map/Courtyard.luau, src/round/client/World/Sounds.client.luau, src/shared/Config/Story.luau, src/shared/Config/Global.luau; dieselben Änderungen direkt in Studio eingetragen. Tests außerhalb des Spiels: 104 von 105 bestanden, der eine Fehler kommt daher, dass das Modul nur auf einem laufenden Server startet.
- Status: teilweise
- Offen: Place speichern und kurz im Spiel ansehen, sobald der laufende Spieltest des Nutzers beendet ist.

### 2026-12-23 – Großer Umbau nach dem ersten Durchspielen
- Start: 2026-12-23T22:09:41+01:00
- Ende: 2026-12-23T22:43:35+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Alle Punkte des Nutzers nach seinem ersten kompletten Durchgang umsetzen (mehr tragen, eigene Upgrades je Gerät, kleinere Werkzeuge, weniger Ereignisse, Einrollen, Zeitauftrag weg, Berg, Kollision, Waschmaschinen und Kräne, Sammlung, Tanz), vorher Fragen stellen.
- Ergebnis: Transport-Kette (Mitarbeiter, Drohne, Stapler, Kran bringen; Waschmaschine und Saugroboter putzen und verdienen) mit Anzeige im Menü; 4 bis 5 eigene Upgrades je Maschine, dazu Lauftempo, Tragkraft und Verhandeln für den Spieler und je eins pro Werkzeug; bis zu 6 Teppiche als Stapel tragen, nacheinander putzen, zusammen verkaufen; Seife wird jetzt gezielt gekippt, Seife, Bürste und Abzieher voll ausgebaut 2,5- bis 3-mal kleiner; Einrollen in 0,4 Sekunden in der echten Teppichform; nur noch Goldene Minute alle 8 Minuten und seltenere Eilaufträge, weniger Blitze, Töne und Überschriften; Zeitauftrag, Mäuse, Pakete, verlorene Ladung und Vollgas entfernt; Berg schrumpft gleichmäßiger; keine Kollision mit Personen; 3 sichtbare Waschmaschinen und 2 Kräne; Sammlung nur noch im Menü; Finale mit Walzer und Party. Durchgang laut Simulation 68, 86 und 105 Minuten (schnell, normal, langsam). Neue Dateien: src/shared/CarpetRoll.luau, src/round/client/World/Dance.luau, tools/map/Machines.luau; geändert vor allem Map1, Global, Extras, Story, Economy, RunState, Round, Progress, CarpetSim, CarpetFlow, CarpetView, Crew, WorldView, Washer, Windows, Hud und die Tests. 109 von 109 Tests bestanden. Place gespeichert als Version 78 (damit ist auch der Brunnen gespeichert entfernt).
- Status: fertig
- Offen: Mit echten Spielern die Spielzeit prüfen, auf einem echten Handy und zu mehreren testen, Lautstärke anhören.

### 2026-12-24 – Spiel gründlich verbessert mit Subagenten
- Start: 2026-12-23T22:57:33+01:00
- Ende: 2026-12-24T16:19:23+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Das Spiel selbstständig so gut wie möglich machen, während der Nutzer weg ist, und dabei Subagenten benutzen.
- Ergebnis: Automatischer Testspieler in echter Geschwindigkeit, Test mit zwei Spielern, fünf Prüfungen durch Subagenten (Server, Client, Spielspaß, Handy-Leistung, Gegenlesen). Neu: Omas roter Hochzeitsteppich steckt ab 250.000 sichtbar im Berg und ist der letzte Teppich, den man von Hand putzt, danach kommt das Finale; jeder neue Berg hat eine eigene Tageszeit (Abend, Morgen, Nacht); Geld für die Zeit, in der man weg war; Sammlung gibt dauerhaft etwas mehr Geld; Bonus für gemeinsames Verkaufen; Goldene Minute zählt beim Verkaufen; Aufgaben für die zweite und dritte Waschmaschine; bessere Witze und klarere Upgrade-Namen. Behoben: Wer nach dem Finale neu reinkam, hing fest; Spielstand konnte beim Verlassen oder schnellen Wiederkommen verloren gehen; Einseifen blieb beim Dauerdrücken hängen; Aufrollen ging aus der Ferne; Controller konnte nicht putzen; Combo und Uhr lagen unter Roblox' Spielerliste. Weniger Rechenarbeit für Handys (Putz-Simulation, Schatten, Datenpakete). Neue Dateien: src/round/client/World/Mood.luau, assets/blender/toon/wedding_rug.py. 113 von 113 Tests bestanden. Durchgang laut Simulation 68, 83 und 105 Minuten. Place gespeichert. Zwischen 00:00 und 15:28 Uhr unterbrochen (Nutzungslimit).
- Status: fertig
- Offen: Auf einem echten Handy testen, echtes Speichern testen (geht in Studio nicht), Lautstärke anhören.

### 2026-12-24 – Release-Stand geprüft
- Start: 2026-12-24T16:26:22.1882045+01:00
- Ende: 2026-12-24T16:27:08.5192311+01:00
- Agent und Modell: Codex / gpt-6.2-sol
- Aufgabe: Den aktuellen Stand von Teppich v3 prüfen und die verbleibenden Schritte für den Release benennen.
- Ergebnis: Studio-Verbindung wieder verfügbar. Intro-, Story- und Serverstände stichprobenartig abgeglichen. In Studio vier Reinigungsstationen bei einem Limit von 60 Spielern bestätigt. Speicher-, Geräte- und Freigabeprüfung eingeordnet. Nur DEVLOG.md geändert.
- Status: fertig
- Offen: Spielerlimit prüfen und anpassen, echter Beitritt und Speichern, Smartphone, Controller und Audio, freigegebene Assets und Creator-Dashboard-Einstellungen prüfen.

### 2026-12-24 – Fragen nach dem zweiten Durchspielen
- Start: 2026-12-24T23:25:05+01:00
- Ende: 2026-12-24T23:26:10+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Neue Wünsche nach dem zweiten Durchspielen verstehen (Ladebildschirm, Teppich in der Hand, Eimer, UI, Werkbank, Robux-Shop, Combo, Tempo, Prozent) und fünf Fragen dazu stellen.
- Ergebnis: Betroffene Stellen im Code gelesen, verlinktes Skill-Repo angesehen (nicht installiert), Verständnis zusammengefasst und fünf Fragen gestellt. Am Spiel nichts geändert, nur DEVLOG.md.
- Status: teilweise
- Offen: Antworten des Nutzers, danach Entwurf und Umsetzung.

### 2026-12-24 – Neuer UI-Entwurf in Figma
- Start: 2026-12-24T23:30:16+01:00
- Ende: 2026-12-24T23:40:55+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Antworten auf die fünf Fragen in einen Plan umsetzen und Figma für eine ruhigere, erwachsenere Oberfläche ausprobieren.
- Ergebnis: Figma-Datei „Teppich UI“ mit vier Entwürfen (Putzen, Werkbank, Robux-Shop, Ladebildschirm) aus echten Spielbildern und 3D-Modellen. Bilder in docs/references/ui/entwurf_2026-12-24, Plan in docs/superpowers/specs/2026-12-24-zweiter-durchgang-design.md. In Studio bestätigt, dass man getragene Teppiche nicht sieht. Am Spiel nichts geändert oder gespeichert.
- Status: teilweise
- Offen: Freigabe von Look, Plan und Robux-Preisen, danach Umsetzung.

### 2026-12-24 – Ideen für Robux-Angebote
- Start: 2026-12-24T23:42:43+01:00
- Ende: 2026-12-24T23:43:00+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Dem Nutzer gefällt der neue Look, aber nicht die Robux-Angebote. Neue Ideen zum Verkaufen liefern.
- Ergebnis: Kauf-Code und Roblox-Regeln zu Zufallskäufen und Abos geprüft, Ideenliste mit Preisvorschlägen und Empfehlung gegeben. Am Spiel nichts geändert, nur DEVLOG.md.
- Status: fertig
- Offen: Auswahl des Nutzers, danach Plan und Shop-Entwurf anpassen.

### 2026-12-25 – Umbau nach dem zweiten Durchspielen gebaut
- Start: 2026-12-24T23:44:27+01:00
- Ende: 2026-12-25T00:10:49+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Freigegebenen Entwurf mit den ausgewählten Robux-Angeboten umsetzen und den Code danach ausliefern.
- Ergebnis: Neue ruhige Oberfläche (Hud/Ui, Windows, StepHud, Hud, QuestCard), Ladebildschirm (src/first), Combo beim Putzen, durchgehender Seifenstrahl, 95 % je Schritt, getragene Teppiche sichtbar, Fortschritt in Prozent, ein Hochzeitsteppich im ganzen Film, Werkzeuge nur an der Werkbank, Robux-Shop mit 6 Pässen und 5 Produkten (bei Roblox angelegt) samt Fliegendem Teppich, Goldwerkzeug, Schaum- und Teppich-Kanone, Auto-Putzer, Teppich-Regen und Neon-Teppich. Durchgang laut Simulation 45, 61 und 81 Minuten. 118 von 118 Tests grün, in Studio am PC und in der Handy-Simulation angesehen. Teppich v3 als Version 95 gespeichert, Code auf phase1-kern-loop gepusht.
- Status: fertig
- Offen: Veröffentlichen durch den Nutzer in Studio, echter Kauf- und Speichertest, Serverlimit 60 bei 4 Waschplätzen, Bilder für die Pässe, Test auf einem echten Handy und zu mehreren.

### 2026-12-25 – Alle Robux-Angebote getestet
- Start: 2026-12-25T00:25:12+01:00
- Ende: 2026-12-25T15:09:37+01:00
- Agent und Modell: Claude Code / claude-opus-5-6
- Aufgabe: Alle 11 Dinge, die man mit Robux kaufen kann, ausführlich testen (Wirkung, Aussehen, Kaufablauf, Sonderfälle).
- Ergebnis: 6 Pässe und 5 Produkte in Studio geprüft, dazu ein Test mit zwei Spielern und 118/118 Unit-Tests. Behoben: Starterpaket war doppelt kaufbar, Pässe fehlten nach einem Roblox-Aussetzer beim Beitritt, Geld-Angebote waren am Ende des Bergs wertlos kaufbar, Neon-Teppich leuchtete nicht, Testkäufe blockierten in Studio weitere Käufe. Geändert: src/round/server/Purchases.luau, src/round/client/Hud/Windows.luau, src/round/client/World/OfferModels.luau, src/shared/CarpetRoll.luau. Place Teppich v3 gespeichert (Version 102). Die Zeit enthält eine lange Pause (PC im Standby, Neustart).
- Status: fertig
- Offen: Code-Änderungen sind noch nicht committet; Place veröffentlichen (nur der Nutzer); Speichern nach echtem Kauf, Pass-Kauf durch einen anderen Spieler und echtes Handy ungetestet; Preise von Neon-Teppich, 50 Diamanten und Teppich-Regen passen nicht gut zusammen.
