-- Client-only world effects: island gates and tint, egg boards, golden sparkles,
-- confetti, duck bobbing and the hatch animation.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local player = Players.LocalPlayer

return function(ui)
	local gui, make, style = ui.gui, ui.make, ui.style
	local world = workspace:WaitForChild("World")
	local islands = world:WaitForChild("Islands")
	local hubEgg = world:WaitForChild("CentralHub"):WaitForChild("EggPedestal"):WaitForChild("PlaceholderEgg")

	local function localPart(properties)
		properties.Anchored = true
		properties.CanCollide = false
		properties.CanQuery = false
		properties.CanTouch = false
		properties.CastShadow = false
		return make("Part", properties, workspace)
	end
	local function burst(position, color, count, size)
		local holder = localPart({ Size = Vector3.one, Transparency = 1, Position = position })
		local emitter = make("ParticleEmitter", { Color = ColorSequence.new(color), Enabled = false, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(8, 18), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(size, 0), Acceleration = Vector3.new(0, -18, 0), LightEmission = 0.6 }, holder)
		emitter:Emit(count)
		task.delay(2, holder.Destroy, holder)
	end

	-- ---------- the energy rings on the hub machines ----------
	do
		local tags = game:GetService("CollectionService")
		local homes = {} -- [ring] = its pivot before the first turn
		RunService.RenderStepped:Connect(function()
			local now = os.clock()
			for _, ring in tags:GetTagged("SpinRing") do
				homes[ring] = homes[ring] or ring:GetPivot()
				ring:PivotTo(homes[ring] * CFrame.Angles(0, now * ring:GetAttribute("Spin") % (math.pi * 2), 0))
			end
		end)
	end

	-- ---------- dark pill behind a world sign ----------
	local function plaque(label, trim, distance)
		local look = Config.SignPill
		local board = label:FindFirstAncestorWhichIsA("BillboardGui")
		board.MaxDistance, board.AlwaysOnTop, board.LightInfluence = distance, true, 0
		board.Brightness, board.ZIndexBehavior = 1, Enum.ZIndexBehavior.Sibling
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.96, 0.92)
		label.BackgroundColor3, label.BackgroundTransparency = look.Color, look.Transparency
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label:SetAttribute("Styled", true)
		if not label:FindFirstChild("Trim") then
			make("UICorner", { CornerRadius = UDim.new(0.25, 0) }, label)
			make("UIPadding", { PaddingLeft = UDim.new(0.05, 0), PaddingRight = UDim.new(0.05, 0), PaddingTop = UDim.new(0.08, 0), PaddingBottom = UDim.new(0.08, 0) }, label)
			make("UIStroke", { Color = Color3.new(0, 0, 0), StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize, Thickness = Config.WorldText.Stroke }, label)
			make("UIStroke", { Name = "Trim", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = look.Edge }, label)
		end
		label.Trim.Color = trim
	end

	-- ---------- island gates and egg boards ----------
	local flash = make("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 20, Active = false }, gui)
	local unlocked, boards = {}, {}
	for index, island in Config.Islands do
		local model = islands:WaitForChild(island.Key)
		local egg = model:WaitForChild("IslandEgg")
		boards[index] = ui.eggCard(island.Key .. "EggBoard", 5.8)
		boards[index].board.Adornee = egg
	end

	local function refreshIslands()
		local rebirths = player:GetAttribute("Rebirths")
		local lucky = Config.PlayerLuck(player)
		local mutationPerk = player:GetAttribute("PerkMutation")
		for index, island in Config.Islands do
			local cost = player:GetAttribute(island.Key .. "EggCost") or island.EggCost
			boards[index].set(
				island.EggName .. "  ·  " .. ui.short(cost),
				island.Promise .. "  ·  x" .. island.CoinMultiplier .. " coins" .. (if lucky > 1 then "  ·  x" .. lucky .. " luck" else ""),
				Config.EggOdds(lucky, island.Odds, rebirths, player:GetAttribute("LuckBonus")),
				Config.MutationText(Config.MutationBoost(island.MutationBoost, mutationPerk))
			)

			if rebirths then
				local open = rebirths >= island.Rebirths
				local gate = islands[island.Key].Gate
				gate.CanCollide = not open
				gate.Transparency = if open then 1 else 0.2
				local sign = gate.Sign.TextLabel
				sign.Text = if open
					then string.upper(island.Name) .. "\nUNLOCKED"
					else "LOCKED\n" .. string.upper(island.Name) .. "\nNeeds " .. island.Rebirths .. (if island.Rebirths == 1 then " Rebirth" else " Rebirths")
				local pill = Config.SignPill
			gate.Sign.Size = UDim2.fromScale(pill.GateSize.X, pill.GateSize.Y)
			plaque(sign, if open then pill.OpenTrim else pill.Trim, pill.GateDistance)
				-- celebrate only when it opens during this visit
				if unlocked[index] == false and open then
					flash.BackgroundTransparency = 0.2
					TweenService:Create(flash, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
					ui.play("Unlock")
					ui.showBanner(island.Name .. " UNLOCKED!", island.Color)
					burst(gate.Position, island.Color, 80, 1.2)
				end
				unlocked[index] = open
			end
		end
	end
	player.AttributeChanged:Connect(refreshIslands)
	refreshIslands()

	-- ---------- tint and golden sparkles ----------
	local tint = make("ColorCorrectionEffect", { Name = "ZoneTint" }, Lighting)
	local sparkles = {}
	for i = 1, 10 do
		local angle = i / 10 * math.pi * 2
		local holder = localPart({ Size = Vector3.new(14, 1, 14), Transparency = 1, Position = Vector3.new(math.cos(angle) * 40, 10, math.sin(angle) * 40) })
		sparkles[i] = make("ParticleEmitter", { Color = ColorSequence.new(Color3.fromRGB(255, 215, 60)), Enabled = false, Rate = 8, Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.7, 0), LightEmission = 1 }, holder)
	end

	require(script.Parent:WaitForChild("Flock"))(ui) -- ducks, followers, crystals

	RunService.RenderStepped:Connect(function(step)
		local golden = (ReplicatedStorage:GetAttribute("GoldenEndsAt") or 0) > workspace:GetServerTimeNow()
		for _, emitter in sparkles do
			emitter.Enabled = golden
		end
		local color = Color3.new(1, 1, 1)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		for index = 0, #Config.Islands do
			local island = Config.Place(index)
			local ground = islands:FindFirstChild(island.Key) and islands[island.Key]:FindFirstChild("Ground")
			if root and ground and (root.Position - ground.Position).Magnitude < 34 then
				color = island.Tint
			end
		end
		if golden then
			color = Config.GoldenEvent.Tint or color
		end
		tint.TintColor = tint.TintColor:Lerp(color, math.min(1, step * 3))
	end)

	-- ---------- drifting clouds and galaxy egg stars ----------
	local decor = world:WaitForChild("Decor")
	local clouds, stars = {}, {}
	for _, cloud in decor:WaitForChild("Clouds"):GetChildren() do
		table.insert(clouds, { model = cloud, start = cloud:GetPivot() })
	end
	for _, item in decor:WaitForChild("Galaxy"):GetChildren() do
		if item.Name == "EggStar" then
			table.insert(stars, item)
		end
	end
	local eggCentre = islands:WaitForChild("Galaxy"):WaitForChild("IslandEgg").Position
	RunService.RenderStepped:Connect(function()
		local clock = os.clock()
		for index, cloud in clouds do
			local turn = CFrame.Angles(0, clock * math.rad(Config.Clouds.DegreesPerSecond), 0)
			cloud.model:PivotTo(turn * cloud.start + Vector3.new(0, math.sin(clock * 0.5 + index) * Config.Clouds.BobHeight, 0))
		end
		for i, star in stars do
			local angle = clock * 0.9 + i / #stars * math.pi * 2
			star.Position = eggCentre + Vector3.new(math.cos(angle) * 4, math.sin(angle * 2) * 1.2, math.sin(angle) * 4)
		end
	end)

	-- ---------- new player guides ----------
	do
		local guides = Config.Guides
		local hub = world:WaitForChild("CentralHub")
		local folder = Instance.new("Folder")
		folder.Name = "Guides"
		folder.Parent = workspace
		local markers = {}

		-- an arrow centred on the target's X/Z, just clear of whatever sign is under it
		local function marker(x, z, signTop, color, baseY)
			local spot = Instance.new("Part")
			spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch = true, false, false, false
			spot.Transparency = 1
			spot.Size = Vector3.new(6, 1, 6)
			spot.Position = Vector3.new(x, baseY or 1, z)
			spot.Parent = folder
			local sparkle = Instance.new("ParticleEmitter")
			sparkle.Color = ColorSequence.new(color)
			sparkle.Rate = guides.SparkleRate
			sparkle.Lifetime = NumberRange.new(1.2, 2)
			sparkle.Speed = NumberRange.new(2, 3)
			sparkle.Size = NumberSequence.new(0.45, 0)
			sparkle.LightEmission = 1
			sparkle.Parent = spot
			local height = signTop + guides.ArrowGap + guides.ArrowBob + guides.ArrowSize.Y / 2 - spot.Position.Y
			local board = Instance.new("BillboardGui")
			board.Size = UDim2.fromScale(guides.ArrowSize.X, guides.ArrowSize.Y)
			board.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
			board.Parent = spot
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Text = "▼"
			label.Parent = board
			ui.style(label, 100)
			label.TextColor3 = color
			table.insert(markers, { spot = spot, board = board, height = height })
		end
		-- top edge of a sign that hangs above a part
		local function topOf(part, name)
			local sign = part:WaitForChild(name)
			local anchor = sign.Adornee
			local base = if anchor and anchor:IsA("Attachment") then anchor.WorldPosition.Y else part.Position.Y
			return base + sign.StudsOffsetWorldSpace.Y + sign.Size.Y.Scale / 2
		end
		local pad = hub:WaitForChild("SellRing"):WaitForChild("SellPad")
		local egg = hub:WaitForChild("EggPedestal"):WaitForChild("PlaceholderEgg")
		marker(pad.Position.X, pad.Position.Z, topOf(pad, "Label"), Color3.fromRGB(255, 220, 60))
		-- the hub egg also has the odds board (4 studs tall) above its name
		local eggTop = math.max(topOf(egg, "Label"), egg.Position.Y + Config.WorldText.OddsHeight + 2)
		marker(egg.Position.X, egg.Position.Z, eggTop, Color3.fromRGB(120, 230, 255), egg.Position.Y - 6)
		for _, island in Config.Islands do
			local gate = islands:WaitForChild(island.Key):WaitForChild("Gate")
			marker(gate.Position.X, gate.Position.Z, topOf(gate, "Sign"), island.Color)
		end

		-- a trail from your character to your plot until you first get there
		local trail = Instance.new("Beam")
		trail.Color = ColorSequence.new(Color3.fromRGB(120, 255, 140))
		trail.Width0, trail.Width1 = 0.8, 0.8
		trail.FaceCamera = true
		trail.LightEmission = 1
		trail.Segments = 1
		local target = Instance.new("Attachment")
		local reached = false
		local gold = Instance.new("Attachment")
		local pointer = Instance.new("BillboardGui")
		pointer.Size = UDim2.fromScale(guides.ArrowSize.X, guides.ArrowSize.Y)
		pointer.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
		pointer.AlwaysOnTop = true
		pointer.ResetOnSpawn = false
		local tip = Instance.new("TextLabel")
		tip.Size = UDim2.fromScale(1, 1)
		tip.BackgroundTransparency = 1
		tip.Text = "▼"
		tip:SetAttribute("Styled", true)
		tip.Parent = pointer
		ui.style(tip, 100)
		tip.TextColor3 = Config.Tutorial.Gold

		-- where the current tutorial step happens in the world (nil = a button)
		local function goal(root, floor)
			if not player:GetAttribute("Tutorial") then
				return nil
			end
			local done = string.split(player:GetAttribute("TutorialDone") or "", ",")
			for _, step in Config.Tutorial.Steps do
				if not table.find(done, step.Key) then
					if step.Key == "Collect" and floor then
						return floor.Position + Vector3.new(0, floor.Size.Y / 2 + 0.3, 0)
					elseif step.Key == "Explore" then
						local best
						local crystals = world:FindFirstChild("Crystals")
						for _, model in crystals and crystals:GetChildren() or {} do
							local main = model.PrimaryPart
							if main and string.find(model.Name, Config.Meadow.Key) and (not best or (main.Position - root.Position).Magnitude < (best - root.Position).Magnitude) then
								best = main.Position
							end
						end
						return best
					end
					return nil
				end
			end
			return nil
		end

		RunService.RenderStepped:Connect(function()
			local show = (player:GetAttribute("Rebirths") or 0) < guides.HideAfterRebirths
			local bob = math.sin(os.clock() * 3) * guides.ArrowBob
			for _, item in markers do
				item.board.Enabled = show
				item.spot:FindFirstChildOfClass("ParticleEmitter").Enabled = show
				item.board.StudsOffsetWorldSpace = Vector3.new(0, item.height + bob, 0)
			end
			local index = player:GetAttribute("PlotIndex")
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local plot = index and world.Plots:FindFirstChild("Plot" .. index)
			local floor = plot and plot:FindFirstChild("Floor")
			local step = root and goal(root, floor)
			pointer.Enabled = step ~= nil
			trail.Color = ColorSequence.new(if player:GetAttribute("Tutorial") then Config.Tutorial.Gold else Color3.fromRGB(120, 255, 140))
			if step then
				gold.Parent = workspace.Terrain
				gold.WorldPosition = step
				pointer.Adornee = gold
				pointer.Parent = gui.Parent
				pointer.StudsOffsetWorldSpace = Vector3.new(0, 7 + bob, 0)
				trail.Attachment0, trail.Attachment1 = root:FindFirstChild("RootAttachment"), gold
				trail.Parent = folder
			elseif show and not player:GetAttribute("Tutorial") and not reached and root and floor then
				target.Parent = floor
				target.Position = Vector3.new(0, floor.Size.Y / 2 + 0.3, 0) -- centre of the plot
				local start = root:FindFirstChild("RootAttachment")
				trail.Attachment0, trail.Attachment1 = start, target
				trail.Parent = folder
				reached = (root.Position - floor.Position).Magnitude < guides.TrailReach
			else
				trail.Parent = nil
			end
		end)
	end

	-- ---------- one style for all world text ----------
	do
		local look = Config.WorldText

		local function dress(label)
			local holder = label:IsA("TextLabel") and label:FindFirstAncestorWhichIsA("LayerCollector")
			if not holder or holder:IsA("ScreenGui") or label:GetAttribute("Styled") then
				return
			end
			-- EGGS, SELL and World 2 get the same dark pill as the other signs
			if holder:IsA("BillboardGui") and (holder.Name == "Label" or holder.Name == "Sign") then
				plaque(label, Config.SignPill.Trim, Config.SignPill.LandmarkDistance)
				return
			end
			label:SetAttribute("Styled", true)
			holder.MaxDistance = if holder.MaxDistance > 0 then math.min(holder.MaxDistance, look.MaxDistance) else look.MaxDistance
			holder.AlwaysOnTop = false
			label.Font = Enum.Font.FredokaOne
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.TextYAlignment = Enum.TextYAlignment.Center
			-- labels that fill their sign are centred in it (board rows keep their places)
			if label.Size == UDim2.fromScale(1, 1) then
				label.AnchorPoint = Vector2.new(0.5, 0.5)
				label.Position = UDim2.fromScale(0.5, 0.5)
				local padding = Instance.new("UIPadding")
				padding.PaddingLeft = UDim.new(look.Padding, 0)
				padding.PaddingRight = UDim.new(look.Padding, 0)
				padding.PaddingTop = UDim.new(look.Padding, 0)
				padding.PaddingBottom = UDim.new(look.Padding, 0)
				padding.Parent = label
			end
			local stroke = label:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
			stroke.Color = Config.UIStyle.BorderColor
			stroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
			stroke.Thickness = look.Stroke
			stroke.Parent = label
		end

		-- duck name tags, plot marker and boards appear later, so keep watching
		for _, root in { workspace, gui.Parent } do
			for _, item in root:GetDescendants() do
				dress(item)
			end
			root.DescendantAdded:Connect(function(item)
				task.defer(dress, item)
			end)
		end
	end

	-- ---------- hatch animation ----------
	local function reveal(model)
		-- hide the new duck on this screen only; returns a function that shows it again
		local restore = {}
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				item.LocalTransparencyModifier = 1
				table.insert(restore, function()
					item.LocalTransparencyModifier = 0
				end)
			elseif (item:IsA("ParticleEmitter") or item:IsA("BillboardGui") or item:IsA("PointLight")) and item.Enabled then
				item.Enabled = false
				table.insert(restore, function()
					item.Enabled = true
				end)
			end
		end
		return function()
			for _, show in restore do
				show()
			end
		end
	end

	local function wobblePedestal(egg)
		local mesh = egg:FindFirstChildOfClass("SpecialMesh")
		if not mesh then
			return
		end
		local tween = TweenService:Create(mesh, TweenInfo.new(Config.HatchSeconds / 8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), { Scale = Vector3.new(1.2, 0.85, 1.2) })
		tween.Completed:Connect(function()
			mesh.Scale = Vector3.one
		end)
		tween:Play()
		burst(egg.Position, Color3.fromRGB(255, 245, 180), 20, 0.7)
	end

	-- ---------- hatch reveal ----------
	local DuckBuilder = require(ReplicatedStorage:WaitForChild("DuckBuilder"))
	local showing = 0

	local function still(part)
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	end
	local function copy(part, parent)
		local made = part:Clone()
		for _, child in made:GetChildren() do
			if not child:IsA("DataModelMesh") then
				child:Destroy()
			end
		end
		still(made)
		made.Parent = parent
		return made
	end
	-- the island's own themed egg (or the Meadow egg), shrunk to reveal size
	local function eggModel(originIndex, height)
		local island = Config.Islands[originIndex or 0]
		local real = if island then islands[island.Key].IslandEgg else hubEgg
		local model = Instance.new("Model")
		local shell = copy(real, model)
		model.PrimaryPart = shell
		local decor = if island then islands[island.Key]:FindFirstChild("EggDecor") else real.Parent
		for _, item in decor and decor:GetDescendants() or {} do
			if item:IsA("BasePart") and (island or item.Name == "Speckle") then
				copy(item, model)
			end
		end
		model:ScaleTo(height / shell.Size.Y)
		-- the side players see on the island (towards the map centre) faces us
		local front = Vector3.new(-real.Position.X, 0, -real.Position.Z)
		front = if front.Magnitude > 1 then front.Unit else Vector3.zAxis
		return model, CFrame.lookAt(Vector3.zero, front):Inverse() * real.CFrame.Rotation
	end

	-- the egg shakes harder and harder and cracks, bursts in the rarity colour,
	-- and the duck pops out. A newer hatch replaces the one playing.
	local function hatch(plotDuck, tier, originIndex, mutation)
		showing += 1
		local token = showing
		local rare = Config.IsShowcase(tier, mutation)
		local look = if rare then Config.Showcase else Config.Hatch
		local seconds = if rare then Config.Showcase.Seconds else Config.HatchSeconds
		local mutated = Config.Mutations[mutation]
		local color = if mutated then mutated.Color else Config.Tiers[tier].Color
		local show = if plotDuck and plotDuck.Parent then reveal(plotDuck) else nil

		-- shown close to the camera, so it sits in front of your own character
		local k = Config.Hatch.Scale
		local egg, turned = eggModel(originIndex, Config.Hatch.EggHeight * k)
		local size = egg.PrimaryPart.Size
		egg.Parent = workspace
		local halo = localPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = color, Transparency = 0.85, Size = Vector3.one })
		local light = make("PointLight", { Color = color, Range = 16 * k, Brightness = 1 }, halo)
		local beams = {}
		for i = 1, look.Beams do
			beams[i] = localPart({ Size = Vector3.new(0.3, 4, 0.1) * k, Color = color, Material = Enum.Material.Neon, Transparency = 1 })
		end
		local cracks = {}
		for i = 1, 7 do
			cracks[i] = localPart({ Size = Vector3.new(0.14 * k, size.Y * 0.24, 0.14 * k), Color = Color3.fromRGB(45, 30, 25), Transparency = 1 })
		end

		local duck = DuckBuilder.create(tier)
		for _, part in duck:GetDescendants() do
			if part:IsA("BasePart") then
				still(part)
			end
		end
		local _, full = duck:GetBoundingBox()
		duck:ScaleTo(duck:GetScale() * k * Config.Ducks.Height * Config.Tiers[tier].Scale / full.Y)
		local box, boxSize = duck:GetBoundingBox()
		duck:PivotTo(duck:GetPivot() + Vector3.new(0, boxSize.Y / 2, 0) - box.Position)
		DuckBuilder.decorate(duck, tier, 0, true, originIndex)
		if mutation > 0 then
			DuckBuilder.mutate(duck, mutation, tier, 0)
		end
		local home, scale, middle = duck:GetPivot(), duck:GetScale(), Vector3.new(0, boxSize.Y / 2, 0)

		local burstAt = seconds * look.Burst
		local started, opened = os.clock(), false
		while os.clock() - started < seconds and token == showing do
			local t = os.clock() - started
			local camera = workspace.CurrentCamera.CFrame
			local at = camera * Vector3.new(0, -0.4 * k, -Config.Hatch.Distance)
			local facing = CFrame.lookAt(at, Vector3.new(camera.X, at.Y, camera.Z))
			local plane = CFrame.lookAt(at, camera.Position)
			for i, beam in beams do
				local angle = i / #beams * math.pi * 2 + t * 2.5
				local reach = (2 + math.min(1, t / burstAt) * 2.5) * k
				beam.Size = Vector3.new(0.3 * k, reach, 0.1 * k)
				beam.Transparency = if opened then 0.45 else 1
				beam.CFrame = plane * CFrame.new(0, 0, -3 * k) * CFrame.Angles(0, 0, angle) * CFrame.new(0, reach / 2 + 1.4 * k, 0)
			end
			if t < burstAt then
				local alpha = t / burstAt
				local swing = math.sin(alpha * alpha * 55) * 0.42 * alpha
				local shake = CFrame.new(math.sin(t * 70) * 0.18 * k * alpha * alpha, 0, 0)
				local pose = facing * shake * CFrame.new(0, -size.Y / 2, 0) * CFrame.Angles(0, 0, swing) * CFrame.new(0, size.Y / 2, 0)
				egg:PivotTo(pose * turned)
				for i, crack in cracks do
					crack.Transparency = if alpha > 0.25 + i * 0.09 then 0 else 1
					crack.CFrame = pose * CFrame.new((i - 4) * size.X * 0.11, (i % 2) * size.Y * 0.1, -size.Z / 2 - 0.05 * k) * CFrame.Angles(0, 0, if i % 2 == 0 then 0.7 else -0.7)
				end
				halo.Size = Vector3.one * (k + alpha * size.Y)
				halo.CFrame = CFrame.new(plane * Vector3.new(0, 0, -size.Z))
				halo.Transparency = 0.9 - 0.35 * alpha
				light.Brightness = 1 + 3 * alpha
			else
				if not opened then
					opened = true
					egg:Destroy()
					for _, crack in cracks do
						crack:Destroy()
					end
					halo.CFrame = CFrame.new(at)
					halo.Transparency = 0.15
					TweenService:Create(halo, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = Vector3.one * (if rare then 11 else 7) * k, Transparency = 1 }):Play()
					burst(at, color, if rare then 50 else 30, 0.7 * k)
					if rare then
						for _, confetti in { Color3.fromRGB(80, 220, 255), Color3.fromRGB(255, 230, 60), Color3.fromRGB(255, 110, 190) } do
							burst(at, confetti, 25, 0.45 * k)
						end
					end
					duck.Parent = workspace
					if show then
						show()
						show = nil
					end
				end
				local alpha = math.min(1, (t - burstAt) / (seconds - burstAt))
				-- pop in, overshooting a little
				local x = math.min(1, alpha * 3) - 1
				local grow = math.max(0.05, 1 + 2.7 * x * x * x + 1.7 * x * x)
				local spin = if rare then (1 - (1 - alpha) ^ 3) * math.pi * 4 else (1 - (1 - alpha) ^ 3) * math.pi * 2
				duck:ScaleTo(scale * grow)
				duck:PivotTo(CFrame.new(at + Vector3.new(0, -0.6 * k, 0)) * facing.Rotation * CFrame.Angles(0, spin, 0) * CFrame.new(-middle * grow) * (CFrame.new(home.Position * grow) * home.Rotation))
			end
			RunService.RenderStepped:Wait()
		end
		egg:Destroy()
		duck:Destroy()
		halo:Destroy()
		for _, list in { beams, cracks } do
			for _, part in list do
				part:Destroy()
			end
		end
		if show then
			show()
		end
	end

	-- ---------- giant mega coin: spins, and vanishes once you burst it ----------
	do
		local resting = {} -- [part] = its CFrame before spinning
		RunService.RenderStepped:Connect(function()
			local coin = world:FindFirstChild("MegaCoin")
			if not coin then
				table.clear(resting)
				return
			end
			local turn = CFrame.Angles(0, os.clock() * Config.MegaCoin.SpinSpeed, 0)
			for _, part in coin:GetChildren() do
				if part:IsA("BasePart") and part.Name ~= "Beacon" then
					resting[part] = resting[part] or part.CFrame
					part.CFrame = CFrame.new(resting[part].Position) * turn * resting[part].Rotation
				end
			end
		end)
	end

	-- ---------- merge vortex and shockwave ----------
	local function vortex(slots) -- slots: the duck models being used up
		local plot = world.Plots:FindFirstChild("Plot" .. (player:GetAttribute("PlotIndex") or 0))
		local ducks = plot and plot:FindFirstChild("Ducks")
		if not ducks then
			return
		end
		local ghosts, centre = {}, Vector3.zero
		for _, model in slots do
			if model.Parent then
				local ghost = model:Clone()
				ghost.Name = "MergeGhost"
				ghost.Parent = workspace
				reveal(model) -- the real one stays hidden until the server replaces it
				local at = ghost:GetPivot().Position
				table.insert(ghosts, { model = ghost, from = at, turn = ghost:GetPivot().Rotation, scale = ghost:GetScale() })
				centre += at
			end
		end
		if #ghosts == 0 then
			return
		end
		local settings = Config.MergeFX
		ui.mergeAt = { position = centre / #ghosts, time = os.clock() } -- Flock puts the new duck here
		centre = centre / #ghosts + Vector3.new(0, settings.Lift, 0)
		local glow = localPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Config.Tutorial.Gold, Position = centre, Size = Vector3.one })
		local started = os.clock()
		while os.clock() - started < settings.Seconds do
			local alpha = (os.clock() - started) / settings.Seconds
			local pull = alpha * alpha
			for _, ghost in ghosts do
				local offset = CFrame.Angles(0, alpha * settings.Turns * math.pi * 2, 0) * (ghost.from - centre)
				ghost.model:PivotTo(CFrame.new(centre + offset * (1 - pull)) * CFrame.Angles(0, alpha * 12, 0) * ghost.turn)
				ghost.model:ScaleTo(ghost.scale * (1 - 0.7 * pull))
			end
			glow.Size = Vector3.one * (0.5 + 3.5 * pull)
			glow.Transparency = 0.6 - 0.4 * pull
			RunService.RenderStepped:Wait()
		end
		burst(centre, Config.Tutorial.Gold, 45, 0.9)
		glow:Destroy()
		for _, ghost in ghosts do
			ghost.model:Destroy()
		end
	end
	local function shockwave(model, color, at)
		if not model or not model.Parent then
			return
		end
		local box, size = model:GetBoundingBox()
		if at then
			box = CFrame.new(at.X, box.Position.Y, at.Z)
		end
		local ring = localPart({ Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color, Transparency = 0.25, Size = Vector3.new(0.25, 1, 1), CFrame = CFrame.new(box.Position - Vector3.new(0, size.Y / 2 - 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
		local wide = Config.MergeFX.RingSize
		TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Size = Vector3.new(0.25, wide, wide), Transparency = 1 }):Play()
		task.delay(0.55, ring.Destroy, ring)
		burst(box.Position, color, 25, 0.7)
	end

	ui.feedbackRemote.OnClientEvent:Connect(function(kind, amount, text, tier, extra, originIndex, mutation)
		local mutated = mutation and Config.Mutations[mutation]
		if kind == "Vortex" then
			vortex(tier)
		elseif kind == "Merge" then
			shockwave(extra, Config.Tiers[tier].Color, ui.mergeAt and ui.mergeAt.position)
		elseif kind == "Fused" then
			shockwave(extra, mutated.Color)
		elseif kind == "Hatch" then
			local island = originIndex and Config.Islands[originIndex]
			wobblePedestal(if island then islands[island.Key].IslandEgg else hubEgg)
			hatch(extra, tier, originIndex, mutation or 0)
		elseif kind == "MegaBurst" then
			ui.play("Sell")
			ui.float("MEGA COIN! +" .. amount .. " orbs", Color3.fromRGB(255, 220, 60))
			local coin = world:FindFirstChild("MegaCoin")
			if coin and coin.PrimaryPart then
				burst(coin.PrimaryPart.Position, Color3.fromRGB(255, 205, 40), 60, 1.2)
				for _, item in coin:GetDescendants() do
					if item:IsA("BasePart") then
						item.LocalTransparencyModifier = 1
					elseif item:IsA("PointLight") then
						item.Enabled = false
					end
				end
			end
		elseif kind == "Announce" then
			-- extra = plot index of the player who hatched it
			local floor = world.Plots["Plot" .. extra]:FindFirstChild("Floor")
			if floor then
				for _, color in { Config.Tiers[tier].Color, Color3.fromRGB(80, 220, 255), Color3.fromRGB(255, 230, 60), Color3.fromRGB(130, 255, 130) } do
					burst(floor.Position + Vector3.new(0, 9, 0), color, Config.Announce.Confetti, 0.9)
				end
			end
		end
	end)
end
