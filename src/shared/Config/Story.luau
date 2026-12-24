--!strict
-- Story: Opa's old carpet laundry. A fixed chain of quests; each one has the lines Opa (or a guest) says when it starts.
-- metric: a counter of the player (counted from the quest's start) or a state of the run (absolute):
--   counters: sold, gold, stars3, upgrades, finds, express
--   (while a quest for gold, finds or express runs, every carpet is one: nobody waits for luck)
--   states:   carpets (run total), tool (index in Map1.tools), helper:<id> (owned count), carry (carpets at once)
-- money / gems: reward on completion. stage: decorations of Workspace.StoryStages that appear when the quest is done.
-- The opening film (Config/Film) tells why: Grandma's wedding carpet is lost under the mountain, the player is the
-- grandchild who helps Grandpa to find it, and Grandma must not notice. That is the running gag of these lines.
-- mood: the face the speaker makes (Puppet), nil = unchanged
export type Speaker = "Opa" | "Oma" | "Bürgermeisterin" | "Reporter Rudi"
export type Line = { who: Speaker, text: string, mood: string? }
export type Quest = {
	id: string,
	title: string,
	metric: string,
	target: number,
	money: number,
	gems: number,
	stage: number?,
	lines: { Line },
}

local function opa(text: string, mood: string?): Line
	return { who = "Opa", text = text, mood = mood }
end
local function oma(text: string, mood: string?): Line
	return { who = "Oma", text = text, mood = mood }
end

local quests: { Quest } = {
	{
		id = "firstCarpet", title = "Putze deinen ersten Teppich", metric = "sold", target = 1, money = 0, gems = 5,
		lines = {}, -- the film and the four tutorial steps (World/Guide) lead through it
	},
	{
		id = "firstUpgrade", title = "Kauf deine erste Verbesserung", metric = "upgrades", target = 1, money = 5, gems = 5,
		lines = { opa("Sauber. Ich bin fast beeindruckt.", "cheer"), opa("Steck das Geld ins Werkzeug. Rechts, auf Verbessern.", "sly") },
	},
	{
		id = "deckBrush", title = "Hol dir den Schrubber", metric = "tool", target = 2, money = 10, gems = 5,
		lines = { opa("Eine Handbürste mit Klebeband. Das war nur für den Notfall.", "laugh"), opa("Geh an die Werkbank neben der Waschmaschine. Da gibt es ein richtiges Set.") },
	},
	{
		id = "robot", title = "Kauf einen Saugroboter", metric = "helper:vacuumRobot", target = 1, money = 25, gems = 10, stage = 1,
		lines = { opa("Der Schrubber schafft mehrere auf einmal. Schon besser."), opa("Jetzt lass andere arbeiten: Bei den Maschinen steht ein Saugroboter.") },
	},
	{
		id = "worker", title = "Stell einen Mitarbeiter ein", metric = "helper:worker", target = 1, money = 25, gems = 10,
		lines = { opa("Der Roboter steht nur rum. Ohne Teppich keine Arbeit."), opa("Stell jemanden ein. Der bringt die Teppiche hin und verkauft sie danach.", "sly") },
	},
	{
		id = "gold", title = "Putze einen goldenen Teppich", metric = "gold", target = 1, money = 60, gems = 10,
		lines = { opa("Er schleppt, der Roboter putzt, du kassierst. So geht Chef."), opa("Moment. Im Berg glänzt was. Der nächste Teppich ist aus Gold.", "ask") },
	},
	{
		id = "finds", title = "Finde 3 Fundstücke", metric = "finds", target = 3, money = 100, gems = 15,
		lines = { opa("Gold. So einen hatte ich seit 40 Jahren nicht mehr.", "cheer"), opa("Unter dem Dreck liegt noch mehr. Falls was Peinliches dabei ist: nicht meins.", "sly") },
	},
	{
		id = "washer", title = "Repariere die Waschmaschine", metric = "helper:washer", target = 1, money = 150, gems = 15, stage = 2,
		lines = { opa("Die große Waschmaschine. Seit Jahren kaputt.", "sad"), opa("Reparier sie. Deine Leute bringen ihr dann die Teppiche.") },
	},
	{
		id = "hundred", title = "Schaffe 500 Teppiche", metric = "carpets", target = 500, money = 150, gems = 10,
		lines = {
			opa("Läuft. Und das Schild leuchtet auch wieder."),
			oma("Warum hängen im Hof plötzlich Lichterketten?", "suspicious"),
			opa("Deko. Einfach … Deko.", "nervous"),
		},
	},
	{
		id = "powerBrush", title = "Hol dir die Akku-Bürste", metric = "tool", target = 3, money = 400, gems = 15, stage = 3,
		lines = { opa("500 Teppiche. Okay, du kannst das wirklich.", "proud"), opa("Zeit für die Akku-Bürste. Die Werkbank hat eine.") },
	},
	{
		id = "stars", title = "Putze 2 Teppiche mit 3 Sternen", metric = "stars3", target = 2, money = 250, gems = 15,
		lines = { opa("Mit der Akku-Bürste gibt es keine Ausreden mehr.", "sly"), opa("Jetzt gründlich: 3 Sterne heißt kein Fleck. Nirgends.") },
	},
	{
		id = "carry", title = "Trag 2 Teppiche auf einmal", metric = "carry", target = 2, money = 500, gems = 15,
		lines = { opa("Du rennst für jeden Teppich einzeln. Mir tut schon vom Zusehen der Rücken weh.", "laugh"), opa("Verbessere deine Tragkraft. Dann schaffst du zwei auf einmal.", "sly") },
	},
	{
		id = "drone", title = "Kauf eine Drohne", metric = "helper:drone", target = 1, money = 1500, gems = 20,
		lines = { opa("Zwei auf einmal. Geht doch.", "proud"), opa("Der Nachbar verkauft seine Drohne. Er sagt, sie fliegt. Meistens.") },
	},
	{
		id = "express", title = "Schaffe 2 Eilaufträge", metric = "express", target = 2, money = 800, gems = 15,
		lines = { opa("Wir haben jetzt Kundschaft. Und die hat es eilig.", "gasp"), opa("Sauber, bevor die Uhr abläuft: Dann zahlen sie doppelt.", "hurry") },
	},
	{
		id = "washer2", title = "Kauf eine zweite Waschmaschine", metric = "helper:washer", target = 2, money = 2000, gems = 20,
		lines = { opa("Eine Waschmaschine ist ein Anfang. Zwei sind eine Firma.", "proud"), opa("Hinten in der Halle ist noch Platz. Und denk dran: Ohne Nachschub steht jede Maschine.") },
	},
	{
		id = "polisher", title = "Hol dir die Poliermaschine", metric = "tool", target = 4, money = 8000, gems = 25,
		lines = {
			opa("Zwei Waschmaschinen. Die Nachbarn gucken schon.", "sly"),
			opa("Zeit für die Poliermaschine. Die macht richtig Fläche."),
		},
	},
	{
		id = "forklift", title = "Kauf einen Gabelstapler", metric = "helper:forklift", target = 1, money = 20_000, gems = 30,
		lines = { opa("Der Berg schrumpft. Siehst du das?", "happy"), opa("Ein Gabelstapler holt ganze Stapel. Mehr Futter für die Maschinen.") },
	},
	{
		id = "tenThousand", title = "Schaffe 10.000 Teppiche", metric = "carpets", target = 10_000, money = 4000, gems = 25, stage = 4,
		lines = {
			oma("Was fliegt da über mein Dach?", "surprise"),
			opa("Ein Vogel. Ein sehr … eckiger Vogel.", "nervous"),
			opa("Das war knapp. Weiter: 10.000 Teppiche.", "relieved"),
		},
	},
	{
		id = "townhall", title = "Verkaufe 10 saubere Teppiche", metric = "sold", target = 10, money = 12_000, gems = 20,
		lines = {
			{ who = "Bürgermeisterin", text = "Ich bin die Bürgermeisterin. Das ganze Dorf redet nur noch über euch.", mood = "hello" },
			{ who = "Bürgermeisterin", text = "Im Rathaus liegen übrigens auch noch Teppiche. Viele.", mood = "warm" },
			opa("Zehn Stück fürs Rathaus. Von Hand geputzt, bitte.", "hurry"),
		},
	},
	{
		id = "washer3", title = "Kauf die dritte Waschmaschine", metric = "helper:washer", target = 3, money = 60_000, gems = 30,
		lines = { opa("Zehn Stück fürs Rathaus. Die haben sogar Danke gesagt.", "surprise"), opa("Für die dritte Waschmaschine ist noch genau eine Ecke frei.", "sly") },
	},
	{
		id = "rideOn", title = "Hol dir die Aufsitzmaschine", metric = "tool", target = 5, money = 100_000, gems = 40,
		lines = {
			opa("Die Poliermaschine ist gut. Aber man muss dabei stehen.", "ask"),
			opa("Putzen im Sitzen. Darauf habe ich 40 Jahre gewartet.", "proud"),
		},
	},
	{
		id = "gold2", title = "Putze 2 goldene Teppiche", metric = "gold", target = 2, money = 150_000, gems = 25,
		lines = { opa("Im Berg glänzt es schon wieder.", "gasp"), opa("Zwei Stück. Vorsicht, die sind teuer.", "hurry") },
	},
	{
		id = "crane", title = "Repariere den Mega-Kran", metric = "helper:crane", target = 1, money = 200_000, gems = 50,
		lines = { opa("Siehst du den Kran? Seit 1994 kaputt. Also fast neu."), opa("Er kostet 2,5 Millionen. Omas Teppich ist es wert.") },
	},
	{
		id = "hundredThousand", title = "Schaffe 100.000 Teppiche", metric = "carpets", target = 100_000, money = 50_000, gems = 40, stage = 5,
		lines = {
			oma("Ihr zwei plant doch was.", "suspicious"),
			opa("Wir? Niemals. Wir räumen nur auf.", "nervous"),
			opa("100.000 Teppiche. Das hat noch keiner geschafft.", "proud"),
		},
	},
	{
		id = "quarter", title = "Schaffe 250.000 Teppiche", metric = "carpets", target = 250_000, money = 300_000, gems = 40,
		lines = {
			{ who = "Reporter Rudi", text = "Wir sind live! Hinter mir ein Berg. Davor jemand mit einem Eimer.", mood = "hello" },
			opa("Fernsehen. Na toll. Jetzt merkt sie es bestimmt.", "nervous"),
		},
	},
	{
		id = "cranes", title = "Kauf einen zweiten Kran", metric = "helper:crane", target = 2, money = 400_000, gems = 40,
		lines = {
			oma("Ihr riecht beide nach Shampoo.", "suspicious"),
			opa("Ein Kran ist gut. Zwei Kräne sind Angeberei. Kauf ihn.", "sly"),
		},
	},
	{
		id = "half", title = "Schaffe 500.000 Teppiche", metric = "carpets", target = 500_000, money = 500_000, gems = 50,
		lines = { opa("Der Berg wird kleiner. Oder ich wachse noch.", "cheer"), opa("Moment. Da oben steckt was Rotes drin. Siehst du das auch?", "dreamy") },
	},
	{
		id = "handmade", title = "Verkaufe 12 saubere Teppiche", metric = "sold", target = 12, money = 500_000, gems = 40,
		lines = { opa("Halbzeit. Die Maschinen laufen von allein.", "cheer"), opa("Aber wir putzen trotzdem mit. Zwölf Stück, von Hand.", "sly") },
	},
	{
		id = "threeQuarters", title = "Schaffe 750.000 Teppiche", metric = "carpets", target = 750_000, money = 500_000, gems = 50,
		lines = { opa("Ich sehe den Hofboden. Den hatte ich schon vergessen.", "dreamy"), opa("Omas Teppich kann nicht mehr weit sein.") },
	},
	{
		id = "million", title = "Schaffe 1.000.000 Teppiche", metric = "carpets", target = 1_000_000, money = 0, gems = 150, stage = 6,
		lines = { opa("Fast geschafft. Kleines Problem: Der Hochzeitstag ist morgen.", "nervous"), opa("Also alles weg. Der Teppich muss ganz unten liegen!", "hurry") },
	},
}

return {
	quests = quests,
	-- model: where the speaker stands in the world (workspace or StoryStages), for the portrait; color: of the name tag
	speakers = {
		Opa = { model = "Opa", color = "red" },
		Oma = { model = "Oma", color = "pink" },
		["Bürgermeisterin"] = { model = "Buergermeisterin", color = "purple" },
		["Reporter Rudi"] = { model = "Reporter", color = "yellow" },
	} :: { [string]: { model: string, color: string } },
	-- the menu appears bit by bit: each part of the HUD shows up when the quest with this number starts
	unlocks = { upgrades = 2, gems = 2, shop = 3, collection = 4, missions = 5, gem = 6 } :: { [string]: number },
	eventsFrom = 6, -- the golden minute starts for players who have reached this quest
}
