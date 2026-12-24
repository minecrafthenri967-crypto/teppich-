--!strict
-- Finds: things that lie under the mud of some carpets. The server decides at the mountain which carpet hides one
-- (player attribute CarpetFind); the client shows it as soon as the mud above it is gone and asks for the reward.
-- icon: in Hud/Ui. text: what Opa says about it.
export type Find = { id: string, name: string, text: string }

return {
	chance = 0.2, -- per carpet; until the first real tool every carpet hides one (Progress.findFor)
	share = 0.5, -- money: this part of what one carpet is worth, at least minMoney
	minMoney = 5,
	gems = 3, -- for a thing that is found for the first time
	list = {
		{ id = "teeth", name = "Opas Gebiss", text = "Da ist es ja. Bitte nicht Oma sagen." },
		{ id = "key", name = "Rostiger Schlüssel", text = "Der passt nirgends. Behalten wir trotzdem." },
		{ id = "ring", name = "Omas Ring", text = "Den sucht sie seit 1987." },
		{ id = "glasses", name = "Ersatzbrille", text = "Die habe ich ohne Brille nie gefunden." },
		{ id = "sock", name = "Einzelne Socke", text = "Die andere bleibt verschollen." },
		{ id = "purse", name = "Geldbeutel", text = "Fundbüro? Nie gehört." },
		{ id = "controller", name = "Controller", text = "Ohne Akku. Natürlich." },
		{ id = "duck", name = "Badeente", text = "Quietscht noch. Leider." },
		{ id = "phone", name = "Altes Handy", text = "Noch 40 % Akku. Nach zwanzig Jahren." },
		{ id = "pizza", name = "Pizzastück", text = "Von 2009. Nicht probieren." },
		{ id = "tape", name = "Opas Mixtape", text = "Damit habe ich Oma rumgekriegt." },
		{ id = "trophy", name = "Pokal", text = "Dritter Platz im Staubsaugen. Von drei." },
	} :: { Find },
}
