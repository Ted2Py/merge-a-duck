-- One glossy cartoon look for every HUD button and panel. Only adds decoration:
-- positions and sizes are never changed. Settings are in GameConfig.UIStyle.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local look = Config.UIStyle
local Icons = require(script.Parent:WaitForChild("Icons"))

-- Swaps a button's centred text for an icon plus caption. The button's own Text
-- stays the source of truth (other scripts keep setting it); it is just hidden
-- and copied into the caption. The "Icon" attribute picks the drawing.
local function badge(object, iconName, side)
	local padding = object:FindFirstChildOfClass("UIPadding")
	if padding then
		padding:Destroy()
	end
	local outline = object:FindFirstChildOfClass("UIStroke")
	while outline and outline.Name == "Border" do
		outline = nil
	end
	for _, child in object:GetChildren() do
		if child:IsA("UIStroke") and child.Name ~= "Border" then
			child.Enabled = false
		end
	end
	object.TextTransparency = 1

	local icon = Icons.holder(object,
		if side then UDim2.fromScale(0.17, 0.5) else UDim2.fromScale(0.5, 0.36),
		if side then UDim2.fromScale(0.27, 0.68) else UDim2.fromScale(0.62, 0.52))
	object:SetAttribute("Icon", object:GetAttribute("Icon") or iconName)
	Icons.draw(object:GetAttribute("Icon"), icon)
	object:GetAttributeChangedSignal("Icon"):Connect(function()
		Icons.draw(object:GetAttribute("Icon"), icon)
	end)

	local caption = Instance.new("TextLabel")
	caption.Name = "Caption"
	caption.BackgroundTransparency = 1
	caption.Position = if side then UDim2.fromScale(0.32, 0.08) else UDim2.fromScale(0.03, 0.64)
	caption.Size = if side then UDim2.fromScale(0.65, 0.84) else UDim2.fromScale(0.94, 0.33)
	caption.ZIndex = object.ZIndex
	caption.Font = Enum.Font.FredokaOne
	caption.TextScaled = true
	caption.TextColor3 = Color3.new(1, 1, 1)
	caption.Text = object.Text
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = if side then 28 else 18
	limit.MinTextSize = 8
	limit.Parent = caption
	local stroke = Instance.new("UIStroke")
	stroke.Color = look.BorderColor
	stroke.Thickness = 2
	stroke.Parent = caption
	caption.Parent = object
	object:GetPropertyChangedSignal("Text"):Connect(function()
		caption.Text = object.Text
	end)
end

-- A dark copy behind a button. A sibling, because children always draw on top.
local function shadow(object)
	local back = Instance.new("Frame")
	back.Name = object.Name .. "Shadow"
	back:SetAttribute("Plain", true)
	back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.BackgroundTransparency = look.ShadowTransparency
	back.BorderSizePixel = 0
	back.ZIndex = object.ZIndex - 1
	local corner = object:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = back
	end
	local function follow()
		back.AnchorPoint = object.AnchorPoint
		back.Position = object.Position + UDim2.fromOffset(0, look.ShadowDrop)
		back.Size = object.Size
		back.Visible = object.Visible
	end
	for _, property in { "AnchorPoint", "Position", "Size", "Visible" } do
		object:GetPropertyChangedSignal(property):Connect(follow)
	end
	follow()
	back.Parent = object.Parent
end

-- A white band that sweeps across a button now and then
local function shine(object)
	local sheet = Instance.new("Frame")
	sheet.Name = "Shine"
	sheet:SetAttribute("Plain", true)
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.BackgroundColor3 = Color3.new(1, 1, 1)
	sheet.BorderSizePixel = 0
	sheet.ZIndex = object.ZIndex
	sheet.Visible = false
	local corner = object:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = sheet
	end
	local band = Instance.new("UIGradient")
	band.Rotation = 20
	band.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.38, 1),
		NumberSequenceKeypoint.new(0.5, 0.45),
		NumberSequenceKeypoint.new(0.62, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	band.Parent = sheet
	sheet.Parent = object
	task.spawn(function()
		while object.Parent do
			task.wait(look.ShineEvery)
			if object:GetAttribute("Shine") ~= false then
				band.Offset = Vector2.new(-1, 0)
				sheet.Visible = true
				local sweep = TweenService:Create(band, TweenInfo.new(look.ShineTime), { Offset = Vector2.new(1, 0) })
				sweep:Play()
				sweep.Completed:Wait()
				sheet.Visible = false
			end
		end
	end)
end

local function shaded(value)
	return Color3.new(value, value, value)
end

local function dress(object)
	if object:IsA("ScrollingFrame") then
		-- room for the borders so they aren't clipped at the edges
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 4)
		padding.PaddingTop = UDim.new(0, 4)
		padding.PaddingBottom = UDim.new(0, 4)
		padding.PaddingRight = UDim.new(0, 4)
		padding.Parent = object
		-- leave room for the scrollbar only while there is something to scroll
		local function gutter()
			local scrolls = object.AbsoluteCanvasSize.Y > object.AbsoluteWindowSize.Y + 1
			padding.PaddingRight = UDim.new(0, if scrolls then Config.Popup.ScrollGutter else 4)
		end
		object:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(gutter)
		object:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(gutter)
		gutter()
		return
	end
	if not object:IsA("GuiObject") or object.BackgroundTransparency >= 1 or object.Name == "Dot" or object:GetAttribute("Plain") then
		return
	end
	if not object:FindFirstChildOfClass("UICorner") then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = object
	end

	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90 -- top to bottom
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, shaded(1)),
		ColorSequenceKeypoint.new(0.5, shaded((1 + look.Shade) / 2 + 0.08)),
		ColorSequenceKeypoint.new(1, shaded(look.Shade)),
	})
	gradient.Parent = object

	-- slate cards and navy windows get a soft blue edge instead of the dark one
	local card = object.BackgroundColor3 == Config.Theme.Card or object.BackgroundColor3 == Config.Theme.Window
	if card and not object:FindFirstChild("Border") then
		local edge = Instance.new("UIStroke")
		edge.Name = "Border"
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Thickness = 2
		edge.Color = Config.Theme.CardEdge
		edge.Parent = object
	end
	if not object:FindFirstChild("Border") then
		local border = Instance.new("UIStroke")
		border.Name = "Border"
		border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		border.Thickness = look.BorderThickness
		border.Color = look.BorderColor
		border.Parent = object
	end

	-- squish while held down (the release pop is done by the button's own handler)
	if object:IsA("TextButton") then
		local scale = object:FindFirstChildOfClass("UIScale")
		if not scale then
			scale = Instance.new("UIScale")
			scale.Parent = object
		end
		local function to(value)
			TweenService:Create(scale, TweenInfo.new(0.08), { Scale = value }):Play()
		end
		object.MouseButton1Down:Connect(function()
			to(look.PressScale)
		end)
		object.MouseButton1Up:Connect(function()
			to(1)
		end)
		object.MouseLeave:Connect(function()
			to(1)
		end)
	end
end

-- Menu buttons in a two-column grid on the left; bigger action buttons in landscape
local function layout(gui)
	local menu = Config.Menu
	local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
	if width == 0 then
		return
	end
	local portrait = height > width
	local cell = math.floor(math.clamp(math.min(height * menu.CellOfHeight, width * menu.CellOfWidth), menu.MinCell, menu.MaxCell))
	local top = math.max(menu.MinTop, math.floor(height * (if portrait then menu.TopPortrait else menu.TopLandscape)))
	for index, name in menu.Order do
		local button = gui:FindFirstChild(name)
		if button then
			local column, row = (index - 1) % 2, (index - 1) // 2
			local limit = button:FindFirstChildOfClass("UISizeConstraint")
			if limit then
				limit:Destroy()
			end
			button.AnchorPoint = Vector2.zero
			button.Position = UDim2.fromOffset(menu.Left + column * (cell + menu.Gap), top + row * (cell + menu.Gap))
			button.Size = UDim2.fromOffset(cell, cell)
		end
	end
	local actions = gui.Actions
	actions.Size = UDim2.fromScale(actions.Size.X.Scale, if portrait then Config.ActionsHeight.Portrait else Config.ActionsHeight.Landscape)
	actions.Position = UDim2.fromScale(actions.Position.X.Scale, if portrait then Config.ActionsCentre.Portrait else Config.ActionsCentre.Landscape)
end

-- A small arrow beside each side bar hides it (for this visit) and brings it back
local function sideToggles(ui)
	local gui, menu = ui.gui, Config.Menu
	local actions = gui:WaitForChild("Actions")
	local hidden = { Menu = false, Actions = false }

	local function toggleButton(name)
		local button = ui.panel("TextButton", name, Config.Theme.Window, UDim2.fromOffset(menu.ToggleSize, menu.ToggleSize), UDim2.new(), gui)
		ui.style(button, 20)
		return button
	end
	local left = toggleButton("HideMenu")
	-- follow-duck on / off, tucked under the menu's arrow
	local follow = toggleButton("FollowDuck")
	follow.Text = ""
	local duck = Icons.holder(follow, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.3, 1.3))
	Icons.draw("Duck", duck)
	local player = game:GetService("Players").LocalPlayer
	local following
	local function refreshFollow()
		follow.BackgroundColor3 = if following.value() then Color3.fromRGB(60, 190, 90) else Config.Theme.Grey
	end
	following = ui.synced("Follow", true, function(on)
		ui.actionRemote:FireServer("Follow", on)
	end, refreshFollow)
	refreshFollow()
	follow.Activated:Connect(function()
		ui.pop(follow)
		ui.play("Collect")
		local on = not following.value()
		following.set(on)
		ui.showToast(if on then "Your best duck follows you!" else "Duck stays home", Color3.fromRGB(255, 225, 90))
	end)
	local right = toggleButton("HideActions")
	local dot = ui.dot(left) -- something to claim behind the hidden menu

	local function refreshDot()
		local waiting = false
		for _, name in menu.Order do
			local mark = gui:FindFirstChild(name) and gui[name]:FindFirstChild("Dot")
			waiting = waiting or (mark ~= nil and mark.Visible)
		end
		dot.Visible = hidden.Menu and waiting
	end

	local function place()
		local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
		local cellButton = gui:FindFirstChild(menu.Order[1])
		if width == 0 or not cellButton then
			return
		end
		local cell = cellButton.Size.X.Offset
		local top = cellButton.Position.Y.Offset
		left.Position = UDim2.fromOffset(if hidden.Menu then menu.Left else menu.Left + 2 * (cell + menu.Gap), top)
		left.Text = if hidden.Menu then "▶" else "◀"
		follow.Position = left.Position + UDim2.fromOffset(0, menu.ToggleSize + menu.Gap)
		for _, name in menu.Order do
			local button = gui:FindFirstChild(name)
			if button then
				button.Visible = not hidden.Menu
			end
		end

		-- level with the bottom of the Rebirth button, on the action column's inner side
		local limit = actions:FindFirstChildOfClass("UISizeConstraint")
		local w = math.clamp(actions.Size.X.Scale * width, limit.MinSize.X, limit.MaxSize.X)
		local h = math.clamp(actions.Size.Y.Scale * height, limit.MinSize.Y, limit.MaxSize.Y)
		local edge = actions.Position.X.Scale * width
		local x = if hidden.Actions then edge - menu.ToggleSize else edge - w - menu.Gap - menu.ToggleSize
		-- just above the action column, clear of the AUTO / HATCH buttons and the jump button
		x = edge - menu.ToggleSize
		right.Position = UDim2.fromOffset(x, actions.Position.Y.Scale * height - h / 2 - menu.ToggleSize - menu.Gap)
		right.Text = if hidden.Actions then "◀" else "▶"
		actions.Visible = not hidden.Actions
		refreshDot()
	end

	for key, button in { Menu = left, Actions = right } do
		button.Activated:Connect(function()
			hidden[key] = not hidden[key]
			ui.play("Collect")
			place()
			ui.pop(button)
		end)
	end
	for _, name in menu.Order do
		local mark = gui:FindFirstChild(name) and gui[name]:FindFirstChild("Dot")
		if mark then
			mark:GetPropertyChangedSignal("Visible"):Connect(refreshDot)
		end
	end
	return place
end

-- Slide and scale panels in and out over a dimmed 3D world
local function motion(ui)
	local gui, settings = ui.gui, Config.PanelMotion

	local shade = Instance.new("ScreenGui")
	shade.Name = "Backdrop"
	shade.ResetOnSpawn = false
	shade.ScreenInsets = Enum.ScreenInsets.None
	shade.DisplayOrder = gui.DisplayOrder - 1
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Parent = shade
	shade.Parent = gui.Parent

	local function refreshShade()
		local open = false
		for _, child in gui:GetChildren() do
			if child.Name:match("Window$") and child.Visible and not child:GetAttribute("Closing") then
				open = true
			end
		end
		TweenService:Create(dim, TweenInfo.new(settings.Open), { BackgroundTransparency = if open then settings.Backdrop else 1 }):Play()
	end

	local homes, tokens = {}, {}
	function ui.setOpen(frame, open)
		homes[frame] = homes[frame] or frame.Position
		tokens[frame] = (tokens[frame] or 0) + 1
		local token = tokens[frame]
		local scale = frame:FindFirstChildOfClass("UIScale")
		local low = homes[frame] + UDim2.fromScale(0, settings.Slide)
		if open then
			frame:SetAttribute("Closing", false)
			scale.Scale = settings.Scale
			frame.Position = low
			frame.Visible = true
			local info = TweenInfo.new(settings.Open, Enum.EasingStyle.Back)
			TweenService:Create(scale, info, { Scale = 1 }):Play()
			TweenService:Create(frame, info, { Position = homes[frame] }):Play()
		elseif frame.Visible then
			frame:SetAttribute("Closing", true)
			refreshShade()
			local info = TweenInfo.new(settings.Close, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(scale, info, { Scale = settings.Scale }):Play()
			TweenService:Create(frame, info, { Position = low }):Play()
			task.delay(settings.Close, function()
				if tokens[frame] == token then
					frame.Visible = false
					frame:SetAttribute("Closing", false)
					frame.Position = homes[frame]
					scale.Scale = 1
				end
			end)
		end
	end
	function ui.toggle(frame)
		ui.setOpen(frame, not frame.Visible or frame:GetAttribute("Closing") == true)
	end

	for _, child in gui:GetChildren() do
		if child.Name:match("Window$") then
			child:GetPropertyChangedSignal("Visible"):Connect(refreshShade)
		end
	end
end

-- Building blocks every popup window shares. Added before the panels build.
local function kit(ui)
	local make, style, panel, gui = ui.make, ui.style, ui.panel, ui.gui
	local popup = Config.Popup

	-- the outline named "Border" stops dress() adding its own
	local function edge(object, color, thickness)
		local line = object:FindFirstChild("Border") or Instance.new("UIStroke")
		line.Name = "Border"
		line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		line.Color = color
		line.Thickness = thickness
		line.Parent = object
		return line
	end
	ui.edge = edge

	function ui.card(parent, order, height)
		local card = make("Frame", { Size = UDim2.new(1, -10, 0, height or 0), BackgroundColor3 = Config.Theme.Card, BorderSizePixel = 0, LayoutOrder = order }, parent)
		make("UICorner", { CornerRadius = UDim.new(0, 12) }, card)
		edge(card, popup.Slate, 2.5)
		return card
	end

	-- white outlined text; centred unless an alignment is given
	function ui.label(parent, position, size, maxSize, alignment)
		local label = make("TextLabel", { Position = position, Size = size, BackgroundTransparency = 1, TextXAlignment = alignment or Enum.TextXAlignment.Center, Text = "" }, parent)
		style(label, maxSize)
		return label
	end

	-- a rounded progress bar; returns the fill
	function ui.bar(parent, position, size)
		local track = make("Frame", { Name = "Track", Position = position, Size = size, BackgroundColor3 = Config.Theme.Track, BorderSizePixel = 0 }, parent)
		track:SetAttribute("Plain", true)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
		edge(track, popup.Slate, 1.5)
		local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Config.Theme.Emerald, BorderSizePixel = 0 }, track)
		fill:SetAttribute("Plain", true)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
		return fill, track
	end

	function ui.claimButton(parent, position, size)
		local button = panel("TextButton", "Claim", Config.Theme.Grey, size, position, parent)
		style(button, 22)
		return button
	end

	-- the emerald circle with a white tick that marks anything already claimed
	function ui.tickBadge(parent, position, size)
		local badge = make("Frame", { Name = "Tick", AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(size, size), BackgroundColor3 = popup.Owned, BorderSizePixel = 0, ZIndex = 4 }, parent)
		badge:SetAttribute("Plain", true)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, badge)
		make("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1) }, badge)
		local mark = make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = math.floor(size * 0.68), TextColor3 = Color3.new(1, 1, 1), Text = "✓", ZIndex = 4 }, badge)
		mark:SetAttribute("Styled", true)
		return badge
	end

	-- state: "ready" (glowing emerald), "claimed" (green tick badge) or "waiting"
	local pulses = {}
	function ui.claimState(button, state, text)
		local line = edge(button, popup.Slate, 2.5)
		pulses[button] = pulses[button] or TweenService:Create(line, TweenInfo.new(popup.GlowSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.75 })
		if state == "ready" then
			button.Text = text or "CLAIM!"
			button.BackgroundColor3 = Config.Theme.Emerald
			line.Color, line.Thickness = popup.Glow, 3.5
			pulses[button]:Play()
		else
			pulses[button]:Cancel()
			line.Transparency = 0
			line.Color, line.Thickness = popup.Slate, 2.5
			button.Text = if state == "claimed" then "CLAIMED" else text
			button.BackgroundColor3 = if state == "claimed" then popup.Claimed else Config.Theme.Grey
		end
		button.TextTransparency = 0
		local badge = button:FindFirstChild("Tick")
		if state == "claimed" and not badge then
			badge = ui.tickBadge(button, UDim2.new(0, -12, 0.5, 0), 20)
		end
		if badge then
			badge.Visible = state == "claimed"
		end
		-- the word moves over so the badge never sits on it (the badge is placed
		-- inside that padding, at a negative offset)
		local padding = button:FindFirstChildOfClass("UIPadding")
		if padding then
			if not button:GetAttribute("PadLeft") then
				button:SetAttribute("PadLeft", padding.PaddingLeft)
			end
			padding.PaddingLeft = if state == "claimed" then UDim.new(0, 26) else button:GetAttribute("PadLeft")
		end
	end

	-- a scrolling area below `top` pixels
	function ui.scroller(parent, name, top)
		local list = make("ScrollingFrame", { Name = name, Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y }, parent)
		return list
	end

	-- a full-width block that holds equal cards in rows
	function ui.grid(parent, order, columns, height)
		local holder = make("Frame", { Name = "Grid", Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order }, parent)
		make("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 3) }, holder)
		make("UIGridLayout", { CellSize = UDim2.new(1 / columns, -6, 0, height), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, holder)
		return holder
	end

	-- a row of picture chips (GameConfig.RewardChips), centred and sharing the width
	local Icons = require(script.Parent:WaitForChild("Icons"))
	local DuckView = require(script.Parent:WaitForChild("DuckView"))
	function ui.chips(parent, list, position, size)
		local row = make("Frame", { Name = "Chips", Position = position, Size = size, BackgroundTransparency = 1 }, parent)
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, row)
		for order, entry in list do
			local chip = make("Frame", { Name = "Chip" .. order, Size = UDim2.new(1 / #list, -4, 1, 0), LayoutOrder = order, BackgroundColor3 = entry.Color:Lerp(Config.Theme.Track, 0.68), BorderSizePixel = 0 }, row)
			chip:SetAttribute("Plain", true)
			make("UISizeConstraint", { MaxSize = Vector2.new(88, 200) }, chip)
			make("UICorner", { CornerRadius = UDim.new(0, 8) }, chip)
			make("UIStroke", { Name = "Border", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 1.5, Color = entry.Color }, chip)
			if entry.Duck then
				local duck = table.clone(entry.Duck)
				duck.Size = UDim2.fromScale(1, 0.68)
				DuckView.create(chip, duck)
				if duck.Mutation and Config.Mutations[duck.Mutation].Rainbow then
					chip.BackgroundColor3 = Color3.new(1, 1, 1)
					local keys = {}
					for i = 0, 6 do
						keys[i + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 0.65, 0.55))
					end
					make("UIGradient", { Rotation = 35, Color = ColorSequence.new(keys) }, chip)
				end
			else
				local icon = Icons.holder(chip, UDim2.fromScale(0.5, 0.39), UDim2.fromScale(0.68, 0.5))
				Icons.draw(entry.Icon, icon)
			end
			local text = make("TextLabel", { Position = UDim2.new(0, 2, 0.68, 0), Size = UDim2.new(1, -4, 0.3, 0), BackgroundTransparency = 1 }, chip)
			style(text, 15)
			text.Text = entry.Text
		end
		return row
	end

	-- header bar with a big X, then a scrolling list
	function ui.window(name, title)
		local frame = panel("Frame", name, Config.Theme.Window, UDim2.fromScale(popup.Size.X, popup.Size.Y), UDim2.fromScale(0.5, 0.5), gui)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Visible = false
		frame.ZIndex = 6
		frame.UICorner.CornerRadius = UDim.new(0, 16)
		local padding = frame:FindFirstChildOfClass("UIPadding")
		padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
		padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
		edge(frame, popup.Slate, 3.5)
		make("UISizeConstraint", { MinSize = popup.Min, MaxSize = popup.Max }, frame)

		local header = make("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, popup.HeaderHeight), BackgroundColor3 = popup.Headers[name:gsub("Window$", "")] or Config.Theme.Card, BorderSizePixel = 0 }, frame)
		make("UICorner", { CornerRadius = UDim.new(0, 12) }, header)
		edge(header, popup.Slate, 2.5)
		local titleLabel = ui.label(header, UDim2.new(0, 48, 0, 5), UDim2.new(1, -96, 1, -10), 28)
		titleLabel.Text = title

		local close = panel("TextButton", "Close", Color3.fromRGB(230, 60, 70), UDim2.fromOffset(popup.HeaderHeight - 6, popup.HeaderHeight - 6), UDim2.new(1, -3, 0, 3), frame)
		close.AnchorPoint = Vector2.new(1, 0)
		close.Text = "X"
		style(close, 30)
		close.Activated:Connect(function()
			ui.play("Collect")
			ui.setOpen(frame, false)
		end)
		return frame, ui.scroller(frame, "List", popup.HeaderHeight + 6)
	end
end

local function apply(ui)
	local gui = ui.gui
	motion(ui)
	layout(gui)
	local placeToggles = sideToggles(ui)
	placeToggles()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layout(gui)
		placeToggles()
	end)
	for _, object in gui:GetDescendants() do
		dress(object)
	end
	gui.DescendantAdded:Connect(function(object)
		-- wait a frame so its properties are set
		task.defer(dress, object)
	end)

	for _, name in Config.Menu.Order do
		local button = gui:FindFirstChild(name)
		if button then
			badge(button, name)
			shadow(button)
		end
	end
	local actions = gui.Actions
	for name, icon in { BuyEgg = "Egg", Merge = "Merge", Rebirth = "Rebirth" } do
		local button = actions[name]
		badge(button, icon, true)
		shadow(button)
		shine(button)
	end
	for name, icon in { Coins = "Coins", Collected = "Bag", Gems = "Gem" } do
		local label = gui.TopBar[name]
		badge(label, icon, true)
		shadow(label)
	end
end

return { kit = kit, apply = apply }
