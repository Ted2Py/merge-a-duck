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
	d.block(0, 2.5, -0.45, 0.36, 0.36, 0.36, color, CFrame.Angles(math.rad(45), 0, math.rad(45)), Enum.Material.Neon)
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
	crown(d, 0, 2.02, -0.45, 1)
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

return DuckBuilder
