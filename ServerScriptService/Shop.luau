-- Robux shop: pass ownership, region policy, purchase prompts and receipts.
-- All prices and IDs live in GameConfig.Shop. This is the only ProcessReceipt.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.GameConfig)
local PlayerData = require(ServerScriptService.PlayerData)

local Shop = {}

local hooks -- { getSession, publish, feedback }
local owned = {} -- [player] = { [passKey] = true }
local allowed = {} -- [player] = true when paid random items are permitted
local lastPrompt = {}

function Shop.has(player, key)
	return owned[player] ~= nil and owned[player][key] == true
end

local function givePass(player, key)
	owned[player] = owned[player] or {}
	owned[player][key] = true
	player:SetAttribute("Has_" .. key, true)
end

-- The "purchase finished" event can be faked by an exploiter, so a pass is only
-- unlocked once Roblox itself says this player owns it. Yields.
local function confirmPass(player, item)
	for attempt = 1, Config.PassCheck.Tries do
		local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, item.Id)
		if ok and has then
			return true
		end
		if attempt < Config.PassCheck.Tries then
			task.wait(Config.PassCheck.Wait)
		end
	end
	return false
end

-- Call once per player. Yields.
function Shop.setup(player)
	-- if the policy lookup fails, treat the player as restricted
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	allowed[player] = ok and policy.ArePaidRandomItemsRestricted == false
	player:SetAttribute("PaidRandomAllowed", allowed[player])
	for key, item in Config.Shop do
		if item.Kind == "Pass" and item.Id > 0 then
			local success, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, item.Id)
			if success and has then
				givePass(player, key)
			end
		end
	end
end

function Shop.prompt(player, key)
	local item = type(key) == "string" and Config.Shop[key]
	if not item or os.clock() - (lastPrompt[player] or 0) < Config.ShopCooldown then
		return
	end
	lastPrompt[player] = os.clock()
	local function refuse(message)
		hooks.feedback(player, "Error", 0, message, "Shop")
	end
	if item.PaidRandom and not allowed[player] then
		refuse("Sorry, this item isn't available in your region")
	elseif item.Kind == "Pass" and Shop.has(player, key) then
		refuse("You already own " .. item.Name)
	elseif item.Once and (hooks.getSession(player) and hooks.getSession(player).data.starterPack) then
		refuse("You already own " .. item.Name)
	elseif item.Id <= 0 then
		refuse("Coming soon - the shop isn't open yet")
	elseif item.Kind == "Pass" then
		MarketplaceService:PromptGamePassPurchase(player, item.Id)
	else
		MarketplaceService:PromptProductPurchase(player, item.Id)
	end
end

local grants = {}
function grants.CoinPack(data, item)
	data.coins += item.Coins
	return "+" .. item.Coins .. " coins"
end
function grants.StarterPack(data, item, player)
	data.starterPack = true
	data.coinBoostSeconds += item.CoinBoost
	hooks.giveDuck(player, Config.MakeDuck(item.Tier, item.Island))
	return "Starter pack: a " .. Config.Tiers[item.Tier].Name .. " duck and 2x coins!"
end
function grants.ServerLuck(_, _, player)
	hooks.boost("Luck", player.DisplayName)
	return "You boosted the whole server!"
end
function grants.LuckBoost(data, item)
	data.luckSeconds += item.Duration -- buying again adds more time
	return item.Name .. " is on!"
end

-- the same grant a purchase gives, for /grantcreator
function Shop.grant(key, player, data)
	return grants[key](data, Config.Shop[key], player)
end

-- Says PurchaseGranted only once the purchase is in the saved data
local function processReceipt(receipt)
	local retryLater = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local session = player and hooks.getSession(player)
	if not session or not session.canSave then
		return retryLater
	end
	local key, item
	for name, entry in Config.Shop do
		if entry.Kind == "Product" and entry.Id > 0 and entry.Id == receipt.ProductId then
			key, item = name, entry
		end
	end
	if not key or (item.PaidRandom and not allowed[player]) then
		return retryLater
	end
	local data = session.data
	if not table.find(data.receipts, receipt.PurchaseId) then
		local message = grants[key](data, item, player)
		table.insert(data.receipts, receipt.PurchaseId)
		while #data.receipts > Config.ReceiptHistory do
			table.remove(data.receipts, 1)
		end
		hooks.publish(player)
		hooks.feedback(player, "Purchase", item.Coins or 0, message)
	end
	if PlayerData.save(receipt.PlayerId, data) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return retryLater
end

function Shop.init(newHooks)
	hooks = newHooks
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for key, item in Config.Shop do
			if item.Kind == "Pass" and item.Id == passId and not Shop.has(player, key)
				and confirmPass(player, item) and player.Parent and not Shop.has(player, key)
			then
				givePass(player, key)
				hooks.feedback(player, "Purchase", 0, item.Name .. " unlocked!")
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		owned[player], allowed[player], lastPrompt[player] = nil, nil, nil
	end)
end

return Shop
