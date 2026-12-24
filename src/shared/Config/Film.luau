--!strict
-- Film: words and timing of the opening film and the finale; what the scenes show is in client/World/FilmIntro and
-- FilmFinale (one entry there per id). seconds: length of a scene. at: when a line starts, counted from its scene; its
-- subtitle stays until the next line or the end of the scene. The intro's cuts sit on the bar lines of the music
-- (Global.sounds.musicFilm), so changing one length moves all later cuts off the beat.
local Story = require(script.Parent.Story)

export type Cue = { at: number, who: Story.Speaker, mood: string, text: string }
export type Scene = { id: string, seconds: number, lines: { Cue } }

local function opa(at: number, mood: string, text: string): Cue
	return { at = at, who = "Opa", mood = mood, text = text }
end
local function oma(at: number, mood: string, text: string): Cue
	return { at = at, who = "Oma", mood = mood, text = text }
end

return {
	title = "1.000.000 TEPPICHE",
	titleBelow = "Und Omas Teppich liegt ganz unten.",

	-- 35.7 seconds: Grandma's wedding carpet and all of Grandpa's tools get buried, and nobody but the grandchild may know.
	-- The first 2.1 seconds are quiet: the drop of the music falls on the start of the ride.
	musicAt = 2.1,
	intro = {
		{ id = "proud", seconds = 4.2, lines = { opa(0.3, "proud", "Omas Hochzeitsteppich. Bis Samstag sauber. Easy.") } },
		{ id = "truck", seconds = 4, lines = { opa(2.1, "gasp", "Zehn Teppiche waren abgemacht. Zehn!") } },
		{ id = "avalanche", seconds = 5.7, lines = { opa(0.2, "nervous", "Nicht auf Omas Teppich!"), opa(1.8, "gasp", "Und nicht auf mein Werkzeug!") } },
		{ id = "oma", seconds = 2.7, lines = { oma(0.5, "ask", "Schatz, wo ist unser Hochzeitsteppich?") } },
		{ id = "caught", seconds = 2.2, lines = { opa(0.1, "nervous", "In der Reinigung. Quasi.") } },
		{ id = "whisper", seconds = 2.1, lines = { opa(0, "whisper", "Opa hier. Ich brauche dich. Sofort.") } },
		{ id = "ride", seconds = 10.4, lines = { opa(8.2, "nervous", "Mein ganzes Werkzeug liegt auch da drunter.") } },
		{ id = "gift", seconds = 4.4, lines = { opa(0.4, "giggle", "Nur die alte Handbürste ist noch da."), opa(2.6, "cheer", "Hab ihr einen Stiel drangeklebt.") } },
	} :: { Scene },

	-- the mountain is gone: Grandma knew it all along, and the two dance: first a waltz, then a party
	finale = {
		{ id = "found", seconds = 5, lines = { opa(1, "happy", "Da ist er. Omas Hochzeitsteppich. Endlich.") } },
		{ id = "knew", seconds = 5.6, lines = { oma(0.6, "suspicious", "Soso. Eine Million Teppiche. Wegen einem."), oma(3.2, "giggle", "Ich wusste es übrigens seit Tag eins.") } },
		{ id = "ask", seconds = 3.6, lines = { opa(0.4, "giggle", "Also … tanzen wir?") } },
		{ id = "dance", seconds = 15.5, lines = { oma(6, "sing", "Du trittst mir immer noch auf die Füße."), opa(10.4, "giggle", "Das ist Absicht.") } },
		{ id = "party", seconds = 11, lines = { opa(0.2, "cheer", "Genug Walzer. Jetzt kommt mein Mixtape!") } },
		{ id = "thanks", seconds = 6.4, lines = { opa(0.4, "proud", "Danke. Ohne dich wäre ich geliefert gewesen."), opa(3.4, "cheer", "Die Wäscherei gehört jetzt dir. Kein Umtausch.") } },
	} :: { Scene },
}
