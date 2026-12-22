-- Fusion Machine and Boost Totem windows, the buff badges, the combo badge and
-- the starter tutorial checklist. HUDClient calls this once.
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
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, fusionList)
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
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, totemList)
	local about = make("TextLabel", { Size = UDim2.new(1, -10, 0, 30), BackgroundTransparency = 1, LayoutOrder = 0, TextWrapped = true, TextScaled = false }, totemList)
	style(about, 17)
	local Icons = require(script.Parent:WaitForChild("Icons"))
	-- two picture cards, one per boost: icon, name, Gem cost and whether it runs
	local choices = make("Frame", { Name = "Choices", Size = UDim2.new(1, -10, 0, 162), BackgroundTransparency = 1, LayoutOrder = 1 }, totemList)
	local boostCards = {}
	for order, kind in { "Luck", "Coins" } do
		local boost = Config.Boost.Kinds[kind]
		local button = panel("TextButton", "Boost" .. kind, Config.Theme.Card, UDim2.new(0.5, -5, 1, 0), UDim2.new((order - 1) * 0.5, (order - 1) * 5, 0, 0), choices)
		button:FindFirstChildOfClass("UIPadding"):Destroy()
		button:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 14)
		button.Text = ""
		local rim = make("UIStroke", { Name = "Border", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 3, Color = boost.Color }, button)
		local icon = Icons.holder(button, UDim2.new(0.5, 0, 0, 39), UDim2.fromOffset(46, 46))
		Icons.draw(Config.BuffBar.Buffs[kind].Icon, icon)
		local name = text(button, UDim2.fromOffset(4, 66), UDim2.new(1, -8, 0, 22), boost.Color, 20)
		name.Text = boost.Name .. " · " .. Config.Boost.Seconds // 60 .. " MIN"
		local cost = plain("Frame", { Name = "Cost", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 94), Size = UDim2.fromOffset(78, 28), BackgroundColor3 = Color3.fromRGB(70, 45, 130), BorderSizePixel = 0 }, button)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, cost)
		local gem = Icons.holder(cost, UDim2.new(0, 20, 0.5, 0), UDim2.fromOffset(22, 22), 4)
		Icons.draw("Gem", gem)
		local price = text(cost, UDim2.fromOffset(36, 3), UDim2.new(1, -44, 1, -6), Color3.new(1, 1, 1), 18)
		price.Text = tostring(Config.Boost.Gems)
		local status = text(button, UDim2.new(0, 8, 1, -34), UDim2.new(1, -16, 0, 26), Color3.new(1, 1, 1), 15)
		status.BackgroundTransparency = 0
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, status)
		button.Activated:Connect(function()
			ui.pop(button)
			ui.actionRemote:FireServer("BuyBoost", kind)
		end)
		boostCards[kind] = { button = button, status = status, rim = rim }
	end
	local function refreshBoostCards()
		local gems = player:GetAttribute("Gems") or 0
		for kind, entry in boostCards do
			local left = math.ceil((ReplicatedStorage:GetAttribute("Boost" .. kind .. "EndsAt") or 0) - workspace:GetServerTimeNow())
			local enough = gems >= Config.Boost.Gems
			entry.status.Text = if left > 0 then string.format("ACTIVE %d:%02d", left // 60, left % 60) elseif enough then "TAP TO BOOST" else "NEED GEMS"
			entry.status.BackgroundColor3 = if left > 0 then Config.Popup.Owned elseif enough then Config.Theme.Emerald:Lerp(Config.Theme.Track, 0.35) else Config.Theme.Grey
			entry.rim.Transparency = if left > 0 or enough then 0 else 0.6
		end
	end
	local function totemButton(name, order, color)
		local button = panel("TextButton", name, color, UDim2.new(1, -10, 0, 48), UDim2.new(), totemList)
		button.LayoutOrder = order
		style(button, 21)
		return button
	end
	local robux = totemButton("BoostRobux", 3, Config.Theme.Gold)
	robux.Text = "2x Server Luck (" .. Config.Boost.Seconds // 60 .. " Min)  ·  R$ " .. Config.Shop.ServerLuck.Price
	robux.Activated:Connect(function()
		ui.pop(robux)
		ui.actionRemote:FireServer("ShopBuy", "ServerLuck")
	end)
	local function refreshTotem()
		local gems = player:GetAttribute("Gems") or 0
		about.Text = "Boost EVERYONE for " .. Config.Boost.Seconds // 60 .. " minutes. You have " .. gems .. " Gem(s)."
		refreshBoostCards()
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

	-- what the player should do right now; WorldFX points at "Plot" and "Sell"
	local function goal()
		local _, step = currentStep()
		if not step then
			return ""
		end
		if step.Key == "Collect" then
			return "Plot"
		elseif step.Key == "Explore" then
			return "Index"
		elseif step.Key == "Merge" and (player:GetAttribute("MergeTier") or 0) > 0 then
			return "Merge"
		end
		local island = Config.Islands[player:GetAttribute("BuyContext") or 0]
		local price = player:GetAttribute(if island then island.Key .. "EggCost" else "EggCost") or 0
		if (player:GetAttribute("Coins") or 0) >= price then
			return "BuyEgg"
		end
		return if (player:GetAttribute("Carried") or 0) >= Config.Tutorial.SellAt then "Sell" else "Plot"
	end

	local function stepButton(want)
		local _, step = currentStep()
		if not step then
			return nil
		end
		local broke = (step.Key == "Egg" or step.Key == "Merge") and (want == "Sell" or want == "Plot")
		guideHint.Text = if broke then (if want == "Sell" then Config.Tutorial.SellHint else Config.Tutorial.EarnHint) else step.Hint
		for _, other in gui:GetChildren() do
			if other.Name:match("Window$") and other.Visible then
				return nil
			end
		end
		local actions = gui:FindFirstChild("Actions")
		if want == "BuyEgg" or want == "Merge" then
			return actions[want]
		elseif want == "Index" then
			return gui:FindFirstChild("Index")
		end
		return nil
	end
	RunService.RenderStepped:Connect(function()
		local want = goal()
		if player:GetAttribute("TutorialGoal") ~= want then
			player:SetAttribute("TutorialGoal", want)
		end
		local target = stepButton(want)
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
	watchMenu(gui:WaitForChild("IndexWindow"))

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

	-- ---------- buff badges, top right ----------
	-- One square per boost: icon, how strong it is, and a bar draining as it
	-- runs out. Hover or tap for the details.
	local UserInputService = game:GetService("UserInputService")
	local look = Config.BuffBar
	local bar = plain("Frame", { Name = "BuffBar", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(0, look.Size), BackgroundTransparency = 1, ZIndex = 3 }, gui)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, look.Gap), SortOrder = Enum.SortOrder.LayoutOrder }, bar)
	local tip = plain("TextLabel", { Name = "BuffTip", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(look.TipWidth, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Config.GoldenBanner.Color, BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 14, TextWrapped = true, TextColor3 = Color3.new(1, 1, 1), Text = "", Visible = false, ZIndex = 30 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, tip)
	local tipEdge = make("UIStroke", { Name = "Border", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 2, Color = Config.Theme.Gold }, tip)
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, tip)

	local hovered, tapped, tappedUntil = nil, nil, 0
	local buffs = {}
	local function refreshTip()
		local key = hovered or (if os.clock() < tappedUntil then tapped else nil)
		local buff = key and buffs[key]
		tip.Visible = buff ~= nil and buff.button.Visible
		if tip.Visible then
			tip.Text = buff.about
			tipEdge.Color = look.Buffs[key].Color
		end
	end
	for key, info in look.Buffs do
		local button = plain("TextButton", { Name = "Buff" .. key, Size = UDim2.fromOffset(look.Size, look.Size), LayoutOrder = info.Order, BackgroundColor3 = Config.GoldenBanner.Color, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Visible = false, ZIndex = 3 }, bar)
		make("UICorner", { CornerRadius = UDim.new(0, 10) }, button)
		make("UIStroke", { Name = "Border", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 2, Color = info.Color }, button)
		local scale = make("UIScale", {}, button)
		local icon = Icons.holder(button, UDim2.fromScale(0.45, 0.42), UDim2.fromScale(0.66, 0.66), 4)
		Icons.draw(info.Icon, icon)
		local stack = plain("TextLabel", { Name = "Stack", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -1, 1, -7), Size = UDim2.fromOffset(24, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 6 }, button)
		make("UIStroke", { Thickness = 2, Color = Color3.new(0, 0, 0) }, stack)
		local track = plain("Frame", { Name = "Drain", Position = UDim2.new(0, 4, 1, -7), Size = UDim2.new(1, -8, 0, 4), BackgroundColor3 = Config.Theme.Track, BorderSizePixel = 0, ZIndex = 5 }, button)
		local fill = plain("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = info.Color, BorderSizePixel = 0, ZIndex = 5 }, track)
		buffs[key] = { button = button, scale = scale, stack = stack, fill = fill, peaks = {}, about = "" }
		button.MouseEnter:Connect(function()
			hovered = key
			refreshTip()
		end)
		button.MouseLeave:Connect(function()
			hovered = nil
			refreshTip()
		end)
		button.Activated:Connect(function()
			ui.pop(button)
			ui.play("Collect")
			if tapped == key and os.clock() < tappedUntil then
				tappedUntil, hovered = 0, nil
			else
				tapped, tappedUntil = key, os.clock() + look.TapSeconds
			end
			refreshTip()
		end)
	end

	-- top right, left of the hide arrow and clear of the PC player list, but
	-- never on top of the coin bar
	local function place()
		local width = gui.AbsoluteSize.X
		local right = width - look.Margin
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			right -= look.PlayerListSpace
		end
		local arrow = gui:FindFirstChild("HideActions")
		if arrow and arrow.AbsolutePosition.Y - gui.AbsolutePosition.Y < look.Top + look.Size then
			right = math.min(right, arrow.AbsolutePosition.X - gui.AbsolutePosition.X - look.Gap)
		end
		local coinBar = gui.TopBar
		local needed = coinBar.AbsolutePosition.X - gui.AbsolutePosition.X + coinBar.AbsoluteSize.X + look.Gap + 2 * look.Size + look.Gap
		right = math.min(math.max(right, needed), width - look.Margin)
		bar.Position = UDim2.fromOffset(right, look.Top)
		tip.Position = UDim2.fromOffset(right, look.Top + look.Size + look.Gap)
	end

	local function clock(seconds)
		seconds = math.ceil(seconds)
		return string.format("%d:%02d", seconds // 60, seconds % 60)
	end
	-- show one buff; `sources` are { who, seconds left } for the parts running
	local function show(key, multiplier, sources)
		local buff, info = buffs[key], look.Buffs[key]
		for _, who in { "Personal", "Server" } do
			local found = 0
			for _, source in sources do
				if source[1] == who then
					found = source[2]
				end
			end
			-- the fullest it has been is what the bar drains from
			if found <= 0 then
				buff.peaks[who] = nil
			elseif not buff.peaks[who] or found > buff.peaks[who] then
				buff.peaks[who] = found
			end
		end
		if #sources == 0 then
			buff.button.Visible = false
			return
		end
		-- luck: the time until the stack drops; coins don't stack, so the longest
		table.sort(sources, function(a, b)
			return if key == "Luck" then a[2] < b[2] else a[2] > b[2]
		end)
		local first = sources[1]
		local who = if #sources > 1 then "Server + Personal" else first[1]
		buff.about = who .. " " .. info.Name .. ": x" .. multiplier .. " — " .. clock(first[2]) .. " left"
		if key == "Luck" and #sources > 1 then
			buff.about ..= "\nthen x" .. Config.LuckFactor(true, false) .. " until " .. clock(sources[2][2])
		end
		buff.stack.Text = "x" .. multiplier
		buff.fill.Size = UDim2.fromScale(math.clamp(first[2] / buff.peaks[first[1]], 0, 1), 1)
		if not buff.button.Visible then
			buff.button.Visible = true
			buff.scale.Scale = 1.4
			TweenService:Create(buff.scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
	end

	local active = ""
	task.spawn(function()
		while true do
			local now = workspace:GetServerTimeNow()
			local states = ""
			for _, key in { "Luck", "Coins" } do
				local own = player:GetAttribute(if key == "Luck" then "LuckSeconds" else "CoinBoostSeconds") or 0
				local server = (ReplicatedStorage:GetAttribute("Boost" .. key .. "EndsAt") or 0) - now
				local sources = {}
				if own > 0 then
					table.insert(sources, { "Personal", own })
				end
				if server > 0 then
					table.insert(sources, { "Server", server })
				end
				local multiplier = if key == "Luck" then Config.LuckFactor(own > 0, server > 0) else Config.Boost.Multiplier
				show(key, multiplier, sources)
				if #sources > 0 then
					states ..= key .. multiplier
				end
			end
			if states ~= active then
				active = states
				-- every odds display listens for attribute changes
				player:SetAttribute("BoostTick", (player:GetAttribute("BoostTick") or 0) + 1)
			end
			place()
			refreshTip()
			if totemWindow.Visible then
				refreshBoostCards()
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
			ui.showToast("You fused " .. Config.A(message) .. " duck!", Config.Tutorial.Gold)
		elseif kind == "Boost" then
			local boost = Config.Boost.Kinds[extra]
			ui.play("Unlock")
			ui.showBanner(message .. " popped a SERVER " .. boost.Name .. " boost!", boost.Color)
			ui.setOpen(totemWindow, false)
		elseif kind == "Chase" then
			ui.play("Announce")
			ui.showNotice("Duck", "GOLDEN DUCK LOOSE!", "Catch it in the hub: tap it " .. Config.Chase.Hits .. " times", Config.Theme.Gold)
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
