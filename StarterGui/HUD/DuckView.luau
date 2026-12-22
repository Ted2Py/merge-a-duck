-- One live 3D picture of a duck, for the Index, gifts, daily rewards and shop.
-- Every picture is framed on the duck's body, never on the model's bounding box,
-- so finishes with extra parts around them sit at the same size, dead centre.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))

local FOV = 30
local SIDE = Vector3.new(0.55, 0.28, -1).Unit -- a little to the right of its face

local DuckView = {}

local function sparkle(parent, position, size, color)
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = Vector3.one * size
	part.CFrame = CFrame.new(position) * CFrame.Angles(math.rad(45), 0, math.rad(45))
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Parent = parent
end

-- spec: Tier, Mutation, Origin (island), Skin, Known (false = silhouette),
-- Position and Size of the ViewportFrame
function DuckView.create(parent, spec)
	local DuckBuilder = require(ReplicatedStorage:WaitForChild("DuckBuilder"))
	local view = Instance.new("ViewportFrame")
	view.Name = "View"
	view.Position = spec.Position or UDim2.new()
	view.Size = spec.Size or UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(190, 190, 200)
	view.LightColor = Color3.fromRGB(255, 250, 240)
	view.LightDirection = Vector3.new(-0.4, -0.7, 1)
	view.ZIndex = 2
	view.Parent = parent

	ReplicatedStorage:WaitForChild("Assets"):WaitForChild("BaseDuck")
	local tier, mutation = spec.Tier or 1, spec.Mutation or 0
	local model = DuckBuilder.create()
	local body = model:FindFirstChildWhichIsA("MeshPart") or model.PrimaryPart
	local h = body.Size.Y
	if spec.Known == false then
		-- a plain black silhouette until you hatch one
		body.TextureID = ""
		body.Color = Color3.new(0, 0, 0)
		view.Ambient, view.LightColor = Color3.new(0, 0, 0), Color3.new(0, 0, 0)
	else
		DuckBuilder.decorate(model, tier, 0, true, spec.Origin)
		if mutation > 0 then
			DuckBuilder.mutate(model, mutation, tier, 0)
		end
		if spec.Skin then
			DuckBuilder.applySkin(model, spec.Skin, body.Position.Y - h / 2)
		end
		-- these circle the duck in the world; in a still picture they are clutter
		for _, part in model:GetChildren() do
			if part.Name == "MutationStar" or part.Name == "SkinRing" then
				part:Destroy()
			end
		end
		local info = Config.Mutations[mutation]
		if info and info.Rainbow then
			for i = 1, 9 do
				local angle = i / 9 * math.pi * 2
				local at = body.Position + Vector3.new(math.cos(angle) * h * 0.66, math.sin(angle) * h * 0.66 + h * 0.08, 0)
				sparkle(model, at, h * (if i % 2 == 0 then 0.11 else 0.075), Color3.fromHSV(i / 9, 0.8, 1))
			end
		end
	end
	model.Parent = view

	-- a hat stands taller than any rarity accessory
	local hat = spec.Skin ~= nil
	local centre = body.Position + Vector3.new(0, h * (if hat then 0.3 else 0.08), 0)
	local radius = h * (if hat then 0.92 else 0.74)
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.CFrame = CFrame.lookAt(centre + SIDE * (radius / math.sin(math.rad(FOV / 2)) * Config.IndexStyle.Zoom), centre)
	camera.Parent = view
	view.CurrentCamera = camera
	-- turned about the middle of the picture, so it never wobbles sideways
	local middle = CFrame.new(body.Position)
	return { view = view, model = model, middle = middle, offset = middle:ToObjectSpace(model:GetPivot()) }
end

return DuckView
