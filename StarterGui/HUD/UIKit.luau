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
		padding.Parent = object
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
	local function refreshFollow()
		local on = player:GetAttribute("Follow") ~= false
		follow.BackgroundColor3 = if on then Color3.fromRGB(60, 190, 90) else Config.Theme.Grey
	end
	player:GetAttributeChangedSignal("Follow"):Connect(refreshFollow)
	refreshFollow()
	follow.Activated:Connect(function()
		ui.pop(follow)
		ui.play("Collect")
		ui.actionRemote:FireServer("Follow")
		ui.showToast(if player:GetAttribute("Follow") then "Duck stays home" else "Your best duck follows you!", Color3.fromRGB(255, 225, 90))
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

return function(ui)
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
	for name, icon in { Coins = "Coins", Collected = "Bag" } do
		local label = gui.TopBar[name]
		badge(label, icon, true)
		shadow(label)
	end
end
