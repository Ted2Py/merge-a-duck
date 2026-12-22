-- Core loop: plots, ducks, orbs, selling, eggs, rebirth, saving.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.GameConfig)
local PlayerData = require(ServerScriptService.PlayerData)
local DuckBuilder = require(ReplicatedStorage.DuckBuilder)
local Shop = require(ServerScriptService.Shop)
local Progression = require(ServerScriptService.Progression)
local Rewards = require(ServerScriptService.Rewards)
local Crystals = require(ServerScriptService.Crystals)
local Hub = require(ServerScriptService.HubFeatures)
local AnalyticsService = game:GetService("AnalyticsService")

local world = workspace:WaitForChild("World")
local hub = world.CentralHub
local sellPad = hub.SellRing.SellPad
local egg = hub.EggPedestal.PlaceholderEgg
local SELL_RADIUS = sellPad.Size.Y / 2 -- cylinder lying flat: Y is its diameter

local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage
local function remote(name)
	local event = remotes:FindFirstChild(name) or Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
	return event
end
local actionRemote = remote("Action")
local feedbackRemote = remote("Feedback")

-- ducks, coin orbs and players never push each other
local PhysicsService = game:GetService("PhysicsService")
local groups = Config.Collision
for _, name in groups do
	PhysicsService:RegisterCollisionGroup(name)
end
PhysicsService:CollisionGroupSetCollidable(groups.Ducks, groups.Orbs, false)
PhysicsService:CollisionGroupSetCollidable(groups.Ducks, groups.Players, false)
PhysicsService:CollisionGroupSetCollidable(groups.Orbs, groups.Players, false)

local random = Random.new()
local sessions = {} -- [player] = session
local plotOwners = {} -- [index] = player
local plotCount = #world.Plots:GetChildren()

-- Grid slots on a plot floor, centre first
local slots = {}
do
	local columns = Config.Ducks.GridColumns
	local middle = (columns - 1) / 2
	for row = 0, math.ceil(Config.Ducks.MaxPerPlot / columns) - 1 do
		for column = 0, columns - 1 do
			table.insert(slots, Vector2.new(column - middle, row - middle) * Config.Ducks.GridSpacing)
		end
	end
	table.sort(slots, function(a, b)
		return a.Magnitude < b.Magnitude
	end)
	-- spots for the +1 slot perk, in the gaps between the grid
	for _, gap in { Vector2.new(0.5, 0.5), Vector2.new(-0.5, -0.5), Vector2.new(-0.5, 0.5), Vector2.new(0.5, -0.5), Vector2.new(1.5, 0.5), Vector2.new(-1.5, -0.5), Vector2.new(-0.5, 1.5) } do
		table.insert(slots, gap * Config.Ducks.GridSpacing)
	end
end

local function plotModel(index)
	return world.Plots["Plot" .. index]
end

local function folderIn(parent, name)
	local folder = parent:FindFirstChild(name) or Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

-- a dark slate plaque with a gold edge behind a name
local function dressPlaque(label, parent, edge, round)
	local look = Config.Nameplate
	label.BackgroundColor3 = look.Plaque
	label.BackgroundTransparency = look.PlaqueTransparency
	label.BorderSizePixel = 0
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = look.Owned
	label.TextStrokeTransparency = 1
	label:SetAttribute("Styled", true) -- WorldFX leaves it alone
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(round or 0.18, 0)
	corner.Parent = parent
	local trim = Instance.new("UIStroke")
	trim.Name = "Trim"
	trim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trim.Color = look.Trim
	trim.Thickness = edge
	trim.Parent = parent
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0.05, 0), UDim.new(0.05, 0)
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0.08, 0), UDim.new(0.08, 0)
	padding.Parent = parent
end

local function outline(label, thickness, sizing)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Color = Color3.new(0, 0, 0)
	stroke.StrokeSizingMode = sizing
	stroke.Thickness = thickness
	stroke.Parent = label
end

-- the floating name over each plot, and the matching wooden sign
local function setSign(index, ownerName, rebirths)
	local text = if ownerName
		then ownerName .. "'s Plot" .. (if rebirths > 0 then " [R" .. rebirths .. "]" else "")
		else "Empty Plot"
	local plot = plotModel(index)
	local look = Config.Nameplate
	local sign = plot.PlotSign
	local plate = sign.SurfaceGui.TextLabel
	if not plate:FindFirstChild("Trim") then
		sign.Size = look.SignSize
		sign.Color = look.Plaque
		sign.Material = Enum.Material.SmoothPlastic
		dressPlaque(plate, plate, look.TrimThickness)
		plate.AnchorPoint = Vector2.new(0.5, 0.5)
		plate.Position = UDim2.fromScale(0.5, 0.5)
		plate.Size = UDim2.new(1, -look.TrimThickness * 2, 1, -look.TrimThickness * 2)
		outline(plate, look.TextEdge, Enum.StrokeSizingMode.FixedSize)
		sign.SurfaceGui.LightInfluence = 0 -- no washed-out look in bright light
	end
	plate.Text = text
	-- ground border, sign edge and floating name all wear the plot's own colour
	local own = plot:GetAttribute("PlotColor")
	if not own then
		own = plot.BorderBack.Color
		plot:SetAttribute("PlotColor", own)
	end
	local color = if ownerName then own else look.Neutral
	for _, side in { "BorderBack", "BorderFront", "BorderLeft", "BorderRight" } do
		plot[side].Color = color
	end
	plate.Trim.Color = color
	local board = plot.Floor:FindFirstChild("Nameplate")
	if not board then
		board = Instance.new("BillboardGui")
		board.Name = "Nameplate"
		board.Size = UDim2.fromScale(look.Width, look.Height)
		board.StudsOffsetWorldSpace = Vector3.new(0, look.Up, 0)
		board.MaxDistance = look.MaxDistance
		board.AlwaysOnTop = look.OnTop
		board.LightInfluence = 0 -- full brightness against sky and water
		board.Brightness = 1
		board.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.94, 0.86)
		dressPlaque(label, label, look.BillboardTrim, 0.5)
		outline(label, look.BillboardEdge, Enum.StrokeSizingMode.ScaledSize)
		label.Parent = board
		board.Parent = plot.Floor
	end
	board.Label.Text = text
	board.Label.TextColor3 = if ownerName then look.Owned else look.Empty
	board.Label.Trim.Color = color
end
for index = 1, plotCount do
	setSign(index)
end
for _, island in Config.Islands do
	DuckBuilder.islandEgg(world.Islands:WaitForChild(island.Key), island.Key)
end

-- A finished duck model standing on `spot` (height = floorTop), facing `rotation`
local function buildDuck(session, duck, spot, floorTop, rotation, scale)
	local tier, origin = Config.DuckTier(duck), Config.DuckOrigin(duck)
	local mutation = Config.DuckMutation(duck)
	local top = floorTop

	local model = DuckBuilder.create(tier)
	model.Name = Config.Tiers[tier].Name .. "Duck"
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
		end
	end
	local _, size = model:GetBoundingBox()
	model:ScaleTo(model:GetScale() * Config.Ducks.Height * Config.Tiers[tier].Scale * scale / size.Y)

	-- face the island centre, then rest the bounding box exactly on the floor
	model:PivotTo(CFrame.new(spot) * rotation)
	local box, boxSize = model:GetBoundingBox()
	model:PivotTo(model:GetPivot() + (Vector3.new(spot.X, top + boxSize.Y / 2, spot.Z) - box.Position))

	DuckBuilder.decorate(model, tier, top, false, origin)
	if origin > 0 then
		DuckBuilder.markOrigin(model, origin)
	end
	if mutation > 0 then
		DuckBuilder.mutate(model, mutation, tier, top)
	end
	DuckBuilder.applySkin(model, session.data.skin, top)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = Config.Collision.Ducks
		end
	end
	-- clients bob the duck around this fixed spot, so it can never drift away
	-- measured from the body alone, so wings and rings do not shift the pivot
	local body = model:FindFirstChildWhichIsA("MeshPart") or model.PrimaryPart
	model:SetAttribute("Home", model:GetPivot())
	model:SetAttribute("Foot", body.Position - Vector3.new(0, body.Size.Y / 2, 0))
	model:SetAttribute("Phase", random:NextNumber(0, 6))
	model:SetAttribute("Duck", duck) -- tier, island and finish, for the stat card
	return model
end

-- `how` marks the model for the client: "Merged" or "Redress" (see Flock)
local function spawnDuck(session, slot, duck, how)
	local tier, origin, mutation = Config.DuckTier(duck), Config.DuckOrigin(duck), Config.DuckMutation(duck)
	local plot = plotModel(session.plot)
	local floor = plot.Floor
	local offset = slots[slot]
	local spot = floor.CFrame:PointToWorldSpace(Vector3.new(offset.X, floor.Size.Y / 2, offset.Y))
	local model = buildDuck(session, duck, spot, floor.Position.Y + floor.Size.Y / 2, floor.CFrame.Rotation, 1)
	model:SetAttribute("Slot", slot)
	if how then
		model:SetAttribute(how, true)
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = folderIn(plot, "Ducks")

	table.insert(session.ducks, {
		slot = slot,
		tier = tier,
		origin = origin,
		mutation = mutation,
		position = spot,
		nextDrop = os.clock() + Config.Tiers[tier].DropInterval,
	})
	return model
end

-- Lowest rarity the player owns enough of to merge, or 0
local function mergeableTier(data)
	local counts = {}
	for _, duck in data.ducks do
		local tier = Config.DuckTier(duck)
		counts[tier] = (counts[tier] or 0) + 1
	end
	for tier = 1, #Config.Tiers - 1 do
		if (counts[tier] or 0) >= Config.Merge.Required then
			return tier
		end
	end
	return 0
end

local function clearPlot(index)
	local plot = plotModel(index)
	folderIn(plot, "Ducks"):ClearAllChildren()
	folderIn(plot, "Orbs"):ClearAllChildren()
end

-- rebuild every duck on the plot (after a skin change)
local function respawnDucks(session)
	folderIn(plotModel(session.plot), "Ducks"):ClearAllChildren()
	session.ducks = {}
	local newest
	for slot, owned in session.data.ducks do
		if slot <= #slots then
			newest = spawnDuck(session, slot, owned, "Redress")
		end
	end
	return newest
end

-- After a merge or fusion only the used ducks leave. The others keep their
-- models (so they stay where they had wandered to) and take their new slot
-- numbers. `used` = old slot numbers; returns the models that are on their way out.
local function retireDucks(session, used)
	local function renumbered(slot)
		if table.find(used, slot) then
			return nil
		end
		local new = slot
		for _, gone in used do
			if gone < slot then
				new -= 1
			end
		end
		return new
	end
	local leaving = {}
	for _, model in folderIn(plotModel(session.plot), "Ducks"):GetChildren() do
		local slot = model:GetAttribute("Slot")
		if slot then
			local new = renumbered(slot)
			model:SetAttribute("Slot", new)
			if not new then
				table.insert(leaving, model)
			end
		end
	end
	for index = #session.ducks, 1, -1 do
		local new = renumbered(session.ducks[index].slot)
		if new then
			session.ducks[index].slot = new
		else
			table.remove(session.ducks, index)
		end
	end
	return leaving
end

-- gives a model to every owned duck that has none yet; returns the last one made
local function fillDucks(session)
	local has = {}
	for _, model in folderIn(plotModel(session.plot), "Ducks"):GetChildren() do
		local slot = model:GetAttribute("Slot")
		if slot then
			has[slot] = true
		end
	end
	local newest
	for slot, owned in session.data.ducks do
		if slot <= #slots and not has[slot] then
			newest = spawnDuck(session, slot, owned, "Merged")
		end
	end
	return newest
end

-- Melt the oldest orbs into one bigger orb worth their total: 5 plain make a
-- Silver, 2 Silvers make a Gold. Returns false when nothing can be melted.
local function compactOrbs(orbs)
	local silver, gold = Config.Orbs.Silver, Config.Orbs.Gold
	local plain, silvers = {}, {}
	for _, orb in orbs:GetChildren() do
		local count = orb:GetAttribute("Count")
		if count < silver.Holds then
			table.insert(plain, orb)
		elseif count < gold.Holds then
			table.insert(silvers, orb)
		end
	end
	local group, look, size = plain, silver, silver.Holds
	if #plain < silver.Holds then
		group, look, size = silvers, gold, math.ceil(gold.Holds / silver.Holds)
		if #silvers < size then
			return false
		end
	end
	local keep = group[1]
	local value, count = keep:GetAttribute("Value"), keep:GetAttribute("Count")
	for index = 2, size do
		value += group[index]:GetAttribute("Value")
		count += group[index]:GetAttribute("Count")
		group[index]:Destroy()
	end
	local floorY = keep.Position.Y - keep.Size.Y / 2
	keep.Size = Vector3.one * look.Size
	keep.Position = Vector3.new(keep.Position.X, floorY + look.Size / 2, keep.Position.Z)
	keep.Color = look.Color
	keep:SetAttribute("Value", value)
	keep:SetAttribute("Count", count)
	local light = keep:FindFirstChildOfClass("PointLight") or Instance.new("PointLight")
	light.Color = look.Color
	light.Range = look.LightRange
	light.Parent = keep
	return true
end

local function dropOrb(session, duck)
	local plot = plotModel(session.plot)
	local orbs = folderIn(plot, "Orbs")
	if #orbs:GetChildren() >= Config.Orbs.MaxPerPlot and not compactOrbs(orbs) then
		return -- the pile is full of Gold orbs: go and collect them
	end
	local floor = plot.Floor
	local scatter = Config.Orbs.Scatter
	local half = floor.Size.X / 2 - Config.Orbs.Size
	local localSpot = floor.CFrame:PointToObjectSpace(duck.position)
	local x = math.clamp(localSpot.X + random:NextNumber(-scatter, scatter), -half, half)
	local z = math.clamp(localSpot.Z + random:NextNumber(-scatter, scatter), -half, half)

	local info = Config.Tiers[duck.tier]
	local orb = Instance.new("Part")
	orb.Name = "Orb"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.one * Config.Orbs.Size
	orb.Material = Enum.Material.Neon
	orb.Color = if duck.tier == Config.StarterDuckTier then Color3.fromRGB(255, 200, 40) else info.Color
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanTouch = false
	orb.CanQuery = false
	orb.CastShadow = false
	orb.CollisionGroup = Config.Collision.Orbs
	orb:SetAttribute("Count", 1)
	orb:SetAttribute("Slot", duck.slot) -- which duck laid it, for the hop and quack
	orb.Position = floor.CFrame:PointToWorldSpace(Vector3.new(x, floor.Size.Y / 2 + Config.Orbs.Size / 2, z))
	local island = Config.Islands[duck.origin]
	local mutated = Config.Mutations[duck.mutation]
	if mutated then
		orb.Color = mutated.Color
	end
	local golden = Progression.orbMultiplier()
	if golden > 1 then
		orb.Color = Color3.fromRGB(255, 215, 40)
		orb.Size *= 1.3
	end
	orb:SetAttribute("Value", Config.BaseSellValue * info.Multiplier * (if island then island.CoinMultiplier else 1) * golden * (if mutated then mutated.Multiplier else 1))
	orb.Parent = orbs
end

-- The follower is the player's most valuable duck
local function bestDuck(data)
	local best, score = nil, -1
	for _, duck in data.ducks do
		local mutated = Config.Mutations[Config.DuckMutation(duck)]
		local island = Config.Islands[Config.DuckOrigin(duck)]
		local value = Config.Tiers[Config.DuckTier(duck)].Multiplier
			* (if mutated then mutated.Multiplier else 1) * (if island then island.CoinMultiplier else 1)
		if value > score then
			best, score = duck, value
		end
	end
	return best
end

local followers = workspace.World:FindFirstChild("Followers") or Instance.new("Folder")
followers.Name = "Followers"
followers.Parent = workspace.World

-- Only rebuilds when the duck or its skin changed; clients do the walking
local function refreshFollower(player, session)
	local data = session.data
	local duck = data.follow and bestDuck(data)
	local key = if duck then duck .. "|" .. data.skin else ""
	if key == session.followerKey then
		return
	end
	session.followerKey = key
	if session.follower then
		session.follower:Destroy()
		session.follower = nil
	end
	if not duck then
		return
	end
	local spot = workspace.World.CentralHub.SpawnLocation.Position
	local model = buildDuck(session, duck, spot, spot.Y, CFrame.identity, Config.Follower.Scale)
	model.Name = "Follower" .. player.UserId
	model:SetAttribute("Owner", player.UserId)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- it moves only on clients
	model.Parent = followers
	session.follower = model
end

local function refreshBadge(player)
	local session = sessions[player]
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not session or not head then
		return
	end
	local old = head:FindFirstChild("RebirthBadge")
	if old then
		old:Destroy()
	end
	local rebirths, look = session.data.rebirths, nil
	for _, badge in Config.RebirthBonus.Badges do
		if rebirths >= badge.Rebirths then
			look = badge
		end
	end
	if not look then
		return
	end
	local board = Instance.new("BillboardGui")
	board.Name = "RebirthBadge"
	board.Size = UDim2.fromScale(3, 1.8)
	board.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	board.MaxDistance = 100
	local function block(x, y, w, h, turn)
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(x, y)
		frame.Size = UDim2.fromScale(w, h)
		frame.Rotation = turn
		frame.BackgroundColor3 = look.Color
		frame.BorderSizePixel = 0
		frame.Parent = board
	end
	-- a little crown: band plus three points
	block(0.5, 0.4, 0.36, 0.11, 0)
	for _, x in { 0.36, 0.5, 0.64 } do
		block(x, if x == 0.5 then 0.2 else 0.25, 0.09, 0.15, 45)
		block(x, 0.31, 0.07, 0.11, 0)
	end
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0, 0.48)
	label.Size = UDim2.fromScale(1, 0.52)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = "[R" .. rebirths .. "]"
	label.TextColor3 = look.Color
	label.TextStrokeTransparency = 0
	label.Parent = board
	board.Parent = head
end

local joinExtras -- filled in below, once the grant helpers exist
local friendsHere = {} -- [player] = { [friend in this server] = true }
local function coinBonus(player, data)
	local friends = friendsHere[player]
	return Config.CoinBonus(data) * Config.FriendFactor(friends ~= nil and next(friends) ~= nil)
end

local function publish(player)
	local session = sessions[player]
	if not session then
		return
	end
	local data = session.data
	setSign(session.plot, player.DisplayName, data.rebirths)
	player:SetAttribute("Coins", data.coins)
	player:SetAttribute("Carried", session.carried)
	player:SetAttribute("BagSize", Config.BagSize(data))
	player:SetAttribute("BagLevel", data.bag)
	player:SetAttribute("Rebirths", data.rebirths)
	player:SetAttribute("DuckCount", #data.ducks)
	player:SetAttribute("EggCost", Config.EggCost(data.eggsBought))
	player:SetAttribute("RebirthCost", Config.RebirthCost(data.rebirths))
	player:SetAttribute("PlotIndex", session.plot)
	player:SetAttribute("MergeTier", mergeableTier(data))
	player:SetAttribute("LuckSeconds", math.ceil(data.luckSeconds))
	player:SetAttribute("Discovered", Progression.discover(data))
	Progression.milestones(player, session)
	player:SetAttribute("DexCount", #data.dex)
	player:SetAttribute("Dex", table.concat(data.dex, ","))
	player:SetAttribute("LuckBonus", Config.LuckBonus(data))
	player:SetAttribute("CoinBonus", coinBonus(player, data))
	player:SetAttribute("HatchWait", Config.HatchWait(data))
	player:SetAttribute("Gems", data.gems)
	for key in Config.GemUpgrades do
		player:SetAttribute("Up" .. key, Config.UpgradeLevel(data, key))
	end
	player:SetAttribute("Mutations", table.concat(data.mutations, ","))
	local counts = table.create(#Config.Tiers, 0)
	for _, duck in data.ducks do
		counts[Config.DuckTier(duck)] += 1
	end
	player:SetAttribute("DuckCounts", table.concat(counts, ","))
	player:SetAttribute("Skins", table.concat(data.skins, ","))
	player:SetAttribute("Skin", data.skin)
	player:SetAttribute("Tokens", Progression.tokens(data))
	for key in Config.Perks do
		player:SetAttribute("Perk" .. key, data.perks[key] or 0)
	end
	player:SetAttribute("MaxDucks", Config.MaxDucks(data))
	Rewards.publish(player, session)
	player:SetAttribute("Follow", data.follow)
	player:SetAttribute("Multi", math.min(session.multi or 1, Config.MaxHatch(data.rebirths)))
	refreshFollower(player, session)
	Hub.publish(player, session)
	for _, island in Config.Islands do
		player:SetAttribute(island.Key .. "EggCost", Config.IslandEggCost(island, data.islandEggs[island.Key] or 0))
	end
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Coins.Value = data.coins
		stats.Rebirths.Value = data.rebirths
	end
end

local function rollTier(lucky, weights, rebirths, bonus)
	local roll = random:NextNumber() * 100
	for index, percent in Config.EggOdds(lucky, weights, rebirths, bonus) do
		roll -= percent
		if roll <= 0 then
			return index
		end
	end
	return 1
end

local function rollMutation(boost)
	local roll = random:NextNumber() * 100
	local odds = Config.MutationOdds(boost)
	for index = #odds, 1, -1 do -- rarest first
		roll -= odds[index]
		if roll < 0 then
			return index
		end
	end
	return 0
end

local function buyEgg(player, originIndex)
	local island = originIndex and Config.Islands[originIndex]
	local session = sessions[player]
	if not session or os.clock() - session.lastBuy < Config.Egg.BuyCooldown * Config.HatchWait(session.data) then
		return
	end
	session.lastBuy = os.clock()
	local data = session.data
	if island and not Progression.IsIslandUnlocked(data.rebirths, island.Key) then
		feedbackRemote:FireClient(player, "Error", 0, island.EggName .. " needs " .. Config.GetIslandRequiredRebirths(island.Key) .. " rebirth(s)", "BuyEgg")
		return
	end

	-- multi-hatch: stop early when the coins or the room run out
	local hatched = {}
	local problem
	for _ = 1, math.min(session.multi or 1, Config.MaxHatch(data.rebirths)) do
		local bought = if island then data.islandEggs[island.Key] or 0 else data.eggsBought
		local cost = if island then Config.IslandEggCost(island, bought) else Config.EggCost(bought)
		-- with few slots a full plot can have nothing to merge, so then allow one more
		if #data.ducks >= Config.MaxDucks(data) and (mergeableTier(data) > 0 or #data.ducks >= #slots) then
			problem = "Your plot is full - merge or rebirth"
			break
		end
		if data.coins < cost then
			problem = "Need " .. Config.Short(cost - data.coins) .. " more coins"
			break
		end
		data.coins -= cost
		if island then
			data.islandEggs[island.Key] = bought + 1
		else
			data.eggsBought += 1
		end
		local tier = rollTier(Config.LuckFactor(data.luckSeconds > 0, Config.ServerBoost("Luck")), island and island.Odds, data.rebirths, Config.LuckBonus(data))
		local mutation = rollMutation(Config.MutationBoost(island and island.MutationBoost, data.perks.Mutation))
		local duck = Config.MakeDuck(tier, if island then originIndex else 0, mutation)
		table.insert(data.ducks, duck)
		local model = spawnDuck(session, #data.ducks, duck)
		table.insert(hatched, { cost = cost, tier = tier, mutation = mutation, model = model })
		Rewards.progress(player, "Hatch", 1)
		if island then
			Rewards.progress(player, "Hatch" .. island.Key, 1)
		end
		if mutation > 0 then
			Rewards.progress(player, "Mutation", 1)
		end
	end
	if #hatched == 0 then
		feedbackRemote:FireClient(player, "Error", 0, problem, "BuyEgg")
		return
	end
	publish(player)
	Hub.tutorial(player, "Egg")
	-- rarest last, so its message is the one left on screen
	table.sort(hatched, function(a, b)
		return a.tier * 10 + a.mutation < b.tier * 10 + b.mutation
	end)
	for _, egg in hatched do
		feedbackRemote:FireClient(player, "Hatch", egg.cost, Config.DuckName(egg.tier, egg.mutation), egg.tier, egg.model, originIndex, egg.mutation)
		Progression.announce(player, egg.tier, session.plot, egg.mutation)
	end
end

-- fast travel: 0 is the spawn, otherwise an unlocked island
local function travel(player, index)
	local session = sessions[player]
	local unlocks = Config.Unlocks
	if not session or session.data.rebirths < unlocks.FastTravel or os.clock() - (session.lastTravel or 0) < unlocks.TravelCooldown then
		return
	end
	-- -1 is the Meadow, 0 the spawn
	local island = if index == -1 then Config.Meadow else Config.Islands[index]
	if index ~= 0 and (not island or not Progression.IsIslandUnlocked(session.data.rebirths, island.Key)) then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local world = workspace.World
	if not root then
		return
	end
	session.lastTravel = os.clock()
	local hub = world.CentralHub
	local target, facing
	if island then
		local ground = Progression.islandModel(island).Ground
		local toHub = Vector3.new(-ground.Position.X, 0, -ground.Position.Z).Unit
		local top = ground.Position.Y + ground.Size.X / 2 + 4
		target = Vector3.new(ground.Position.X, top, ground.Position.Z) + toHub * unlocks.ArriveDistance
		facing = Vector3.new(ground.Position.X, top, ground.Position.Z)
	else
		target = hub.SpawnLocation.Position + Vector3.new(0, 4, 0)
		facing = target - Vector3.zAxis
	end
	pcall(player.RequestStreamAroundAsync, player, target) -- yields while the area streams in
	if player.Character == character and root.Parent then
		character:PivotTo(CFrame.lookAt(target, facing))
		feedbackRemote:FireClient(player, "Travel", 0, if island then island.Name else "Spawn")
	end
end

local function rebirth(player)
	local session = sessions[player]
	if not session or os.clock() - session.lastRebirth < Config.Rebirth.Cooldown then
		return
	end
	session.lastRebirth = os.clock()
	local data = session.data
	local cost = Config.RebirthCost(data.rebirths)
	if data.coins < cost then
		feedbackRemote:FireClient(player, "Error", 0, "Rebirth needs " .. Config.Short(cost - data.coins) .. " more coins", "Rebirth")
		return
	end
	data.rebirths += 1
	local gems = Config.GemReward(data.rebirths)
	data.gems += gems
	data.coins = Config.StartingCoins
	data.eggsBought = 0
	data.islandEggs = {}
	data.ducks = { Config.StarterDuckTier } -- a rebirth always leaves one starter duck
	session.carried = 0
	session.carriedValue = 0
	session.ducks = {}
	clearPlot(session.plot)
	spawnDuck(session, 1, Config.StarterDuckTier)
	Rewards.progress(player, "Rebirth", 1)
	publish(player)
	Progression.applySpeed(player)
	refreshBadge(player)
	feedbackRemote:FireClient(player, "Rebirth", Config.RebirthMultiplier(data.rebirths), gems)
end

-- Turns 3 ducks of one tier into 1 of the next. Plain ducks are used before
-- mutated ones, and the new duck keeps the best mutation of the three.
local function mergeOnce(data, tier, slotsUsed)
	local matching = {}
	for index, duck in data.ducks do
		if Config.DuckTier(duck) == tier then
			table.insert(matching, index)
		end
	end
	table.sort(matching, function(a, b)
		return data.ducks[a] < data.ducks[b] -- mutation is the highest digit
	end)
	local used = { table.unpack(matching, 1, Config.Merge.Required) }
	local origin, mutation = nil, 0
	for _, index in used do
		-- the new duck comes from the earliest island used
		local from = Config.DuckOrigin(data.ducks[index])
		if not origin or Config.OriginRank(from) < Config.OriginRank(origin) then
			origin = from
		end
		mutation = math.max(mutation, Config.DuckMutation(data.ducks[index]))
	end
	table.sort(used, function(a, b)
		return a > b
	end)
	for _, index in used do
		table.remove(data.ducks, index)
		table.remove(slotsUsed, index)
	end
	table.insert(data.ducks, Config.MakeDuck(tier + 1, origin, mutation))
	table.insert(slotsUsed, false) -- new ducks have no model to pull in
	return tier + 1, mutation
end

local function merge(player, everything)
	local session = sessions[player]
	-- Nothing below yields, so one request finishes before the next starts;
	-- the cooldown stops a double tap from merging twice.
	if not session or os.clock() - session.lastMerge < Config.Merge.Cooldown then
		return
	end
	session.lastMerge = os.clock()
	local data = session.data
	local tier = mergeableTier(data)
	if tier == 0 then
		feedbackRemote:FireClient(player, "Error", 0, "You need " .. Config.Merge.Required .. " ducks of one rarity", "Merge")
		return
	end
	local made, newTier, mutation = 0, 0, 0
	-- follows which plot models get used up, for the vortex
	local left = {}
	for slot in data.ducks do
		left[slot] = slot
	end
	local before = #left
	repeat
		newTier, mutation = mergeOnce(data, tier, left)
		made += 1
		tier = mergeableTier(data)
	until not everything or tier == 0
	local kept = {}
	for _, slot in left do
		if slot then
			kept[slot] = true
		end
	end
	local used = {}
	for slot = 1, before do
		if not kept[slot] then
			table.insert(used, slot)
		end
	end
	Rewards.progress(player, "Merge", made)
	local leaving = retireDucks(session, used)
	publish(player)
	Hub.tutorial(player, "Merge")
	-- the old ducks swirl together first, then the new one appears
	feedbackRemote:FireClient(player, "Vortex", 0, "", leaving)
	task.delay(Config.MergeFX.Seconds, function()
		if sessions[player] ~= session then
			return
		end
		for _, model in leaving do
			model:Destroy()
		end
		local newest = fillDucks(session)
		feedbackRemote:FireClient(player, "Merge", made, Config.DuckName(newTier, mutation), newTier, newest)
	end)
end

local function redeem(player, text)
	local session = sessions[player]
	if not session or type(text) ~= "string" or #text > Config.CodeMaxLength then
		return
	end
	if os.clock() - session.lastCode < Config.CodeCooldown then
		return
	end
	session.lastCode = os.clock()
	local function refuse(message)
		feedbackRemote:FireClient(player, "Error", 0, message, "Codes")
	end
	local code = string.upper((string.gsub(text, "%s", "")))
	local reward = Config.Codes[code]
	local data = session.data
	local creator = reward ~= nil and reward.Type == "Creator"
	if not reward then
		return refuse("Invalid code - check the spelling")
	elseif not session.canSave then
		return refuse("Your save didn't load - try again after rejoining")
	elseif data.codes[code] then
		return refuse("Already Redeemed - you used that code")
	elseif creator and Config.CreatorOnePerPlayer and data.creatorCode ~= "" then
		return refuse("You already used a creator code")
	elseif #data.ducks + (if creator then reward.Eggs else 1) > Config.MaxDucks(data) then
		return refuse("Make room on your plot first")
	end
	local first = data.firstCode == ""
	data.codes[code] = os.time()
	if first then
		data.firstCode = code -- the video that brought this player in
	end
	data.coins += reward.Coins
	local tier = reward.Tier
	if creator then
		if data.creatorCode == "" then
			data.creatorCode = code
		end
		for _ = 1, reward.Eggs do
			Rewards.grant(session, { MinTier = reward.MinTier })
			tier = Config.DuckTier(data.ducks[#data.ducks])
		end
		-- one line per redemption: search the server log for [CreatorCode]
		print(string.format("[CreatorCode] code=%s userId=%d firstCode=%s minutesPlayed=%d",
			code, player.UserId, tostring(first), data.timePlayed // 60))
	else
		table.insert(data.ducks, tier)
		spawnDuck(session, #data.ducks, tier)
	end
	publish(player)
	feedbackRemote:FireClient(player, "Code", reward.Coins, Config.Tiers[tier].Name, tier)

	task.spawn(function()
		PlayerData.save(player.UserId, data)
		PlayerData.countCode(code, first)
	end)
	local ok, problem = pcall(function()
		AnalyticsService:LogCustomEvent(player, "CodeRedeemed", 1, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = code,
			[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = if first then "First code" else "Later code",
			[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = if creator then "Creator" else "Promo",
		})
	end)
	if not ok then
		warn("[Codes] analytics: " .. tostring(problem))
	end
end

local function inFrenzy(session)
	return (session.frenzyEnds or 0) > workspace:GetServerTimeNow()
end

-- each press fills the meter; a full meter starts the frenzy
local function quack(player)
	local session = sessions[player]
	local frenzy = Config.Frenzy
	if not session or inFrenzy(session) or os.clock() - (session.lastQuack or 0) < frenzy.PressGap then
		return
	end
	session.lastQuack = os.clock()
	Hub.combo(session, Config.Combo.PerQuack)
	session.frenzy = (session.frenzy or 0) + frenzy.PerPress
	if session.frenzy >= 100 then
		session.frenzy = 0
		session.frenzyEnds = workspace:GetServerTimeNow() + frenzy.Seconds
		player:SetAttribute("FrenzyEndsAt", session.frenzyEnds)
		-- drops already waiting speed up too
		for _, duck in session.ducks do
			duck.nextDrop = math.min(duck.nextDrop, os.clock() + Config.Tiers[duck.tier].DropInterval / frenzy.DropSpeed)
		end
		feedbackRemote:FireClient(player, "Frenzy", frenzy.Seconds)
		Hub.tutorial(player, "Frenzy")
	end
	player:SetAttribute("Frenzy", session.frenzy)
end

-- Toggles are sent as the value the player wants, not as "flip". Requests that
-- come too close together are not dropped: the last one is applied a moment later.
local function setLater(player, field, value, apply)
	local session = sessions[player]
	if not session then
		return
	end
	session.wanted = session.wanted or {}
	session.applied = session.applied or {}
	local waiting = session.wanted[field] ~= nil
	session.wanted[field] = value
	if waiting then
		return -- already scheduled; it will pick up this newer value
	end
	local wait = math.max(0, (session.applied[field] or 0) + Config.Toggle.Apply - os.clock())
	task.delay(wait, function()
		if sessions[player] ~= session then
			return
		end
		local latest = session.wanted[field]
		session.wanted[field] = nil
		session.applied[field] = os.clock()
		apply(session, latest)
		publish(player)
	end)
end

actionRemote.OnServerEvent:Connect(function(player, action, argument)
	if Hub.action(player, action, argument) then
		return
	elseif action == "Quack" then
		quack(player)
	elseif action == "BuyBag" then
		Progression.buyBag(player)
	elseif action == "Upgrade" then
		Progression.buyUpgrade(player, argument)
	elseif action == "Merge" then
		merge(player)
	elseif action == "MergeAll" then
		merge(player, true)
	elseif action == "Follow" then
		if type(argument) == "boolean" then
			setLater(player, "follow", argument, function(session, on)
				session.data.follow = on
			end)
		end
	elseif action == "ShopBuy" then
		Shop.prompt(player, argument)
	elseif action == "Redeem" then
		redeem(player, argument)
	elseif action == "Skin" then
		if type(argument) == "string" then
			setLater(player, "skin", argument, function(_, key)
				Progression.useSkin(player, key)
			end)
		end
	elseif action == "Perk" then
		Progression.buyPerk(player, argument)
	elseif action == "ClaimQuest" then
		Rewards.claimQuest(player, argument)
	elseif action == "ClaimDaily" then
		Rewards.claimDaily(player)
	elseif action == "ClaimGift" then
		Progression.claimGift(player, argument)
	elseif action == "BuyEgg" then
		-- the island index comes from the client; buyEgg checks it is unlocked
		buyEgg(player, if type(argument) == "number" and Config.Islands[argument] then argument else nil)
	elseif action == "Rebirth" then
		rebirth(player)
	elseif action == "Travel" then
		if type(argument) == "number" then
			travel(player, argument)
		end
	elseif action == "Multi" then
		-- the x1 / x2 / x3 pills: any count the rebirths allow
		local session = sessions[player]
		if session and type(argument) == "number" and argument % 1 == 0
			and argument >= 1 and argument <= Config.MaxHatch(session.data.rebirths) then
			setLater(player, "multi", argument, function(current, count)
				current.multi = count
			end)
		end
	end
end)

local prompt = egg:FindFirstChild("BuyPrompt") or Instance.new("ProximityPrompt")
prompt.Name = "BuyPrompt"
prompt.ActionText = "Buy Egg"
prompt.ObjectText = "Duck Egg"
prompt.HoldDuration = 0
prompt.RequiresLineOfSight = false
prompt.MaxActivationDistance = Config.Egg.PromptDistance
-- the button floats in front of the egg (on the side players arrive from), never inside it
local function floatPrompt(promptObject, eggPart, toward)
	local point = eggPart:FindFirstChild("PromptPoint") or Instance.new("Attachment")
	point.Name = "PromptPoint"
	point.Parent = eggPart
	local flat = Vector3.new(toward.X - eggPart.Position.X, 0, toward.Z - eggPart.Position.Z)
	local direction = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	point.WorldPosition = eggPart.Position + direction * (math.max(eggPart.Size.X, eggPart.Size.Z) / 2 + Config.EggPrompt.Out) + Vector3.new(0, Config.EggPrompt.Up, 0)
	promptObject.Parent = point
end
floatPrompt(prompt, egg, Vector3.zero) -- the bridge side
prompt.Triggered:Connect(function(player)
	buyEgg(player)
end)

-- one egg on each island
for index, island in Config.Islands do
	local islandEgg = Progression.islandModel(island).IslandEgg
	local islandPrompt = prompt:Clone()
	islandPrompt.Name = "BuyPrompt"
	islandPrompt.ObjectText = island.EggName
	floatPrompt(islandPrompt, islandEgg, Vector3.zero) -- the bridge side
	islandPrompt.Triggered:Connect(function(player)
		buyEgg(player, index)
	end)
end

local waiting = {} -- loaded players waiting for a free plot

local function assignPlot(player, data, loaded)
	for index = 1, plotCount do
		if not plotOwners[index] then
			plotOwners[index] = player
			local session = {
				plot = index,
				data = data,
				canSave = loaded,
				carried = 0,
				carriedValue = 0,
				ducks = {},
				lastBuy = 0,
				lastSell = 0,
				lastRebirth = 0,
				lastMerge = 0,
				lastCode = 0,
			}
			sessions[player] = session
			Progression.startVisit(player, session)
			clearPlot(index)
			for slot, tier in data.ducks do
				if slot <= #slots then
					spawnDuck(session, slot, tier)
				end
			end
			-- publish() below writes the plot's name
			publish(player)
			Progression.applySpeed(player)
			refreshBadge(player)
			if not loaded then
				feedbackRemote:FireClient(player, "Error", 0, "Couldn't load your save - this visit won't be saved")
			end
			local gems = PlayerData.backfilled[player.UserId]
			if gems then
				PlayerData.backfilled[player.UserId] = nil
				-- after the HUD has finished loading
				task.delay(Config.Daily.PopupDelay, function()
					feedbackRemote:FireClient(player, "Perk", gems, "+" .. gems .. " Gems for your past rebirths!")
				end)
			end
			joinExtras(player, sessions[player])
			return true
		end
	end
	return false
end

local function applyGrant(player, session)
	local data = session.data
	if not session.canSave or data.creatorGrant then
		return false
	end
	data.creatorGrant = true
	data.gems += Config.CreatorGrant.Gems
	if not data.starterPack then
		Shop.grant("StarterPack", player, data)
	end
	publish(player)
	feedbackRemote:FireClient(player, "Purchase", 0, "Creator gift: Starter Pack + " .. Config.CreatorGrant.Gems .. " Gems!")
	print("[CreatorGrant] applied to userId=" .. player.UserId)
	task.spawn(PlayerData.save, player.UserId, data)
	return true
end

function joinExtras(player, session)
	task.spawn(function()
		if not session.data.creatorGrant and PlayerData.hasGrant(player.UserId) and sessions[player] == session then
			applyGrant(player, session)
		end
	end)
	task.delay(Config.Friends.NoticeDelay, function()
		if sessions[player] == session and not session.data.friendNotice and not player:GetAttribute("FriendBoost") then
			session.data.friendNotice = true
			feedbackRemote:FireClient(player, "Notice", Config.Friends.NoticeSeconds, Config.Friends.Notice)
		end
	end)
end

Progression.init({
	getSession = function(player)
		return sessions[player]
	end,
	publish = publish,
	spawnDuck = spawnDuck,
	respawnDucks = respawnDucks,
	feedback = function(player, ...)
		feedbackRemote:FireClient(player, ...)
	end,
	broadcast = function(...)
		feedbackRemote:FireAllClients(...)
	end,
})

Rewards.init({
	getSession = function(player)
		return sessions[player]
	end,
	publish = publish,
	spawnDuck = spawnDuck,
	feedback = function(player, ...)
		feedbackRemote:FireClient(player, ...)
	end,
})

Hub.init({
	getSession = function(player)
		return sessions[player]
	end,
	publish = publish,
	spawnDuck = spawnDuck,
	retireDucks = retireDucks,
	fillDucks = fillDucks,
	maxSlots = Config.MaxDucks,
	burstOrbs = Crystals.burst,
	announce = Progression.announce,
	feedback = function(player, ...)
		feedbackRemote:FireClient(player, ...)
	end,
	broadcast = function(...)
		feedbackRemote:FireAllClients(...)
	end,
})

Shop.init({
	boost = Hub.startBoost,
	giveDuck = function(player, duck)
		local session = sessions[player]
		table.insert(session.data.ducks, duck)
		if #session.data.ducks <= #slots then
			spawnDuck(session, #session.data.ducks, duck)
		end
	end,
	getSession = function(player)
		return sessions[player]
	end,
	publish = publish,
	feedback = function(player, ...)
		feedbackRemote:FireClient(player, ...)
	end,
})

local function groupCharacter(character)
	local function assign(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = Config.Collision.Players
		end
	end
	for _, part in character:GetDescendants() do
		assign(part)
	end
	character.DescendantAdded:Connect(assign)
end

local function onPlayerAdded(player)
	task.spawn(Shop.setup, player)
	if player.Character then
		groupCharacter(player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		groupCharacter(character)
		character:WaitForChild("Humanoid", 10)
		Progression.applySpeed(player)
		character:WaitForChild("Head", 10)
		refreshBadge(player)
	end)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Coins", "Rebirths" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player

	-- wait until the player has really loaded in (pre-roll ads delay this on mobile)
	while player.Parent and player.Presence ~= Enum.PlayerPresence.Connected do
		player:GetPropertyChangedSignal("Presence"):Wait()
	end
	local data, loaded = PlayerData.load(player.UserId)
	if not player.Parent then
		return
	end
	if not assignPlot(player, data, loaded) then
		waiting[player] = { data, loaded }
		feedbackRemote:FireClient(player, "Error", 0, "All plots are full - you'll get the next free one")
	end
end

local function save(session, userId)
	if session.canSave then
		PlayerData.save(userId, session.data)
		Progression.recordScore(userId, session.data)
	end
end

local pendingSaves = 0
Players.PlayerRemoving:Connect(function(player)
	waiting[player] = nil
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	if session.follower then
		session.follower:Destroy()
	end
	pendingSaves += 1
	save(session, player.UserId)
	pendingSaves -= 1
	clearPlot(session.plot)
	plotOwners[session.plot] = nil
	setSign(session.plot)
	local nextPlayer, entry = next(waiting)
	if nextPlayer then
		waiting[nextPlayer] = nil
		assignPlot(nextPlayer, entry[1], entry[2])
	end
end)

-- friend boost: decided only here, from Roblox's friend list; nothing to spoof
local function refreshFriend(player)
	local friends = friendsHere[player]
	local active = friends ~= nil and next(friends) ~= nil
	if active == (player:GetAttribute("FriendBoost") == true) then
		return
	end
	player:SetAttribute("FriendBoost", active)
	publish(player)
	if active then
		feedbackRemote:FireClient(player, "FriendBoost", 0, Config.Friends.ActiveNotice)
	end
end

local function trackFriends(player)
	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		end
		local ok, friends = pcall(player.IsFriendsWithAsync, player, other.UserId)
		if ok and friends and player.Parent and other.Parent then
			friendsHere[player] = friendsHere[player] or {}
			friendsHere[other] = friendsHere[other] or {}
			friendsHere[player][other] = true
			friendsHere[other][player] = true
			refreshFriend(player)
			refreshFriend(other)
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	local friends = friendsHere[player]
	friendsHere[player] = nil
	for other in friends or {} do
		if friendsHere[other] then
			friendsHere[other][player] = nil
			refreshFriend(other)
		end
	end
end)
Players.PlayerAdded:Connect(trackFriends)
for _, player in Players:GetPlayers() do
	task.spawn(trackFriends, player)
end

-- owner-only chat commands (the game's creator, checked on the server)
local TextChatService = game:GetService("TextChatService")
local function ownerCommand(alias, run)
	local command = Instance.new("TextChatCommand")
	command.Name = "Owner" .. string.sub(alias, 2)
	command.PrimaryAlias = alias
	command.Triggered:Connect(function(textSource, message)
		if game.CreatorType ~= Enum.CreatorType.User or textSource.UserId ~= game.CreatorId then
			return
		end
		local player = Players:GetPlayerByUserId(textSource.UserId)
		if player then
			run(player, message)
		end
	end)
	command.Parent = TextChatService
end

ownerCommand("/grantcreator", function(owner, message)
	local function reply(text)
		feedbackRemote:FireClient(owner, "Notice", Config.Friends.NoticeSeconds, text)
	end
	local userId = tonumber(string.match(message, "^%S+%s+(%d+)%s*$"))
	if not userId or userId <= 0 then
		return reply("Use: /grantcreator <UserId>")
	end
	if not PlayerData.setGrant(userId) then
		return reply("Grant failed to save - try again")
	end
	print("[CreatorGrant] owner granted userId=" .. userId)
	local target = Players:GetPlayerByUserId(userId)
	local session = target and sessions[target]
	if not session then
		reply("Granted - they get it next time they join")
	elseif applyGrant(target, session) then
		reply("Granted to " .. target.DisplayName .. " now")
	else
		reply(target.DisplayName .. " already has the creator gift")
	end
end)

ownerCommand("/codestats", function(owner)
	local codes = {}
	for code in Config.Codes do
		table.insert(codes, code)
	end
	table.sort(codes)
	for _, code in codes do
		local total, first = PlayerData.codeCounts(code)
		print(string.format("[CodeStats] %s redeemed=%d asFirstCode=%d", code, total, first))
	end
	feedbackRemote:FireClient(owner, "Notice", Config.Friends.NoticeSeconds, "Code totals are in F9 > Server log")
end)

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(function()
	for player, session in sessions do
		pendingSaves += 1
		task.spawn(function()
			save(session, player.UserId)
			pendingSaves -= 1
		end)
	end
	while pendingSaves > 0 do
		task.wait()
	end
end)

task.spawn(function()
	while true do
		task.wait(Config.Data.AutoSaveInterval)
		for player, session in sessions do
			task.spawn(save, session, player.UserId)
		end
	end
end)

local function flatDistance(a, b)
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

Crystals.build()

-- a giant coin lands on a random island that somebody here has unlocked
task.spawn(function()
	while true do
		task.wait(Config.MegaCoin.Every)
		local open = if next(sessions) then { 0 } else {} -- the Meadow is always open
		for index, island in Config.Islands do
			for _, session in sessions do
				if Progression.IsIslandUnlocked(session.data.rebirths, island.Key) then
					table.insert(open, index)
					break
				end
			end
		end
		if #open > 0 then
			local index = open[random:NextInteger(1, #open)]
			Crystals.dropCoin(index)
			feedbackRemote:FireAllClients("MegaCoin", index)
		end
	end
end)

local lastTick = os.clock()
while true do
	task.wait(Config.Server.Tick)
	local now = os.clock()
	local elapsed = now - lastTick
	lastTick = now
	for player, session in sessions do
		local data = session.data
		data.timePlayed += elapsed
		-- the safety net: fell off the map somehow
		local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if body and body.Position.Y < Config.Bounds.FallY then
			body.AssemblyLinearVelocity = Vector3.zero
			player.Character:PivotTo(CFrame.new(hub.SpawnLocation.Position + Vector3.new(0, 4, 0)))
			feedbackRemote:FireClient(player, "Travel", 0, "Back to safety")
		end
		if data.luckSeconds > 0 then
			data.luckSeconds = math.max(0, data.luckSeconds - elapsed)
			player:SetAttribute("LuckSeconds", math.ceil(data.luckSeconds))
		end
		if data.coinBoostSeconds > 0 then
			data.coinBoostSeconds = math.max(0, data.coinBoostSeconds - elapsed)
			player:SetAttribute("CoinBoostSeconds", math.ceil(data.coinBoostSeconds))
		end
		Hub.tick(player, session, elapsed)

		-- Auto-Collect pass: pull orbs from your own plot into the bag
		local magnet
		if Shop.has(player, "AutoCollect") then
			magnet = { Interval = Config.Shop.AutoCollect.Interval, Orbs = Config.Shop.AutoCollect.OrbsPerPull }
		else
			magnet = Config.GemUpgrades.Collect.Levels[Config.UpgradeLevel(data, "Collect")]
		end
		if magnet and now - (session.lastPull or 0) >= magnet.Interval then
			session.lastPull = now
			local pulled = {}
			for _, orb in folderIn(plotModel(session.plot), "Orbs"):GetChildren() do
				if session.carried >= Config.BagSize(data) or #pulled >= magnet.Orbs then
					break
				end
				session.carried = math.min(Config.BagSize(data), session.carried + orb:GetAttribute("Count"))
				session.carriedValue += orb:GetAttribute("Value")
				table.insert(pulled, { orb.Position, orb.Color })
				orb:Destroy()
			end
			if #pulled > 0 then
				Rewards.progress(player, "Collect", #pulled)
				publish(player)
				Hub.tutorial(player, "Collect")
				feedbackRemote:FireClient(player, "Magnet", #pulled, "", pulled)
			end
		end

		for _, duck in session.ducks do
			if now >= duck.nextDrop then
				duck.nextDrop = now + Config.Tiers[duck.tier].DropInterval / (if inFrenzy(session) then Config.Frenzy.DropSpeed else 1)
				dropOrb(session, duck)
			end
		end

		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then
			continue
		end
		Progression.checkGate(player, session, root)

		local burst = Crystals.update(player, session, root, Progression.orbMultiplier())
		if burst then
			feedbackRemote:FireClient(player, "Crystal", burst)
			Rewards.progress(player, "Crystal", 1)
			publish(player)
			Hub.combo(session, Config.Combo.PerCrystal)
			Hub.tutorial(player, "Collect")
		end

		if Crystals.touchCoin(player, session, root, Progression.orbMultiplier()) then
			feedbackRemote:FireClient(player, "MegaBurst", Config.MegaCoin.Orbs)
		end

		local picked = 0
		for _, orb in folderIn(plotModel(session.plot), "Orbs"):GetChildren() do
			if session.carried >= Config.BagSize(data) then
				break
			end
			if flatDistance(orb.Position, root.Position) <= Config.CollectRadius(session.data.rebirths, data.perks.Magnet) then
				session.carried = math.min(Config.BagSize(data), session.carried + orb:GetAttribute("Count"))
				session.carriedValue += orb:GetAttribute("Value")
				picked += orb:GetAttribute("Count")
				orb:Destroy()
			end
		end
		for _, orb in Crystals.orbsFor(player) do
			if session.carried >= Config.BagSize(data) then
				break
			end
			if flatDistance(orb.Position, root.Position) <= Config.CollectRadius(session.data.rebirths, data.perks.Magnet) then
				session.carried += 1
				session.carriedValue += orb:GetAttribute("Value")
				picked += 1
				orb:Destroy()
			end
		end
		if picked > 0 then
			Rewards.progress(player, "Collect", picked)
			publish(player)
			Hub.combo(session, picked * Config.Combo.PerOrb)
			Hub.tutorial(player, "Collect")
			feedbackRemote:FireClient(player, "Collect", picked)
		end

		if session.carried > 0
			and now - session.lastSell >= Config.Sell.Cooldown
			and flatDistance(sellPad.Position, root.Position) <= SELL_RADIUS
		then
			session.lastSell = now
			local bonus = (if Shop.has(player, "DoubleCoins") then Config.Shop.DoubleCoins.Multiplier else 1)
				* (if data.coinBoostSeconds > 0 or Config.ServerBoost("Coins") then Config.Boost.Multiplier else 1)
				* (session.combo or 1)
			local earned = math.floor(session.carriedValue * Config.RebirthMultiplier(session.data.rebirths) * coinBonus(player, session.data) * bonus + 0.5)
			session.data.coins += earned
			session.carried = 0
			session.carriedValue = 0
			Rewards.progress(player, "Sell", earned)
			publish(player)
			feedbackRemote:FireClient(player, "Sell", earned)
		end
	end
end
