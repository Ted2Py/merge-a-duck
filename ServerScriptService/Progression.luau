-- Island locks, golden event, hatch announcements, duck index and playtime gifts.
-- GameServer owns the sessions and passes in what this needs. Numbers are in GameConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.GameConfig)
local Players = game:GetService("Players")

local Progression = {}

local hooks -- { getSession, publish, feedback, broadcast, spawnDuck }
local Rewards = require(script.Parent:WaitForChild("Rewards"))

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
				-- worn straight away unless the player already picked a look
				if data.skin == "" then
					data.skin = step.Skin
					hooks.respawnDucks(session)
				end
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
	if Rewards.needsRoom(gift) and #data.ducks >= Config.MaxDucks(data) then
		return refuse("Make room on your plot first")
	end
	session.gifts[index] = true
	local message = "Gift: " .. Rewards.grant(session, gift)
	local claimed = {}
	for claimedIndex in session.gifts do
		table.insert(claimed, claimedIndex)
	end
	player:SetAttribute("GiftsClaimed", table.concat(claimed, ","))
	hooks.publish(player)
	hooks.feedback(player, "Gift", gift.Coins or 0, message)
end

-- ---------- aura skins ----------

-- key is the skin to wear ("" = none). A skin not owned yet is bought first.
-- GameServer spaces these out, so the last choice always lands.
function Progression.useSkin(player, key)
	local session = hooks.getSession(player)
	if not session or type(key) ~= "string" then
		return
	end
	local data = session.data
	if key == "" then
		if data.skin ~= "" then
			data.skin = ""
			hooks.respawnDucks(session)
			hooks.publish(player)
			hooks.feedback(player, "Skin", 0, "Skin taken off")
		end
		return
	end
	local skin = Config.Skins[key]
	if not skin or data.skin == key then
		return
	end
	local message
	if not table.find(data.skins, key) then
		if skin.Unlock then
			local how = if skin.Milestone then "Discover " .. skin.Milestone .. " ducks in the Index" else "Unlock: " .. skin.Unlock
			hooks.feedback(player, "Error", 0, how, "Shop")
			return
		end
		if data.coins < skin.Price then
			hooks.feedback(player, "Error", 0, "Need " .. Config.Short(skin.Price - data.coins) .. " more coins", "Shop")
			return
		end
		data.coins -= skin.Price
		table.insert(data.skins, key)
		data.skin = key
		message = skin.Name .. " unlocked!"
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
		hooks.feedback(player, "Error", 0, "Need " .. Config.Short(cost - data.coins) .. " more coins", "Shop")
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
		[Config.Leaderboard.GlobalTimeStore] = math.floor(data.timePlayed),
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
	Coins = { store = "GlobalCoinsStore", value = function(data) return data.coins end, text = Config.Short },
	Rebirths = { store = "GlobalRebirthsStore", value = function(data) return data.rebirths end },
	Index = { store = "GlobalIndexStore", value = function(data) return #data.dex end },
	Time = { store = "GlobalTimeStore", value = function(data) return data.timePlayed end, text = Config.PlayTime },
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

-- The Index and Time boards are copies of the Rebirths one. All four then stand
-- two each side of the hub, turned towards the spawn.
local function buildBoards()
	local boards = workspace.World.Boards
	local settings = Config.Leaderboard
	for name, title in settings.Titles do
		if not boards:FindFirstChild(name) then
			local board = boards.Rebirths:Clone()
			board.Name = name
			board.Screen.Gui.Title.Text = title
			board.Parent = boards
		end
	end
	for name, position in settings.Spots do
		local board = boards:FindFirstChild(name)
		local screen = board.Screen
		local spot = Vector3.new(position.X, screen.Position.Y, position.Z)
		local target = CFrame.lookAt(spot, Vector3.new(settings.FaceTo.X, spot.Y, settings.FaceTo.Z))
		local from = screen.CFrame
		for _, item in board:GetDescendants() do
			if item:IsA("BasePart") then
				item.CFrame = target * from:ToObjectSpace(item.CFrame)
			end
		end
		board.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		-- each board has its own colour on the frame and title
		local accent = settings.Accents[name]
		board.Frame.Color = accent
		screen.Gui.Title.TextColor3 = accent
	end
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
			gui["Row" .. row].Text = if entry then row .. ".  " .. entry.name .. "  -  " .. (if board.text then board.text(entry.value) else math.floor(entry.value)) else ""
		end
	end
end

-- ---------- island locks ----------
function Progression.islandModel(island)
	return workspace.World.Islands[island.Key]
end

function Progression.IsIslandUnlocked(rebirths, islandId)
	return Config.IsIslandUnlocked(rebirths, islandId)
end

-- on the island itself, or on its bridge past the gate (never anywhere else)
local function trespassing(island, position)
	local model, lock = Progression.islandModel(island), Config.IslandLock
	local flat = Vector3.new(1, 0, 1)
	local at, ground, gate = position * flat, model.Ground, model.Gate
	local centre = ground.Position * flat
	if (at - centre).Magnitude <= ground.Size.Y / 2 + lock.Margin then
		return true
	end
	local out = gate.Position * flat
	local along = at:Dot(out.Unit)
	return along > out.Magnitude + lock.PastGate
		and along < centre.Magnitude
		and (at - out.Unit * along).Magnitude <= gate.Size.X / 2 + lock.BridgeMargin
end

-- The client opens the gate for players who qualify; this is the real check.
function Progression.checkGate(player, session, root)
	for _, island in Config.Islands do
		if not Progression.IsIslandUnlocked(session.data.rebirths, island.Key) and trespassing(island, root.Position) then
			local spawnPad = workspace.World.CentralHub.SpawnLocation
			player.Character:PivotTo(spawnPad.CFrame + Vector3.new(0, 4, 0))
			hooks.feedback(player, "Error", 0, island.Name .. " needs " .. Config.GetIslandRequiredRebirths(island.Key) .. " rebirth(s)", "Rebirth")
		end
	end
end

function Progression.init(newHooks)
	hooks = newHooks
	ReplicatedStorage:SetAttribute("GoldenEndsAt", 0)
	buildBoards()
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
