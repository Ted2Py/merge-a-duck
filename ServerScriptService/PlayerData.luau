-- DataStore load/save for coins, ducks, rebirths and eggs bought.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.GameConfig)

local PlayerData = {}
PlayerData.backfilled = {} -- [userId] = Gems just paid for old rebirths

-- Saves from before Gems existed are owed them for every past rebirth. Gems
-- already held or spent count against that, and it only ever runs once.
local function backfillGems(userId, data)
	if data.gemsBackfilled then
		return
	end
	local owed = 0
	for rebirth = 1, data.rebirths or 0 do
		owed += Config.GemReward(rebirth)
	end
	for key, level in data.upgrades do
		local upgrade = Config.GemUpgrades[key]
		owed -= if upgrade then upgrade.Cost * level else 0
	end
	local grant = owed - data.gems
	if grant > 0 then
		data.gems += grant
		PlayerData.backfilled[userId] = grant
	end
	data.gemsBackfilled = true
end

local function getStore()
	return DataStoreService:GetDataStore(Config.Data.StoreName)
end

local function retry(action)
	local result
	for attempt = 1, Config.Data.Retries do
		local ok, value = pcall(action)
		if ok then
			return true, value
		end
		result = value
		if attempt < Config.Data.Retries then
			task.wait(Config.Data.RetryDelay)
		end
	end
	warn("[PlayerData] " .. tostring(result))
	return false, result
end

local function defaults()
	return {
		version = 1,
		coins = Config.StartingCoins,
		ducks = { Config.StarterDuckTier },
		rebirths = 0,
		eggsBought = 0,
		codes = {}, -- [code] = time redeemed
		firstCode = "",
		creatorCode = "", -- the creator code they used, if any
		creatorGrant = false, -- /grantcreator has been applied
		friendNotice = false, -- saw the "invite a friend" message
		receipts = {}, -- purchase ids already granted
		discovered = {}, -- tiers ever owned, for the Duck Index
		mutations = {}, -- tier + 10 x mutation ever owned, for the Duck Index
		islandEggs = {}, -- [island key] = eggs bought since the last rebirth
		skins = {}, -- aura skins owned
		skin = "", -- equipped skin, "" = none
		perks = {}, -- [perk key] = level bought with rebirth tokens
		quests = {}, -- active quest slots, see Rewards
		daily = {}, -- { day, lastDay, lastTime }
		follow = true, -- best duck walks behind the player
		luckSeconds = 0, -- luck boost time left, counts down while playing
		dex = {}, -- every duck number (rarity + island + mutation) ever owned
		gems = 0, -- from rebirths
		upgrades = {}, -- [upgrade key] = level bought with gems
		bag = 0, -- backpack level bought with coins
		gemsBackfilled = false, -- past rebirths have been paid their Gems
		CompletedTutorial = false,
		tutorialDone = {}, -- [step key] = true
		starterPack = false, -- the one-time Starter Duck Pack was bought
		coinBoostSeconds = 0, -- 2x coins time left, counts down while playing
		timePlayed = 0, -- seconds, for the Top Time Played board
	}
end

PlayerData.defaults = defaults

-- Returns data, loaded. When loaded is false the caller must not save,
-- so a failed load can never overwrite a real save.
function PlayerData.load(userId)
	local ok, saved = retry(function()
		return getStore():GetAsync("User_" .. userId)
	end)
	if not ok then
		return defaults(), false
	end
	local data = defaults()
	if type(saved) == "table" then
		for key in data do
			if saved[key] ~= nil then
				data[key] = saved[key]
			end
		end
	end
	-- anyone who already got going before the tutorial existed skips it
	if type(saved) == "table" and saved.CompletedTutorial == nil and ((saved.rebirths or 0) > 0 or (saved.eggsBought or 0) > 0) then
		data.CompletedTutorial = true
	end
	if #data.ducks == 0 then
		data.ducks = { Config.StarterDuckTier }
	end
	backfillGems(userId, data)
	return data, true
end

function PlayerData.save(userId, data)
	return (retry(function()
		getStore():UpdateAsync("User_" .. userId, function()
			return data, { userId }
		end)
	end))
end

-- Running totals per code, to compare which video brings players
function PlayerData.countCode(code, first)
	retry(function()
		local stats = DataStoreService:GetDataStore(Config.Data.CodeStatsStore)
		stats:IncrementAsync(code, 1)
		if first then
			stats:IncrementAsync(code .. "_first", 1)
		end
	end)
end

function PlayerData.codeCounts(code)
	local total, first = 0, 0
	retry(function()
		local stats = DataStoreService:GetDataStore(Config.Data.CodeStatsStore)
		total = stats:GetAsync(code) or 0
		first = stats:GetAsync(code .. "_first") or 0
	end)
	return total, first
end

-- Creator grants wait in their own store, so granting someone who is offline
-- (or in another server) never writes over their save
function PlayerData.setGrant(userId)
	return (retry(function()
		DataStoreService:GetDataStore(Config.Data.GrantStore):SetAsync("User_" .. userId, true, { userId })
	end))
end

function PlayerData.hasGrant(userId)
	local ok, value = retry(function()
		return DataStoreService:GetDataStore(Config.Data.GrantStore):GetAsync("User_" .. userId)
	end)
	return ok and value == true
end

return PlayerData
