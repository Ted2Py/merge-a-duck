-- Hub features: Fusion Machine, Server Boost Totem, Golden Duck Chase, combo
-- streak and the starter tutorial. GameServer owns the sessions and passes in
-- what this needs. All numbers are in GameConfig.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.GameConfig)
local Progression = require(game:GetService("ServerScriptService").Progression)

local Hub = {}
local hooks -- { getSession, publish, feedback, broadcast, spawnDuck, retireDucks, fillDucks, burstOrbs, announce, maxSlots }
local random = Random.new()

local function now()
	return workspace:GetServerTimeNow()
end

-- ---------- monuments ----------
local function part(parent, properties)
	local made = Instance.new("Part")
	made.Anchored = true
	made.TopSurface, made.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for key, value in properties do
		made[key] = value
	end
	made.Parent = parent
	return made
end

-- a cylinder standing upright, its foot at `foot`
local function drum(parent, foot, diameter, height, color, material, name)
	return part(parent, {
		Name = name or "Drum", Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(foot + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color, Material = material or Enum.Material.SmoothPlastic,
	})
end

-- an unseen, unturned point to hang things from, so they sit dead centre
local function point(model, name, position)
	return part(model, { Name = name, Size = Vector3.one * 0.2, Position = position, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
end

-- the name floating right above a machine, on the same dark pill as the plots
local function sign(model, at, text, color, height)
	local look = Config.SignPill
	local board = Instance.new("BillboardGui")
	board.Name = "Label"
	board.Size = UDim2.fromScale(look.HubSize.X, look.HubSize.Y)
	board.MaxDistance = look.HubDistance
	board.LightInfluence = 0
	board.Brightness = 1
	board.AlwaysOnTop = true -- water and haze cannot wash it out
	board.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.96, 0.92)
	label.BackgroundColor3 = look.Color
	label.BackgroundTransparency = look.Transparency
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	local outline = Instance.new("UIStroke")
	outline.Color = Color3.new(0, 0, 0)
	outline.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
	outline.Thickness = Config.WorldText.Stroke
	outline.Parent = label
	label:SetAttribute("Styled", true) -- WorldFX leaves it alone
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = label
	local trim = Instance.new("UIStroke")
	trim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trim.Color = color
	trim.Thickness = look.Edge
	trim.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0.05, 0), UDim.new(0.05, 0)
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0.08, 0), UDim.new(0.08, 0)
	padding.Parent = label
	label.Parent = board
	board.Parent = point(model, "SignPoint", at + Vector3.new(0, height, 0))
end

local function prompt(model, at, offset, action, object, distance, triggered)
	local made = Instance.new("ProximityPrompt")
	made.Name = "HubPrompt"
	made.ActionText, made.ObjectText = action, object
	made.HoldDuration = 0
	made.RequiresLineOfSight = false
	made.MaxActivationDistance = distance
	made.Parent = point(model, "PromptPoint", at + offset) -- outside the model
	made.Triggered:Connect(triggered)
end

-- a stepped stone foot with a gold lip; returns the height of its top
local function plinth(model, at)
	local stone, gold = Color3.fromRGB(92, 98, 122), Color3.fromRGB(255, 196, 40)
	drum(model, at, 9.4, 0.3, stone:Lerp(Color3.new(0, 0, 0), 0.25), Enum.Material.Slate)
	drum(model, at + Vector3.new(0, 0.3, 0), 8.6, 0.3, stone, Enum.Material.Slate)
	drum(model, at + Vector3.new(0, 0.6, 0), 7.9, 0.2, gold, Enum.Material.Metal)
	drum(model, at + Vector3.new(0, 0.8, 0), 7.2, 0.3, stone:Lerp(Color3.new(0, 0, 0), 0.4), Enum.Material.Slate)
	return 1.1
end

-- a glowing ring of segments; WorldFX turns every model tagged SpinRing
local function ring(model, center, radius, color, tilt, speed)
	local made = Instance.new("Model")
	made.Name = "EnergyRing"
	local count = 18
	local frame = CFrame.new(center) * CFrame.Angles(tilt, 0, 0)
	for i = 1, count do
		local angle = i / count * math.pi * 2
		part(made, { Name = "Arc", Size = Vector3.new(0.18, 0.18, radius * math.pi * 2 / count * 0.8),
			CFrame = frame * CFrame.Angles(0, angle, 0) * CFrame.new(radius, 0, 0),
			Color = color, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	end
	made.WorldPivot = CFrame.new(center)
	made:SetAttribute("Spin", speed)
	made:AddTag("SpinRing")
	made.Parent = model
end

-- a see-through crystal shell (plain plastic: Glass would hide what is inside)
local function dome(model, center, diameter, color)
	part(model, { Name = "Dome", Shape = Enum.PartType.Ball, Size = Vector3.one * diameter, Position = center, Color = color,
		Transparency = 0.78, Reflectance = 0.2, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
end

local function sparkles(model, position, color)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(1.4, 2.4)
	emitter.Rate = 7
	emitter.Speed = NumberRange.new(0.4, 1.2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, 0.8, 0)
	emitter.LightEmission = 0.8
	local holder = point(model, "Sparkles", position)
	holder.Size = Vector3.new(5, 3, 5)
	emitter.Parent = holder
end

-- the paved pad the two machines stand on
local function buildAlcove(folder)
	local look = Config.Alcove
	local model = Instance.new("Model")
	model.Name = "Alcove"
	part(model, { Name = "Trim", Size = look.Size + Vector3.new(0.8, -0.04, 0.8), Position = look.Center + Vector3.new(0, 0.02, 0), Color = look.Trim, CanCollide = false })
	part(model, { Name = "Floor", Size = look.Size, Position = look.Center + Vector3.new(0, 0.06, 0), Color = look.Color, CanCollide = false })
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = folder
end

local function buildFusion(folder)
	local look = Config.Fusion
	local model = Instance.new("Model")
	model.Name = "FusionMachine"
	local at = look.Position
	local dark, gold = Color3.fromRGB(38, 34, 62), Color3.fromRGB(255, 196, 40)
	local top = plinth(model, at)
	drum(model, at + Vector3.new(0, top, 0), 4.8, 0.3, gold, Enum.Material.Metal)
	drum(model, at + Vector3.new(0, top + 0.3, 0), 4, 2, dark, nil, "Core")
	drum(model, at + Vector3.new(0, top + 1.1, 0), 4.2, 0.4, Color3.fromRGB(190, 110, 255), Enum.Material.Neon)
	drum(model, at + Vector3.new(0, top + 2.3, 0), 4.8, 0.35, gold, Enum.Material.Metal)
	for i = 0, 3 do
		local angle = math.rad(45 + i * 90)
		local foot = at + Vector3.new(math.cos(angle) * 3.2, top, math.sin(angle) * 3.2)
		drum(model, foot, 1.1, 0.5, gold, Enum.Material.Metal)
		drum(model, foot, 0.6, 4, Color3.fromRGB(92, 98, 122), Enum.Material.Slate)
		drum(model, foot + Vector3.new(0, 4, 0), 1, 0.3, gold, Enum.Material.Metal)
		-- a little cut crystal on each pillar
		part(model, { Name = "Tip", Size = Vector3.one * 0.8, CFrame = CFrame.new(foot + Vector3.new(0, 5, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color = Color3.fromHSV(i / 4, 0.6, 1), Material = Enum.Material.Neon, CanCollide = false })
	end
	local heart = at + Vector3.new(0, 6.2, 0)
	local orb = part(model, { Name = "Orb", Shape = Enum.PartType.Ball, Size = Vector3.one * 2.2, Position = heart, Color = gold, Material = Enum.Material.Neon, CanCollide = false })
	dome(model, heart, 4.2, Color3.fromRGB(190, 150, 255))
	ring(model, heart, 2.6, Color3.fromRGB(190, 110, 255), math.rad(22), 1.4)
	ring(model, heart, 3.1, gold, math.rad(-18), -0.9)
	sparkles(model, heart, gold)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = gold, 14, 2
	light.Parent = orb
	sign(model, at, "FUSION MACHINE\n" .. look.Required .. " ducks → 1 better one", Color3.fromRGB(255, 225, 90), look.SignHeight)
	prompt(model, at, look.PromptOffset, "Fuse Ducks", "Fusion Machine", look.PromptDistance, function(player)
		hooks.feedback(player, "OpenFusion", 0)
	end)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = folder
end

local function buildTotem(folder)
	local look = Config.Boost
	local model = Instance.new("Model")
	model.Name = "BoostTotem"
	local at = look.Position
	local wood, green = Color3.fromRGB(96, 62, 46), Color3.fromRGB(70, 245, 140)
	local top = plinth(model, at)
	local gold = Color3.fromRGB(255, 196, 40)
	local colors = { Color3.fromRGB(60, 190, 110), Color3.fromRGB(245, 176, 30), Color3.fromRGB(150, 90, 230) }
	for i, color in colors do
		local size = 3.6 - i * 0.4
		local middle = at + Vector3.new(0, top + (i - 0.5) * 2, 0)
		-- carved face: two glowing eyes towards the front, a gold wing each side
		for _, side in { -1, 1 } do
			part(model, { Name = "Eye", Size = Vector3.new(0.45, 0.45, 0.2), Position = middle + Vector3.new(side * size * 0.22, 0.1, size / 2 + 0.05), Color = green, Material = Enum.Material.Neon, CanCollide = false })
			part(model, { Name = "Wing", Size = Vector3.new(1.3, 0.35, 0.6), CFrame = CFrame.new(middle + Vector3.new(side * (size / 2 + 0.5), 0.2, 0)) * CFrame.Angles(0, 0, side * math.rad(24)), Color = gold, Material = Enum.Material.Metal, CanCollide = false })
		end
		local block = part(model, { Name = "Block" .. i, Size = Vector3.new(size, 2, size), Position = middle, Color = if i == 1 then wood else color, Material = Enum.Material.WoodPlanks })
		part(model, { Name = "Band", Size = Vector3.new(size + 0.3, 0.25, size + 0.3), Position = block.Position + Vector3.new(0, 1, 0), Color = color, Material = Enum.Material.Neon, CanCollide = false })
	end
	local heart = at + Vector3.new(0, 9.1, 0)
	drum(model, at + Vector3.new(0, top + 6.1, 0), 2.6, 0.3, gold, Enum.Material.Metal)
	dome(model, heart, 3.4, Color3.fromRGB(150, 255, 200))
	ring(model, heart, 2.2, green, math.rad(20), 1.8)
	ring(model, heart, 2.6, gold, math.rad(-24), -1.2)
	sparkles(model, heart, green)
	local gem = part(model, { Name = "Crystal", Size = Vector3.one * 1.6, CFrame = CFrame.new(heart) * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color = green, Material = Enum.Material.Neon, CanCollide = false })
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = green, 16, 2.5
	light.Parent = gem
	sign(model, at, "BOOST TOTEM\n2x for everyone!", Color3.fromRGB(140, 255, 180), look.SignHeight)
	prompt(model, at, look.PromptOffset, "Boost the Server", "Boost Totem", look.PromptDistance, function(player)
		hooks.feedback(player, "OpenTotem", 0)
	end)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = folder
end

local function near(player, position, distance)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - position).Magnitude <= distance
end

-- ---------- tutorial ----------
local function tutorialText(data)
	local done = {}
	for _, step in Config.Tutorial.Steps do
		if data.tutorialDone[step.Key] then
			table.insert(done, step.Key)
		end
	end
	return table.concat(done, ",")
end

function Hub.tutorial(player, key)
	local session = hooks.getSession(player)
	if not session or session.data.CompletedTutorial then
		return
	end
	local data = session.data
	local known = false
	for _, step in Config.Tutorial.Steps do
		known = known or step.Key == key
	end
	if not known then
		return
	end
	local first = not data.tutorialDone[key]
	data.tutorialDone[key] = true
	for _, step in Config.Tutorial.Steps do
		if not data.tutorialDone[step.Key] then
			if first then
				hooks.publish(player)
				hooks.feedback(player, "TutorialStep", 0)
			end
			return
		end
	end
	data.CompletedTutorial = true
	local reward = Config.Tutorial.Reward
	data.coins += reward.Coins
	local message = "+" .. reward.Coins .. " coins"
	if #data.ducks < hooks.maxSlots(data) then
		table.insert(data.ducks, reward.Tier)
		hooks.spawnDuck(session, #data.ducks, reward.Tier)
		message ..= " and a free " .. Config.Tiers[reward.Tier].Name .. " duck"
	end
	hooks.publish(player)
	hooks.feedback(player, "TutorialDone", reward.Coins, message)
end

-- ---------- combo streak ----------
function Hub.combo(session, gain)
	local cap = Config.Combo.Max + Config.PerkBonus("Combo", session.data.perks.Combo)
	session.combo = math.min(cap, (session.combo or 1) + gain)
	session.comboAt = os.clock()
end

-- ---------- server boosts ----------
function Hub.startBoost(kind, name)
	if not Config.Boost.Kinds[kind] then
		return
	end
	local attribute = "Boost" .. kind .. "EndsAt"
	local ends = math.max(now(), ReplicatedStorage:GetAttribute(attribute) or 0)
	ReplicatedStorage:SetAttribute(attribute, ends + Config.Boost.Seconds) -- popping again adds time
	hooks.broadcast("Boost", 0, name, kind)
end

local function buyBoost(player, kind)
	local session = hooks.getSession(player)
	if not session or type(kind) ~= "string" or not Config.Boost.Kinds[kind] then
		return
	end
	if os.clock() - (session.lastBoost or 0) < Config.Boost.Cooldown then
		return
	end
	session.lastBoost = os.clock()
	local data = session.data
	local function refuse(message)
		hooks.feedback(player, "Error", 0, message, "Totem")
	end
	if not near(player, Config.Boost.Position, Config.Boost.PromptDistance + Config.HubReach) then
		return refuse("Walk up to the Boost Totem first")
	elseif data.gems < Config.Boost.Gems then
		return refuse("Need " .. Config.Boost.Gems .. " Gems - rebirth to earn them")
	end
	data.gems -= Config.Boost.Gems
	hooks.publish(player)
	Hub.startBoost(kind, player.DisplayName)
end

-- ---------- fusion ----------
-- "tier.finish:count" for every kind that could still be fused
local function fusionCounts(data)
	local counts, order = {}, {}
	for _, duck in data.ducks do
		local mutation = Config.DuckMutation(duck)
		if mutation < #Config.Mutations then
			local key = Config.DuckTier(duck) .. "." .. mutation
			if not counts[key] then
				counts[key] = 0
				table.insert(order, key)
			end
			counts[key] += 1
		end
	end
	for i, key in order do
		order[i] = key .. ":" .. counts[key]
	end
	return table.concat(order, ",")
end

-- code = tier + 100 x finish of the ducks to use
local function fuse(player, code)
	local session = hooks.getSession(player)
	if not session or type(code) ~= "number" or code % 1 ~= 0 then
		return
	end
	local tier, mutation = code % 100, code // 100
	if not Config.Tiers[tier] or mutation < 0 or mutation >= #Config.Mutations then
		return
	end
	if os.clock() - (session.lastFuse or 0) < Config.Fusion.Cooldown then
		return
	end
	session.lastFuse = os.clock()
	local data = session.data
	local function refuse(message)
		hooks.feedback(player, "Error", 0, message, "Fusion")
	end
	if not near(player, Config.Fusion.Position, Config.Fusion.PromptDistance + Config.HubReach) then
		return refuse("Walk up to the Fusion Machine first")
	end
	local matching = {}
	for index, duck in data.ducks do
		if Config.DuckTier(duck) == tier and Config.DuckMutation(duck) == mutation then
			table.insert(matching, index)
		end
	end
	if #matching < Config.Fusion.Required then
		return refuse("You need " .. Config.Fusion.Required .. " " .. Config.DuckName(tier, mutation) .. " ducks")
	end
	-- the new duck comes from the earliest island used, the same as merging
	local origin
	for i = 1, Config.Fusion.Required do
		local from = Config.DuckOrigin(data.ducks[matching[i]])
		if not origin or Config.OriginRank(from) < Config.OriginRank(origin) then
			origin = from
		end
	end
	local used = { table.unpack(matching, 1, Config.Fusion.Required) }
	for i = Config.Fusion.Required, 1, -1 do
		table.remove(data.ducks, matching[i])
	end
	local made = mutation + 1
	table.insert(data.ducks, Config.MakeDuck(tier, origin, made))
	for _, model in hooks.retireDucks(session, used) do
		model:Destroy()
	end
	local newest = hooks.fillDucks(session)
	local skin = Config.FusionSkin
	if not table.find(data.skins, skin) then
		table.insert(data.skins, skin)
		hooks.feedback(player, "Skin", 0, Config.Skins[skin].Name .. " skin unlocked - equip it in the Shop!")
	end
	hooks.publish(player)
	hooks.feedback(player, "Fused", 0, Config.DuckName(tier, made), tier, newest, nil, made)
	hooks.announce(player, tier, session.plot, made)
end

-- ---------- golden duck chase ----------
local chase -- { part, hits = { [userId] = count }, last = { [userId] = time }, ends }

local function chasePosition()
	local p = chase.part
	local alpha = math.clamp((now() - p:GetAttribute("Start")) / p:GetAttribute("Seconds"), 0, 1)
	return p:GetAttribute("From"):Lerp(p:GetAttribute("To"), alpha), alpha
end

local function sprint(speed)
	local settings = Config.Chase
	local from = chasePosition()
	local to
	for _ = 1, 8 do
		local angle = random:NextNumber(0, math.pi * 2)
		local reach = random:NextNumber(settings.MinRadius, settings.MaxRadius)
		to = Vector3.new(math.cos(angle) * reach, 0, math.sin(angle) * reach)
		if (to - from).Magnitude >= settings.MinRun then
			break
		end
	end
	local p = chase.part
	p:SetAttribute("From", from)
	p:SetAttribute("To", to)
	p:SetAttribute("Seconds", math.max(0.2, (to - from).Magnitude / speed))
	p:SetAttribute("Start", now())
end

local function endChase()
	if chase then
		chase.part:Destroy()
		chase = nil
	end
end

function Hub.spawnChase()
	endChase()
	local marker = Instance.new("Configuration")
	marker.Name = "GoldenChase"
	local start = Vector3.new(0, 0, -Config.Chase.MaxRadius)
	marker:SetAttribute("From", start)
	marker:SetAttribute("To", start)
	marker:SetAttribute("Start", now())
	marker:SetAttribute("Seconds", 1)
	chase = { part = marker, hits = {}, last = {}, ends = now() + Config.Chase.Lifetime }
	sprint(Config.Chase.Speed)
	marker.Parent = workspace.World
	hooks.broadcast("Chase", 0)
end

local function catchDuck(player, reach)
	local session = hooks.getSession(player)
	if not session or not chase then
		return
	end
	local settings = Config.Chase
	local id = player.UserId
	if os.clock() - (chase.last[id] or 0) < settings.HitGap or not near(player, chasePosition(), reach) then
		return
	end
	chase.last[id] = os.clock()
	chase.hits[id] = (chase.hits[id] or 0) + 1
	if chase.hits[id] < settings.Hits then
		sprint(settings.DashSpeed)
		hooks.feedback(player, "ChaseHit", chase.hits[id])
		return
	end
	local position = chasePosition()
	endChase()
	-- worth more the further this player has unlocked
	local value = settings.MinOrbValue
	for _, island in Config.Islands do
		if Progression.IsIslandUnlocked(session.data.rebirths, island.Key) then
			value = math.max(value, island.CrystalValue * settings.ValueTimes)
		end
	end
	hooks.burstOrbs(player, position, settings.Orbs, value)
	local gem = random:NextNumber() < settings.GemChance
	if gem then
		session.data.gems += 1
	end
	hooks.publish(player)
	hooks.feedback(player, "ChaseWon", settings.Orbs, if gem then "gem" else "")
	hooks.broadcast("ChaseOver", 0, player.DisplayName)
end

-- ---------- shared ----------
-- client requests; true when the action was one of ours
function Hub.action(player, action, argument)
	if action == "Fuse" then
		fuse(player, argument)
	elseif action == "BuyBoost" then
		buyBoost(player, argument)
	elseif action == "CatchDuck" then
		catchDuck(player, Config.Chase.TapRange)
	elseif action == "TutorialMenu" then
		Hub.tutorial(player, "Explore")
	else
		return false
	end
	return true
end

-- every server tick, per player
function Hub.tick(player, session, elapsed)
	-- the last, optional step ticks itself off after a while; this also closes the
	-- tutorial for a save that already has every step done
	if not session.data.CompletedTutorial then
		local optional, ready = nil, true
		for _, step in Config.Tutorial.Steps do
			if step.Optional then
				optional = step
			elseif not session.data.tutorialDone[step.Key] then
				ready = false
			end
		end
		if ready and optional then
			session.tutorialWait = (session.tutorialWait or 0) + elapsed
			if session.tutorialWait >= optional.Optional or session.data.tutorialDone[optional.Key] then
				Hub.tutorial(player, optional.Key)
			end
		end
	end
	if chase then
		catchDuck(player, Config.Chase.TouchRadius)
	end
	local combo = session.combo or 1
	if combo > 1 and os.clock() - (session.comboAt or 0) > Config.Combo.IdleSeconds then
		combo = math.max(1, combo - Config.Combo.DecayPerSecond * elapsed)
		session.combo = combo
	end
	local shown = math.floor(combo * 100 + 0.5) / 100
	if player:GetAttribute("Combo") ~= shown then
		player:SetAttribute("Combo", shown)
	end
end

function Hub.publish(player, session)
	local data = session.data
	player:SetAttribute("FusionCounts", fusionCounts(data))
	player:SetAttribute("TutorialDone", tutorialText(data))
	player:SetAttribute("Tutorial", not data.CompletedTutorial)
	player:SetAttribute("Has_StarterPack", data.starterPack)
	player:SetAttribute("CoinBoostSeconds", math.ceil(data.coinBoostSeconds))
end

function Hub.init(newHooks)
	hooks = newHooks
	for kind in Config.Boost.Kinds do
		ReplicatedStorage:SetAttribute("Boost" .. kind .. "EndsAt", 0)
	end
	local folder = Instance.new("Folder")
	folder.Name = "HubFeatures"
	folder.Parent = workspace.World
	buildAlcove(folder)
	buildFusion(folder)
	buildTotem(folder)

	task.spawn(function()
		while true do
			task.wait(random:NextNumber(Config.Chase.EveryMin, Config.Chase.EveryMax))
			if #Players:GetPlayers() > 0 then
				Hub.spawnChase()
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Config.Server.Tick)
			if chase then
				local _, alpha = chasePosition()
				if now() > chase.ends then
					endChase()
				elseif alpha >= 1 then
					sprint(Config.Chase.Speed)
				end
			end
		end
	end)
end

return Hub
