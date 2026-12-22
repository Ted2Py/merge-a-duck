-- Quests and the daily login streak. GameServer owns the sessions and passes in
-- what this needs. Rewards and goals are in GameConfig.Quests / GameConfig.Daily.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.GameConfig)

local Rewards = {}

local hooks -- { getSession, publish, feedback, spawnDuck }
local random = Random.new()

-- a reward that brings a duck needs a free slot
function Rewards.needsRoom(reward)
	return reward.Tier ~= nil or reward.Egg ~= nil
end

-- a free hatch of an island's egg, with the player's usual luck
local function rollEgg(data, index)
	local island = Config.Islands[index]
	local odds = Config.EggOdds(Config.LuckFactor(data.luckSeconds > 0, Config.ServerBoost("Luck")), island.Odds, data.rebirths, Config.LuckBonus(data))
	local roll, sum, tier = random:NextNumber(0, 100), 0, #odds
	for i, percent in odds do
		sum += percent
		if percent > 0 and roll <= sum then
			tier = i
			break
		end
	end
	local mutation
	roll, sum, mutation = random:NextNumber(0, 100), 0, 0
	for i, chance in Config.MutationOdds(Config.MutationBoost(island.MutationBoost, data.perks.Mutation)) do
		sum += chance
		if roll < sum then
			mutation = i
			break
		end
	end
	return Config.MakeDuck(tier, index, mutation), Config.DuckName(tier, mutation)
end

-- Hands out a gift or daily reward (fields: see GameConfig.Gifts) and returns
-- what to tell the player. Check needsRoom against the duck slots first.
-- a free egg with a guaranteed floor, using the plain egg odds
local function rollAtLeast(minTier)
	local total = 0
	for index = minTier, #Config.Tiers do
		total += Config.Tiers[index].Odds
	end
	local roll = random:NextNumber(0, total)
	for index = minTier, #Config.Tiers do
		roll -= Config.Tiers[index].Odds
		if roll <= 0 then
			return index
		end
	end
	return minTier
end

function Rewards.grant(session, reward)
	local data = session.data
	data.coins += reward.Coins or 0
	data.gems += reward.Gems or 0
	data.luckSeconds += reward.LuckSeconds or 0
	data.coinBoostSeconds += reward.CoinSeconds or 0
	local message = Config.RewardText(reward, ", ")
	local duck
	if reward.Egg then
		local name
		duck, name = rollEgg(data, reward.Egg)
		message ..= " - you got a " .. name .. " duck!"
	elseif reward.Tier then
		duck = Config.MakeDuck(reward.Tier, 0, reward.Mutation or 0)
	elseif reward.MinTier then
		duck = Config.MakeDuck(rollAtLeast(reward.MinTier), 0, 0)
	end
	if duck then
		table.insert(data.ducks, duck)
		hooks.spawnDuck(session, #data.ducks, duck)
	end
	if reward.Skin and not table.find(data.skins, reward.Skin) then
		table.insert(data.skins, reward.Skin)
	end
	return message
end

local function definition(key)
	for _, quest in Config.Quests.Pool do
		if quest.Key == key then
			return quest
		end
	end
	return nil
end

local function scaled(quest, value, cycle)
	return math.ceil(value * (1 + (if quest.Once then 0 else cycle * Config.Quests.CycleGrowth)))
end

local function progressOf(data, slot, quest)
	if quest.Stat == "Rebirth" then
		return data.rebirths or 0
	end
	return slot.n or 0
end

-- The next quest in the pool that isn't already showing or used up
local function draw(state, rebirths)
	rebirths = rebirths or 0
	local pool = Config.Quests.Pool
	for index = state.next, state.next + #pool * 2 do
		local quest = pool[(index - 1) % #pool + 1]
		local showing = false
		for _, slot in state.slots do
			showing = showing or slot.key == quest.Key
		end
		local island = Config.Islands[quest.Island or 0]
		local locked = island ~= nil and not Config.IsIslandUnlocked(rebirths, island.Key)
		if not showing and not locked and not (quest.Once and state.done[quest.Key]) then
			state.next = index + 1
			return { key = quest.Key, n = 0, cycle = (index - 1) // #pool }
		end
	end
	return nil
end

-- Fills in missing slots (new players, or quests removed from the config)
local function prepare(data)
	local state = data.quests
	state.next = state.next or 1
	state.slots = state.slots or {}
	state.done = state.done or {}
	for index = #state.slots, 1, -1 do
		local slot = state.slots[index]
		if not definition(slot.key) then
			table.remove(state.slots, index)
		else
			slot.n = slot.n or 0
			slot.cycle = slot.cycle or 0
		end
	end
	while #state.slots < Config.Quests.Active do
		local slot = draw(state, data.rebirths)
		if not slot then
			break
		end
		table.insert(state.slots, slot)
	end
end

function Rewards.publish(player, session)
	local data = session.data
	prepare(data)
	local list = {}
	for index, slot in data.quests.slots do
		local quest = definition(slot.key)
		local goal = scaled(quest, quest.Goal, slot.cycle)
		list[index] = {
			text = if quest.Once then quest.Text else (quest.Text:gsub("%d+", goal, 1)),
			progress = math.min(progressOf(data, slot, quest), goal),
			goal = goal,
			coins = scaled(quest, quest.Coins, slot.cycle),
			tier = quest.Tier,
		}
	end
	player:SetAttribute("Quests", HttpService:JSONEncode(list))
	player:SetAttribute("DailyDay", data.daily.day or 0)
	player:SetAttribute("DailyLastDay", data.daily.lastDay or 0)
end

-- Call after something quest-worthy happens (before publishing)
function Rewards.progress(player, stat, amount)
	local session = hooks.getSession(player)
	if not session then
		return
	end
	local data = session.data
	prepare(data)
	for _, slot in data.quests.slots do
		local quest = definition(slot.key)
		if quest.Stat == stat then
			slot.n = (slot.n or 0) + amount
			if not slot.told and progressOf(data, slot, quest) >= scaled(quest, quest.Goal, slot.cycle) then
				slot.told = true
				hooks.feedback(player, "QuestReady", 0, "Quest complete! Claim your reward")
			end
		end
	end
end

function Rewards.claimQuest(player, index)
	local session = hooks.getSession(player)
	if not session or type(index) ~= "number" then
		return
	end
	local data = session.data
	prepare(data)
	local slot = data.quests.slots[index]
	if not slot then
		return
	end
	local quest = definition(slot.key)
	if progressOf(data, slot, quest) < scaled(quest, quest.Goal, slot.cycle) then
		return
	end
	if quest.Tier and #data.ducks >= Config.MaxDucks(data) then
		hooks.feedback(player, "Error", 0, "Make room on your plot first", "Quests")
		return
	end
	local coins = scaled(quest, quest.Coins, slot.cycle)
	data.coins += coins
	if quest.Tier then
		table.insert(data.ducks, quest.Tier)
		hooks.spawnDuck(session, #data.ducks, quest.Tier)
	end
	if quest.Once then
		data.quests.done[quest.Key] = true
	end
	-- the new quest takes the same place in the list
	local nextSlot = draw(data.quests, data.rebirths)
	if nextSlot then
		data.quests.slots[index] = nextSlot
	else
		table.remove(data.quests.slots, index)
	end
	hooks.publish(player)
	local message = "Quest reward: " .. (if quest.Tier then "a free " .. Config.Tiers[quest.Tier].Name .. " duck" else "+" .. coins .. " coins")
	hooks.feedback(player, "Quest", coins, message)
end

function Rewards.claimDaily(player)
	local session = hooks.getSession(player)
	if not session then
		return
	end
	local function refuse(message)
		hooks.feedback(player, "Error", 0, message, "Daily")
	end
	local data = session.data
	local daily = data.daily
	local today = os.time() // Config.Daily.DayLength
	if not session.canSave then
		return refuse("Your save didn't load - try again after rejoining")
	elseif daily.lastDay == today then
		return refuse("Come back tomorrow")
	end
	-- the streak carries on only if yesterday was claimed
	local day = if daily.lastDay == today - 1 then daily.day % #Config.Daily.Rewards + 1 else 1
	local reward = Config.Daily.Rewards[day]
	if Rewards.needsRoom(reward) and #data.ducks >= Config.MaxDucks(data) then
		return refuse("Make room on your plot first")
	end
	daily.day, daily.lastDay, daily.lastTime = day, today, os.time()
	local message = "Day " .. day .. ": " .. Rewards.grant(session, reward)
	hooks.publish(player)
	hooks.feedback(player, "Daily", reward.Coins or 0, message)
end

function Rewards.init(newHooks)
	hooks = newHooks
end

return Rewards
