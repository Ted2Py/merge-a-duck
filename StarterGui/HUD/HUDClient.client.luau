-- Mobile-first HUD plus all player feedback (sound, pop/shake, floating numbers).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local actionRemote = remotes:WaitForChild("Action")
local feedbackRemote = remotes:WaitForChild("Feedback")

local player = Players.LocalPlayer
local gui = script.Parent

-- On touch screens the default player list covers the top bar, so hide it there
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local function updatePlayerList()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not touch)
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updatePlayerList)
updatePlayerList()

-- Audio (new audio API: AudioPlayer -> Wire -> AudioDeviceOutput)
local output = Instance.new("AudioDeviceOutput")
output.Parent = SoundService
local sounds = {}
for name, info in Config.Sounds do
	local audio = Instance.new("AudioPlayer")
	audio.Name = "HUD_" .. name
	audio.Asset = "rbxassetid://" .. info.Id
	audio.Volume = info.Volume
	audio.PlaybackSpeed = info.Speed
	audio.Parent = SoundService
	local wire = Instance.new("Wire")
	wire.SourceInstance = audio
	wire.TargetInstance = output
	wire.Parent = audio
	sounds[name] = audio
end
-- spam-proof sounds take turns over a few copies, so none cuts another off
local pools = {}
for name, size in Config.SoundPool do
	pools[name] = { sounds[name], next = 1 }
	for _ = 2, size do
		local copy = sounds[name]:Clone() -- the Wire comes with it
		copy:FindFirstChildOfClass("Wire").SourceInstance = copy
		copy.Parent = SoundService
		table.insert(pools[name], copy)
	end
end
local muted = false -- the speaker button silences everything
local function play(name)
	local audio = sounds[name]
	if muted or Config.Sounds[name].Id == 0 then
		return
	end
	local pool = pools[name]
	if pool then
		audio = pool[pool.next]
		pool.next = pool.next % #pool + 1
	end
	audio.TimePosition = 0
	audio:Play()
end
-- orbs picked up in quick succession climb in pitch
local streak, lastOrb = 0, 0
local function orbSound()
	local pitch = Config.OrbPitch
	streak = if os.clock() - lastOrb <= pitch.Reset then streak + 1 else 0
	lastOrb = os.clock()
	sounds.Collect.PlaybackSpeed = Config.Sounds.Collect.Speed + math.min(pitch.Max, streak * pitch.Step)
	play("Collect")
end

local function make(className, properties, parent)
	local instance = Instance.new(className)
	for key, value in properties do
		instance[key] = value
	end
	instance.Parent = parent
	return instance
end

local function style(object, maxTextSize)
	object.Font = Enum.Font.FredokaOne
	object.TextScaled = true
	object.TextColor3 = Color3.new(1, 1, 1)
	make("UITextSizeConstraint", { MaxTextSize = maxTextSize, MinTextSize = 10 }, object)
	make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(30, 30, 45) }, object)
end

local function panel(className, name, color, size, position, parent)
	local object = make(className, {
		Name = name,
		Size = size,
		Position = position,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0.25, 0) }, object)
	make("UIPadding", {
		PaddingLeft = UDim.new(0.05, 0),
		PaddingRight = UDim.new(0.05, 0),
		PaddingTop = UDim.new(0.08, 0),
		PaddingBottom = UDim.new(0.08, 0),
	}, object)
	make("UIScale", {}, object)
	return object
end

-- Top centre: coins and collected count
local top = make("Frame", {
	Name = "TopBar",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.02),
	Size = UDim2.fromScale(0.5, 0.09),
	BackgroundTransparency = 1,
}, gui)
make("UISizeConstraint", { MinSize = Vector2.new(320, 36), MaxSize = Vector2.new(640, 70) }, top)

local coins = panel("TextLabel", "Coins", Color3.fromRGB(240, 170, 30), UDim2.fromScale(0.4, 1), UDim2.fromScale(0, 0), top)
style(coins, 34)
local carried = panel("TextLabel", "Collected", Color3.fromRGB(70, 140, 230), UDim2.fromScale(0.34, 1), UDim2.fromScale(0.42, 0), top)
style(carried, 30)
local gemCount = panel("TextLabel", "Gems", Color3.fromRGB(125, 90, 215), UDim2.fromScale(0.22, 1), UDim2.fromScale(0.78, 0), top)
style(gemCount, 30)

-- Right side, above the mobile jump button: egg and rebirth
local actions = make("Frame", {
	Name = "Actions",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.fromScale(0.98, 0.42),
	Size = UDim2.fromScale(0.2, 0.42),
	BackgroundTransparency = 1,
}, gui)
make("UISizeConstraint", { MinSize = Vector2.new(120, 150), MaxSize = Vector2.new(260, 270) }, actions)

local eggButton = panel("TextButton", "BuyEgg", Color3.fromRGB(70, 200, 90), UDim2.fromScale(1, 0.31), UDim2.fromScale(0, 0), actions)
style(eggButton, 28)
local rebirthButton = panel("TextButton", "Rebirth", Color3.fromRGB(170, 90, 230), UDim2.fromScale(1, 0.31), UDim2.fromScale(0, 0.69), actions)
style(rebirthButton, 26)
local mergeButton = panel("TextButton", "Merge", Config.Theme.Grey, UDim2.fromScale(1, 0.31), UDim2.fromScale(0, 0.345), actions)
style(mergeButton, 26)
-- the merge button's border doubles as its "ready" glow
local mergeGlow = make("UIStroke", {
	Name = "Border",
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Color = Config.UIStyle.BorderColor,
	Thickness = Config.UIStyle.BorderThickness,
}, mergeButton)
local mergePulse = TweenService:Create(mergeGlow, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.7 })

-- Left side, clear of the thumbstick: promo codes
local codesButton = panel("TextButton", "Codes", Color3.fromRGB(40, 170, 200), UDim2.fromScale(0.11, 0.1), UDim2.fromScale(0.02, 0.36), gui)
codesButton.AnchorPoint = Vector2.new(0, 0.5)
codesButton.Text = "CODES"
style(codesButton, 24)
make("UISizeConstraint", { MinSize = Vector2.new(76, 40), MaxSize = Vector2.new(150, 56) }, codesButton)

-- one centred column in pixels; the window grows by one row when a result shows
local CODE = { Pad = 14, Gap = 10, Title = 32, Row = 44, Status = 28 }
local boxTop = CODE.Pad + CODE.Title + CODE.Gap
local redeemTop = boxTop + CODE.Row + CODE.Gap
local statusTop = redeemTop + CODE.Row + CODE.Gap
local shortHeight = redeemTop + CODE.Row + CODE.Pad
local tallHeight = statusTop + CODE.Status + CODE.Pad

local codesWindow = panel("Frame", "CodesWindow", Config.Theme.Window, UDim2.new(0.46, 0, 0, shortHeight), UDim2.fromScale(0.5, 0.45), gui)
codesWindow.AnchorPoint = Vector2.new(0.5, 0.5)
codesWindow.Visible = false
codesWindow.ZIndex = 5
codesWindow.UICorner.CornerRadius = UDim.new(0, 16)
codesWindow:FindFirstChildOfClass("UIPadding"):Destroy()
make("UISizeConstraint", { MinSize = Vector2.new(260, shortHeight), MaxSize = Vector2.new(380, tallHeight) }, codesWindow)
local function column(object, top)
	object.AnchorPoint = Vector2.new(0.5, 0)
	object.Position = UDim2.new(0.5, 0, 0, top)
end
local codesTitle = make("TextLabel", { Size = UDim2.new(1, -96, 0, CODE.Title), BackgroundTransparency = 1, Text = "ENTER CODE" }, codesWindow)
column(codesTitle, CODE.Pad)
style(codesTitle, 28)
local closeButton = panel("TextButton", "Close", Color3.fromRGB(220, 80, 80), UDim2.fromOffset(CODE.Title, CODE.Title), UDim2.new(1, -CODE.Pad, 0, CODE.Pad), codesWindow)
closeButton.AnchorPoint = Vector2.new(1, 0)
closeButton.Text = "X"
style(closeButton, 22)
local codeBox = panel("TextBox", "CodeBox", Color3.fromRGB(25, 28, 45), UDim2.new(1, -CODE.Pad * 2, 0, CODE.Row), UDim2.new(), codesWindow)
column(codeBox, boxTop)
codeBox.Text = ""
codeBox.PlaceholderText = "Type code here"
codeBox.ClearTextOnFocus = false
style(codeBox, 26)
local redeemButton = panel("TextButton", "Redeem", Color3.fromRGB(70, 200, 90), UDim2.new(1, -CODE.Pad * 2, 0, CODE.Row), UDim2.new(), codesWindow)
column(redeemButton, redeemTop)
redeemButton.Text = "REDEEM"
style(redeemButton, 26)
-- the result of a code, inside the popup so nothing can cover it
local codeStatus = make("TextLabel", { Name = "Status", Size = UDim2.new(1, -CODE.Pad * 2, 0, CODE.Status), BorderSizePixel = 0, ZIndex = 6, Visible = false }, codesWindow)
column(codeStatus, statusTop)
codeStatus:GetPropertyChangedSignal("Visible"):Connect(function()
	codesWindow.Size = UDim2.new(0.46, 0, 0, if codeStatus.Visible then tallHeight else shortHeight)
end)
codeStatus:SetAttribute("Plain", true)
make("UICorner", { CornerRadius = UDim.new(0.3, 0) }, codeStatus)
style(codeStatus, 18)
local function showCodeStatus(text, good)
	codeStatus.Text = text
	codeStatus.BackgroundColor3 = if good then Color3.fromRGB(22, 163, 74) else Color3.fromRGB(200, 36, 36)
	codeStatus.Visible = true
end
codeBox.Focused:Connect(function()
	codeStatus.Visible = false
end)

local toast = make("TextLabel", {
	Name = "Toast",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.15),
	Size = UDim2.fromScale(0.6, 0.08),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 200, -- above every window
}, gui)
style(toast, 36)
make("UIScale", {}, toast)

-- Feedback helpers
local function pop(object)
	local scale = object:FindFirstChildOfClass("UIScale")
	scale.Scale = 1.18
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function shake(object)
	object.Rotation = -7
	local tween = TweenService:Create(object, TweenInfo.new(0.06, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 4, true), { Rotation = 7 })
	tween.Completed:Connect(function()
		object.Rotation = 0
	end)
	tween:Play()
end

local function float(text, color)
	local label = make("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.4 + math.random() * 0.2, 0.58),
		Size = UDim2.fromScale(0.3, 0.08),
		BackgroundTransparency = 1,
		Text = text,
	}, gui)
	style(label, 40)
	label.TextColor3 = color
	local tween = TweenService:Create(label, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = label.Position - UDim2.fromScale(0, 0.2),
		TextTransparency = 1,
	})
	tween.Completed:Connect(function()
		label:Destroy()
	end)
	tween:Play()
end

local toastToken = 0
local function showToast(text, color, seconds)
	toastToken += 1
	local token = toastToken
	toast.Text = text
	toast.TextColor3 = color
	toast.Visible = true
	task.delay(seconds or 2, function()
		if token == toastToken then
			toast.Visible = false
		end
	end)
end

local short = Config.Short

-- State
local ui -- filled in below, shared with the panel modules
local function openRebirth()
	ui.openRebirth()
end

local function refresh()
	local rebirths = player:GetAttribute("Rebirths") or 0
	local amount = player:GetAttribute("Carried") or 0
	coins.Text = short(player:GetAttribute("Coins") or 0)
	gemCount.Text = short(player:GetAttribute("Gems") or 0)
	carried.Text = amount .. "/" .. (player:GetAttribute("BagSize") or Config.Orbs.MaxCarried)
	local mergeTier = player:GetAttribute("MergeTier") or 0
	local ready = mergeTier > 0
	mergeButton.Text = if ready then "MERGE\n3 " .. Config.Tiers[mergeTier].Name else "MERGE\nneed " .. Config.Merge.Required
	mergeButton.BackgroundColor3 = if ready then Color3.fromRGB(255, 140, 30) else Config.Theme.Grey
	mergeGlow.Color = if ready then Color3.fromRGB(255, 255, 160) else Config.UIStyle.BorderColor
	mergeButton:SetAttribute("Shine", ready)
	if ready then
		mergePulse:Play()
	else
		mergePulse:Cancel()
		mergeGlow.Transparency = 0
	end
	-- which egg the button sells right now (0 = the starter egg)
	local island = Config.Islands[player:GetAttribute("BuyContext") or 0]
	local price = player:GetAttribute(if island then island.Key .. "EggCost" else "EggCost") or 0
	eggButton.Text = (if island then string.upper(island.Name:match("^%S+")) .. " EGG" else "BUY EGG") .. "\n" .. short(price)
	eggButton:SetAttribute("Icon", if island then "Egg" .. island.Key else "Egg")
	rebirthButton.Text = "REBIRTH x" .. Config.RebirthMultiplier(rebirths + 1) .. "\n" .. short(player:GetAttribute("RebirthCost") or 0)
end
player.AttributeChanged:Connect(refresh)
refresh()

eggButton.Activated:Connect(function()
	pop(eggButton)
	actionRemote:FireServer("BuyEgg", player:GetAttribute("BuyContext"))
end)

-- on an island: that island's egg; anywhere else (hub, plots, bridges): your
-- best unlocked egg
local function buyContext()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local world = workspace:FindFirstChild("World")
	if not root or not world then
		return 0
	end
	local rebirths = player:GetAttribute("Rebirths") or 0
	local best = 0
	local meadow = world.Islands:FindFirstChild(Config.Meadow.Key)
	local meadowGround = meadow and meadow:FindFirstChild("Ground")
	if meadowGround then
		local away = root.Position - meadowGround.Position
		if Vector2.new(away.X, away.Z).Magnitude < Config.BuyButton.IslandRadius then
			return 0
		end
	end
	for index, island in Config.Islands do
		if Config.IsIslandUnlocked(rebirths, island.Key) then
			if Config.GetIslandRequiredRebirths(island.Key) >= Config.OriginRank(best) then
				best = index
			end
			local model = world.Islands:FindFirstChild(island.Key)
			local ground = model and model:FindFirstChild("Ground")
			if ground then
				local away = root.Position - ground.Position
				if Vector2.new(away.X, away.Z).Magnitude < Config.BuyButton.IslandRadius then
					return index
				end
			end
		end
	end
	return best
end
task.spawn(function()
	while true do
		player:SetAttribute("BuyContext", buyContext())
		task.wait(Config.BuyButton.CheckEvery)
	end
end)
rebirthButton.Activated:Connect(function()
	pop(rebirthButton)
	openRebirth() -- the Rebirth panel (ExtrasPanel)
end)
mergeButton.Activated:Connect(function()
	pop(mergeButton)
	ui.openMerge() -- the Merge panel (ExtrasPanel)
end)
codesButton.Activated:Connect(function()
	pop(codesButton)
	codeStatus.Visible = false
	ui.toggle(codesWindow)
end)
closeButton.Activated:Connect(function()
	ui.setOpen(codesWindow, false)
end)
local function submitCode()
	pop(redeemButton)
	actionRemote:FireServer("Redeem", string.sub(codeBox.Text, 1, Config.CodeMaxLength))
end
redeemButton.Activated:Connect(submitCode)
codeBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		submitCode()
	end
end)

-- Little bounce on a freshly merged duck
local function popModel(model)
	if not model then
		return
	end
	local base = model:GetScale()
	local value = Instance.new("NumberValue")
	value.Value = 1.6
	value.Changed:Connect(function(factor)
		if model.Parent then
			model:ScaleTo(base * factor)
		end
	end)
	model:ScaleTo(base * 1.6)
	local tween = TweenService:Create(value, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Value = 1 })
	tween.Completed:Connect(function()
		value:Destroy()
	end)
	tween:Play()
end

feedbackRemote.OnClientEvent:Connect(function(kind, amount, text, tier, model, _, mutation)
	if kind == "Collect" then
		orbSound()
		pop(carried)
		float("+" .. amount, Color3.fromRGB(150, 210, 255))
	elseif kind == "Sell" then
		play("Sell")
		pop(coins)
		shake(coins)
		float("+" .. short(amount) .. " coins", Color3.fromRGB(255, 220, 60))
	elseif kind == "Hatch" then
		play("Crack")
		pop(coins)
		shake(eggButton)
		float("-" .. short(amount), Color3.fromRGB(255, 120, 120))
		-- reveal the result when the egg animation (WorldFX) finishes
		-- a rare one is named as its showcase egg bursts
		local wait = if Config.IsShowcase(tier, mutation) then Config.Showcase.Seconds * Config.Showcase.Burst else Config.HatchSeconds * Config.Hatch.Burst
		task.delay(wait, function()
			play("Hatch")
			if Config.IsShowcase(tier, mutation) then
				play("Reveal")
			end
			local mutated = mutation and Config.Mutations[mutation]
			if mutated then
				float("x" .. mutated.Multiplier .. " " .. string.upper(mutated.Name) .. "!", mutated.Color)
				pop(toast)
			end
			showToast("You hatched " .. Config.A(text) .. " duck!", if mutated then mutated.Color else Config.Tiers[tier].Color)
		end)
	elseif kind == "Rebirth" then
		play("Rebirth")
		pop(coins)
		shake(rebirthButton)
		float("x" .. amount .. " coins", Color3.fromRGB(220, 150, 255))
		float("+" .. text .. " GEMS", Color3.fromRGB(110, 235, 255))
		showToast("REBIRTH! Everything now sells for x" .. amount, Color3.fromRGB(220, 150, 255))
	elseif kind == "Vortex" then
		play("Merge")
		pop(mergeButton)
	elseif kind == "Merge" then
		play("Hatch")
		pop(mergeButton)
		shake(mergeButton)
		popModel(model)
		float(Config.MergeFX.Text .. (if amount > 1 then "  x" .. amount else ""), Config.Tiers[tier].Color)
		showToast("You made " .. Config.A(text) .. " duck!", Config.Tiers[tier].Color)
	elseif kind == "Code" then
		play("Code")
		pop(coins)
		shake(coins)
		codeBox.Text = ""
		showCodeStatus("Redeemed! +" .. short(amount) .. " coins & " .. Config.A(text) .. " duck", true)
		float("+" .. short(amount) .. " coins", Color3.fromRGB(255, 220, 60))
		if not codesWindow.Visible then -- otherwise the popup's own banner says it
			showToast("Code redeemed: coins + " .. Config.A(text) .. " duck!", Config.Tiers[tier].Color)
		end
	elseif kind == "Notice" then
		play("Code")
		showToast(text, Color3.fromRGB(255, 225, 90), amount)
	elseif kind == "FriendBoost" then
		play("Code")
		pop(coins)
		float("+" .. math.floor(Config.Friends.CoinBonus * 100 + 0.5) .. "% coins", Color3.fromRGB(120, 255, 140))
		showToast(text, Color3.fromRGB(120, 255, 140), 4)
	elseif kind == "Error" then
		play("Error")
		-- the 4th argument names which button the error came from
		local source = { BuyEgg = eggButton, Rebirth = rebirthButton, Merge = mergeButton, Codes = redeemButton, Shop = gui:FindFirstChild("Shop"), Fusion = gui:FindFirstChild("FusionWindow"), Totem = gui:FindFirstChild("TotemWindow"), Gifts = gui:FindFirstChild("Gifts"), Quests = gui:FindFirstChild("Quests"), Daily = gui:FindFirstChild("Daily") }
		shake(source[tier] or eggButton)
		if tier == "Codes" then
			showCodeStatus(text, false)
		end
		if tier ~= "Codes" or not codesWindow.Visible then
			showToast(text, Color3.fromRGB(255, 130, 130))
		end
	end
end)

-- The shop lives in its own module and reuses the helpers above
ui = {
	gui = gui, make = make, style = style, panel = panel, pop = pop, shake = shake,
	float = float, showToast = showToast, play = play,
	actionRemote = actionRemote, feedbackRemote = feedbackRemote,
	orbSound = orbSound,
	stack = {}, -- extra pills under the coin bar
	setMuted = function(value)
		muted = value
	end,
}
ui.short = short

-- A button whose state lives on the server. It flips at once, sends only the
-- latest choice (never faster than Toggle.Send) and keeps showing that choice
-- until the server has had time to agree, so late answers cannot undo it.
function ui.synced(attribute, default, send, paint)
	local want, queued, lastSent, stamp = nil, false, 0, 0
	local toggle = {}
	function toggle.value()
		if want ~= nil then
			return want
		end
		local now = player:GetAttribute(attribute)
		if now == nil then
			return default
		end
		return now
	end
	function toggle.set(value)
		want = value
		stamp += 1
		local mine = stamp
		paint()
		if not queued then
			queued = true
			task.delay(math.max(0, lastSent + Config.Toggle.Send - os.clock()), function()
				queued = false
				lastSent = os.clock()
				send(want)
			end)
		end
		task.delay(Config.Toggle.Give, function()
			if mine == stamp then
				want = nil
				paint()
			end
		end)
	end
	player:GetAttributeChangedSignal(attribute):Connect(paint)
	return toggle
end

-- Dark card over an egg: name and price, promise, odds in two columns, mutations
function ui.eggCard(name, offsetY)
	local card = Config.EggCard
	local board = make("BillboardGui", { Name = name, AlwaysOnTop = true, LightInfluence = 0, Brightness = 1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Size = UDim2.fromScale(card.Width, card.Height), StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0), MaxDistance = card.MaxDistance, ResetOnSpawn = false }, gui.Parent)
	local back = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = card.Color, BackgroundTransparency = card.Transparency, BorderSizePixel = 0 }, board)
	make("UICorner", { CornerRadius = UDim.new(0.09, 0) }, back)
	make("UIStroke", { Thickness = 1.5, Color = Color3.new(1, 1, 1), Transparency = card.Edge }, back)
	local function row(x, y, width, height, color)
		local label = make("TextLabel", { Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(width, height), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = color, Text = "" }, back)
		make("UIStroke", { Color = Color3.new(0, 0, 0), StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize, Thickness = Config.WorldText.Stroke }, label)
		label:SetAttribute("Styled", true) -- already styled, leave it alone
		return label
	end
	local title = row(0.04, 0.04, 0.92, 0.17, Color3.new(1, 1, 1))
	local promise = row(0.04, 0.22, 0.92, 0.12, Color3.fromRGB(255, 215, 90))
	local mutations = row(0.04, 0.86, 0.92, 0.1, Color3.fromRGB(200, 190, 255))
	local cells = {}
	for i = 1, #Config.Tiers do
		cells[i] = row(0, 0, 0.44, 0.14, Color3.new(1, 1, 1))
	end

	local result = { board = board }
	-- odds is the list from Config.EggOdds; tiers that cannot hatch are left out
	function result.set(titleText, promiseText, odds, mutationText)
		title.Text, promise.Text, mutations.Text = titleText, promiseText, mutationText
		local used = 0
		for tier, value in odds do
			if value > 0 then
				used += 1
				local cell = cells[used]
				cell.Text = Config.Tiers[tier].Name .. "  " .. Config.Percent(value)
				cell.TextColor3 = Config.Tiers[tier].Color
				cell.Position = UDim2.fromScale(0.05 + (used - 1) % 2 * 0.46, 0.38 + (used - 1) // 2 * 0.155)
				cell.Visible = true
			end
		end
		for i = used + 1, #cells do
			cells[i].Visible = false
		end
	end
	return result
end

local UIKit = require(gui:WaitForChild("UIKit"))
UIKit.kit(ui) -- popup building blocks, used by every panel
require(gui:WaitForChild("ShopPanel"))(ui)
require(gui:WaitForChild("ExtrasPanel"))(ui) -- banners, gifts, music
require(gui:WaitForChild("DuckCard"))(ui) -- hover / tap stat card
require(gui:WaitForChild("IndexPanel"))(ui) -- duck index
require(gui:WaitForChild("RewardsPanel"))(ui) -- quests and daily rewards
require(gui:WaitForChild("HubPanel"))(ui) -- fusion, boost totem, combo, tutorial
require(gui:WaitForChild("WorldFX"))(ui) -- islands, bobbing, hatch animation
-- Rebirth unlocks: the Travel menu, Auto-Hatch and Multi-Hatch
do
	local unlocks = Config.Unlocks
	-- one "Travel" button that drops down a list of places
	local look = Config.TravelMenu
	local travel = make("Frame", { Name = "Travel", AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Size = UDim2.fromOffset(look.Width, look.Height), Visible = false, ZIndex = 2 }, gui)
	local toggle = panel("TextButton", "TravelToggle", Color3.fromRGB(37, 99, 235), UDim2.fromScale(1, 1), UDim2.new(), travel)
	toggle:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	toggle.Text = "Travel ▼"
	style(toggle, 18)
	local rows = #look.Order
	local list = panel("Frame", "TravelList", Config.Theme.Window, UDim2.fromOffset(look.ListWidth, rows * (look.RowHeight + look.Gap) + look.Gap), UDim2.new(0.5, 0, 1, 4), travel)
	list.AnchorPoint = Vector2.new(0.5, 0)
	list.Visible = false
	list:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 12)
	list:FindFirstChildOfClass("UIPadding"):Destroy()
	local function setList(open)
		list.Visible = open
		travel.ZIndex = if open then 40 else 2 -- over everything only while open
		toggle.Text = if open then "Travel ▲" else "Travel ▼"
		if open then
			pop(list)
		end
	end
	local function placeFor(index)
		return if index == -1 then Config.Meadow else Config.Islands[index]
	end
	local entries = {}
	for order, index in look.Order do
		local island = placeFor(index)
		local row = panel("TextButton", "Go" .. index, Config.Theme.Grey, UDim2.new(1, -look.Gap * 2, 0, look.RowHeight), UDim2.fromOffset(look.Gap, look.Gap + (order - 1) * (look.RowHeight + look.Gap)), list)
		row:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 8)
		style(row, 16)
		row.Activated:Connect(function()
			pop(row)
			if island and not Config.IsIslandUnlocked(player:GetAttribute("Rebirths") or 0, island.Key) then
				local needed = Config.GetIslandRequiredRebirths(island.Key)
				play("Error")
				shake(row)
				showToast(island.Key .. " needs " .. needed .. (if needed == 1 then " Rebirth" else " Rebirths"), Color3.fromRGB(255, 130, 130))
				return
			end
			play("Collect")
			actionRemote:FireServer("Travel", index)
			setList(false)
		end)
		entries[index] = row
	end
	toggle.Activated:Connect(function()
		pop(toggle)
		play("Collect")
		setList(not list.Visible)
	end)
	-- an opening window closes the list
	for _, child in gui:GetChildren() do
		if child.Name:match("Window$") then
			child:GetPropertyChangedSignal("Visible"):Connect(function()
				if child.Visible then
					setList(false)
				end
			end)
		end
	end

	-- under the coin bar, wherever that ends on this screen
	local function placeTravel()
		local bar = gui.TopBar
		travel.Position = UDim2.fromOffset(gui.AbsoluteSize.X / 2, bar.AbsolutePosition.Y - gui.AbsolutePosition.Y + bar.AbsoluteSize.Y + 6)
	end
	-- after a turn of the phone the coin bar settles a moment later, so place again
	local function replace()
		task.defer(placeTravel)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(replace)
	gui.TopBar:GetPropertyChangedSignal("AbsoluteSize"):Connect(replace)
	gui.TopBar:GetPropertyChangedSignal("AbsolutePosition"):Connect(replace)
	task.defer(placeTravel)

	-- a slim strip beside the BUY EGG column: Egg Odds, Auto and the hatch pills
	local S = Config.ActionStrip
	local GOLD = Config.Theme.Gold
	-- as tall as the three action buttons beside it
	local strip = make("Frame", { Name = "Strip", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0, -4, 0, 0), Size = UDim2.new(0, S.Width, 1, 0), BackgroundColor3 = Config.Theme.Window, BorderSizePixel = 0 }, actions)
	strip:SetAttribute("Plain", true)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, strip)
	make("UIStroke", { Name = "Border", Thickness = 2, Color = GOLD }, strip)
	local nextY = S.Gap
	local function stripButton(name, height)
		local button = panel("TextButton", name, Config.Theme.Card, UDim2.fromOffset(S.Width - S.Gap * 2, height), UDim2.fromOffset(S.Gap, nextY), strip)
		nextY += height + S.Gap
		button:FindFirstChildOfClass("UIPadding"):Destroy()
		button:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 9)
		style(button, 16)
		return button
	end
	-- the arrow folds everything under it away, and brings it back
	local fullSize = strip.Size
	local foldButton = stripButton("Fold", Config.StripToggle)
	foldButton.Text = "▶"
	local folded = false
	foldButton.Activated:Connect(function()
		folded = not folded
		pop(foldButton)
		play("Collect")
		foldButton.Text = if folded then "◀" else "▶"
		strip.Size = if folded then UDim2.fromOffset(S.Width, Config.StripToggle + S.Gap * 2) else fullSize
		for _, child in strip:GetChildren() do
			if child:IsA("GuiObject") and child ~= foldButton then
				child.Visible = not folded
			end
		end
	end)
	local oddsButton = stripButton("Odds", S.Row)
	oddsButton.Text = "EGG\nODDS"
	oddsButton.Activated:Connect(function()
		pop(oddsButton)
		play("Collect")
		ui.openOdds()
	end)
	local autoButton = stripButton("AutoHatch", S.Row)
	local stacked = { { oddsButton, S.Row }, { autoButton, S.Row } } -- button, share of the height
	local hatchPills = {}
	for count = 1, Config.MaxHatch(math.huge) do
		local pill = stripButton("Hatch" .. count, S.Pill)
		pill.Text = "x" .. count
		hatchPills[count] = pill
		table.insert(stacked, { pill, S.Pill })
	end
	-- share the column's height between them, so the bottoms line up
	local function stretch()
		local total = 0
		for _, entry in stacked do
			total += entry[2]
		end
		local free = actions.AbsoluteSize.Y - Config.StripToggle - S.Gap * (#stacked + 2)
		local y = Config.StripToggle + S.Gap * 2
		for _, entry in stacked do
			local height = math.floor(free * entry[2] / total)
			entry[1].Size = UDim2.fromOffset(S.Width - S.Gap * 2, height)
			entry[1].Position = UDim2.fromOffset(S.Gap, y)
			y += height + S.Gap
		end
	end
	actions:GetPropertyChangedSignal("AbsoluteSize"):Connect(stretch)
	stretch()
	local auto = false
	local autoRun = 0 -- only the newest auto-hatch loop keeps going
	local multi -- the x1 / x2 / x3 choice, set up below
	-- rebirths needed before the pill for `count` unlocks
	local function neededFor(count)
		for _, step in unlocks.MultiHatch do
			if step.Count >= count then
				return step.Rebirths
			end
		end
		return 0
	end
	local function refreshUnlocks()
		local rebirths = player:GetAttribute("Rebirths") or 0
		travel.Visible = rebirths >= unlocks.FastTravel
		ui.placeBanner()
		for index, row in entries do
			local island = placeFor(index)
			local locked = island ~= nil and not Config.IsIslandUnlocked(rebirths, island.Key)
			local name = if index == 0 then look.HubName else island.Key
			row.Text = if locked then "🔒 " .. name else name
			row.BackgroundColor3 = if locked then Config.Theme.Grey elseif island then island.Color:Lerp(Color3.new(0, 0, 0), 0.3) else Color3.fromRGB(55, 150, 85)
		end
		local autoLocked = rebirths < unlocks.AutoHatch
		autoButton.Text = if autoLocked then "🔒\nAUTO" elseif auto then "AUTO\nON" else "AUTO\nOFF"
		autoButton.TextTransparency = if autoLocked then 0.45 else 0
		autoButton.BackgroundColor3 = if auto then Color3.fromRGB(34, 160, 90) else Config.Theme.Card
		local most = Config.MaxHatch(rebirths)
		local chosen = math.min(multi.value(), most)
		for count, pill in hatchPills do
			local on = count == chosen
			pill.BackgroundColor3 = if on then GOLD else Config.Theme.Card
			pill.TextTransparency = if count > most then 0.6 else 0
		end
	end
	multi = ui.synced("Multi", 1, function(count)
		actionRemote:FireServer("Multi", count)
	end, refreshUnlocks)
	player.AttributeChanged:Connect(refreshUnlocks)
	refreshUnlocks()

	local function locked(button, what, rebirths)
		play("Error")
		shake(button)
		showToast(what .. " needs " .. rebirths .. (if rebirths == 1 then " Rebirth" else " Rebirths"), Color3.fromRGB(255, 130, 130))
	end
	for count, pill in hatchPills do
		pill.Activated:Connect(function()
			pop(pill)
			if count > Config.MaxHatch(player:GetAttribute("Rebirths") or 0) then
				return locked(pill, "Hatch x" .. count, neededFor(count))
			end
			play("Collect")
			float("Hatch x" .. count, GOLD)
			multi.set(count)
		end)
	end
	autoButton.Activated:Connect(function()
		pop(autoButton)
		if (player:GetAttribute("Rebirths") or 0) < unlocks.AutoHatch then
			return locked(autoButton, "Auto-Hatch", unlocks.AutoHatch)
		end
		auto = not auto
		play("Collect")
		refreshUnlocks()
		showToast(if auto then "Auto-Hatch on" else "Auto-Hatch off", Color3.fromRGB(150, 255, 160))
		autoRun += 1
		if auto then
			local mine = autoRun
			task.spawn(function()
				while auto and mine == autoRun do
					actionRemote:FireServer("BuyEgg", player:GetAttribute("BuyContext"))
					task.wait(unlocks.AutoInterval * (player:GetAttribute("HatchWait") or 1))
				end
			end)
		end
	end)
	feedbackRemote.OnClientEvent:Connect(function(kind, _, message, source)
		if kind == "Error" and source == "BuyEgg" and auto then
			auto = false -- out of coins or room: stop instead of nagging
			refreshUnlocks()
		elseif kind == "Travel" then
			play("Unlock")
			showToast(message .. "!", Color3.fromRGB(150, 220, 255))
		end
	end)
end

-- Quack button: every press fills the meter; full = Quack Frenzy
do
	local frenzy = Config.Frenzy
	local button = panel("TextButton", "Quack", Color3.fromRGB(255, 150, 30), UDim2.fromOffset(frenzy.ButtonSize.X, frenzy.ButtonSize.Y), UDim2.new(), gui)
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Text = ""
	button:FindFirstChildOfClass("UIPadding"):Destroy()
	local meter = make("Frame", { Name = "Meter", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 225, 60), BorderSizePixel = 0 }, button)
	meter:SetAttribute("Plain", true)
	make("UICorner", { CornerRadius = UDim.new(0.25, 0) }, meter)
	local label = make("TextLabel", { Name = "Label", Position = UDim2.fromScale(0.05, 0.1), Size = UDim2.fromScale(0.9, 0.8), BackgroundTransparency = 1, ZIndex = 2 }, button)
	style(label, 22)

	local function place()
		local portrait = gui.AbsoluteSize.Y > gui.AbsoluteSize.X
		button.Position = UDim2.fromScale(0.5, if portrait then frenzy.Portrait else frenzy.Landscape)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	place()

	button.Activated:Connect(function()
		pop(button)
		actionRemote:FireServer("Quack")
		play("Quack") -- every tap, frenzy or not
		if (player:GetAttribute("FrenzyEndsAt") or 0) <= workspace:GetServerTimeNow() then
			float("Quack!", Color3.fromRGB(255, 235, 120))
		end
	end)
	feedbackRemote.OnClientEvent:Connect(function(kind)
		if kind == "Frenzy" then
			play("Unlock")
			shake(button)
			float("QUACK FRENZY!", Color3.fromRGB(255, 200, 40))
			showToast("QUACK FRENZY! Ducks drop coins " .. frenzy.DropSpeed .. "x faster", Color3.fromRGB(255, 225, 90))
		end
	end)
	task.spawn(function()
		while true do
			local left = (player:GetAttribute("FrenzyEndsAt") or 0) - workspace:GetServerTimeNow()
			if left > 0 then
				meter.Size = UDim2.fromScale(math.clamp(left / frenzy.Seconds, 0, 1), 1)
				label.Text = "FRENZY " .. math.ceil(left) .. "s"
			else
				local filled = player:GetAttribute("Frenzy") or 0
				meter.Size = UDim2.fromScale(filled / 100, 1)
				label.Text = if filled > 0 then "QUACK! " .. filled .. "%" else "QUACK!"
			end
			task.wait(0.1)
		end
	end)
end

UIKit.apply(ui) -- shared look, applied last

-- your own plot's floating name is starred on your screen
local function markPlot()
	local index = player:GetAttribute("PlotIndex")
	if not index then
		return
	end
	local floor = workspace:WaitForChild("World"):WaitForChild("Plots"):WaitForChild("Plot" .. index):WaitForChild("Floor")
	local label = floor:WaitForChild("Nameplate"):WaitForChild("Label")
	local mark = Config.Nameplate.OwnMark
	local function paint()
		if string.sub(label.Text, 1, #mark) ~= mark then
			label.Text = mark .. label.Text
		end
	end
	label:GetPropertyChangedSignal("Text"):Connect(paint)
	paint()
end
player:GetAttributeChangedSignal("PlotIndex"):Connect(markPlot)
task.spawn(markPlot)
