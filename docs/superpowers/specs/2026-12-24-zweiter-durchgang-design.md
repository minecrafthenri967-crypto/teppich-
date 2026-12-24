# Umbau nach dem zweiten Durchspielen

Stand: 2026-12-25, **freigegeben und gebaut** (Robux-Angebote nach Wunsch des Nutzers ausgetauscht). Entwürfe: Figma „Teppich UI“ (https://www.figma.com/design/PpZ86nHWae0NiS1YtzwBSS), Bilder in `docs/references/ui/entwurf_2026-12-24/`.

## Warum
Der Nutzer fand beim zweiten Durchspielen: Oberfläche zu bunt und kindlich, Fortschritt zu langsam, Teppich in der Hand unsichtbar, Seife ruckelig. Dazu soll das Spiel Robux verdienen, ohne Spieler zu vertreiben.

## Vom Nutzer entschieden
1. Alle Menüs und Anzeigen neu, weniger Farbe, nichts für Babys.
2. Schneller auf allen Wegen, ein Durchgang dauert etwa 60 Minuten.
3. Fortschritt in Prozent vom ganzen Berg, bis 10 % mit Nachkommastellen.
4. Combo steigt beim Putzen ohne Pause und macht schneller und reicher.
5. Starke Robux-Vorteile, alles bleibt ohne Robux schaffbar.
6. Neue Werkzeuge nur an der Werkbank neben dem Teppichreiniger. Das Shop-Menü wird zum Robux-Shop.
7. Fast der ganze Teppich muss sauber sein, nur letzte Kleckse dürfen fehlen.

## Aussehen
- Farben: Fenster 16181D, Karte 20232A, erhöht 2C303A, Text F4F1EA, leiser Text A3A9B6, eine Akzentfarbe FFC23D (Kaufen, Fortschritt, Combo). Rot nur für Warnungen.
- Schrift: Oswald für Überschriften und Zahlen, Montserrat für Text. Beide gibt es in Roblox. Kein schwarzer Rand um jeden Text, keine Noppen, keine Strahlenkränze.
- Werkzeuge und Maschinen als echte 3D-Modelle (ViewportFrame) statt Sticker. Menüknöpfe als einfache Liniensymbole.
- Bewegung bleibt: Knöpfe wachsen und sinken, Zahlen zählen hoch, Geld fliegt. Ohne sie wirkte die frühere dunkle Oberfläche leblos.
- Gilt auch für Verbessern, Missionen, Sammlung, Diamanten, Schilder in der Halle, Hinweise, Aufgabenkarte und Untertitel.
- Handy: eigene Anordnung mit größeren Karten zum Scrollen. Kleinster Text mindestens 12 Punkt auf einem Bildschirm von 640 x 360.

## Verhalten
- **Ladebildschirm:** erscheint sofort (ReplicatedFirst), zeigt echten Fortschritt in Prozent und einen Tipp, wartet auf Bilder, Modelle und Töne. Nach höchstens 20 Sekunden geht es trotzdem weiter.
- **Film:** Omas Gedankenblase zeigt dasselbe Teppichmodell wie Opas Hand.
- **Tragen:** Rollen liegen gut sichtbar unten im Bild vor dem Spieler, schmutzig und nach dem Aufrollen sauber. Die anderen Spieler sehen sie weiter am Körper.
- **Eimer:** Solange man drückt, läuft ein durchgehender Strahl, der dem Zielpunkt folgt. Keine Pausen zwischen Güssen.
- **Fertig:** Jeder Schritt endet bei 95 %. Der letzte Schritt bietet Aufrollen ab 95 % an und rollt bei 99 % selbst auf. Übrige Flecken werden ab 85 % markiert.
- **Combo:** steigt von x1 bis x5, solange immer neue Fläche geputzt wird. Je Stufe über x1 gibt es 15 % mehr Tempo und Geld (x3 = 30 %). 1,5 Sekunden ohne neue Fläche: eine Stufe verloren. Beim Tragen, Ablegen und Verkaufen steht sie still. Die bisherige Verkaufs-Combo entfällt. Der Server begrenzt den gemeldeten Wert.
- **Prozent:** unter 1 % drei Nachkommastellen, 1 bis 10 % zwei, ab 10 % ganze Zahlen. Der erste Teppich zählt so viel, dass die Anzeige sich sichtbar bewegt (mindestens 0,001 %).
- **Tempo:** größere und stärkere Werkzeuge, mehr Teppiche pro Putzen, passende Preise. Ziel: etwa 15 Sekunden Putzen für den ersten Teppich eines normalen Spielers, 60 Minuten für den ganzen Berg.
- **Werkbank:** Taste E an der Werkbank neben dem Teppichreiniger öffnet das Fenster. Die große Werkzeugwand bleibt als Ausstellung ohne Kauf. Der Server prüft beim Kauf die Nähe.
- **Maschinen:** Kauf an den Podesten in der Halle, wie heute schon möglich.
- **Musik an/aus** ist aus dem Shop in das Menü Missionen gezogen, weil der Shop nur noch Robux enthält.

## Robux-Angebote (angelegt am 2026-12-25, IDs in `Config/Extras.luau`)
| Angebot | Art | Robux |
|---|---|---|
| Fliegender Teppich: schweben, 1,6x so schnell, für alle sichtbar | für immer | 349 |
| Goldenes Werkzeug: Gold, goldener Schaum, 25 % größer | für immer | 299 |
| Schaumkanone: ein Schuss seift alles ein | für immer | 399 |
| Teppich-Kanone: verkauft vom Waschplatz aus | für immer | 249 |
| Auto-Putzer: ein Teppich alle 20 Sekunden, solange der Platz frei ist | für immer | 499 |
| 2x Geld | für immer | 399 |
| Starterpaket: mindestens $2.500, 100 Diamanten, 30 Min. doppeltes Geld | einmal pro Spieler | 99 |
| Teppich-Regen: Geld und Teppiche für den ganzen Server | mehrfach | 79 |
| Neon-Teppich: der nächste ist garantiert Neon | mehrfach | 49 |
| 50 / 300 Diamanten | mehrfach | 49 / 199 |

- Regeln: echte Preise aus dem MarketplaceService, keine falschen Rabatte oder Countdowns, kein Kauffenster beim Putzen, keine Zufallskäufe.
- Der Shop-Knopf erscheint erst nach dem ersten verkauften Teppich.
- Käufe gehen nie verloren: Gutschrift und Kaufnummer werden zusammen gespeichert.
- Ein gekaufter Neon-Teppich gilt erst beim Verkauf als verbraucht, er geht also nicht verloren.

## Wege, die geprüft wurden
1. **Ui.luau umbauen, Fenster einzeln neu zeichnen (gewählt).** Alle Menüs laufen schon über diese Datei, Bewegung und Töne bleiben.
2. Figma automatisch in Roblox umwandeln. Verworfen: erzeugt starre Fenster, die auf Handys nicht passen.
3. Nur Farben tauschen. Verworfen: bleibt derselbe Aufbau und wirkt weiter kindlich.

## Reihenfolge
1. Spielgefühl: Tragen, Eimer, 95 %, Combo, Film
2. Tempo und Prozent, geprüft mit Pacing_Test
3. Neue Oberfläche und Ladebildschirm
4. Werkbank und Robux-Shop

Nach jedem Teil in Studio testen, am Ende auf Handygröße.

## Nicht dabei
Neue Karten, neue Maschinen, exklusive Robux-Werkzeuge, Abos, Werbung.
