--!strict
-- Net: one RemoteEvent per name under ReplicatedStorage.Remotes.
-- Client -> Server: CarpetPickup(), CarpetPlaced(), CarpetDone(stars: 1..3), BuyTool(toolId), BuyUpgrade(target, stat), BuyHelper(helperId)
-- Server -> Client: State(snapshot), Reward(money, carpets), RunFinished(elapsed); player attribute CarpetState
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

Net.names = { "CarpetPickup", "CarpetPlaced", "CarpetDone", "BuyTool", "BuyUpgrade", "BuyHelper", "State", "Reward", "RunFinished", "RedeemCode" }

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
