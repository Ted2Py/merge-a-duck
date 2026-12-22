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
		local lucky = (player:GetAttribute("LuckSeconds") or 0) > 0
		for index, island in Config.Islands do
			local cost = player:GetAttribute(island.Key .. "EggCost") or island.EggCost
			boards[index].set(
				island.EggName .. "  ·  " .. ui.short(cost),
				island.Promise .. "  ·  x" .. island.CoinMultiplier .. " coins" .. (if lucky then "  ·  2x luck" else ""),
				Config.EggOdds(lucky, island.Odds, rebirths, player:GetAttribute("LuckBonus")),
				Config.MutationText(island.MutationBoost)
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
				sign.TextColor3 = if open then Color3.fromRGB(140, 255, 160) else Color3.new(1, 1, 1)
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
			if show and not reached and root and floor then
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

	local function hatch(model, color)
		if not model or not model.Parent then
			return -- not streamed in: the pedestal wobble still plays
		end
		local box, size = model:GetBoundingBox()
		local show = reveal(model)
		local egg = localPart({ Size = Vector3.new(2.2, 2.8, 2.2), Color = Color3.fromRGB(250, 245, 230), Material = Enum.Material.SmoothPlastic })
		make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, egg)
		local cracks = {}
		for i = 1, 5 do
			cracks[i] = localPart({ Size = Vector3.new(0.12, 0.8, 0.12), Color = Color3.fromRGB(70, 55, 45), Transparency = 1 })
		end
		local base = CFrame.new(box.Position.X, box.Position.Y - size.Y / 2 + 1.4, box.Position.Z) * model:GetPivot().Rotation
		local started = os.clock()
		while os.clock() - started < Config.HatchSeconds do
			local alpha = (os.clock() - started) / Config.HatchSeconds
			egg.CFrame = base * CFrame.new(0, -1.4, 0) * CFrame.Angles(0, 0, math.sin(alpha * 34) * 0.3 * alpha) * CFrame.new(0, 1.4, 0)
			for i, crack in cracks do
				crack.Transparency = if alpha > 0.3 + i * 0.1 then 0 else 1
				crack.CFrame = egg.CFrame * CFrame.new((i - 3) * 0.28, (i % 2) * 0.35, -1.08) * CFrame.Angles(0, 0, if i % 2 == 0 then 0.7 else -0.7)
			end
			RunService.RenderStepped:Wait()
		end
		burst(egg.Position, color, 35, 0.8)
		egg:Destroy()
		for _, crack in cracks do
			crack:Destroy()
		end
		show()
	end

	-- ---------- rare hatch showcase ----------
	local DuckBuilder = require(ReplicatedStorage:WaitForChild("DuckBuilder"))
	local showing = 0
	-- Epic+ and mutations: the egg shakes among beams in front of the camera,
	-- bursts into confetti and the duck spins up. A newer one replaces it.
	local function showcase(plotDuck, tier, originIndex, mutation)
		showing += 1
		local token = showing
		local settings = Config.Showcase
		local mutated = Config.Mutations[mutation]
		local color = if mutated then mutated.Color else Config.Tiers[tier].Color
		local show = if plotDuck and plotDuck.Parent then reveal(plotDuck) else nil

		local egg = localPart({ Size = Vector3.new(3, 3.8, 3), Color = Color3.fromRGB(250, 245, 230), Material = Enum.Material.SmoothPlastic })
		make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, egg)
		make("PointLight", { Color = color, Range = 14, Brightness = 3 }, egg)
		local beams = {}
		for i = 1, settings.Beams do
			beams[i] = localPart({ Size = Vector3.new(0.3, 4, 0.1), Color = color, Material = Enum.Material.Neon, Transparency = 0.45 })
		end

		local duck = DuckBuilder.create(tier)
		for _, part in duck:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
			end
		end
		local _, size = duck:GetBoundingBox()
		duck:ScaleTo(duck:GetScale() * Config.Ducks.Height * Config.Tiers[tier].Scale / size.Y)
		local box, boxSize = duck:GetBoundingBox()
		duck:PivotTo(duck:GetPivot() + Vector3.new(0, boxSize.Y / 2, 0) - box.Position)
		DuckBuilder.decorate(duck, tier, 0, true, originIndex)
		if mutation > 0 then
			DuckBuilder.mutate(duck, mutation, tier, 0)
		end
		local home, middle = duck:GetPivot(), Vector3.new(0, boxSize.Y / 2, 0)

		local burstAt = settings.Seconds * settings.Burst
		local started, opened = os.clock(), false
		while os.clock() - started < settings.Seconds and token == showing do
			local t = os.clock() - started
			local camera = workspace.CurrentCamera.CFrame
			local at = camera * Vector3.new(0, 0, -settings.Distance)
			local facing = CFrame.lookAt(at, Vector3.new(camera.X, at.Y, camera.Z))
			local plane = CFrame.lookAt(at, camera.Position)
			for i, beam in beams do
				local angle = i / #beams * math.pi * 2 + t * 2.5
				local reach = 2 + math.min(1, t / burstAt) * 2.5
				beam.Size = Vector3.new(0.3, reach, 0.1)
				beam.CFrame = plane * CFrame.new(0, 0, -2.5) * CFrame.Angles(0, 0, angle) * CFrame.new(0, reach / 2 + 1.2, 0)
			end
			if t < burstAt then
				local alpha = t / burstAt
				egg.CFrame = facing * CFrame.Angles(0, 0, math.sin(t * 55) * 0.35 * alpha)
			else
				if not opened then
					opened = true
					egg.Transparency = 1
					ui.play("Unlock")
					for _, confetti in { color, Color3.fromRGB(80, 220, 255), Color3.fromRGB(255, 230, 60), Color3.fromRGB(255, 110, 190) } do
						burst(at, confetti, 25, 0.45)
					end
					duck.Parent = workspace
				end
				local alpha = math.min(1, (t - burstAt) / (settings.Seconds - burstAt))
				local spin = (1 - (1 - alpha) ^ 3) * math.pi * 4
				local lift = math.sin(math.min(1, alpha * 1.6) * math.pi / 2) * 0.8
				duck:PivotTo(CFrame.new(at + Vector3.new(0, lift - 0.8, 0)) * facing.Rotation * CFrame.Angles(0, spin, 0) * CFrame.new(-middle) * home)
			end
			RunService.RenderStepped:Wait()
		end
		egg:Destroy()
		duck:Destroy()
		for _, beam in beams do
			beam:Destroy()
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

	ui.feedbackRemote.OnClientEvent:Connect(function(kind, amount, text, tier, extra, originIndex, mutation)
		local mutated = mutation and Config.Mutations[mutation]
		if kind == "Hatch" then
			local island = originIndex and Config.Islands[originIndex]
			wobblePedestal(if island then islands[island.Key].IslandEgg else hubEgg)
			if Config.IsShowcase(tier, mutation) then
				showcase(extra, tier, originIndex, mutation or 0)
			else
				hatch(extra, if mutated then mutated.Color else Config.Tiers[tier].Color)
			end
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
