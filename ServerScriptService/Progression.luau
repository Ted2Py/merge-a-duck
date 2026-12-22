-- Island locks, golden event, hatch announcements, duck index and playtime gifts.
-- GameServer owns the sessions and passes in what this needs. Numbers are in GameConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.GameConfig)
local Players = game:GetService("Players")

local Progression = {}

local hooks -- { getSession, publish, feedback, broadcast, spawnDuck }

local function now()
	return workspace:GetServerTimeNow()
end

-- ---------- golden event ----------
local goldenEnds = 0

function Progression.orbMultiplier()
	return if now() < goldenEnds then Config.GoldenEvent.OrbMultiplier else 1
end

function Progression.startGoldenEvent()
	goldenEnds = now() + Config.GoldenEvent.Duration
	ReplicatedStorage:SetAttribute("GoldenEndsAt", goldenEnds)
end

-- ---------- hatch announcements ----------
function Progression.announce(player, tier, plotIndex, mutation)
	local rare = Config.Mutations[mutation]
	if tier < Config.Announce.MinTier and not (rare and rare.Announce) then
		return
	end
	-- wait for the hatch animation so the banner doesn't spoil it
	local name = player.DisplayName
	local wait = if Config.IsShowcase(tier, mutation) then Config.Showcase.Seconds else Config.HatchSeconds
	task.delay(wait, hooks.broadcast, "Announce", 0, name, tier, plotIndex, nil, mutation)
end

-- ---------- duck index ----------
-- Records every tier the player owns; returns the list as "1,2,5"
function Progression.discover(data)
	-- saves from before the dex: count what the old lists remember
	if #data.dex == 0 then
		for _, tier in data.discovered do
			table.insert(data.dex, tier)
		end
		for _, found in data.mutations do
			table.insert(data.dex, Config.MakeDuck(found % 10, 0, found // 10))
		end
	end
	for _, duck in data.ducks do
		if not table.find(data.dex, duck) then
			table.insert(data.dex, duck)
		end
		local tier = Config.DuckTier(duck)
		if not table.find(data.discovered, tier) then
			table.insert(data.discovered, tier)
		end
		local mutation = Config.DuckMutation(duck)
		local found = tier + 10 * mutation
		if mutation > 0 and not table.find(data.mutations, found) then
			table.insert(data.mutations, found)
		end
	end
	return table.concat(data.discovered, ",")
end

-- Announces newly reached Index milestones and hands out their skin
function Progression.milestones(player, session)
	local data = session.data
	local count = #data.dex
	for _, step in Config.Milestones do
		if count >= step.Count then
			if step.Skin and not table.find(data.skins, step.Skin) then
				table.insert(data.skins, step.Skin)
				data.skin = step.Skin
				hooks.respawnDucks(session)
			end
			if session.dexSeen and session.dexSeen < step.Count then
				hooks.feedback(player, "Milestone", step.Count, step.Text)
			end
		end
	end
	session.dexSeen = count
end

-- ---------- playtime gifts (per visit) ----------
function Progression.startVisit(player, session)
	session.joinedAt = now()
	session.gifts = {}
	player:SetAttribute("JoinedAt", session.joinedAt)
	player:SetAttribute("GiftsClaimed", "")
end

function Progression.claimGift(player, index)
	local session = hooks.getSession(player)
	local gift = type(index) == "number" and Config.Gifts[index]
	if not session or not gift or session.gifts[index] then
		return
	end
	local function refuse(message)
		hooks.feedback(player, "Error", 0, message, "Gifts")
	end
	if now() - session.joinedAt < gift.Minutes * 60 then
		return refuse("That gift isn't ready yet")
	end
	local data = session.data
	if gift.Tier and #data.ducks >= Config.MaxDucks(data) then
		return refuse("Make room on your plot first")
	end
	session.gifts[index] = true
	local message
	if gift.Coins then
		data.coins += gift.Coins
		message = "Gift: +" .. gift.Coins .. " coins"
	elseif gift.LuckSeconds then
		data.luckSeconds += gift.LuckSeconds
		message = "Gift: 2x luck for " .. gift.LuckSeconds // 60 .. " minutes"
	else
		table.insert(data.ducks, gift.Tier)
		hooks.spawnDuck(session, #data.ducks, gift.Tier)
		message = "Gift: a free " .. Config.Tiers[gift.Tier].Name .. " duck"
	end
	local claimed = {}
	for claimedIndex in session.gifts do
		table.insert(claimed, claimedIndex)
	end
	player:SetAttribute("GiftsClaimed", table.concat(claimed, ","))
	hooks.publish(player)
	hooks.feedback(player, "Gift", gift.Coins or 0, message)
end

-- ---------- aura skins ----------
local lastSkin = setmetatable({}, { __mode = "k" })

-- Buys the skin if it isn't owned, otherwise puts it on or takes it off
function Progression.useSkin(player, key)
	local session = hooks.getSession(player)
	local skin = type(key) == "string" and Config.Skins[key]
	if not session or not skin or os.clock() - (lastSkin[player] or 0) < Config.SkinCooldown then
		return
	end
	lastSkin[player] = os.clock()
	local data = session.data
	local message
	if not table.find(data.skins, key) then
		if skin.Milestone then
			hooks.feedback(player, "Error", 0, "Discover " .. skin.Milestone .. " ducks in the Index", "Shop")
			return
		end
		if data.coins < skin.Price then
			hooks.feedback(player, "Error", 0, "Need " .. (skin.Price - data.coins) .. " more coins", "Shop")
			return
		end
		data.coins -= skin.Price
		table.insert(data.skins, key)
		data.skin = key
		message = skin.Name .. " unlocked!"
	elseif data.skin == key then
		data.skin = ""
		message = skin.Name .. " taken off"
	else
		data.skin = key
		message = skin.Name .. " equipped"
	end
	hooks.respawnDucks(session)
	hooks.publish(player)
	hooks.feedback(player, "Skin", 0, message)
end

-- ---------- rebirth perks ----------
function Progression.tokens(data)
	local tokens = data.rebirths * Config.TokensPerRebirth
	for key, level in data.perks do
		tokens -= level * Config.Perks[key].Cost
	end
	return math.max(0, tokens)
end

function Progression.applySpeed(player)
	local session = hooks.getSession(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if session and humanoid then
		humanoid.WalkSpeed = Config.WalkSpeed(session.data.rebirths, session.data.perks.Speed or 0)
	end
end

function Progression.buyPerk(player, key)
	local session = hooks.getSession(player)
	local perk = type(key) == "string" and Config.Perks[key]
	if not session or not perk then
		return
	end
	local data = session.data
	local level = data.perks[key] or 0
	if level >= perk.MaxLevel then
		hooks.feedback(player, "Error", 0, perk.Name .. " is maxed out", "Rebirth")
	elseif Progression.tokens(data) < perk.Cost then
		hooks.feedback(player, "Error", 0, "Rebirth to earn a token", "Rebirth")
	else
		data.perks[key] = level + 1
		Progression.applySpeed(player)
		hooks.publish(player)
		hooks.feedback(player, "Perk", 0, perk.Name .. " upgraded!")
	end
end

-- ---------- gem upgrades ----------
function Progression.buyUpgrade(player, key)
	local session = hooks.getSession(player)
	local upgrade = type(key) == "string" and Config.GemUpgrades[key]
	if not session or not upgrade then
		return
	end
	local data = session.data
	local level = Config.UpgradeLevel(data, key)
	if level >= upgrade.MaxLevel then
		hooks.feedback(player, "Error", 0, upgrade.Name .. " is maxed out", "Rebirth")
	elseif data.gems < upgrade.Cost then
		hooks.feedback(player, "Error", 0, "Rebirth to earn Gems", "Rebirth")
	else
		data.gems -= upgrade.Cost
		data.upgrades[key] = level + 1
		hooks.publish(player)
		hooks.feedback(player, "Perk", 0, upgrade.Name .. " level " .. (level + 1) .. "!")
	end
end

-- ---------- backpack (coins) ----------
function Progression.buyBag(player)
	local session = hooks.getSession(player)
	if not session or os.clock() - (session.lastBag or 0) < Config.ShopCooldown then
		return
	end
	session.lastBag = os.clock()
	local data = session.data
	local cost = Config.Backpack.Costs[data.bag + 1]
	if not cost then
		hooks.feedback(player, "Error", 0, "Your backpack is maxed out", "Shop")
	elseif data.coins < cost then
		hooks.feedback(player, "Error", 0, "Need " .. (cost - data.coins) .. " more coins", "Shop")
	else
		data.coins -= cost
		data.bag += 1
		hooks.publish(player)
		hooks.feedback(player, "Perk", cost, "Backpack holds " .. Config.BagSize(data) .. " orbs!")
	end
end

-- ---------- leaderboards ----------
local DataStoreService = game:GetService("DataStoreService")
local written = {} -- last values sent to the all-time stores

-- All-time scores (Creator Hub can show one of these in the player list)
function Progression.recordScore(userId, data)
	local scores = {
		[Config.Leaderboard.GlobalCoinsStore] = math.floor(data.coins),
		[Config.Leaderboard.GlobalRebirthsStore] = data.rebirths,
		[Config.Leaderboard.GlobalIndexStore] = #data.dex,
	}
	for name, value in scores do
		local id = name .. userId
		if written[id] ~= value then
			local ok, problem = pcall(function()
				DataStoreService:GetOrderedDataStore(name):SetAsync("User_" .. userId, value)
			end)
			if ok then
				written[id] = value
			else
				warn("[Leaderboard] " .. tostring(problem))
			end
		end
	end
end

local BOARDS = {
	Coins = { store = "GlobalCoinsStore", value = function(data) return data.coins end },
	Rebirths = { store = "GlobalRebirthsStore", value = function(data) return data.rebirths end },
	Index = { store = "GlobalIndexStore", value = function(data) return #data.dex end },
}
local allTime = {} -- [board] = { { userId, name, value } }
local names = {} -- [userId] = name

-- All-time top scores. If the read fails (Studio without API access), the
-- boards simply show the players in this server.
local function readAllTime()
	for field, board in BOARDS do
		local ok, problem = pcall(function()
			local pages = DataStoreService:GetOrderedDataStore(Config.Leaderboard[board.store]):GetSortedAsync(false, Config.Leaderboard.Rows)
			local list = {}
			for _, entry in pages:GetCurrentPage() do
				local userId = tonumber(string.match(entry.key, "%d+"))
				if userId then
					if not names[userId] then
						local found, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
						names[userId] = if found then name else "Player"
					end
					table.insert(list, { userId = userId, name = names[userId], value = entry.value })
				end
			end
			allTime[field] = list
		end)
		if not ok then
			warn("[Leaderboard] " .. tostring(problem))
		end
	end
end

-- the third board is a copy of the Rebirths one, standing between the other two
local function buildIndexBoard()
	local boards = workspace.World.Boards
	if boards:FindFirstChild("Index") then
		return
	end
	local board = boards.Rebirths:Clone()
	board.Name = "Index"
	local screen = board.Screen
	local spot = Config.Leaderboard.IndexBoard + Vector3.new(0, screen.Position.Y, 0)
	local target = CFrame.lookAt(spot, spot + Vector3.zAxis)
	local from = screen.CFrame
	for _, item in board:GetDescendants() do
		if item:IsA("BasePart") then
			item.CFrame = target * from:ToObjectSpace(item.CFrame)
		end
	end
	screen.Gui.Title.Text = "TOP INDEX"
	board.Parent = boards
end

local function updateBoards()
	for field, board in BOARDS do
		local ranked, here = {}, {}
		for _, player in Players:GetPlayers() do
			local session = hooks.getSession(player)
			if session then
				here[player.UserId] = true
				table.insert(ranked, { name = player.DisplayName, value = board.value(session.data) })
			end
		end
		for _, entry in allTime[field] or {} do
			if not here[entry.userId] then
				table.insert(ranked, entry)
			end
		end
		table.sort(ranked, function(a, b)
			return a.value > b.value
		end)
		local gui = workspace.World.Boards[field].Screen.Gui
		for row = 1, Config.Leaderboard.Rows do
			local entry = ranked[row]
			gui["Row" .. row].Text = if entry then row .. ".  " .. entry.name .. "  -  " .. math.floor(entry.value) else ""
		end
	end
end

-- ---------- island locks ----------
function Progression.islandModel(island)
	return workspace.World.Islands[island.Key]
end

-- The client opens the gate for players who qualify; this is the real check.
function Progression.checkGate(player, session, root)
	for _, island in Config.Islands do
		if session.data.rebirths < island.Rebirths then
			local gate = Progression.islandModel(island).Gate
			-- how far past the gate you are, along the line from the hub to it
			local out = gate.Position * Vector3.new(1, 0, 1)
			if root.Position:Dot(out.Unit) > out.Magnitude + 1.5 then
				local spawnPad = workspace.World.CentralHub.SpawnLocation
				player.Character:PivotTo(spawnPad.CFrame + Vector3.new(0, 4, 0))
				hooks.feedback(player, "Error", 0, island.Name .. " needs " .. island.Rebirths .. " rebirth(s)", "Rebirth")
			end
		end
	end
end

function Progression.init(newHooks)
	hooks = newHooks
	ReplicatedStorage:SetAttribute("GoldenEndsAt", 0)
	buildIndexBoard()
	task.spawn(function()
		while true do
			readAllTime()
			task.wait(Config.Leaderboard.GlobalRefresh)
		end
	end)
	task.spawn(function()
		while true do
			updateBoards()
			task.wait(Config.Leaderboard.Refresh)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Config.GoldenEvent.Every)
			Progression.startGoldenEvent()
		end
	end)
end

return Progression
