-- Glowing crystals on the locked islands. Walking up to one bursts it into bonus
-- orbs that only that player can collect. Settings are in GameConfig.Crystals.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local Config = require(ReplicatedStorage.GameConfig)
local Progression = require(game:GetService("ServerScriptService").Progression)

local Crystals = {}
local random = Random.new()
local nodes = {} -- { island (number, 0 = Meadow), position, model }
local orbFolder

local function crystalPart(model, size, cframe, color)
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.Material = Enum.Material.Neon
	part.Transparency = 0.15
	part.Color = color
	part.Size = size
	part.CFrame = cframe
	part.Parent = model
	return part
end

function Crystals.build()
	local settings = Config.Crystals
	local world = workspace.World
	orbFolder = Instance.new("Folder")
	orbFolder.Name = "CrystalOrbs"
	orbFolder.Parent = world
	local folder = Instance.new("Folder")
	folder.Name = "Crystals"
	folder.Parent = world
	for index = 0, #Config.Islands do
		local island = Config.Place(index)
		local ground = world.Islands[island.Key].Ground
		local top = ground.Position.Y + ground.Size.X / 2 -- a cylinder lying on its side
		local outward = (ground.Position * Vector3.new(1, 0, 1)).Unit
		-- spread either side of the egg, leaving the bridge side and the back clear
		local angles = { 55, -55, 110, -110 }
		for i = 1, settings.PerIsland do
			local direction = CFrame.Angles(0, math.rad(angles[(i - 1) % #angles + 1]), 0) * outward
			local position = Vector3.new(ground.Position.X, top, ground.Position.Z) + direction * settings.Distance
			local model = Instance.new("Model")
			model.Name = island.Key .. "Crystal" .. i
			local main = crystalPart(model, Vector3.new(1.4, 3.6, 1.4), CFrame.new(position + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, math.rad(45), 0), island.Color)
			main.Name = "Main"
			for _, side in { -1, 1 } do
				crystalPart(model, Vector3.new(0.8, 2.2, 0.8), CFrame.new(position + Vector3.new(side * 1.1, 1, side * 0.4)) * CFrame.Angles(0, 0, -side * 0.45), island.Color:Lerp(Color3.new(1, 1, 1), 0.35))
			end
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = island.Color, 10, 1.5
			light.Parent = main
			model.PrimaryPart = main
			model:SetAttribute("Node", #nodes + 1)
			model.Parent = folder
			table.insert(nodes, { island = index, position = position, model = model })
		end
	end
end

-- Called every server tick for each player
function Crystals.update(player, session, root, golden)
	local settings = Config.Crystals
	session.crystals = session.crystals or {}
	for number, node in nodes do
		local island = Config.Place(node.island)
		if Progression.IsIslandUnlocked(session.data.rebirths, island.Key)
			and os.clock() >= (session.crystals[number] or 0)
			and (root.Position - node.position).Magnitude <= settings.TriggerRadius
		then
			session.crystals[number] = os.clock() + settings.Cooldown
			for _ = 1, settings.Orbs do
				local angle = random:NextNumber(0, math.pi * 2)
				local reach = random:NextNumber(1.5, settings.Scatter)
				local orb = Instance.new("Part")
				orb.Name = "Orb"
				orb.Shape = Enum.PartType.Ball
				orb.Size = Vector3.one * Config.Orbs.Size
				orb.Material = Enum.Material.Neon
				orb.Color = island.Color
				orb.Anchored, orb.CanCollide, orb.CanTouch, orb.CanQuery, orb.CastShadow = true, false, false, false, false
				orb.CollisionGroup = Config.Collision.Orbs
				orb.Position = node.position + Vector3.new(math.cos(angle) * reach, Config.Orbs.Size / 2, math.sin(angle) * reach)
				orb:SetAttribute("Value", island.CrystalValue * golden)
				orb:SetAttribute("Owner", player.UserId)
				orb:SetAttribute("ReadyAt", os.clock() + settings.PickupDelay)
				orb:SetAttribute("From", node.position + Vector3.new(0, 2.5, 0))
				orb.Parent = orbFolder
				Debris:AddItem(orb, settings.Lifetime)
			end
			return number
		end
	end
	return nil
end

-- ---------- giant mega coin ----------
local coin -- { island, position, model, taken = {[userId] = true} }

local function burstOrb(player, from, position, color, value, delay, lifetime)
	local orb = Instance.new("Part")
	orb.Name = "Orb"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.one * Config.Orbs.Size
	orb.Material = Enum.Material.Neon
	orb.Color = color
	orb.Anchored, orb.CanCollide, orb.CanTouch, orb.CanQuery, orb.CastShadow = true, false, false, false, false
	orb.CollisionGroup = Config.Collision.Orbs
	orb.Position = position
	orb:SetAttribute("Value", value)
	orb:SetAttribute("Owner", player.UserId)
	orb:SetAttribute("ReadyAt", os.clock() + delay)
	orb:SetAttribute("From", from)
	orb.Parent = orbFolder
	Debris:AddItem(orb, lifetime)
end

-- Is a coin standing at `at` clear of the crystals and of everything built on the island?
local function clearSpot(model, ground, at, settings)
	local half = settings.Size / 2
	for _, node in nodes do
		if (node.position - at).Magnitude < half + settings.CrystalClearance then
			return false
		end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.World.Islands, workspace.World.Decor }
	local reach = settings.Size + settings.PropClearance * 2
	-- a box from just above the grass to the top of the coin
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, half + 1, 0)), Vector3.new(reach, settings.Size, reach), params) do
		if part ~= ground and part.Transparency < 1 then
			return false
		end
	end
	return true
end

-- a random flat spot on the island; falls back to the back of the island
local function coinSpot(model, ground, top, settings)
	local centre = Vector3.new(ground.Position.X, top, ground.Position.Z)
	local outer = settings.IslandRadius - settings.Size / 2 - settings.EdgeMargin
	for _ = 1, settings.Tries do
		local angle = random:NextNumber(0, math.pi * 2)
		-- even over the area, not bunched towards the middle
		local distance = math.sqrt(random:NextNumber(settings.EggClearance ^ 2, outer ^ 2))
		local at = centre + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		if clearSpot(model, ground, at, settings) then
			return at
		end
	end
	return centre + (ground.Position * Vector3.new(1, 0, 1)).Unit * settings.EggClearance
end

function Crystals.dropCoin(index)
	local settings = Config.MegaCoin
	local island = Config.Place(index)
	local islandModel = workspace.World.Islands[island.Key]
	local ground = islandModel.Ground
	local top = ground.Position.Y + ground.Size.X / 2

	if coin then
		coin.model:Destroy()
	end
	local position = coinSpot(islandModel, ground, top, settings)
	local model = Instance.new("Model")
	model.Name = "MegaCoin"
	local centre = CFrame.new(position + Vector3.new(0, settings.Size / 2 + 1, 0))
	local function disc(thickness, size, color, material)
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder -- its flat faces point along X
		part.Size = Vector3.new(thickness, size, size)
		part.CFrame = centre
		part.Color = color
		part.Material = material
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		part.Parent = model
		return part
	end
	local body = disc(1, settings.Size, Color3.fromRGB(255, 195, 30), Enum.Material.Metal)
	disc(1.3, settings.Size * 0.62, Color3.fromRGB(255, 232, 110), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = body.Color, 18, 2
	light.Parent = body
	model.PrimaryPart = body
	-- a tall soft beam so it can be spotted from anywhere (a cylinder stood on end)
	local beam = settings.Beam
	local pillar = disc(beam.Height, beam.Width, beam.Color, Enum.Material.Neon)
	pillar.Name = "Beacon"
	pillar.Transparency = beam.Transparency
	pillar.CastShadow = false
	pillar.CFrame = CFrame.new(position + Vector3.new(0, settings.Size + 1 + beam.Height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = workspace.World
	coin = { island = index, position = position, model = model, taken = {} }
	local this = coin
	task.delay(settings.Lifetime, function()
		if coin == this then
			coin.model:Destroy()
			coin = nil
		end
	end)
	return position
end

-- True when this player just burst the coin (once each, unlocked islands only)
function Crystals.touchCoin(player, session, root, golden)
	local settings = Config.MegaCoin
	if not coin or coin.taken[player.UserId] then
		return false
	end
	local island = Config.Place(coin.island)
	local away = root.Position - coin.position
	if not Progression.IsIslandUnlocked(session.data.rebirths, island.Key) or Vector2.new(away.X, away.Z).Magnitude > settings.Radius or math.abs(away.Y) > settings.Size + 4 then
		return false
	end
	coin.taken[player.UserId] = true
	local from = coin.position + Vector3.new(0, settings.Size / 2 + 1, 0)
	for _ = 1, settings.Orbs do
		local angle = random:NextNumber(0, math.pi * 2)
		local reach = random:NextNumber(3, settings.Scatter)
		local spot = coin.position + Vector3.new(math.cos(angle) * reach, Config.Orbs.Size / 2, math.sin(angle) * reach)
		burstOrb(player, from, spot, Color3.fromRGB(255, 205, 40), island.CrystalValue * settings.ValueTimes * golden, Config.Crystals.PickupDelay, settings.OrbLifetime)
	end
	return true
end

-- a shower of this player's own orbs around a spot (the Golden Duck)
function Crystals.burst(player, position, count, value)
	local settings = Config.MegaCoin
	for _ = 1, count do
		local angle = random:NextNumber(0, math.pi * 2)
		local reach = random:NextNumber(2, settings.Scatter)
		local spot = position + Vector3.new(math.cos(angle) * reach, Config.Orbs.Size / 2, math.sin(angle) * reach)
		burstOrb(player, position + Vector3.new(0, 3, 0), spot, Color3.fromRGB(255, 205, 40), value, Config.Crystals.PickupDelay, settings.OrbLifetime)
	end
end

-- This player's crystal orbs within reach
function Crystals.orbsFor(player)
	local mine = {}
	for _, orb in orbFolder:GetChildren() do
		if orb:GetAttribute("Owner") == player.UserId and os.clock() >= orb:GetAttribute("ReadyAt") then
			table.insert(mine, orb)
		end
	end
	return mine
end

return Crystals
