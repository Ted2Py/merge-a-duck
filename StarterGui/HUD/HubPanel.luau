-- Fusion Machine and Boost Totem windows, the server boost pill, the combo
-- badge and the starter tutorial checklist. HUDClient calls this once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local player = Players.LocalPlayer

return function(ui)
	local gui, make, style, panel = ui.gui, ui.make, ui.style, ui.panel
	local function plain(className, properties, parent)
		local object = make(className, properties, parent)
		object:SetAttribute("Plain", true) -- UIKit adds no border or shading
		return object
	end
	local function text(parent, position, size, color, maxSize)
		local label = plain("TextLabel", { Position = position, Size = size, BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = color, Text = "", ZIndex = 5 }, parent)
		make("UITextSizeConstraint", { MaxTextSize = maxSize, MinTextSize = 9 }, label)
		return label
	end

	-- ---------- fusion window ----------
	local fusionWindow, fusionList = ui.window("FusionWindow", "FUSION MACHINE")
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, fusionList)
	local intro = make("TextLabel", { Size = UDim2.new(1, -10, 0, 44), BackgroundTransparency = 1, LayoutOrder = 0, TextWrapped = true }, fusionList)
	style(intro, 17)
	local rows = {}
	for tier in Config.Tiers do
		for finish, mutation in Config.Mutations do
			local code = tier + 100 * (finish - 1)
			local row = make("Frame", { Name = "Recipe" .. code, Size = UDim2.new(1, -10, 0, 54), BackgroundColor3 = Config.Theme.Card, BorderSizePixel = 0, LayoutOrder = (finish - 1) * 10 + tier, Visible = false }, fusionList)
			make("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
			local label = make("TextLabel", { Position = UDim2.fromOffset(8, 4), Size = UDim2.new(0.66, -10, 1, -8), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left }, row)
			style(label, 17)
			label.TextColor3 = mutation.Color
			local button = panel("TextButton", "Fuse", Config.Theme.Grey, UDim2.new(0.32, 0, 0, 42), UDim2.new(0.66, 0, 0, 6), row)
			button.Text = "FUSE"
			style(button, 20)
			button.Activated:Connect(function()
				ui.pop(button)
				ui.actionRemote:FireServer("Fuse", code)
			end)
			rows[tier .. "." .. (finish - 1)] = { row = row, label = label, button = button, tier = tier, finish = finish }
		end
	end
	local function refreshFusion()
		local counts = {}
		for key, count in string.gmatch(player:GetAttribute("FusionCounts") or "", "([%d%.]+):(%d+)") do
			counts[key] = tonumber(count)
		end
		local need = Config.Fusion.Required
		local any = false
		for key, entry in rows do
			local have = counts[key] or 0
			entry.row.Visible = have > 0
			any = any or have > 0
			local from = Config.DuckName(entry.tier, entry.finish - 1)
			entry.label.Text = need .. " " .. from .. "  " .. math.min(have, need) .. "/" .. need .. "\n→ 1 " .. Config.DuckName(entry.tier, entry.finish)
			entry.button.BackgroundColor3 = if have >= need then Config.Theme.Emerald else Config.Theme.Grey
		end
		intro.Text = if any then need .. " ducks of one rarity and finish → 1 guaranteed upgrade" else "Hatch some ducks first!"
	end

	-- ---------- boost totem window ----------
	local totemWindow, totemList = ui.window("TotemWindow", "BOOST TOTEM")
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, totemList)
	local about = make("TextLabel", { Size = UDim2.new(1, -10, 0, 48), BackgroundTransparency = 1, LayoutOrder = 0, TextWrapped = true }, totemList)
	style(about, 17)
	local function totemButton(name, order, color)
		local button = panel("TextButton", name, color, UDim2.new(1, -10, 0, 48), UDim2.new(), totemList)
		button.LayoutOrder = order
		style(button, 21)
		return button
	end
	local gemButtons = {}
	for order, kind in { "Luck", "Coins" } do
		local button = totemButton("Boost" .. kind, order, Config.Theme.Grey)
		button.Activated:Connect(function()
			ui.pop(button)
			ui.actionRemote:FireServer("BuyBoost", kind)
		end)
		gemButtons[kind] = button
	end
	local robux = totemButton("BoostRobux", 3, Config.Theme.Gold)
	robux.Text = "R$ " .. Config.Shop.ServerLuck.Price .. "  ·  " .. Config.Boost.Kinds.Luck.Name .. " for all"
	robux.Activated:Connect(function()
		ui.pop(robux)
		ui.actionRemote:FireServer("ShopBuy", "ServerLuck")
	end)
	local function refreshTotem()
		local gems = player:GetAttribute("Gems") or 0
		about.Text = "Boost EVERYONE for " .. Config.Boost.Seconds // 60 .. " minutes. You have " .. gems .. " Gem(s)."
		for kind, button in gemButtons do
			button.Text = Config.Boost.Kinds[kind].Name .. "  ·  " .. Config.Boost.Gems .. " Gems"
			button.BackgroundColor3 = if gems >= Config.Boost.Gems then Config.Boost.Kinds[kind].Color:Lerp(Color3.new(0, 0, 0), 0.25) else Config.Theme.Grey
		end
		robux.Visible = player:GetAttribute("PaidRandomAllowed") == true
	end

	-- ---------- pills under the coin bar (ExtrasPanel stacks them) ----------
	local function pill(name, height, trim)
		local frame = plain("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Config.GoldenBanner.Color, BorderSizePixel = 0, Visible = false, ZIndex = 4 }, gui)
		make("UICorner", { CornerRadius = UDim.new(0, 14) }, frame)
		make("UIScale", {}, frame)
		local stroke = make("UIStroke", { Name = "Border", Color = trim, Thickness = 2 }, frame)
		table.insert(ui.stack, { frame = frame, height = height, width = Config.GoldenBanner.Width })
		return frame, stroke
	end
	local boostPill, boostStroke = pill("BoostPill", 30, Config.Boost.Kinds.Luck.Color)
	local boostText = text(boostPill, UDim2.fromOffset(10, 5), UDim2.new(1, -20, 1, -10), Color3.new(1, 1, 1), 15)

	local steps = Config.Tutorial.Steps
	local guide = pill("TutorialPill", 44, Config.Tutorial.Gold)
	local guideTitle = text(guide, UDim2.fromOffset(10, 3), UDim2.new(1, -20, 0, 18), Config.Tutorial.Gold, 15)
	local guideHint = text(guide, UDim2.fromOffset(10, 21), UDim2.new(1, -20, 0, 12), Color3.new(1, 1, 1), 12)
	local ticks = {}
	for i = 1, #steps do
		local tick = plain("Frame", { Position = UDim2.new((i - 1) / #steps, 14 - (i - 1) * 4, 1, -8), Size = UDim2.new(1 / #steps, -8, 0, 4), BorderSizePixel = 0, ZIndex = 5 }, guide)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, tick)
		ticks[i] = tick
	end

	-- a gold ring and arrow on the button the current step needs
	local ring = plain("Frame", { Name = "TutorialRing", BackgroundTransparency = 1, Visible = false, ZIndex = 4, Active = false }, gui)
	make("UICorner", { CornerRadius = UDim.new(0.25, 0) }, ring)
	local ringStroke = make("UIStroke", { Name = "Border", Color = Config.Tutorial.Gold, Thickness = 4 }, ring)
	TweenService:Create(ringStroke, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.65 }):Play()
	local arrow = plain("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(30, 26), BackgroundTransparency = 1, Text = "▼", ZIndex = 5 }, ring)
	style(arrow, 28)
	arrow.TextColor3 = Config.Tutorial.Gold

	local function currentStep()
		if not player:GetAttribute("Tutorial") then
			return nil
		end
		local done = string.split(player:GetAttribute("TutorialDone") or "", ",")
		for index, step in steps do
			if not table.find(done, step.Key) then
				return index, step
			end
		end
		return nil
	end
	local function refreshTutorial()
		local index, step = currentStep()
		local show = index ~= nil
		if show then
			local done = string.split(player:GetAttribute("TutorialDone") or "", ",")
			local count = 0
			for i, each in steps do
				local finished = table.find(done, each.Key) ~= nil
				count += if finished then 1 else 0
				ticks[i].BackgroundColor3 = if finished then Config.Theme.Emerald elseif i == index then Config.Tutorial.Gold else Color3.fromRGB(51, 65, 85)
			end
			guideTitle.Text = (count + 1) .. "/" .. #steps .. "  " .. step.Text
			guideHint.Text = step.Hint
		end
		if guide.Visible ~= show then
			guide.Visible = show
			ui.placeBanner()
		end
	end

	local function stepButton()
		local _, step = currentStep()
		if not step then
			return nil
		end
		for _, other in gui:GetChildren() do
			if other.Name:match("Window$") and other.Visible then
				return nil
			end
		end
		local actions = gui:FindFirstChild("Actions")
		if step.Key == "Egg" then
			return actions.BuyEgg
		elseif step.Key == "Merge" then
			return if (player:GetAttribute("MergeTier") or 0) > 0 then actions.Merge else actions.BuyEgg
		elseif step.Key == "Frenzy" then
			return gui:FindFirstChild("Quack")
		end
		return nil
	end
	RunService.RenderStepped:Connect(function()
		local target = stepButton()
		ring.Visible = target ~= nil and target.Visible
		if ring.Visible then
			local at = target.AbsolutePosition - gui.AbsolutePosition
			ring.Position = UDim2.fromOffset(at.X - 3, at.Y - 3)
			ring.Size = UDim2.fromOffset(target.AbsoluteSize.X + 6, target.AbsoluteSize.Y + 6)
			arrow.Position = UDim2.new(0.5, 0, 0, 8 + math.sin(os.clock() * 6) * 4)
		end
	end)

	-- looking at the Rebirth menu (or Travel) counts for the last step
	local function watchMenu(frame)
		frame:GetPropertyChangedSignal("Visible"):Connect(function()
			if frame.Visible and player:GetAttribute("Tutorial") then
				ui.actionRemote:FireServer("TutorialMenu")
			end
		end)
	end
	watchMenu(gui:WaitForChild("RebirthWindow"))

	-- ---------- combo badge, left of the QUACK! button ----------
	local badge = plain("TextLabel", { Name = "ComboBadge", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(58, 28), BackgroundColor3 = Config.GoldenBanner.Color, BorderSizePixel = 0, Font = Enum.Font.GothamBlack, TextSize = 16, TextColor3 = Config.Tutorial.Gold, Visible = false, Text = "" }, gui)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, badge)
	make("UIStroke", { Name = "Border", Color = Config.Tutorial.Gold, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, badge)
	local badgeScale = make("UIScale", {}, badge)
	local function placeBadge()
		local portrait = gui.AbsoluteSize.Y > gui.AbsoluteSize.X
		badge.Position = UDim2.new(0.5, -Config.Frenzy.ButtonSize.X / 2 - 8, if portrait then Config.Frenzy.Portrait else Config.Frenzy.Landscape, -8)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeBadge)
	placeBadge()
	local lastTenth = 10
	local function refreshCombo()
		local combo = player:GetAttribute("Combo") or 1
		badge.Visible = combo >= Config.Combo.Show - 0.001
		local tenth = math.floor(combo * 10 + 0.001)
		badge.Text = "x" .. string.format("%.1f", tenth / 10)
		if tenth > lastTenth then
			badgeScale.Scale = 1.35
			TweenService:Create(badgeScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			ui.play("Collect")
		end
		lastTenth = tenth
	end

	-- ---------- updates ----------
	player.AttributeChanged:Connect(function(name)
		if name == "FusionCounts" then
			refreshFusion()
		elseif name == "Gems" or name == "PaidRandomAllowed" then
			refreshTotem()
		elseif name == "Tutorial" or name == "TutorialDone" then
			refreshTutorial()
		elseif name == "Combo" then
			refreshCombo()
		end
	end)
	refreshFusion()
	refreshTotem()
	refreshTutorial()
	refreshCombo()

	local active = ""
	task.spawn(function()
		while true do
			local parts, now = {}, workspace:GetServerTimeNow()
			local states = ""
			for _, kind in { "Luck", "Coins" } do
				local left = (ReplicatedStorage:GetAttribute("Boost" .. kind .. "EndsAt") or 0) - now
				-- the starter pack's own coin boost shows here too
				local own = if kind == "Coins" then player:GetAttribute("CoinBoostSeconds") or 0 else 0
				left = math.max(left, own)
				if left > 0 then
					local seconds = math.ceil(left)
					table.insert(parts, Config.Boost.Kinds[kind].Name .. " " .. string.format("%d:%02d", seconds // 60, seconds % 60))
					states ..= kind
					boostStroke.Color = Config.Boost.Kinds[kind].Color
				end
			end
			boostText.Text = table.concat(parts, "  ·  ")
			if states ~= active then
				active = states
				boostPill.Visible = states ~= ""
				ui.placeBanner()
				-- every odds display listens for attribute changes
				player:SetAttribute("BoostTick", (player:GetAttribute("BoostTick") or 0) + 1)
			end
			task.wait(0.25)
		end
	end)

	ui.feedbackRemote.OnClientEvent:Connect(function(kind, amount, message, extra)
		if kind == "OpenFusion" then
			ui.play("Collect")
			ui.setOpen(fusionWindow, true)
		elseif kind == "OpenTotem" then
			ui.play("Collect")
			ui.setOpen(totemWindow, true)
		elseif kind == "Fused" then
			ui.play("Merge")
			ui.play("Reveal")
			ui.shake(fusionWindow)
			ui.float("FUSED!", Config.Tutorial.Gold)
			ui.showToast("You fused a " .. message .. " duck!", Config.Tutorial.Gold)
		elseif kind == "Boost" then
			local boost = Config.Boost.Kinds[extra]
			ui.play("Unlock")
			ui.showBanner(message .. " popped a SERVER " .. boost.Name .. " boost!", boost.Color)
			ui.setOpen(totemWindow, false)
		elseif kind == "Chase" then
			ui.play("Announce")
			ui.showBanner("✨ A Golden Duck is loose in the hub! Tap it " .. Config.Chase.Hits .. " times!", Config.Theme.Gold)
		elseif kind == "ChaseHit" then
			ui.play("Quack")
			ui.float("HIT " .. amount .. "/" .. Config.Chase.Hits, Config.Tutorial.Gold)
		elseif kind == "ChaseWon" then
			ui.play("Sell")
			ui.float("GOLDEN DUCK! +" .. amount .. " orbs", Config.Tutorial.Gold)
			if message == "gem" then
				ui.float("+1 GEM", Color3.fromRGB(110, 235, 255))
			end
		elseif kind == "ChaseOver" then
			ui.showToast(message .. " caught the Golden Duck!", Config.Tutorial.Gold)
		elseif kind == "TutorialStep" then
			ui.play("Gift")
			ui.pop(guide)
		elseif kind == "TutorialDone" then
			ui.play("Rebirth")
			ui.float("TUTORIAL COMPLETE!", Config.Tutorial.Gold)
			ui.showToast("Starter bonus: " .. message, Config.Tutorial.Gold)
		end
	end)
end
