--!strict
-- Net: one RemoteEvent per name under ReplicatedStorage.Remotes.
-- Client -> Server: CarpetPickup(), CarpetPlaced(), CarpetDone(stars: 1..3, combo: 1..5), BuyTool(toolId), BuyUpgrade(target, upgrade), BuyHelper(helperId)
--   BuyGemUpgrade(id), ClaimMission(index), IntroSeen(), NewMountain(), Uncovered() the find of the placed carpet,
--   RideRug() gets on or off the flying carpet, ShootCarpets() the carpet cannon sells the clean batch
-- Server -> Client: Meta(Types.Meta), QuestDone(index, money, gems, silent: it was already fulfilled), RareFound(playerName, rarity), Found(id, money, gems: 0 = known),
--   Milestone(carpets, money, gems), Express(inTime), RugShot(from, designs) to everybody, Rain(playerName, seconds) to everybody
-- Server -> Client: State(snapshot), Reward(money, carpets, rolls, together: money for selling with somebody) after a stand sale;
--   player attributes CarpetState, CarpetBatch, CarpetIndex, GoldenEndsAt
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

Net.names = { "CarpetPickup", "CarpetPlaced", "CarpetDone", "BuyTool", "BuyUpgrade", "BuyHelper", "State", "Reward", "RedeemCode",
	"BuyGemUpgrade", "ClaimMission", "IntroSeen", "NewMountain", "Meta", "QuestDone", "RareFound", "Uncovered", "Found",
	"Milestone", "Express", "RideRug", "ShootCarpets", "RugShot", "Rain" }

-- Server only: creates the Remotes folder and its events (idempotent).
function Net.create(): ()
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	assert(folder)
	for _, name in Net.names do
		if not folder:FindFirstChild(name) then
			local event = Instance.new("RemoteEvent")
			event.Name = name
			event.Parent = folder
		end
	end
end

-- Client: waits until the server has created the event.
function Net.get(name: string): RemoteEvent
	assert(table.find(Net.names, name), `unknown remote {name}`)
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name) :: RemoteEvent
end

return Net
