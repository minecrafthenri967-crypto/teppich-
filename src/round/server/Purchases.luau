--!strict
-- Purchases: game passes and developer products from Config/Extras. Items with id 0 do not exist yet and are ignored.
-- A receipt counts as granted only after the profile with its purchase id was really stored, so nothing is lost or paid twice.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local PlayerData = require(script.Parent.PlayerData)

local Purchases = {}

export type Buyer = { data: PlayerData.Data, addMoney: (number) -> (), incomePerSecond: () -> number, finished: () -> boolean, rain: () -> (), changed: () -> (), save: () -> boolean }

-- sets the player attributes Pass_<key>; Round reads them for the boosts
function Purchases.loadPasses(player: Player, changed: () -> ())
	for _, pass in Extras.passes do
		if pass.id == 0 then continue end
		task.spawn(function()
			local ok, owned = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
			if ok and owned and player.Parent then
				player:SetAttribute("Pass_" .. pass.key, true)
				changed()
			end
		end)
	end
end

-- what a product gives; the caller stores the profile together with the receipt
function Purchases.grant(product: any, buyer: Buyer)
	local data = buyer.data
	-- lihfolk-ignore: receipt-grant-before-save (grant + receipt are one atomic profile write, see ProcessReceipt)
	if product.gems then data.gems += product.gems end
	if product.incomeMinutes then buyer.addMoney(math.max(product.money or 100, buyer.incomePerSecond() * product.incomeMinutes * 60)) end
	if product.boostMinutes then data.boostUntil = math.max(data.boostUntil, os.time()) + product.boostMinutes * 60 end
	if product.once then data.starter = true end
	if product.key == "neon" then data.neon += 1 end
	if product.key == "rain" then buyer.rain() end
end

function Purchases.start(find: (Player) -> Buyer?)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if not bought then return end
		for _, pass in Extras.passes do
			if pass.id == passId and pass.id ~= 0 then
				player:SetAttribute("Pass_" .. pass.key, true)
				local buyer = find(player)
				if buyer then buyer.changed() end
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receipt)
		local later = Enum.ProductPurchaseDecision.NotProcessedYet
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		local buyer = player and find(player)
		if not player or not buyer then return later end
		local data = buyer.data
		if not data.receipts[receipt.PurchaseId] then
			local product: any
			for _, item in Extras.products do
				if item.id == receipt.ProductId and item.id ~= 0 then product = item end
			end
			if not product then return later end
			if product.incomeMinutes and buyer.finished() then return later end -- there is nothing to buy until the next mountain
			Purchases.grant(product, buyer)
			-- grant and receipt id live in the same profile and are stored by the same write below: a failed save keeps both
			-- in memory, and the retried receipt only saves again
			data.receipts[receipt.PurchaseId] = true
			buyer.changed()
		end
		return if buyer.save() then Enum.ProductPurchaseDecision.PurchaseGranted else later
	end
end

return Purchases
