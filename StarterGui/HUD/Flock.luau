-- Everything that moves a duck on this screen: the waddling plot flocks, the
-- follower ducks, skin and mutation effects, quacks and crystal bursts.
-- Each duck's position is kept here (never read back from the model) and is
-- clamped to its plot, so it cannot drift or be flung.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local player = Players.LocalPlayer

return function(ui)
	local gui, make, style = ui.gui, ui.make, ui.style
	local world = workspace:WaitForChild("World")
	local plots = world:WaitForChild("Plots")
	local look, follow = Config.Flock, Config.Follower
	local random = Random.new()
	local states = {} -- [model] = state; strong on purpose, cleared when the duck is gone
	local remembered = {} -- [plot name][slot] = state, for ducks that get rebuilt

	local function yawOf(direction)
		return math.atan2(-direction.X, -direction.Z)
	end
	local function turnToward(current, goal, dt)
		local difference = (goal - current + math.pi) % (math.pi * 2) - math.pi
		return current + difference * math.min(1, dt * look.TurnSharpness)
	end
	local function rootOf(who)
		return who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	end

	-- stands the duck with its feet at `foot`, turned by `turn` from how it was built
	local function place(model, foot, turn, roll)
		local home, built = model:GetAttribute("Home"), model:GetAttribute("Foot")
		local axis = (CFrame.Angles(0, turn, 0) * home.LookVector).Unit
		model:PivotTo(CFrame.new(foot) * CFrame.fromAxisAngle(axis, roll) * CFrame.Angles(0, turn, 0) * CFrame.new(-built) * home)
	end

	-- skin stars, cyber pulse, mutation gems and rainbow colours
	local function effects(model, state, foot, clock)
		if not state.stars then
			state.stars, state.pulse, state.gems, state.ring = {}, {}, {}, {}
			state.orbit, state.twinkles, state.feathers = {}, {}, {}
			for _, item in model:GetChildren() do
				if item.Name == "MutationStar" then
					table.insert(state.gems, item)
				elseif item.Name == "RainbowFeather" then
					table.insert(state.feathers, item)
				elseif item.Name == "OrbitStar" then
					table.insert(state.orbit, item)
				elseif string.sub(item.Name, 1, 7) == "Twinkle" then
					table.insert(state.twinkles, item)
				elseif item.Name == "SkinStar" then
					table.insert(state.stars, item)
				elseif item.Name == "SkinRing" then
					table.insert(state.pulse, item)
				end
			end
		end
		local mutation = Config.MutationLook
		for i, gem in state.gems do
			local angle = -clock * mutation.OrbitSpeed + i / #state.gems * math.pi * 2
			local radius = model:GetAttribute("MutationRadius")
			gem.CFrame = CFrame.new(foot + Vector3.new(math.cos(angle) * radius, model:GetAttribute("MutationHeight"), math.sin(angle) * radius)) * CFrame.Angles(math.rad(45), clock * 2, math.rad(45))
		end
		if model:GetAttribute("Rainbow") then
			for _, list in { state.feathers } do
				for i, item in list do
					item.Color = Color3.fromHSV((i / #list + clock * mutation.RainbowSpeed) % 1, 0.85, 1)
				end
			end
		end
		-- galaxy ducks: star specks circling the body
		for i, star in state.orbit do
			local angle = clock * Config.DuckMotion.OrbitSpeed + i / #state.orbit * math.pi * 2
			local radius = model:GetAttribute("OrbitRadius")
			local bounce = math.sin(clock * 2 + i) * radius * 0.12
			star.CFrame = CFrame.new(foot + Vector3.new(math.cos(angle) * radius, model:GetAttribute("OrbitHeight") + bounce, math.sin(angle) * radius)) * CFrame.Angles(math.rad(45), clock * 3, math.rad(45))
		end
		for _, ray in state.twinkles do
			local which = tonumber(string.sub(ray.Name, 8)) or 1
			ray.Transparency = math.max(0, math.sin(clock * Config.DuckMotion.TwinkleSpeed + which * 1.7))
		end
		local height = model:GetAttribute("SkinHeight")
		for i, star in state.stars do
			local angle = clock * Config.Skins.Galaxy.OrbitSpeed + i / #state.stars * math.pi * 2
			star.Position = foot + Vector3.new(math.cos(angle) * height * 0.6, height * 0.6, math.sin(angle) * height * 0.6)
		end
		if #state.stars == 0 and height and #state.pulse > 0 and state.pulse[1].Color == Config.Skins.Cyber.Color then
			local fade = 0.35 + 0.35 * math.sin(clock * Config.Skins.Cyber.PulseSpeed)
			for _, segment in state.pulse do
				segment.Transparency = fade
			end
		end
	end

	-- ---------- plot flocks ----------
	local function updatePlot(plot, floor, dt, clock)
		local folder = plot:FindFirstChild("Ducks")
		if not folder then
			return
		end
		local halfX, halfZ = floor.Size.X / 2 - look.Margin, floor.Size.Z / 2 - look.Margin
		local top = floor.Size.Y / 2
		local baseYaw = yawOf(floor.CFrame.LookVector)

		-- your ducks stop and look at you while you stand on your plot
		local visitor
		local root = rootOf(player)
		if root and plot.Name == "Plot" .. tostring(player:GetAttribute("PlotIndex")) then
			local spot = floor.CFrame:PointToObjectSpace(root.Position)
			if math.abs(spot.X) < floor.Size.X / 2 and math.abs(spot.Z) < floor.Size.Z / 2 then
				visitor = spot
			end
		end

		-- the whole plot bounces while its owner's Quack Frenzy runs
		local frenzied = false
		for _, someone in Players:GetPlayers() do
			if "Plot" .. tostring(someone:GetAttribute("PlotIndex")) == plot.Name then
				frenzied = (someone:GetAttribute("FrenzyEndsAt") or 0) > workspace:GetServerTimeNow()
			end
		end

		local flockmates = {}
		local memory = remembered[plot.Name] or {}
		remembered[plot.Name] = memory
		for _, model in folder:GetChildren() do
			local foot = model:GetAttribute("Foot")
			if foot and model:GetAttribute("Home") then
				local state = states[model]
				if not state then
					local spot = floor.CFrame:PointToObjectSpace(foot)
					state = {
						at = Vector2.new(spot.X, spot.Z), yaw = baseYaw,
						rise = foot.Y - floor.Position.Y - top,
						-- a new duck waits for its hatch animation before wandering
						rest = clock + Config.HatchSeconds + random:NextNumber(0.3, look.PauseMax),
					}
					local old = memory[model:GetAttribute("Slot")]
					local merged = ui.mergeAt
					if model:GetAttribute("Redress") and old then
						-- same duck in new clothes: carry on from where it was
						state.at, state.yaw, state.rest = old.at, old.yaw, old.rest
					elseif model:GetAttribute("Merged") and merged and clock - merged.time < Config.MergeFX.Seconds + 3 then
						-- the merged duck appears where the vortex closed
						local centre = floor.CFrame:PointToObjectSpace(merged.position)
						state.at = Vector2.new(centre.X, centre.Z)
					end
					states[model] = state
				end
				local slot = model:GetAttribute("Slot")
				if slot then
					memory[slot] = state
				end
				table.insert(flockmates, { model = model, state = state })
			end
		end

		for _, entry in flockmates do
			local model, state = entry.model, entry.state
			local moving, goal = false, nil
			if visitor then
				state.target = nil
				local toward = floor.CFrame:VectorToWorldSpace(Vector3.new(visitor.X - state.at.X, 0, visitor.Z - state.at.Y))
				if toward.Magnitude > 0.5 then
					goal = yawOf(toward)
				end
			elseif state.target then
				local gap = state.target - state.at
				if gap.Magnitude < 0.25 or clock > state.giveUp then
					state.target = nil
					state.rest = clock + random:NextNumber(look.PauseMin, look.PauseMax)
				else
					state.at += gap.Unit * math.min(gap.Magnitude, look.Speed * dt)
					moving = true
					goal = yawOf(floor.CFrame:VectorToWorldSpace(Vector3.new(gap.X, 0, gap.Y)))
				end
			elseif clock > state.rest then
				-- somewhere on the plot that no other duck is standing
				for _ = 1, 6 do
					local try = Vector2.new(random:NextNumber(-halfX, halfX), random:NextNumber(-halfZ, halfZ))
					local free = true
					for _, other in flockmates do
						if other.state ~= state and ((other.state.target or other.state.at) - try).Magnitude < look.Spacing then
							free = false
							break
						end
					end
					if free then
						state.target, state.giveUp = try, clock + 8
						break
					end
				end
				state.rest = clock + 1
			end
			for _, other in flockmates do
				local apart = state.at - other.state.at
				local distance = apart.Magnitude
				if other.state ~= state and distance < look.Spacing and distance > 0.01 then
					state.at += apart.Unit * (look.Spacing - distance) * math.min(1, dt * 6)
				end
			end
			state.at = Vector2.new(math.clamp(state.at.X, -halfX, halfX), math.clamp(state.at.Y, -halfZ, halfZ))
			if goal then
				state.yaw = turnToward(state.yaw, goal, dt)
			end

			local phase = model:GetAttribute("Phase")
			local lift = math.abs(math.sin(clock * Config.Bob.Speed + phase)) * Config.Bob.Height
			local roll = 0
			if moving then
				roll = math.sin(clock * look.WaddleSpeed + phase) * math.rad(look.WaddleDegrees)
				lift = math.abs(math.cos(clock * look.WaddleSpeed + phase)) * Config.Bob.Height
			end
			if frenzied then
				lift = math.abs(math.sin(clock * Config.Bob.Speed * Config.Frenzy.BounceSpeed + phase)) * Config.Bob.Height * Config.Frenzy.BounceHeight
			end
			if state.hop then
				local t = (clock - state.hop) / look.HopTime
				if t >= 1 then
					state.hop = nil
				else
					lift += math.sin(math.pi * t) * look.HopHeight
				end
			end
			local ground = floor.CFrame:PointToWorldSpace(Vector3.new(state.at.X, top, state.at.Y))
			local foot = ground + Vector3.new(0, state.rise + lift, 0)
			place(model, foot, state.yaw - baseYaw, roll)
			effects(model, state, foot, clock)
			-- the glowing disc stays flat on the floor
			local disc = model:FindFirstChild("Disc")
			if disc then
				disc.CFrame = CFrame.new(ground.X, ground.Y + 0.24, ground.Z) * CFrame.Angles(0, 0, math.rad(90))
			end
		end
	end

	-- ---------- follower ducks ----------
	local followers = world:WaitForChild("Followers")
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.RespectCanCollide = true -- only floors and bridges, never ducks or orbs

	local function updateFollower(model, dt, clock)
		local owner = Players:GetPlayerByUserId(model:GetAttribute("Owner") or 0)
		local root = owner and rootOf(owner)
		if not root or not model:GetAttribute("Home") then
			return
		end
		local ahead = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		ahead = if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.zAxis
		local right = ahead:Cross(Vector3.yAxis)
		local wanted = root.Position - ahead * follow.Back + right * follow.Side

		local state = states[model]
		if not state then
			state = { at = wanted, yaw = yawOf(ahead), ground = root.Position.Y - 3 }
			states[model] = state
		end
		local before = state.at
		local gap = (wanted - state.at) * Vector3.new(1, 0, 1)
		if gap.Magnitude > follow.SnapDistance then
			state.at, state.ground = wanted, root.Position.Y - 3
			before = wanted
		else
			state.at += gap * (1 - math.exp(-follow.Sharpness * dt))
		end

		local ignore = {}
		for _, someone in Players:GetPlayers() do
			table.insert(ignore, someone.Character)
		end
		ray.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(Vector3.new(state.at.X, root.Position.Y + 3, state.at.Z), Vector3.new(0, -30, 0), ray)
		local floorY = if hit then hit.Position.Y else root.Position.Y - 3
		state.ground += (floorY - state.ground) * math.min(1, dt * 14)

		local step = (state.at - before) * Vector3.new(1, 0, 1)
		local moving = step.Magnitude > dt * 1.5
		local toward = if moving then step else (root.Position - state.at) * Vector3.new(1, 0, 1)
		if toward.Magnitude > 0.01 then
			state.yaw = turnToward(state.yaw, yawOf(toward), dt)
		end
		local lift = if moving then math.abs(math.sin(clock * follow.HopSpeed)) * follow.HopHeight else math.abs(math.sin(clock * Config.Bob.Speed)) * Config.Bob.Height
		local foot = Vector3.new(state.at.X, state.ground + lift, state.at.Z)
		place(model, foot, state.yaw, 0) -- followers are built facing -Z (yaw 0)
		effects(model, state, foot, clock)
	end

	RunService.RenderStepped:Connect(function(dt)
		local clock = os.clock()
		local camera = workspace.CurrentCamera.CFrame.Position
		for model in states do
			if not model.Parent then
				states[model] = nil
			end
		end
		for _, plot in plots:GetChildren() do
			local floor = plot:FindFirstChild("Floor")
			if floor and (floor.Position - camera).Magnitude <= Config.Bob.MaxDistance then
				updatePlot(plot, floor, dt, clock)
			end
		end
		for _, model in followers:GetChildren() do
			updateFollower(model, dt, clock)
		end
	end)

	-- ---------- laying orbs: fly out of the duck, hop and quack ----------
	local function fly(orb, from)
		local rest = orb.Position
		orb.Position = from
		TweenService:Create(orb, TweenInfo.new(look.OrbFlyTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = rest }):Play()
	end

	local function bubble(part, text, color)
		local board = make("BillboardGui", { Adornee = part, Size = UDim2.fromScale(3, 1), StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0), ResetOnSpawn = false }, gui.Parent)
		local label = make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = text }, board)
		style(label, 60)
		label.TextColor3 = color
		TweenService:Create(board, TweenInfo.new(0.9), { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }):Play()
		task.delay(0.9, board.Destroy, board)
	end

	local lastQuack, watching = 0, nil
	local function onPlotOrb(plot, orb)
		local slot, folder = orb:GetAttribute("Slot"), plot:FindFirstChild("Ducks")
		if not slot or not folder then
			return
		end
		for _, model in folder:GetChildren() do
			local state = states[model]
			local mesh = model:FindFirstChildWhichIsA("MeshPart")
			if state and mesh and model:GetAttribute("Slot") == slot then
				fly(orb, mesh.Position)
				local now = os.clock()
				if now - lastQuack >= look.QuackGap and random:NextNumber() < look.QuackChance then
					lastQuack, state.hop = now, now
					local worth = math.floor(orb:GetAttribute("Value") * Config.RebirthMultiplier(player:GetAttribute("Rebirths") or 0) * (player:GetAttribute("CoinBonus") or 1) + 0.5)
					if random:NextNumber() < 0.5 then
						bubble(mesh, "Quack!", Color3.new(1, 1, 1))
					else
						bubble(mesh, "+$" .. worth, Color3.fromRGB(255, 225, 70))
					end
				end
				return
			end
		end
	end
	local function watchPlot()
		local index = player:GetAttribute("PlotIndex")
		if not index or watching then
			return
		end
		local plot = plots:WaitForChild("Plot" .. index)
		watching = plot:WaitForChild("Orbs").ChildAdded:Connect(function(orb)
			task.defer(onPlotOrb, plot, orb)
		end)
	end
	player:GetAttributeChangedSignal("PlotIndex"):Connect(watchPlot)
	task.spawn(watchPlot)

	-- ---------- quack frenzy: ducks take turns calling out ----------
	local calls = { "Quack!", "♪ Quack ♫", "QUACK!!", "♫ ♪ ♫" }
	task.spawn(function()
		while true do
			task.wait(Config.Frenzy.PopEvery)
			if (player:GetAttribute("FrenzyEndsAt") or 0) <= workspace:GetServerTimeNow() then
				continue
			end
			local plot = plots:FindFirstChild("Plot" .. tostring(player:GetAttribute("PlotIndex")))
			local folder = plot and plot:FindFirstChild("Ducks")
			local ducks = folder and folder:GetChildren() or {}
			if #ducks == 0 then
				continue
			end
			local model = ducks[random:NextInteger(1, #ducks)]
			local state, mesh = states[model], model:FindFirstChildWhichIsA("MeshPart")
			if state and mesh then
				state.hop = os.clock()
				bubble(mesh, calls[random:NextInteger(1, #calls)], Color3.fromHSV(random:NextNumber(), 0.55, 1))
				ui.play("Quack")
			end
		end
	end)

	-- ---------- golden duck chase ----------
	-- the server only publishes its path; the duck itself is drawn here
	local DuckBuilder = require(ReplicatedStorage:WaitForChild("DuckBuilder"))
	local function chase(marker)
		local tier = #Config.Tiers - 1
		local duck = DuckBuilder.create(tier)
		for _, part in duck:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored, part.CanCollide, part.CanTouch = true, false, false
			end
		end
		local _, size = duck:GetBoundingBox()
		duck:ScaleTo(duck:GetScale() * Config.Chase.Height / size.Y)
		local box, boxSize = duck:GetBoundingBox()
		duck:PivotTo(duck:GetPivot() + Vector3.new(0, boxSize.Y / 2, 0) - box.Position)
		DuckBuilder.mutate(duck, 1, tier, 0)
		local home = duck:GetPivot()
		local function glowPart(properties)
			properties.Anchored, properties.CanCollide, properties.CanTouch, properties.CastShadow = true, false, false, false
			return make("Part", properties, duck)
		end
		local hit = glowPart({ Name = "Hit", Shape = Enum.PartType.Ball, Size = Vector3.one * 7, Transparency = 1 })
		local beam = glowPart({ Name = "Beacon", Size = Vector3.new(1, 60, 1), Color = Config.Tutorial.Gold, Material = Enum.Material.Neon, Transparency = 0.65, CanQuery = false })
		make("ParticleEmitter", { Color = ColorSequence.new(Config.Tutorial.Gold), Rate = 25, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(0, 2), Size = NumberSequence.new(0.6, 0), LightEmission = 1 }, hit)
		local click = make("ClickDetector", { MaxActivationDistance = Config.Chase.TapRange }, hit)
		click.MouseClick:Connect(function()
			ui.actionRemote:FireServer("CatchDuck")
		end)
		duck.Parent = workspace
		local connection
		connection = RunService.RenderStepped:Connect(function()
			if not marker.Parent then
				connection:Disconnect()
				duck:Destroy()
				return
			end
			local from, to = marker:GetAttribute("From"), marker:GetAttribute("To")
			local alpha = math.clamp((workspace:GetServerTimeNow() - marker:GetAttribute("Start")) / marker:GetAttribute("Seconds"), 0, 1)
			local at = from:Lerp(to, alpha)
			local heading = to - from
			local turn = CFrame.Angles(0, if heading.Magnitude > 0.1 then yawOf(heading) else 0, 0)
			local hop = math.abs(math.sin(os.clock() * 9)) * 1.1
			-- the model faces -Z at yaw 0, like the follower ducks
			duck:PivotTo(CFrame.new(at + Vector3.new(0, hop, 0)) * turn * home)
			hit.Position = at + Vector3.new(0, 2, 0)
			beam.Position = at + Vector3.new(0, 34, 0)
		end)
	end
	world.ChildAdded:Connect(function(child)
		if child.Name == "GoldenChase" then
			chase(child)
		end
	end)
	if world:FindFirstChild("GoldenChase") then
		chase(world.GoldenChase)
	end

	-- ---------- crystals ----------
	world:WaitForChild("CrystalOrbs").ChildAdded:Connect(function(orb)
		task.defer(function()
			if orb:GetAttribute("Owner") ~= player.UserId then
				orb.LocalTransparencyModifier = 1 -- only its owner can see and collect it
			else
				fly(orb, orb:GetAttribute("From"))
			end
		end)
	end)
	ui.feedbackRemote.OnClientEvent:Connect(function(kind, number)
		if kind ~= "Crystal" then
			return
		end
		ui.play("Crystal")
		ui.float("CRYSTAL BURST!", Color3.fromRGB(150, 240, 255))
		for _, model in world.Crystals:GetChildren() do
			if model:GetAttribute("Node") == number then
				-- dim until it is ready for you again
				local function glow(transparency, lit)
					for _, part in model:GetChildren() do
						if part:IsA("BasePart") then
							part.LocalTransparencyModifier = transparency
							local light = part:FindFirstChildOfClass("PointLight")
							if light then
								light.Enabled = lit
							end
						end
					end
				end
				glow(0.7, false)
				bubble(model.PrimaryPart, "POP!", model.PrimaryPart.Color)
				task.delay(Config.Crystals.Cooldown, glow, 0, true)
			end
		end
	end)
end
