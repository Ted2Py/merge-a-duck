-- Stat card for one duck: hover it (mouse) or tap it (touch), on a plot or in
-- the Index. Gives the other panels ui.duckCard and ui.hideDuckCard.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local player = Players.LocalPlayer

return function(ui)
	local gui, make = ui.gui, ui.make
	local look = Config.DuckCard
	local function plain(className, properties, parent)
		local object = make(className, properties, parent)
		object:SetAttribute("Plain", true) -- UIKit adds no border or shading
		return object
	end

	local card = plain("Frame", { Name = "DuckCard", Size = UDim2.fromOffset(look.Size.X, look.Size.Y), BackgroundColor3 = Config.SignPill.Color, BorderSizePixel = 0, Visible = false, ZIndex = 150 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, card)
	local edge = make("UIStroke", { Name = "Border", Thickness = 2.5 }, card)
	local function line(y, height, size, color)
		return plain("TextLabel", { Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, height), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextSize = size, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = color, ZIndex = 151 }, card)
	end
	local title = line(6, 22, 19, Color3.new(1, 1, 1))
	local rarity = line(30, 17, 14, Color3.fromRGB(200, 205, 225))
	local income = line(49, 22, 18, Color3.fromRGB(255, 220, 80))
	local from = line(74, 16, 13, Color3.fromRGB(200, 205, 225))
	local finish = line(91, 16, 13, Color3.fromRGB(200, 205, 225))
	local wears = line(108, 16, 13, Color3.fromRGB(200, 205, 225))

	local token = 0
	function ui.hideDuckCard()
		token += 1
		card.Visible = false
	end

	-- code: the saved duck number; at: screen point; owner: whose ducks
	function ui.duckCard(code, at, owner, seconds)
		token += 1
		local mine = token
		local tier, origin, mutation = Config.DuckTier(code), Config.DuckOrigin(code), Config.DuckMutation(code)
		local info, island, mutated = Config.Tiers[tier], Config.Islands[origin], Config.Mutations[mutation]
		if not info then
			return
		end
		local color = if mutated then mutated.Color else info.Color
		title.Text = Config.DuckName(tier, mutation) .. " Duck"
		title.TextColor3 = color
		edge.Color = color
		rarity.Text = "Rarity: " .. info.Name
		-- what it earns, before passes and timed boosts
		local each = Config.BaseSellValue * info.Multiplier * (if island then island.CoinMultiplier else 1) * (if mutated then mutated.Multiplier else 1)
		local rate = each / info.DropInterval * Config.RebirthMultiplier(owner:GetAttribute("Rebirths") or 0) * (owner:GetAttribute("CoinBonus") or 1)
		income.Text = (if rate < 100 then string.format("%.1f", rate) else Config.Short(rate)) .. " coins / sec"
		from.Text = "From: " .. (if island then island.EggName .. "  (x" .. island.CoinMultiplier .. " coins)" else "Meadow Egg")
		finish.Text = "Finish: " .. (if mutated then mutated.Name .. "  (x" .. mutated.Multiplier .. " coins)" else "Normal")
		local items = table.clone(info.Accessories)
		for _, item in island and island.Accessories or {} do
			table.insert(items, item)
		end
		for i, item in items do
			items[i] = item:gsub("(%l)(%u)", "%1 %2")
		end
		wears.Text = "Traits: " .. (if #items > 0 then table.concat(items, ", ") else "none")

		-- beside the pointer, kept on screen
		local spot = at - gui.AbsolutePosition
		local x = spot.X + 24
		if x + look.Size.X > gui.AbsoluteSize.X - 6 then
			x = spot.X - look.Size.X - 24
		end
		local y = math.clamp(spot.Y - look.Size.Y / 2, 6, math.max(6, gui.AbsoluteSize.Y - look.Size.Y - 6))
		card.Position = UDim2.fromOffset(math.max(6, x), y)
		card.Visible = true
		if seconds then
			task.delay(seconds, function()
				if mine == token then
					card.Visible = false
				end
			end)
		end
	end

	-- ---------- ducks in the world ----------
	local world = workspace:WaitForChild("World")
	local function windowOpen()
		for _, child in gui:GetChildren() do
			if child.Name:match("Window$") and child.Visible then
				return true
			end
		end
		return false
	end
	local function ownerOfPlot(name)
		for _, someone in Players:GetPlayers() do
			if "Plot" .. tostring(someone:GetAttribute("PlotIndex")) == name then
				return someone
			end
		end
		return player
	end
	-- the duck drawn closest to a screen point
	local function duckAt(point)
		local camera = workspace.CurrentCamera
		local bestCode, bestOwner, closest = nil, nil, look.Pick
		local function try(model, owner)
			local code = model:GetAttribute("Duck")
			local mesh = code and model:FindFirstChildWhichIsA("MeshPart")
			if not mesh or (mesh.Position - camera.CFrame.Position).Magnitude > look.Reach then
				return
			end
			local screen, visible = camera:WorldToScreenPoint(mesh.Position)
			local gap = (Vector2.new(screen.X, screen.Y) - point).Magnitude
			if visible and gap < closest then
				bestCode, bestOwner, closest = code, owner(), gap
			end
		end
		for _, plot in world.Plots:GetChildren() do
			local folder = plot:FindFirstChild("Ducks")
			for _, model in folder and folder:GetChildren() or {} do
				try(model, function()
					return ownerOfPlot(plot.Name)
				end)
			end
		end
		for _, model in world.Followers:GetChildren() do
			try(model, function()
				return Players:GetPlayerByUserId(model:GetAttribute("Owner") or 0) or player
			end)
		end
		return bestCode, bestOwner
	end

	UserInputService.TouchTapInWorld:Connect(function(position, processed)
		if processed or windowOpen() then
			return
		end
		local code, owner = duckAt(position)
		if code then
			ui.duckCard(code, position, owner, look.TapSeconds)
		else
			ui.hideDuckCard()
		end
	end)

	task.spawn(function()
		local hovering = false
		while true do
			task.wait(look.CheckEvery)
			if UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse or windowOpen() then
				if hovering then
					hovering = false
					ui.hideDuckCard()
				end
				continue
			end
			local inset = GuiService:GetGuiInset()
			local point = UserInputService:GetMouseLocation() - inset
			local code, owner = duckAt(point)
			if code then
				hovering = true
				ui.duckCard(code, point, owner)
			elseif hovering then
				hovering = false
				ui.hideDuckCard()
			end
		end
	end)
end
