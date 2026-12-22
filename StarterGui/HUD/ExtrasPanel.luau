-- Banners, playtime Gifts, Rebirth and Merge windows, background music and mute.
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
	local notice -- the news pill, made below
	local function showBanner(text, color)
		bannerToken += 1
		local token = bannerToken
		notice.Visible = false -- the two share one spot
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

	-- ---------- glossy news pill: an icon, a headline and a line under it ----------
	local news = Config.Notice
	notice = plain("Frame", { Name = "Notice", AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Visible = false, ZIndex = 4 }, gui)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, notice)
	local noticeEdge = make("UIStroke", { Name = "Border", Thickness = 3 }, notice)
	local paint = make("UIGradient", { Rotation = 90 }, notice)
	local noticeScale = make("UIScale", {}, notice)
	local gloss = plain("Frame", { Position = UDim2.new(0, 18, 0, 4), Size = UDim2.new(1, -36, 0.34, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 8 }, notice)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, gloss)
	local medal = plain("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 5, 0.5, 0), Size = UDim2.fromOffset(news.Height - 10, news.Height - 10), BackgroundColor3 = Config.SignPill.Color, BorderSizePixel = 0, ZIndex = 9 }, notice)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, medal)
	local medalEdge = make("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1) }, medal)
	local medalIcon = Icons.holder(medal, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.78, 0.78), 10)
	local function noticeLine(y, height, size)
		local label = plain("TextLabel", { Position = UDim2.new(0, news.Height + 4, 0, y), Size = UDim2.new(1, -news.Height - 22, 0, height), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), ZIndex = 10 }, notice)
		make("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 9 }, label)
		make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(25, 20, 40) }, label)
		return label
	end
	local headline = noticeLine(6, 25, 23)
	local detail = noticeLine(31, 17, 15)
	local noticeToken = 0
	function ui.showNotice(icon, title, text, color)
		noticeToken += 1
		local token = noticeToken
		placeBanner()
		notice.Size = UDim2.fromOffset(math.min(news.Width, gui.AbsoluteSize.X * news.MaxScreen), news.Height)
		notice.Position = announceBanner.Position
		paint.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.15), color:Lerp(Color3.new(0, 0, 0), 0.55))
		noticeEdge.Color = color:Lerp(Color3.new(1, 1, 1), 0.45)
		medalEdge.Color = color
		Icons.draw(icon, medalIcon)
		headline.Text, detail.Text = title, text
		announceBanner.Visible = false
		notice.Visible = true
		noticeScale.Scale = 0.6
		game:GetService("TweenService"):Create(noticeScale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.delay(news.Seconds, function()
			if token == noticeToken then
				notice.Visible = false
			end
		end)
	end

	-- ---------- windows ----------
	local window = ui.window -- header bar, X and list, from UIKit
	local function toggle(button, frame)
		button.Activated:Connect(function()
			ui.pop(button)
			ui.toggle(frame)
		end)
	end

	-- ---------- gifts ----------
	local lastClaim -- the gift just asked for, so its pictures can be shown
	-- a centred "you won this" card over everything, with a burst of confetti
	local party = Config.Celebrate
	local partyCard
	function ui.celebrate(title, words, chips)
		if partyCard then
			partyCard:Destroy()
		end
		local size = gui.AbsoluteSize
		local card = plain("Frame", { Name = "Celebration", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromOffset(math.min(party.Width, size.X - 32), math.min(party.Height, size.Y - 32)), BackgroundColor3 = Config.SignPill.Color, BorderSizePixel = 0, ZIndex = 30 }, gui)
		partyCard = card
		make("UICorner", { CornerRadius = UDim.new(0, 18) }, card)
		make("UIStroke", { Name = "Border", Color = Config.Theme.Gold, Thickness = 4 }, card)
		local function line(y, height, most, color)
			local label = plain("TextLabel", { Position = UDim2.new(0, 12, 0, y), Size = UDim2.new(1, -24, 0, height), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, TextWrapped = true, TextColor3 = color, Text = "", ZIndex = 31 }, card)
			make("UITextSizeConstraint", { MaxTextSize = most, MinTextSize = 10 }, label)
			make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(20, 18, 35) }, label)
			return label
		end
		line(8, 30, 28, Config.Theme.Gold).Text = title
		if chips then
			ui.chips(card, chips, UDim2.new(0, 12, 0, 44), UDim2.new(1, -24, 1, -86))
		end
		local said = line(0, 30, 19, Color3.new(1, 1, 1))
		said.Text = words
		said.Position = UDim2.new(0, 12, 1, -38)
		if not chips then
			said.Position, said.Size = UDim2.new(0, 12, 0, 48), UDim2.new(1, -24, 1, -60)
		end
		local grow = make("UIScale", { Scale = 0.4 }, card)
		local tweens = game:GetService("TweenService")
		tweens:Create(grow, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local colors = { Config.Theme.Gold, Color3.fromRGB(80, 220, 255), Color3.fromRGB(255, 110, 190), Color3.fromRGB(110, 240, 130) }
		for i = 1, party.Confetti do
			local bit = plain("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = card.Position, Size = UDim2.fromOffset(9, 9), Rotation = math.random(0, 90), BackgroundColor3 = colors[i % #colors + 1], BorderSizePixel = 0, ZIndex = 32 }, gui)
			local angle = i / party.Confetti * math.pi * 2
			local far = math.random(110, 250)
			local tween = tweens:Create(bit, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Position = card.Position + UDim2.fromOffset(math.cos(angle) * far, math.sin(angle) * far * 0.7 + 40), Rotation = bit.Rotation + 220, BackgroundTransparency = 1 })
			tween.Completed:Connect(function()
				bit:Destroy()
			end)
			tween:Play()
		end
		task.delay(party.Seconds, function()
			if partyCard == card then
				partyCard = nil
				card:Destroy()
			end
		end)
	end

	local giftsWindow, giftsList = window("GiftsWindow", "PLAYTIME GIFTS")
	toggle(giftsButton, giftsWindow)
	local giftGrid = ui.grid(giftsList, 1, 2, 172)
	local tiles = {}
	for index, gift in Config.Gifts do
		local card = ui.card(giftGrid, index)
		ui.chips(card, Config.RewardChips(gift), UDim2.fromOffset(4, 6), UDim2.new(1, -8, 0, 82))
		local after = ui.label(card, UDim2.fromOffset(4, 92), UDim2.new(1, -8, 0, 16), 15)
		after.Text = "after " .. gift.Minutes .. " min"
		after.TextColor3 = Color3.fromRGB(255, 220, 110)
		local fill = ui.bar(card, UDim2.new(0, 10, 0, 113), UDim2.new(1, -20, 0, 10))
		local claim = ui.claimButton(card, UDim2.new(0, 8, 0, 128), UDim2.new(1, -16, 0, 36))
		claim.Activated:Connect(function()
			ui.pop(claim)
			lastClaim = index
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
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, rebirthList)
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
			line.label.Text = perk.Name .. "  " .. level .. "/" .. perk.MaxLevel .. "\n" .. perk.About
			line.buy.Text = if level >= perk.MaxLevel then "MAX" else perk.Cost .. (if perk.Cost == 1 then " token" else " tokens")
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
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, mergeList)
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
	-- invite friends, beside the speaker; turns green while the friend boost is on
	local invite = panel("TextButton", "InviteFriends", Config.Friends.Color, UDim2.fromOffset(Config.Friends.Width, Config.Menu.ToggleSize),
		UDim2.new(0.02, Config.Menu.ToggleSize + Config.Menu.Gap, 0.02, 0), gui)
	ui.style(invite, 20)
	invite.TextScaled = true
	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = 16
	textLimit.Parent = invite
	local player = game:GetService("Players").LocalPlayer
	local function refreshInvite()
		local boosted = player:GetAttribute("FriendBoost") == true
		invite.Text = if boosted then Config.Friends.ActiveLabel else Config.Friends.Label
		invite.BackgroundColor3 = if boosted then Config.Friends.ActiveColor else Config.Friends.Color
		ui.pop(invite)
	end
	player:GetAttributeChangedSignal("FriendBoost"):Connect(refreshInvite)
	refreshInvite()
	invite.Activated:Connect(function()
		ui.pop(invite)
		ui.play("Collect")
		task.spawn(function()
			local social = game:GetService("SocialService")
			local ok, can = pcall(social.CanSendGameInviteAsync, social, player)
			if ok and can then
				ok = pcall(social.PromptGameInvite, social, player)
			end
			if not (ok and can) then
				ui.showToast(Config.Friends.Unavailable, Color3.fromRGB(255, 130, 130))
			end
		end)
	end)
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
		if name == "GiftsClaimed" then
			refreshGifts()
		end
	end)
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
			showBanner(text .. " hatched " .. (Config.A(Config.DuckName(tier, mutation or 0)):gsub(" .+", string.upper)) .. " Duck!", if mutated then mutated.Color else Config.Tiers[tier].Color)
			ui.play("Announce")
		elseif kind == "MegaCoin" then
			local island = Config.Place(amount)
			ui.showNotice("Coins", "MEGA COIN SPAWNED!", "A giant coin landed on " .. island.Name, island.Color)
			ui.play("Announce")
		elseif kind == "Gift" then
			ui.play("Gift")
			ui.pop(giftsButton)
			ui.shake(giftsButton)
			ui.play("Unlock")
			local gift = lastClaim and Config.Gifts[lastClaim]
			ui.celebrate("🎁 GIFT CLAIMED!", "+" .. string.gsub(string.gsub(text, "^Gift: ", ""), "\n", ", "), gift and Config.RewardChips(gift))
		end
	end)
end
