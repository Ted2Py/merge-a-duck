-- Banners, Duck Index, playtime Gifts, background music and mute button.
-- HUDClient calls this once and passes its UI helpers in `ui`.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local player = Players.LocalPlayer
local Icons = require(script.Parent:WaitForChild("Icons"))

return function(ui)
	local gui, make, style, panel = ui.gui, ui.make, ui.style, ui.panel

	local function sideButton(name, text, color, y)
		local button = panel("TextButton", name, color, UDim2.fromScale(0.11, 0.1), UDim2.fromScale(0.02, y), gui)
		button.AnchorPoint = Vector2.new(0, 0.5)
		button.Text = text
		style(button, 24)
		make("UISizeConstraint", { MinSize = Vector2.new(76, 40), MaxSize = Vector2.new(150, 56) }, button)
		return button
	end
	local giftsButton = sideButton("Gifts", "GIFTS", Color3.fromRGB(240, 130, 40), 0.22)
	local indexButton = sideButton("Index", "INDEX", Color3.fromRGB(100, 110, 220), 0.64)

	-- red "something to claim" dot on a menu button
	local function addDot(button)
		local mark = make("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1.02, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromRGB(235, 40, 40), Visible = false, ZIndex = 2 }, button)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, mark)
		make("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1) }, mark)
		return mark
	end
	ui.dot = addDot
	local dot = addDot(giftsButton)

	-- ---------- banners ----------
	local function makeBanner(name, anchorY, y, width, height)
		local banner = panel("TextLabel", name, Config.Theme.Window, UDim2.fromScale(width, height), UDim2.fromScale(0.5, y), gui)
		banner.AnchorPoint = Vector2.new(0.5, anchorY)
		banner.Visible = false
		banner.ZIndex = 4
		style(banner, 30)
		make("UISizeConstraint", { MaxSize = Vector2.new(520, 64) }, banner)
		return banner
	end
	local announceBanner = makeBanner("AnnounceBanner", 0, 0.235, 0.44, 0.07)
	announceBanner:FindFirstChildOfClass("UISizeConstraint").MinSize = Vector2.new(240, 36)
	-- Golden Event: a small dark pill with a gold glow and a countdown bar
	local pill = Config.GoldenBanner
	local function plain(className, properties, parent)
		local object = make(className, properties, parent)
		object:SetAttribute("Plain", true) -- UIKit adds no border or shading
		return object
	end
	local goldenBanner = plain("Frame", { Name = "GoldenBanner", AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = pill.Color, BorderSizePixel = 0, Visible = false, ZIndex = 4 }, gui)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, goldenBanner)
	local glow = make("UIStroke", { Name = "Border", Color = pill.Trim, Thickness = 2.5 }, goldenBanner)
	game:GetService("TweenService"):Create(glow, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.55 }):Play()
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(165, 170, 190)) }, goldenBanner)
	local goldIcon = Icons.holder(goldenBanner, UDim2.new(0, 20, 0.5, -1), UDim2.fromOffset(24, 24), 5)
	Icons.draw("Coins", goldIcon)
	local function goldText(position, size, alignment, color)
		local label = plain("TextLabel", { Position = position, Size = size, BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = color, TextXAlignment = alignment, ZIndex = 5, Text = "" }, goldenBanner)
		make("UITextSizeConstraint", { MaxTextSize = 15, MinTextSize = 9 }, label)
		return label
	end
	local goldTitle = goldText(UDim2.new(0, 38, 0, 5), UDim2.new(1, -92, 1, -13), Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
	goldTitle.Text = string.format(pill.Text, Config.GoldenEvent.OrbMultiplier)
	local goldTime = goldText(UDim2.new(1, -52, 0, 5), UDim2.fromOffset(38, pill.Height - 13), Enum.TextXAlignment.Right, pill.Trim)
	local track = plain("Frame", { Name = "Countdown", Position = UDim2.new(0, 22, 1, -6), Size = UDim2.new(1, -44, 0, 3), BackgroundColor3 = Color3.fromRGB(51, 65, 85), BorderSizePixel = 0, ZIndex = 5 }, goldenBanner)
	local timeLeft = plain("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = pill.Trim, BorderSizePixel = 0, ZIndex = 5 }, track)

	-- the message banners stack under the coin bar: Travel button, Golden Event,
	-- announcement, toast
	local goldenOn, goldenSlot = false, 0
	local function placeBanner()
		local size = gui.AbsoluteSize
		local portrait = size.Y > size.X
		local bar = gui.TopBar
		local top = bar.AbsolutePosition.Y - gui.AbsolutePosition.Y + bar.AbsoluteSize.Y + 6
		local travel = gui:FindFirstChild("Travel")
		if travel and travel.Visible then
			top += Config.TravelMenu.Height + 4
		end
		goldenSlot = top
		goldenBanner.Size = UDim2.fromOffset(math.min(pill.Width, size.X - 24), pill.Height)
		if goldenOn then
			goldenBanner.Position = UDim2.new(0.5, 0, 0, goldenSlot)
			top += pill.Height + 4
		end
		for _, entry in ui.stack do
			entry.frame.Size = UDim2.fromOffset(math.min(entry.width, size.X - 24), entry.height)
			if entry.frame.Visible then
				entry.frame.Position = UDim2.new(0.5, 0, 0, top)
				top += entry.height + 4
			end
		end
		-- upright phones have no room beside the menus: messages go under QUACK!
		if portrait then
			top = math.floor(Config.Frenzy.Portrait * size.Y) + 6
		end
		announceBanner.Position = UDim2.new(0.5, 0, 0, top)
		announceBanner.Size = UDim2.fromScale(if portrait then 0.42 else 0.35, if portrait then 0.05 else 0.07)
		local under = top + math.max(36, announceBanner.Size.Y.Scale * size.Y) + 2
		gui.Toast.Position = UDim2.new(0.5, 0, 0, under)
		gui.Toast.Size = UDim2.fromScale(if portrait then 0.34 else 0.35, if portrait then 0.037 else 0.08)
	end
	-- after a turn of the phone the coin bar settles a moment later, so place again
	local function replace()
		task.defer(placeBanner)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(replace)
	gui.TopBar:GetPropertyChangedSignal("AbsoluteSize"):Connect(replace)
	gui.TopBar:GetPropertyChangedSignal("AbsolutePosition"):Connect(replace)
	task.defer(placeBanner)
	ui.placeBanner = placeBanner

	local slideToken = 0
	local function setGolden(on)
		if on == goldenOn then
			return
		end
		goldenOn = on
		slideToken += 1
		local token = slideToken
		local tweens = game:GetService("TweenService")
		placeBanner()
		local home = UDim2.new(0.5, 0, 0, goldenSlot)
		local above = home - UDim2.fromOffset(0, pill.Drop)
		if on then
			goldenBanner.Position = above
			goldenBanner.Visible = true
			local slide = tweens:Create(goldenBanner, TweenInfo.new(pill.Slide, Enum.EasingStyle.Back), { Position = home })
			-- the screen may have turned while it slid: settle in the current slot
			slide.Completed:Connect(function()
				if goldenOn then
					placeBanner()
				end
			end)
			slide:Play()
			ui.play("Announce")
		else
			tweens:Create(goldenBanner, TweenInfo.new(pill.Slide, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Position = above }):Play()
			task.delay(pill.Slide, function()
				if token == slideToken then
					goldenBanner.Visible = false
				end
			end)
		end
	end

	local bannerToken = 0
	local function showBanner(text, color)
		bannerToken += 1
		local token = bannerToken
		announceBanner.Text = text
		announceBanner.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.45)
		announceBanner.Visible = true
		ui.pop(announceBanner)
		ui.shake(announceBanner)
		task.delay(Config.Announce.Seconds, function()
			if token == bannerToken then
				announceBanner.Visible = false
			end
		end)
	end
	ui.showBanner = showBanner

	-- ---------- windows ----------
	local window = ui.window -- header bar, X and list, from UIKit
	local function toggle(button, frame)
		button.Activated:Connect(function()
			ui.pop(button)
			ui.toggle(frame)
		end)
	end

	-- ---------- duck index ----------
	local indexWindow, indexList = window("IndexWindow", "DUCK INDEX")
	toggle(indexButton, indexWindow)
	-- taller than the other windows, so a whole card fits under the progress bar
	indexWindow.Size = UDim2.fromScale(Config.Popup.Size.X, 0.96)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(126, 170), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, indexList)

	local percent = Config.Percent

	-- milestone progress above the cards
	local under = Config.Popup.HeaderHeight + 6
	indexList.Position = UDim2.fromOffset(0, under + 60)
	indexList.Size = UDim2.new(1, 0, 1, -(under + 60))
	local progress = make("Frame", { Name = "Milestones", Position = UDim2.fromOffset(4, under), Size = UDim2.new(1, -8, 0, 54), BackgroundColor3 = Config.Theme.Card, BorderSizePixel = 0 }, indexWindow)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, progress)
	ui.edge(progress, Config.Popup.Slate, 2.5)
	local progressText = make("TextLabel", { Position = UDim2.fromOffset(8, 3), Size = UDim2.new(1, -16, 0, 22), BackgroundTransparency = 1 }, progress)
	style(progressText, 19)
	local nextText = make("TextLabel", { Position = UDim2.fromOffset(8, 36), Size = UDim2.new(1, -16, 0, 16), BackgroundTransparency = 1 }, progress)
	style(nextText, 15)
	nextText.TextColor3 = Color3.fromRGB(255, 215, 90)
	local track = make("Frame", { Position = UDim2.new(0, 12, 0, 24), Size = UDim2.new(1, -30, 0, 11), BackgroundColor3 = Config.Theme.Track, BorderSizePixel = 0 }, progress)
	track:SetAttribute("Plain", true)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Config.Theme.Emerald, BorderSizePixel = 0 }, track)
	fill:SetAttribute("Plain", true)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	local last = Config.Milestones[#Config.Milestones].Count
	local marks = {}
	for i, step in Config.Milestones do
		local mark = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(step.Count / last, 0.5), Size = UDim2.fromOffset(16, 16), BorderSizePixel = 0 }, track)
		mark:SetAttribute("Plain", true)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, mark)
		make("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1) }, mark)
		marks[i] = mark
	end
	local function refreshProgress()
		local count = player:GetAttribute("DexCount") or 0
		local upcoming
		for i, step in Config.Milestones do
			marks[i].BackgroundColor3 = if count >= step.Count then Config.Theme.Gold else Config.Theme.Grey
			if not upcoming and count < step.Count then
				upcoming = step
			end
		end
		fill.Size = UDim2.fromScale(math.clamp(count / last, 0, 1), 1)
		progressText.Text = "Discovered " .. math.min(count, last) .. "/" .. last
		nextText.Text = if upcoming then "At " .. upcoming.Count .. ": " .. upcoming.Text else "All rewards unlocked!"
	end
	player:GetAttributeChangedSignal("DexCount"):Connect(refreshProgress)
	refreshProgress()
	ui.feedbackRemote.OnClientEvent:Connect(function(kind, amount, message)
		if kind == "Milestone" then
			ui.play("Unlock")
			ui.pop(indexButton)
			ui.shake(indexButton)
			ui.float(amount .. " DUCKS FOUND!", Color3.fromRGB(255, 220, 60))
			ui.showToast("Index reward: " .. message, Color3.fromRGB(255, 220, 90))
		end
	end)

	-- the same model (and accessories) as the duck on your plot, lit evenly and untinted
	local DuckBuilder = require(ReplicatedStorage:WaitForChild("DuckBuilder"))
	local function duckView(parent, tier, known)
		local view = make("ViewportFrame", { Name = "View", Size = UDim2.new(1, 0, 0, 92), BackgroundTransparency = 1, Ambient = Color3.fromRGB(190, 190, 200), LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.4, -0.7, 1), ZIndex = 2 }, parent)
		ReplicatedStorage:WaitForChild("Assets"):WaitForChild("BaseDuck")
		local model = DuckBuilder.create(tier)
		if known then
			DuckBuilder.decorate(model, tier, 0, true)
		else
			-- a plain black silhouette until you hatch one
			local mesh = model:FindFirstChildWhichIsA("MeshPart")
			mesh.TextureID = ""
			mesh.Color = Color3.new(0, 0, 0)
			view.Ambient, view.LightColor = Color3.new(0, 0, 0), Color3.new(0, 0, 0)
		end
		model.Parent = view
		local box, size = model:GetBoundingBox()
		local camera = make("Camera", { FieldOfView = 30 }, view)
		local distance = size.Magnitude / 2 / math.sin(math.rad(15)) * Config.IndexStyle.Zoom
		camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(0.55, 0.28, -1).Unit * distance, box.Position)
		view.CurrentCamera = camera
		return model, model:GetPivot()
	end

	local cards, shown = {}, {}
	for index, tier in Config.Tiers do
		local card = make("Frame", { Name = tier.Name, BackgroundColor3 = Color3.fromRGB(150, 160, 195), BorderSizePixel = 0, LayoutOrder = index }, indexList)
		make("UICorner", { CornerRadius = UDim.new(0, 10) }, card)
		local border = make("UIStroke", { Name = "Border", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 3 }, card)
		local glows = {}
		for _, ring in { { 90, 0.72 }, { 66, 0.55 } } do
			local glow = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 48), Size = UDim2.fromOffset(ring[1], ring[1]), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = ring[2], BorderSizePixel = 0 }, card)
			glow:SetAttribute("Plain", true) -- no border or shading from UIKit
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, glow)
			table.insert(glows, glow)
		end
		local sparkles = {}
		for _, spot in { { 0.14, 16, 18 }, { 0.86, 34, 14 }, { 0.16, 72, 12 }, { 0.84, 80, 18 } } do
			local sparkle = Icons.holder(card, UDim2.new(spot[1], 0, 0, spot[2]), UDim2.fromOffset(spot[3], spot[3]), 3)
			Icons.draw("Sparkle", sparkle)
			table.insert(sparkles, sparkle)
		end
		local name = make("TextLabel", { Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1 }, card)
		style(name, 20)
		local odds = make("TextLabel", { Position = UDim2.fromOffset(0, 118), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1 }, card)
		style(odds, 15)
		-- one badge per mutation, lit once you have owned that kind of this duck
		local badges = {}
		local count = #Config.Mutations
		for number, mutation in Config.Mutations do
			local badge = make("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, (number - (count + 1) / 2) * 30, 0, 141), Size = UDim2.fromOffset(25, 25), BorderSizePixel = 0, Text = mutation.Short }, card)
			badge:SetAttribute("Plain", true)
			make("UICorner", { CornerRadius = UDim.new(1, 0) }, badge)
			style(badge, 16)
			local rim = make("UIStroke", { Name = "Rim", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 2 }, badge)
			badges[number] = { label = badge, rim = rim }
		end
		cards[index] = { frame = card, name = name, odds = odds, border = border, glows = glows, sparkles = sparkles, badges = badges }
	end

	local function refreshIndex()
		local known = {}
		for _, value in string.split(player:GetAttribute("Discovered") or "", ",") do
			if tonumber(value) then
				known[tonumber(value)] = true
			end
		end
		local odds = Config.EggOdds(Config.IsLucky(player), nil, player:GetAttribute("Rebirths") or 0, player:GetAttribute("LuckBonus"))
		local found = string.split(player:GetAttribute("Mutations") or "", ",")
		for index, card in cards do
			for number, badge in card.badges do
				local owned = table.find(found, tostring(index + 10 * number)) ~= nil
				local mutation = Config.Mutations[number]
				badge.label.BackgroundColor3 = if owned then mutation.Color else Config.IndexStyle.Unknown
				badge.label.TextTransparency = if owned then 0 else 0.5
				badge.rim.Color = if owned then Color3.new(1, 1, 1) else mutation.Color
			end
			local has = known[index] == true
			if shown[index] ~= has then
				shown[index] = has
				local old = card.frame:FindFirstChild("View")
				if old then
					old:Destroy()
				end
				card.model, card.home = duckView(card.frame, index, has)
			end
			card.name.Text = if has then Config.Tiers[index].Name else "???"
			card.name.TextColor3 = Color3.new(1, 1, 1)
			local color = Config.IndexStyle.Cards[index]
			card.frame.BackgroundColor3 = if has then Config.IndexStyle.Card else Config.IndexStyle.Unknown
			card.border.Color = color
			for ring, glow in card.glows do
				glow.BackgroundColor3 = color
				glow.BackgroundTransparency = 0.72 + 0.14 * (2 - ring)
			end
			for _, sparkle in card.sparkles do
				sparkle.Visible = has
			end
			card.odds.Text = "Basic egg " .. percent(odds[index])
		end
	end

	-- discovered ducks sway and sparkle while the Index is open
	game:GetService("RunService").RenderStepped:Connect(function()
		if not indexWindow.Visible then
			return
		end
		local clock = os.clock() * Config.IndexStyle.SwingSpeed
		for index, card in cards do
			if shown[index] and card.model then
				local angle = math.rad(Config.IndexStyle.SwingDegrees) * math.sin(clock + index)
				card.model:PivotTo(CFrame.new(card.home.Position) * CFrame.Angles(0, angle, 0) * card.home.Rotation)
				for i, sparkle in card.sparkles do
					local fade = 0.5 + 0.5 * math.sin(clock * 2 + i * 1.7 + index)
					for _, ray in sparkle:GetChildren() do
						if ray:IsA("Frame") then
							ray.BackgroundTransparency = fade
						end
					end
				end
			end
		end
	end)

	-- ---------- gifts ----------
	local giftsWindow, giftsList = window("GiftsWindow", "PLAYTIME GIFTS")
	toggle(giftsButton, giftsWindow)
	local giftGrid = ui.grid(giftsList, 1, 2, 156)
	local tiles = {}
	for index, gift in Config.Gifts do
		local card = ui.card(giftGrid, index)
		local icon = Icons.holder(card, UDim2.new(0.5, 0, 0, 30), UDim2.fromOffset(44, 44))
		Icons.draw(if gift.Coins then "Coins" elseif gift.LuckSeconds then "Clover" else "Duck", icon)
		ui.label(card, UDim2.fromOffset(4, 54), UDim2.new(1, -8, 0, 22), 20).Text = if gift.Coins then gift.Coins .. " coins" elseif gift.LuckSeconds then "2x luck " .. gift.LuckSeconds // 60 .. " min" else Config.Tiers[gift.Tier].Name .. " duck"
		local after = ui.label(card, UDim2.fromOffset(4, 76), UDim2.new(1, -8, 0, 16), 15)
		after.Text = "after " .. gift.Minutes .. " min"
		after.TextColor3 = Color3.fromRGB(255, 220, 110)
		local fill = ui.bar(card, UDim2.new(0, 10, 0, 97), UDim2.new(1, -20, 0, 10))
		local claim = ui.claimButton(card, UDim2.new(0, 8, 0, 114), UDim2.new(1, -16, 0, 36))
		claim.Activated:Connect(function()
			ui.pop(claim)
			ui.actionRemote:FireServer("ClaimGift", index)
		end)
		tiles[index] = { claim = claim, fill = fill }
	end

	local function refreshGifts()
		local joined = player:GetAttribute("JoinedAt")
		local claimed = string.split(player:GetAttribute("GiftsClaimed") or "", ",")
		local ready = false
		for index, tile in tiles do
			local seconds = Config.Gifts[index].Minutes * 60
			local left = joined and math.ceil(seconds - (workspace:GetServerTimeNow() - joined)) or seconds
			local done = table.find(claimed, tostring(index)) ~= nil
			tile.fill.Size = UDim2.fromScale(if done then 1 else math.clamp(1 - left / seconds, 0, 1), 1)
			tile.fill.BackgroundColor3 = if done or left <= 0 then Config.Theme.Emerald else Config.Theme.Gold
			if done then
				ui.claimState(tile.claim, "claimed")
			elseif left <= 0 then
				ready = true
				ui.claimState(tile.claim, "ready")
			else
				ui.claimState(tile.claim, "waiting", string.format("%d:%02d", left // 60, left % 60))
			end
		end
		dot.Visible = ready
	end

	-- ---------- rebirth panel with perks ----------
	local rebirthWindow, rebirthList = window("RebirthWindow", "REBIRTH")
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, rebirthList)
	local function row(order, height)
		local frame = make("Frame", { Size = UDim2.new(1, -10, 0, height), BackgroundColor3 = Config.Theme.Card, BorderSizePixel = 0, LayoutOrder = order }, rebirthList)
		make("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
		return frame
	end
	local function rowText(parent, position, size, maxSize)
		local label = make("TextLabel", { Position = position, Size = size, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left }, parent)
		style(label, maxSize)
		return label
	end
	local function rowButton(parent, name, y)
		local button = panel("TextButton", name, Color3.fromRGB(170, 90, 230), UDim2.new(0.34, 0, 0, 44), UDim2.new(0.64, 0, 0, y), parent)
		style(button, 20)
		return button
	end
	local top = row(1, 62)
	local info = rowText(top, UDim2.fromOffset(10, 6), UDim2.new(0.62, -10, 1, -12), 20)
	local now = rowButton(top, "Now", 9)
	now.Activated:Connect(function()
		ui.pop(now)
		ui.actionRemote:FireServer("Rebirth")
	end)
	-- what the next rebirth gives: three rows, before > after
	local rewards = row(2, 120)
	local lines = {}
	for i, color in { Color3.fromRGB(255, 210, 70), Color3.fromRGB(120, 200, 255), Color3.fromRGB(205, 150, 255) } do
		local y = 8 + (i - 1) * 36
		local function cell(x, width, textColor, alignment)
			local label = rowText(rewards, UDim2.new(x, 0, 0, y), UDim2.new(width, 0, 0, 32), 21)
			label.TextColor3 = textColor
			label.TextXAlignment = alignment
			return label
		end
		lines[i] = {
			name = cell(0.04, 0.4, color, Enum.TextXAlignment.Left),
			before = cell(0.44, 0.2, Color3.fromRGB(170, 175, 195), Enum.TextXAlignment.Right),
			arrow = cell(0.66, 0.08, Color3.new(1, 1, 1), Enum.TextXAlignment.Center),
			after = cell(0.76, 0.2, Color3.fromRGB(130, 255, 150), Enum.TextXAlignment.Left),
		}
		lines[i].arrow.Text = "→"
	end
	local function showLine(i, name, before, after)
		local line = lines[i]
		line.name.Text, line.before.Text, line.after.Text = name, before or "", after
		-- an unlock has no "before": it gets the rest of the row
		line.before.Visible, line.arrow.Visible = before ~= nil, before ~= nil
		line.after.Position = UDim2.new(if before then 0.76 else 0.26, 0, 0, line.after.Position.Y.Offset)
		line.after.Size = UDim2.new(if before then 0.2 else 0.72, 0, 0, 32)
	end
	-- two tabs: the rebirth itself, and the permanent upgrades it pays for
	local rebirthRows = { top, rewards }
	local upgradeRows = {}
	local tabs = make("Frame", { Name = "Tabs", Size = UDim2.new(1, -10, 0, 34), BackgroundTransparency = 1, LayoutOrder = 0 }, rebirthList)
	local function tab(name, text, x)
		local button = panel("TextButton", name, Config.Theme.Grey, UDim2.new(0.5, -3, 1, 0), UDim2.new(x, if x > 0 then 3 else 0, 0, 0), tabs)
		button.Text = text
		style(button, 20)
		return button
	end
	local rebirthTab = tab("RebirthTab", "REBIRTH", 0)
	local upgradeTab = tab("UpgradeTab", "UPGRADES", 0.5)

	local gemInfoRow = row(3, 30)
	table.insert(rebirthRows, gemInfoRow)
	local gemInfo = rowText(gemInfoRow, UDim2.fromOffset(10, 3), UDim2.new(1, -20, 1, -6), 19)
	gemInfo.TextColor3 = Color3.fromRGB(110, 235, 255)

	local gemRow = row(10, 30)
	table.insert(upgradeRows, gemRow)
	local gems = rowText(gemRow, UDim2.fromOffset(10, 3), UDim2.new(1, -20, 1, -6), 20)
	gems.TextColor3 = Color3.fromRGB(110, 235, 255)
	local gemRows = {}
	for key, upgrade in Config.GemUpgrades do
		local frame = row(10 + upgrade.Order, 58)
		frame.Name = "Gem" .. key
		table.insert(upgradeRows, frame)
		local label = rowText(frame, UDim2.fromOffset(10, 6), UDim2.new(0.62, -10, 1, -12), 19)
		local buy = rowButton(frame, "Buy", 7)
		buy.Activated:Connect(function()
			ui.pop(buy)
			ui.actionRemote:FireServer("Upgrade", key)
		end)
		gemRows[key] = { label = label, buy = buy }
	end

	local tokensRow = row(20, 30)
	table.insert(upgradeRows, tokensRow)
	local tokens = rowText(tokensRow, UDim2.fromOffset(10, 3), UDim2.new(1, -20, 1, -6), 20)
	local perkRows = {}
	for key, perk in Config.Perks do
		local frame = row(20 + perk.Order, 58)
		table.insert(upgradeRows, frame)
		local label = rowText(frame, UDim2.fromOffset(10, 6), UDim2.new(0.62, -10, 1, -12), 19)
		local buy = rowButton(frame, "Buy", 7)
		buy.Activated:Connect(function()
			ui.pop(buy)
			ui.actionRemote:FireServer("Perk", key)
		end)
		perkRows[key] = { label = label, buy = buy }
	end

	local function showTab(upgrades)
		for _, frame in rebirthRows do
			frame.Visible = not upgrades
		end
		for _, frame in upgradeRows do
			frame.Visible = upgrades
		end
		rebirthTab.BackgroundColor3 = if upgrades then Config.Theme.Grey else Color3.fromRGB(170, 90, 230)
		upgradeTab.BackgroundColor3 = if upgrades then Color3.fromRGB(170, 90, 230) else Config.Theme.Grey
		rebirthList.CanvasPosition = Vector2.zero
	end
	rebirthTab.Activated:Connect(function()
		ui.pop(rebirthTab)
		ui.play("Collect")
		showTab(false)
	end)
	upgradeTab.Activated:Connect(function()
		ui.pop(upgradeTab)
		ui.play("Collect")
		showTab(true)
	end)
	showTab(false)

	local function refreshRebirth()
		local rebirths = player:GetAttribute("Rebirths") or 0
		info.Text = "Rebirth " .. (rebirths + 1) .. "\nCost: " .. ui.short(player:GetAttribute("RebirthCost") or 0)
		now.Text = "REBIRTH"
		now.BackgroundColor3 = if (player:GetAttribute("Coins") or 0) >= (player:GetAttribute("RebirthCost") or math.huge) then Config.Theme.Emerald else Config.Theme.Grey
		showLine(1, "COINS", "x" .. Config.RebirthMultiplier(rebirths), "x" .. Config.RebirthMultiplier(rebirths + 1))
		showLine(2, "DUCK SLOTS", tostring(Config.BaseSlots(rebirths)), tostring(Config.BaseSlots(rebirths + 1)))
		local unlock = Config.Unlocks.Names[rebirths + 1]
		if unlock then
			showLine(3, "NEW", nil, unlock)
		else
			local rate = Config.RebirthBonus.SpeedPerRebirth * 100
			showLine(3, "SPEED", "+" .. math.floor(rate * rebirths + 0.5) .. "%", "+" .. math.floor(rate * (rebirths + 1) + 0.5) .. "%")
		end
		gemInfo.Text = "Also earns " .. Config.GemReward(rebirths + 1) .. " Gem(s) for upgrades"

		local haveGems = player:GetAttribute("Gems") or 0
		gems.Text = "Gems: " .. haveGems
		for key, line in gemRows do
			local upgrade = Config.GemUpgrades[key]
			local level = player:GetAttribute("Up" .. key) or 0
			line.label.Text = upgrade.Name .. "  " .. level .. "/" .. upgrade.MaxLevel .. "\n" .. upgrade.About
			line.buy.Text = if level >= upgrade.MaxLevel then "MAX" else upgrade.Cost .. (if upgrade.Cost == 1 then " Gem" else " Gems")
			line.buy.BackgroundColor3 = if level < upgrade.MaxLevel and haveGems >= upgrade.Cost then Color3.fromRGB(40, 160, 210) else Config.Theme.Grey
		end

		local have = player:GetAttribute("Tokens") or 0
		tokens.Text = "Perk tokens: " .. have
		for key, line in perkRows do
			local perk = Config.Perks[key]
			local level = player:GetAttribute("Perk" .. key) or 0
			line.label.Text = perk.Name .. "  " .. level .. "/" .. perk.MaxLevel
			line.buy.Text = if level >= perk.MaxLevel then "MAX" else perk.Cost .. " token"
			line.buy.BackgroundColor3 = if level < perk.MaxLevel and have >= perk.Cost then Color3.fromRGB(170, 90, 230) else Config.Theme.Grey
		end
	end
	player.AttributeChanged:Connect(refreshRebirth)
	refreshRebirth()
	ui.openRebirth = function()
		ui.toggle(rebirthWindow)
	end
	ui.feedbackRemote.OnClientEvent:Connect(function(kind, _, message)
		if kind == "Perk" then
			ui.play("Purchase")
			ui.showToast(message, Color3.fromRGB(220, 150, 255))
		end
	end)

	-- ---------- merge panel ----------
	do
		local mergeWindow, mergeList = window("MergeWindow", "MERGE")
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, mergeList)
		local buttons = make("Frame", { Size = UDim2.new(1, -10, 0, 56), BackgroundTransparency = 1, LayoutOrder = 0 }, mergeList)
		local function action(name, text, x, remoteName)
			local button = panel("TextButton", name, Color3.fromRGB(255, 140, 30), UDim2.new(0.5, -4, 0, 50), UDim2.new(x, if x > 0 then 4 else 0, 0, 3), buttons)
			button.Text = text
			style(button, 24)
			button.Activated:Connect(function()
				ui.pop(button)
				ui.actionRemote:FireServer(remoteName)
				if remoteName == "MergeAll" then
					ui.setOpen(mergeWindow, false) -- show the new ducks
				end
			end)
			return button
		end
		local one = action("MergeOne", "MERGE", 0, "Merge")
		local all = action("MergeAll", "MERGE ALL", 0.5, "MergeAll")
		local lines = {}
		for index, tier in Config.Tiers do
			if index < #Config.Tiers then
				local line = make("TextLabel", { Size = UDim2.new(1, -10, 0, 30), BackgroundColor3 = Config.Theme.Card, BorderSizePixel = 0, LayoutOrder = index }, mergeList)
				make("UICorner", { CornerRadius = UDim.new(0, 8) }, line)
				style(line, 19)
				line.TextColor3 = tier.Color
				lines[index] = line
			end
		end
		make("TextLabel", { Size = UDim2.new(1, -10, 0, 22), BackgroundTransparency = 1, LayoutOrder = 20, Text = "The new duck keeps the best mutation used.", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.FredokaOne, TextScaled = true }, mergeList)
		local function refreshMerge()
			local counts = string.split(player:GetAttribute("DuckCounts") or "", ",")
			for index, line in lines do
				line.Text = Config.Tiers[index].Name .. "  " .. (tonumber(counts[index]) or 0) .. "/" .. Config.Merge.Required .. "  >  " .. Config.Tiers[index + 1].Name
			end
			local ready = (player:GetAttribute("MergeTier") or 0) > 0
			for _, button in { one, all } do
				button.BackgroundColor3 = if ready then Color3.fromRGB(255, 140, 30) else Config.Theme.Grey
			end
		end
		player.AttributeChanged:Connect(refreshMerge)
		refreshMerge()
		ui.openMerge = function()
			ui.toggle(mergeWindow)
		end
	end

	-- ---------- only one window at a time ----------
	local function watch(child)
		if child.Name:match("Window$") then
			child:GetPropertyChangedSignal("Visible"):Connect(function()
				if child.Visible then
					for _, other in gui:GetChildren() do
						if other ~= child and other.Name:match("Window$") then
							other.Visible = false
						end
					end
				end
			end)
		end
	end
	gui.ChildAdded:Connect(watch)
	for _, child in gui:GetChildren() do
		watch(child)
	end

	-- ---------- music ----------
	local output = make("AudioDeviceOutput", {}, SoundService)
	local music = make("AudioPlayer", { Name = "Music", Asset = "rbxassetid://" .. Config.Music.Id, Volume = Config.Music.Volume, Looping = true }, SoundService)
	make("Wire", { SourceInstance = music, TargetInstance = output }, music)
	music:Play()
	-- same compact slate button as the hide arrows
	local mute = panel("TextButton", "Mute", Config.Theme.Window, UDim2.fromOffset(Config.Menu.ToggleSize, Config.Menu.ToggleSize), UDim2.new(0.02, 0, 0.02, 0), gui)
	mute:FindFirstChildOfClass("UIPadding"):Destroy()
	mute:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 10)
	mute.Text = ""
	local speaker = Icons.holder(mute, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.8, 0.8))
	Icons.draw("SoundOn", speaker)
	local muted = false
	mute.Activated:Connect(function()
		ui.pop(mute)
		ui.play("Collect")
		muted = not muted
		ui.setMuted(muted)
		music.Volume = if muted then 0 else Config.Music.Volume
		if not muted then
			ui.play("Collect")
		end
		Icons.draw(if muted then "SoundOff" else "SoundOn", speaker)
	end)

	-- ---------- updates ----------
	player.AttributeChanged:Connect(function(name)
		if name == "Discovered" or name == "LuckSeconds" or name == "BoostTick" or name == "Mutations" or name == "Rebirths" or name == "LuckBonus" then
			refreshIndex()
		elseif name == "GiftsClaimed" then
			refreshGifts()
		end
	end)
	refreshIndex()
	task.spawn(function()
		while true do
			refreshGifts()
			local left = (ReplicatedStorage:GetAttribute("GoldenEndsAt") or 0) - workspace:GetServerTimeNow()
			setGolden(left > 0)
			if left > 0 then
				goldTime.Text = math.ceil(left) .. "s"
				timeLeft.Size = UDim2.fromScale(math.clamp(left / Config.GoldenEvent.Duration, 0, 1), 1)
			end
			task.wait(0.25)
		end
	end)

	ui.feedbackRemote.OnClientEvent:Connect(function(kind, amount, text, tier, _, _, mutation)
		if kind == "Announce" then
			local mutated = mutation and Config.Mutations[mutation]
			showBanner(text .. " hatched a " .. string.upper(Config.DuckName(tier, mutation or 0)) .. " Duck!", if mutated then mutated.Color else Config.Tiers[tier].Color)
			ui.play("Announce")
		elseif kind == "MegaCoin" then
			local island = Config.Place(amount)
			showBanner("💰 A Giant Mega Coin landed on " .. island.Name .. "!", Config.Theme.Gold)
			ui.play("Announce")
		elseif kind == "Gift" then
			ui.play("Gift")
			ui.pop(giftsButton)
			ui.shake(giftsButton)
			if amount > 0 then
				ui.float("+" .. amount .. " coins", Color3.fromRGB(255, 220, 60))
			end
			ui.showToast(text, Color3.fromRGB(255, 200, 120))
		end
	end)
end
