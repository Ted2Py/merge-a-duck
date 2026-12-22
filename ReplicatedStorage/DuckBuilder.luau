-- Builds the look of each rarity tier from ReplicatedStorage.Assets.BaseDuck.
-- What each tier gets is set in GameConfig; this file only draws the shapes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.GameConfig)

local DuckBuilder = {}

-- Stand-in used only if the BaseDuck asset is missing
local function placeholder()
	local model = Instance.new("Model")
	local body = Instance.new("Part")
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.one * 2
	body.Color = Color3.fromRGB(255, 215, 50)
	body.Parent = model
	model.PrimaryPart = body
	return model
end

-- A fresh clone. Every duck keeps the baked texture: rarity and island are shown
-- with accessories, never by repainting the body.
function DuckBuilder.create()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("BaseDuck")
	return if template then template:Clone() else placeholder()
end

local function piece(model, anchor, size, cframe, color, shape, material)
	local part = Instance.new("Part")
	part.Name = "Accessory"
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = anchor
	weld.Part1 = part
	weld.Parent = part
	part.Parent = model
	return part
end

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.fromRGB(20, 20, 28)
local GOLD = Color3.fromRGB(255, 200, 40)
local RED = Color3.fromRGB(225, 45, 65)

-- Accessory positions are measured on BaseDuck (4 studs tall, front is -Z, head
-- top at y 2). kit() turns those numbers into parts on a duck of any size.
local function kit(model)
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	local body = model:FindFirstChildWhichIsA("MeshPart") or anchor
	local k = body.Size.Y / 4
	local tools = { model = model, anchor = anchor, k = k, body = body }
	function tools.at(x, y, z)
		return body.CFrame * CFrame.new(x * k, y * k, z * k)
	end
	function tools.block(x, y, z, w, h, d, color, turn, material)
		return piece(model, anchor, Vector3.new(w, h, d) * k, tools.at(x, y, z) * (turn or CFrame.identity), color, nil, material)
	end
	function tools.ball(x, y, z, size, color, material)
		return piece(model, anchor, Vector3.one * size * k, tools.at(x, y, z), color, Enum.PartType.Ball, material)
	end
	-- a stretched sphere: feathers, lenses, bows
	function tools.oval(x, y, z, w, h, d, color, turn, material)
		local part = tools.block(x, y, z, w, h, d, color, turn, material)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		return part
	end
	function tools.ring(y, z, radius, thickness, segments, color, tilt, name)
		local length = 2 * radius * math.tan(math.pi / segments)
		for i = 1, segments do
			local cf = tools.at(0, y, z) * (tilt or CFrame.identity) * CFrame.Angles(0, i / segments * math.pi * 2, 0) * CFrame.new(0, 0, radius * k)
			local part = piece(model, anchor, Vector3.new(length, thickness, thickness) * k, cf, color, nil, Enum.Material.Neon)
			part.Name = name or "Accessory"
		end
	end
	return tools
end

local builders = {}

function builders.Bowtie(d, color)
	for _, side in { -1, 1 } do
		d.oval(side * 0.34, -0.14, -1.52, 0.62, 0.42, 0.22, color, CFrame.Angles(0, 0, side * 0.3))
	end
	d.ball(0, -0.14, -1.6, 0.26, WHITE)
end

function builders.Shades(d, color)
	for _, side in { -1, 1 } do
		d.oval(side * 0.54, 1.1, -1.55, 0.72, 0.46, 0.14, BLACK)
		d.block(side * 0.68, 1.19, -1.63, 0.2, 0.07, 0.02, WHITE, CFrame.Angles(0, 0, 0.5))
		d.block(side * 1.04, 1.18, -1.05, 0.08, 0.09, 1, BLACK, CFrame.Angles(0, side * 0.1, 0))
	end
	d.block(0, 1.27, -1.56, 1.55, 0.1, 0.09, color)
end

function builders.Tufts(d, color)
	for _, side in { -1, 1 } do
		for feather = 0, 2 do
			d.oval(side * (1.46 - feather * 0.03), -0.55 - feather * 0.24, 0.3 + feather * 0.14, 0.2, 0.26, 1.15 - feather * 0.2, color, CFrame.Angles(0.35, side * 0.12, 0))
		end
		d.oval(side * 0.18, 2.12, -0.4, 0.2, 0.62, 0.2, color, CFrame.Angles(0, 0, -side * 0.5))
	end
end

function builders.Gem(d, color)
	d.block(0, 2.5, -0.45, 0.36, 0.36, 0.36, color, CFrame.Angles(math.rad(45), 0, math.rad(45)), Enum.Material.Neon).Name = "Headwear"
end

local function crown(d, x, y, z, size, turn)
	local base = d.at(x, y, z) * (turn or CFrame.identity)
	local k = d.k * size
	piece(d.model, d.anchor, Vector3.new(0.34, 1.2, 1.2) * k, base * CFrame.Angles(0, 0, math.rad(90)), GOLD, Enum.PartType.Cylinder, Enum.Material.Metal)
	for i = 1, 5 do
		local spot = base * CFrame.Angles(0, i / 5 * math.pi * 2, 0) * CFrame.new(0, 0.32 * k, -0.48 * k)
		piece(d.model, d.anchor, Vector3.new(0.24, 0.42, 0.14) * k, spot, GOLD, nil, Enum.Material.Metal)
		piece(d.model, d.anchor, Vector3.one * 0.2 * k, spot * CFrame.new(0, 0.28 * k, 0), RED, Enum.PartType.Ball, Enum.Material.Neon)
	end
end

function builders.Crown(d)
	local before = #d.model:GetChildren()
	crown(d, 0, 2.02, -0.45, 1)
	for index, item in d.model:GetChildren() do
		if index > before then
			item.Name = "Headwear" -- a hat skin takes its place
		end
	end
end

function builders.Flames(d)
	for _, side in { -1, 1 } do
		local base = d.ball(side * 1.45, -1.35, 0.9, 0.4, Color3.fromRGB(255, 110, 20), Enum.Material.Neon)
		local fire = Instance.new("ParticleEmitter")
		fire.Color = ColorSequence.new(Color3.fromRGB(255, 230, 80), Color3.fromRGB(255, 40, 40))
		fire.Rate = 6
		fire.Lifetime = NumberRange.new(0.4, 0.7)
		fire.Speed = NumberRange.new(1, 2)
		fire.Size = NumberSequence.new(0.5 * d.k, 0)
		fire.LightEmission = 1
		fire.Parent = base
	end
end

-- ---------- island accessories ----------
function builders.Horns(d)
	for _, side in { -1, 1 } do
		local lean = CFrame.Angles(0, 0, -side * 0.45)
		d.block(side * 0.86, 1.78, -0.45, 0.4, 0.42, 0.4, Color3.fromRGB(110, 30, 25), lean)
		d.block(side * 1.02, 2.12, -0.45, 0.3, 0.42, 0.3, Color3.fromRGB(235, 80, 25), lean, Enum.Material.Neon)
		d.block(side * 1.16, 2.42, -0.45, 0.17, 0.34, 0.17, Color3.fromRGB(255, 215, 60), lean, Enum.Material.Neon)
	end
end

function builders.LavaTail(d)
	d.oval(0, -0.3, 2.05, 0.62, 0.56, 0.7, Color3.fromRGB(235, 70, 20), CFrame.Angles(-0.5, 0, 0), Enum.Material.Neon)
	d.ball(0, 0.02, 2.34, 0.34, Color3.fromRGB(255, 205, 50), Enum.Material.Neon)
end

function builders.SaturnRing(d)
	d.ring(-0.7, 0.2, 2.15, 0.14, 22, Color3.fromRGB(190, 145, 255), CFrame.Angles(math.rad(-10), 0, math.rad(20)))
end

function builders.OrbitStars(d)
	d.model:SetAttribute("OrbitRadius", 2.1 * d.k)
	d.model:SetAttribute("OrbitHeight", 3.6 * d.k)
	for i = 1, 4 do
		local angle = i / 4 * math.pi * 2
		d.block(math.cos(angle) * 2.1, 1.6, math.sin(angle) * 2.1, 0.24, 0.24, 0.24, if i % 2 == 0 then WHITE else Color3.fromRGB(150, 210, 255), CFrame.Angles(math.rad(45), 0, math.rad(45)), Enum.Material.Neon).Name = "OrbitStar"
	end
end

function builders.Wings(d)
	for _, side in { -1, 1 } do
		for feather = 0, 2 do
			d.oval(side * (1.72 - feather * 0.14), 0.12 - feather * 0.32, 0.55 + feather * 0.1, 0.18, 0.46, 1.35 - feather * 0.25, Color3.fromRGB(245, 250, 255), CFrame.Angles(0.5, side * 0.5, 0))
		end
	end
end

function builders.Halo(d)
	-- floats higher when there is a crown underneath
	local y = if d.crowned then 3.25 else 2.75
	d.ring(y, -0.45, 0.72, 0.16, 16, Color3.fromRGB(255, 220, 80))
end

-- a ring of ice spikes; it widens to sit around a tier's gold crown
function builders.IceCrown(d)
	local radius = if d.crowned then 0.9 else 0.56
	local y = if d.crowned then 1.95 else 2.08
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2
		local tall = if i % 2 == 0 then 0.62 else 0.42
		d.block(math.sin(angle) * radius, y + tall / 2 - 0.1, -0.45 + math.cos(angle) * radius, 0.18, tall, 0.18, Color3.fromRGB(190, 240, 255), CFrame.Angles(math.cos(angle) * 0.3, math.rad(45), -math.sin(angle) * 0.3), Enum.Material.Neon)
	end
end

-- three leaves fanned over the back of the head, with a small bud
function builders.LeafCrest(d)
	for _, side in { -1, 0, 1 } do
		d.oval(side * 0.42, 2.12 - math.abs(side) * 0.16, 0.12, 0.34, 0.12, 0.95, Color3.fromRGB(50, 190, 80), CFrame.Angles(-0.65, -side * 0.5, side * 0.25))
	end
	d.ball(0, 2.02, -0.14, 0.24, Color3.fromRGB(255, 225, 80), Enum.Material.Neon)
end

-- Call after the duck has been scaled and placed. floorTop is the plot floor
-- height. preview = only the accessories (used by the Duck Index).
function DuckBuilder.decorate(model, tier, floorTop, preview, origin)
	local info = Config.Tiers[tier]
	local d = kit(model)
	d.crowned = table.find(info.Accessories, "Crown") ~= nil
	for _, name in info.Accessories do
		builders[name](d, info.Color)
	end
	local island = Config.Islands[origin or 0]
	if island then
		for _, name in island.Accessories do
			builders[name](d, island.Color)
		end
	end
	if preview or tier == 1 then
		return
	end
	local anchor, h = d.anchor, d.body.Size.Y

	-- soft disc under the duck: the easiest rarity cue to read on a phone
	local disc = piece(model, anchor, Vector3.new(0.08, h * 0.85, h * 0.85), CFrame.new(d.body.Position.X, floorTop + 0.24, d.body.Position.Z) * CFrame.Angles(0, 0, math.rad(90)), info.Color, Enum.PartType.Cylinder)
	disc.Name = "Disc"
	disc.Transparency = 0.5

	if info.Particles > 0 then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(info.Color)
		sparkle.Rate = info.Particles
		sparkle.Lifetime = NumberRange.new(0.8, 1.2)
		sparkle.Speed = NumberRange.new(0.5, 1.5)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Size = NumberSequence.new(0.25, 0)
		sparkle.LightEmission = 0.8
		sparkle.Parent = anchor
	end

	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromScale(3, 0.7)
	tag.StudsOffsetWorldSpace = Vector3.new(0, h / 2 + 1.4, 0)
	tag.MaxDistance = 45
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = info.Name
	label.TextColor3 = info.Color
	label.TextStrokeTransparency = 0
	label.Parent = tag
	tag.Parent = anchor
end

-- Golden / Shiny / Rainbow: an outer ring, orbiting gems, sparkles and a name tag.
-- Only adds parts, so it stacks on any tier or skin and never edits the mesh.
function DuckBuilder.mutate(model, mutation, tier, floorTop)
	local info, look = Config.Mutations[mutation], Config.MutationLook
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	local box, size = model:GetBoundingBox()
	local mesh = model:FindFirstChildWhichIsA("MeshPart")
	local h = if mesh then mesh.Size.Y else size.Y
	local centre = Vector3.new(box.Position.X, floorTop, box.Position.Z)
	local function shade(i, count)
		return if info.Rainbow then Color3.fromHSV(i / count % 1, 0.85, 1) else info.Color
	end

	local d = kit(model)
	local radius = h * look.RingRadius
	model:SetAttribute("MutationRadius", radius) -- the client orbits the stars
	model:SetAttribute("MutationHeight", h * 0.75)
	model:SetAttribute("Rainbow", info.Rainbow == true)
	if info.Accent == "Crown" then
		local worn = table.find(Config.Tiers[tier].Accessories, "Crown")
		if worn then -- already crowned: a gold medal instead
			d.oval(0, -0.62, -1.62, 0.66, 0.66, 0.2, GOLD, nil, Enum.Material.Metal)
			d.oval(0, -0.62, -1.72, 0.32, 0.32, 0.1, WHITE, nil, Enum.Material.Neon)
		else
			crown(d, 0.55, 1.93, -0.55, 0.6, CFrame.Angles(0, 0, -0.35))
		end
	elseif info.Accent == "Twinkle" then
		for i, spot in { { -1.6, 1.5, -0.6 }, { 1.55, 0.6, -1.1 }, { 1.2, 2.2, 0.3 }, { -1.5, -0.2, 0.9 } } do
			for _, turn in { 0, math.rad(90) } do
				local ray = d.block(spot[1], spot[2], spot[3], 0.09, 0.62, 0.09, info.Color, CFrame.Angles(0, 0, turn), Enum.Material.Neon)
				ray.Name = "Twinkle" .. i
			end
		end
	elseif info.Accent == "Rainbow" then
		for i = 1, 5 do
			local spread = (i - 3) * 0.32
			local feather = d.oval(math.sin(spread) * 0.8, -0.15 + math.cos(spread) * 0.35, 2.05, 0.24, 0.8, 0.24, shade(i, 5), CFrame.Angles(0.6, 0, -spread), Enum.Material.Neon)
			feather.Name = "RainbowFeather"
		end
		local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
		top.Position, bottom.Position = Vector3.new(0, 0.3, 1.9) * d.k, Vector3.new(0, -1.1, 1.9) * d.k
		top.Parent, bottom.Parent = d.body, d.body
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = top, bottom
		local points = {}
		for i = 0, 6 do
			points[i + 1] = ColorSequenceKeypoint.new(i / 6, shade(i, 6))
		end
		trail.Color = ColorSequence.new(points)
		trail.Transparency = NumberSequence.new(0.45, 1)
		trail.Lifetime = 0.7
		trail.LightEmission = 0.6
		trail.Parent = d.body
	end
	for i = 1, (if info.Accent == "Crown" then look.Stars else 0) do
		local angle = i / look.Stars * math.pi * 2
		local spot = centre + Vector3.new(math.cos(angle) * radius, h * 0.75, math.sin(angle) * radius)
		piece(model, anchor, Vector3.one * 0.2, CFrame.new(spot) * CFrame.Angles(math.rad(45), 0, math.rad(45)), info.Color, nil, Enum.Material.Neon).Name = "MutationStar"
	end

	local keys = {}
	for i = 0, 6 do
		keys[i + 1] = ColorSequenceKeypoint.new(i / 6, shade(i, 6))
	end
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Mutation"
	sparkle.Color = ColorSequence.new(keys)
	sparkle.Rate = look.ParticleRate
	sparkle.Lifetime = NumberRange.new(0.8, 1.3)
	sparkle.Speed = NumberRange.new(1, 2)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new(0.4, 0)
	sparkle.LightEmission = 1
	sparkle.Parent = anchor

	local tag = anchor:FindFirstChildOfClass("BillboardGui")
	if not tag then
		tag = Instance.new("BillboardGui")
		tag.StudsOffsetWorldSpace = Vector3.new(0, h / 2 + 1.4, 0)
		tag.MaxDistance = 45
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextStrokeTransparency = 0
		label.Parent = tag
		tag.Parent = anchor
	end
	tag.Size = UDim2.fromScale(4.2, 0.7)
	local label = tag:FindFirstChildOfClass("TextLabel")
	label.Text = Config.DuckName(tier, mutation)
	label.TextColor3 = info.Color
end

-- Sparkle in the island's colour for ducks hatched on an island egg
function DuckBuilder.markOrigin(model, origin)
	local island = Config.Islands[origin]
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Origin"
	sparkle.Color = ColorSequence.new(island.Color)
	sparkle.Rate = 3
	sparkle.Lifetime = NumberRange.new(0.6, 1)
	sparkle.Speed = NumberRange.new(1, 2)
	sparkle.Size = NumberSequence.new(0.35, 0)
	sparkle.LightEmission = 1
	sparkle.Parent = anchor
end

-- ---------- hat skins ----------
-- Same measurements as the accessories above: head top at y 2, its middle at
-- z -0.45, the eyes at y 1.1, front at z -1.55.
local hats = {}
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

-- a flat round slab (or a short tube) standing level at x, y, z
local function disc(d, x, y, z, diameter, height, color, turn, material)
	return piece(d.model, d.anchor, Vector3.new(height, diameter, diameter) * d.k, d.at(x, y, z) * (turn or CFrame.identity) * UPRIGHT, color, Enum.PartType.Cylinder, material)
end

function hats.Pirate(d, skin)
	local black = Color3.fromRGB(28, 26, 34)
	d.oval(0, 2.12, -0.45, 2.9, 0.34, 1.9, black)
	d.oval(0, 2.5, -0.4, 1.7, 1.15, 1.25, black)
	d.block(0, 2.27, -0.42, 1.72, 0.2, 1.22, skin.Color)
	d.oval(0, 2.66, -1.04, 0.42, 0.42, 0.14, WHITE) -- skull
	for _, side in { -1, 1 } do
		d.block(0, 2.5, -1.08, 0.66, 0.09, 0.06, WHITE, CFrame.Angles(0, 0, side * 0.6))
	end
	d.oval(-0.56, 1.1, -1.66, 0.66, 0.6, 0.12, black) -- eye patch
	d.block(-0.2, 1.45, -1.52, 1.5, 0.08, 0.08, black, CFrame.Angles(0, 0, 0.45))
	disc(d, 1.34, 0.75, -0.45, 0.42, 0.1, GOLD, UPRIGHT, Enum.Material.Metal) -- earring
end

function hats.Ninja(d, skin)
	local cloth, band = skin.Color, Color3.fromRGB(215, 45, 55)
	disc(d, 0, 1.72, -0.45, 2.42, 0.34, band)
	d.block(0, 1.72, -1.66, 0.86, 0.42, 0.1, Color3.fromRGB(200, 205, 215), nil, Enum.Material.Metal)
	d.block(0, 1.72, -1.72, 0.3, 0.1, 0.04, cloth)
	for _, side in { -1, 1 } do -- tails of the headband
		d.block(side * 0.28, 1.52, 1.05, 0.26, 0.09, 1.1, band, CFrame.Angles(0.35, side * 0.35, 0))
	end
	-- sword across the back
	local lean = CFrame.Angles(0, 0, 0.7)
	local function sword(y, w, h, depth, color, material)
		local cf = d.at(0, 0.15, 1.95) * lean * CFrame.new(0, y * d.k, 0)
		piece(d.model, d.anchor, Vector3.new(w, h, depth) * d.k, cf, color, nil, material)
	end
	sword(-0.3, 0.26, 2.2, 0.16, cloth)
	sword(0.86, 0.66, 0.14, 0.3, GOLD, Enum.Material.Metal)
	sword(1.32, 0.2, 0.8, 0.18, BLACK)
	sword(1.78, 0.26, 0.16, 0.24, GOLD, Enum.Material.Metal)
end

function hats.Astronaut(d, skin)
	local suit, grey = skin.Color, Color3.fromRGB(130, 140, 160)
	local helmet = d.ball(0, 1.05, -0.5, 3.1, Color3.fromRGB(170, 220, 255), Enum.Material.Glass)
	helmet.Transparency = 0.72
	disc(d, 0, -0.02, -0.45, 2.5, 0.32, suit)
	disc(d, 0, -0.2, -0.45, 2.6, 0.12, Color3.fromRGB(255, 140, 40))
	for _, side in { -1, 1 } do
		disc(d, side * 1.52, 1.1, -0.45, 0.7, 0.24, grey, UPRIGHT)
		-- jet pack
		disc(d, side * 0.42, -0.45, 1.95, 0.66, 1.5, suit)
		disc(d, side * 0.42, -1.28, 1.95, 0.46, 0.18, grey)
		d.ball(side * 0.42, -1.46, 1.95, 0.34, Color3.fromRGB(255, 150, 30), Enum.Material.Neon)
	end
	disc(d, 0.6, 2.75, -0.3, 0.1, 0.6, grey)
	d.ball(0.6, 3.12, -0.3, 0.26, RED, Enum.Material.Neon)
end

function hats.Wizard(d, skin)
	disc(d, 0, 2.02, -0.45, 2.6, 0.16, skin.Color)
	disc(d, 0, 2.2, -0.45, 1.6, 0.24, GOLD, nil, Enum.Material.Metal)
	for i, width in { 1.45, 1.12, 0.8, 0.5, 0.26 } do
		disc(d, i * i * 0.014, 2.12 + i * 0.4, -0.45 + i * i * 0.022, width, 0.42, skin.Color)
	end
	d.ball(0.4, 4.32, 0.15, 0.36, Color3.fromRGB(255, 225, 90), Enum.Material.Neon)
	for _, spot in { { -0.4, 2.62, -1.12 }, { 0.3, 3.1, -0.93 } } do
		for _, turn in { 0, math.pi / 4 } do
			d.block(spot[1], spot[2], spot[3], 0.24, 0.24, 0.06, Color3.fromRGB(255, 225, 90), CFrame.Angles(0, 0, turn), Enum.Material.Neon)
		end
	end
end

function hats.Crystal(d, skin)
	local pink = Color3.fromRGB(235, 130, 255)
	local function shard(x, y, z, width, tall, color, turn)
		local cf = d.at(x, y, z) * turn * CFrame.new(0, tall * d.k / 2, 0) * CFrame.Angles(0, math.pi / 4, 0)
		local body = piece(d.model, d.anchor, Vector3.new(width, tall, width) * d.k, cf, color, nil, Enum.Material.Neon)
		body.Transparency = 0.15
		local tip = piece(d.model, d.anchor, Vector3.one * width * 0.72 * d.k, cf * CFrame.new(0, tall * d.k / 2, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), color, nil, Enum.Material.Glass)
		tip.Transparency = 0.2
	end
	shard(0, 1.85, -0.45, 0.42, 1.15, skin.Color, CFrame.identity)
	for _, side in { -1, 1 } do
		shard(side * 0.45, 1.8, -0.4, 0.3, 0.78, pink, CFrame.Angles(0, 0, -side * 0.5))
		shard(side * 0.75, 1.55, -0.3, 0.22, 0.55, skin.Color, CFrame.Angles(0, 0, -side * 0.95))
		shard(side * 0.6, 0.1, 1.55, 0.34, 0.85, if side > 0 then pink else skin.Color, CFrame.Angles(0.8, 0, -side * 0.45))
	end
end

-- Aura skin worn over a duck on its plot. The baked texture is never touched.
function DuckBuilder.applySkin(model, key, floorTop)
	local skin = Config.Skins[key]
	if not skin then
		return
	end
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	local body = model:FindFirstChildWhichIsA("MeshPart") or anchor
	local h = body.Size.Y
	local centre = Vector3.new(body.Position.X, floorTop, body.Position.Z)
	model:SetAttribute("SkinHeight", h)

	local function ring(name, radius, height, thickness)
		local segments = 10
		local length = 2 * radius * math.tan(math.pi / segments)
		for i = 1, segments do
			local cf = CFrame.new(centre + Vector3.new(0, height, 0)) * CFrame.Angles(0, i / segments * math.pi * 2, 0) * CFrame.new(0, 0, radius)
			piece(model, anchor, Vector3.new(length, thickness, thickness), cf, skin.Color).Name = name
		end
	end

	if key == "Crowned" then
		ring("SkinRing", h * 0.55, 0.45, 0.14)
		crown(kit(model), 0, 2.02, -0.45, 1)
		local mesh = model:FindFirstChildWhichIsA("MeshPart")
		if mesh then
			mesh.Reflectance = skin.Reflectance
		end
	elseif key == "Golden" then
		ring("SkinRing", h * 0.55, 0.45, 0.14)
		local mesh = model:FindFirstChildWhichIsA("MeshPart")
		if mesh then
			mesh.Reflectance = skin.Reflectance
		end
	elseif key == "Cyber" then
		ring("SkinRing", h * 0.62, 0.4, 0.1) -- pulses on the client
		ring("SkinTrim", h * 0.34, h * 0.48, 0.09)
		for _, offset in { -0.3, 0.3 } do
			for _, turn in { 0, math.pi / 2 } do
				local cf = CFrame.new(centre + Vector3.new(0, 0.32, 0)) * CFrame.Angles(0, turn, 0) * CFrame.new(offset * h, 0, 0)
				piece(model, anchor, Vector3.new(0.05, 0.05, h * 1.1), cf, skin.Color).Name = "SkinTrim"
			end
		end
	elseif key == "Lava" then
		ring("SkinRing", h * 0.5, 0.35, 0.2)
	elseif key == "Galaxy" then
		ring("SkinTrim", h * 0.55, 0.3, 0.07)
		for i = 1, skin.Stars do
			local angle = i / skin.Stars * math.pi * 2
			local spot = centre + Vector3.new(math.cos(angle) * h * 0.6, h * 0.6, math.sin(angle) * h * 0.6)
			piece(model, anchor, Vector3.one * 0.28, CFrame.new(spot), if i % 2 == 0 then skin.Color else Color3.new(1, 1, 1), Enum.PartType.Ball).Name = "SkinStar"
		end
	end

	local hat = hats[key]
	if hat then
		-- the hat takes the place of a rarity crown or head gem
		for _, item in model:GetChildren() do
			if item.Name == "Headwear" then
				item:Destroy()
			end
		end
		hat(kit(model), skin)
	end

	if skin.ParticleRate > 0 then
		local fx = Instance.new("ParticleEmitter")
		fx.Name = "SkinFX"
		fx.Color = ColorSequence.new(skin.Color)
		fx.Rate = skin.ParticleRate
		fx.Lifetime = NumberRange.new(0.7, 1.2)
		fx.Speed = NumberRange.new(0.5, 1.2)
		fx.SpreadAngle = Vector2.new(180, 180)
		fx.Size = NumberSequence.new(0.28, 0)
		fx.LightEmission = 1
		if skin.Rise then
			fx.Acceleration = Vector3.new(0, skin.Rise, 0)
		end
		fx.Parent = anchor
	end
end

-- ---------- island eggs ----------
-- Turns each island's plain egg into its own little model. The egg part keeps
-- its name and place (signs, prompts and the hatch wobble hang from it); the
-- extra parts go in an "EggDecor" model beside it. Colours: GameConfig.EggLooks.
local function decorPart(model, className, size, cframe, color, material)
	local part = Instance.new(className)
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = model
	return part
end

local function ellipsoid(model, size, cframe, color, material)
	local part = decorPart(model, "Part", size, cframe, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- a thin rod from a to b
local function rod(model, a, b, thickness, color, material)
	return decorPart(model, "Part", Vector3.new(thickness, thickness, (b - a).Magnitude + thickness * 0.5), CFrame.lookAt((a + b) / 2, b), color, material)
end

-- a four-sided spike standing on `base`, pointing along its up direction
local function spike(model, base, width, height, color, material, transparency)
	for turn = 0, 3 do
		local quarter = decorPart(model, "CornerWedgePart", Vector3.new(width / 2, height, width / 2), base * CFrame.Angles(0, turn * math.pi / 2, 0) * CFrame.new(-width / 4, height / 2, width / 4), color, material)
		quarter.Transparency = transparency or 0
	end
end

-- a point on the egg's shell: angle round it, then up (radians), lifted by `out`
local function shell(egg, around, up, out)
	local half = egg.Size / 2
	local point = Vector3.new(half.X * math.cos(up) * math.cos(around), half.Y * math.sin(up), half.Z * math.cos(up) * math.sin(around))
	return egg.Position + point + point.Unit * (out or 0)
end

local function ring(model, centre, radius, segments, thickness, color)
	local function at(i)
		local angle = i / segments * math.pi * 2
		return centre * Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
	end
	for i = 1, segments do
		rod(model, at(i - 1), at(i), thickness, color, Enum.Material.Neon)
	end
end

local function sparks(parent, color, rate, rise)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(1.2, 2.2)
	emitter.Speed = NumberRange.new(0.5, 1.5)
	emitter.Acceleration = Vector3.new(0, rise, 0)
	emitter.SpreadAngle = Vector2.new(60, 60)
	emitter.Size = NumberSequence.new(0.28, 0)
	emitter.LightEmission = 0.8
	emitter.Parent = parent
end

local eggStyles = {}

function eggStyles.Volcano(model, egg, front, look)
	-- jagged magma cracks down the shell
	for crack = 1, 6 do
		local around = crack / 6 * math.pi * 2
		local last = shell(egg, around, 1.15, 0.04)
		for step = 1, 6 do
			local point = shell(egg, around + (if step % 2 == 0 then 0.2 else -0.2), 1.15 - step * 0.36, 0.04)
			rod(model, last, point, if step < 3 then 0.14 else 0.22, look.Glow, Enum.Material.Neon)
			last = point
		end
	end
	-- a nest of black rocks and hot embers
	local floor = CFrame.new(egg.Position.X, egg.Position.Y - egg.Size.Y / 2, egg.Position.Z)
	for i = 1, 10 do
		local turn = CFrame.Angles(0, i / 10 * math.pi * 2, 0)
		local hot = i % 2 == 0
		spike(model, floor * turn * CFrame.new(0, -0.3, -2.1) * CFrame.Angles(-0.45, 0, 0), if hot then 0.7 else 1.1, if hot then 1.1 else 1.7, if hot then look.Ember else look.Rock, if hot then Enum.Material.Neon else Enum.Material.Slate)
	end
	sparks(egg, look.Glow, 9, 3)
end

function eggStyles.Frozen(model, egg, front, look)
	local floor = CFrame.new(egg.Position.X, egg.Position.Y - egg.Size.Y / 2, egg.Position.Z)
	for i = 1, 9 do
		local turn = CFrame.Angles(0, i / 9 * math.pi * 2, 0)
		local tall = i % 3 == 0
		spike(model, floor * turn * CFrame.new(0, -0.4, -1.9) * CFrame.Angles(-0.4, 0, 0), if tall then 1 else 0.75, if tall then 4.2 else 2.4, look.Crystal, Enum.Material.Glass, 0.3)
	end
	-- frost spikes growing out of the shell
	for i = 1, 7 do
		local around, up = i * 2.4, 0.15 + (i % 3) * 0.35
		local point = shell(egg, around, up, -0.2)
		local out = (point - egg.Position).Unit
		spike(model, CFrame.lookAt(point, point + out) * CFrame.Angles(-math.pi / 2, 0, 0), 0.55, 1.4, look.Frost, Enum.Material.Ice)
	end
	sparks(egg, look.Frost, 6, -1)
end

function eggStyles.Galaxy(model, egg, front, look)
	local tilt = front * CFrame.Angles(math.rad(14), 0, math.rad(24))
	ring(model, tilt, 3.4, 36, 0.28, look.Ring)
	ring(model, tilt, 3.95, 40, 0.1, look.Glow)
	-- stars hanging in the air and dotted on the shell
	for i, spot in { Vector3.new(-3.6, 2.6, 0), Vector3.new(3.4, 3.4, 1), Vector3.new(3.8, -1.2, -0.6), Vector3.new(-3, -1.8, -1.4), Vector3.new(0.6, 4.4, 1.6) } do
		local at = front * CFrame.new(spot)
		local size = if i % 2 == 0 then 0.9 else 0.65
		for _, axis in { Vector3.new(1, 0.22, 0.22), Vector3.new(0.22, 1, 0.22) } do
			decorPart(model, "Part", axis * size, at, look.Ring, Enum.Material.Neon)
		end
	end
	for i = 1, 14 do
		local point = shell(egg, i * 2.4, -0.9 + (i % 7) * 0.3, 0)
		decorPart(model, "Part", Vector3.one * 0.18, CFrame.new(point) * CFrame.Angles(0.7, 0.7, 0), Color3.new(1, 1, 1), Enum.Material.Neon)
	end
	sparks(egg, look.Glow, 5, 0.5)
end

function eggStyles.Jungle(model, egg, front, look)
	-- two vines winding up the shell, with golden leaves
	for vine = 0, 1 do
		local start = vine * math.pi
		local last = shell(egg, start, -1.2, 0.08)
		for step = 1, 26 do
			local around = start + step * 0.34
			local point = shell(egg, around, -1.2 + step * 0.085, 0.08)
			rod(model, last, point, 0.26, look.Vine, Enum.Material.Grass)
			last = point
			if step % 4 == 2 then
				local out = (point - egg.Position).Unit
				local side = if step % 8 == 2 then 1 else -1
				local leaf = CFrame.lookAt(point + out * 0.25, point + out * 2) * CFrame.Angles(0, 0, side * 0.7) * CFrame.new(0, 0.5, 0)
				ellipsoid(model, Vector3.new(0.6, 1.2, 0.18), leaf, look.Leaf, Enum.Material.Metal)
			end
		end
	end
	local floor = CFrame.new(egg.Position.X, egg.Position.Y - egg.Size.Y / 2 + 0.2, egg.Position.Z)
	for i = 1, 8 do
		local turn = CFrame.Angles(0, i / 8 * math.pi * 2, 0)
		ellipsoid(model, Vector3.new(1.1, 0.25, 2.2), floor * turn * CFrame.new(0, 0, -2.2) * CFrame.Angles(0.35, 0, 0), if i % 2 == 0 then look.Leaf else look.Vine)
	end
	sparks(egg, look.Leaf, 4, 0.8)
end

function eggStyles.Cloud(model, egg, front, look)
	-- a wing on each side: three rows of feathers fanning up and out
	for _, side in { -1, 1 } do
		local root = front * CFrame.new(side * 1.7, 0.2, 0.4)
		for row, shape in { { 6, 3.2, 0 }, { 5, 2.3, -0.2 }, { 4, 1.5, -0.4 } } do
			for i = 1, shape[1] do
				local lift = math.rad(62 - (i - 1) * 19)
				local length = shape[2] * (1 - (i - 1) * 0.08)
				local feather = root * CFrame.new(0, 0, shape[3] * 0.6 + i * 0.02) * CFrame.Angles(0, 0, side * lift) * CFrame.new(side * length / 2, 0, 0)
				ellipsoid(model, Vector3.new(length, 0.7, 0.22), feather, if row == 3 then look.Tip else look.Feather)
			end
		end
	end
	ring(model, CFrame.new(egg.Position + Vector3.new(0, egg.Size.Y / 2 + 1.1, 0)), 1.6, 28, 0.32, look.Halo)
	-- puffs of cloud to sit on
	local floor = CFrame.new(egg.Position.X, egg.Position.Y - egg.Size.Y / 2, egg.Position.Z)
	for i = 1, 9 do
		local turn = CFrame.Angles(0, i / 9 * math.pi * 2, 0)
		ellipsoid(model, Vector3.one * (if i % 2 == 0 then 1.7 else 1.3), floor * turn * CFrame.new(0, 0.1, -2), look.Feather)
	end
	sparks(egg, look.Halo, 4, 0.5)
end

function DuckBuilder.islandEgg(island, key)
	local egg = island:FindFirstChild("IslandEgg")
	local look = Config.EggLooks[key]
	if not egg or not look or island:FindFirstChild("EggDecor") then
		return
	end
	-- the plain speckles and ring of the old egg
	for _, child in island:GetDescendants() do
		if child.Name == "Speckle" or child.Name == "Halo" then
			child:Destroy()
		end
	end
	egg.Color = look.Shell
	egg.Material = look.Material or Enum.Material.SmoothPlastic
	local model = Instance.new("Model")
	model.Name = "EggDecor"
	-- looking from the egg to the middle of the map, where players arrive from
	local front = CFrame.lookAt(egg.Position, Vector3.new(0, egg.Position.Y, 0))
	eggStyles[key](model, egg, front, look)
	model.Parent = island
end

return DuckBuilder
