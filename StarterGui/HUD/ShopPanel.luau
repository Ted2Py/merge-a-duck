-- SHOP button and window, egg odds display, and purchase/magnet feedback.
-- HUDClient calls this once and passes its UI helpers in `ui`.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local player = Players.LocalPlayer

return function(ui)
	local gui, make, style, panel = ui.gui, ui.make, ui.style, ui.panel
	local actionRemote, feedbackRemote = ui.actionRemote, ui.feedbackRemote

	local percent = Config.Percent

	local shopButton = panel("TextButton", "Shop", Color3.fromRGB(235, 80, 130), UDim2.fromScale(0.11, 0.1), UDim2.fromScale(0.02, 0.5), gui)
	shopButton.AnchorPoint = Vector2.new(0, 0.5)
	style(shopButton, 24)
	make("UISizeConstraint", { MinSize = Vector2.new(76, 40), MaxSize = Vector2.new(150, 56) }, shopButton)

	local Icons = require(script.Parent:WaitForChild("Icons"))
	local window, list = ui.window("ShopWindow", "SHOP")
	local top = Config.Popup.HeaderHeight + 6
	local function tab(name, text, x)
		local button = panel("TextButton", name, Color3.fromRGB(235, 80, 130), UDim2.new(0.5, -5, 0, 34), UDim2.new(x, if x > 0 then 3 else 2, 0, top), window)
		button.Text = text
		style(button, 22)
		return button
	end
	local itemsTab = tab("ItemsTab", "ITEMS", 0)
	local skinsTab = tab("SkinsTab", "SKINS", 0.5)
	list.Position = UDim2.fromOffset(0, top + 40)
	list.Size = UDim2.new(1, 0, 1, -(top + 40))
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, list)

	-- an equal tile: icon, name, a line about it and one button
	local function tile(parent, order, icon)
		local card = ui.card(parent, order)
		local holder = Icons.holder(card, UDim2.new(0.5, 0, 0, 28), UDim2.fromOffset(40, 40))
		Icons.draw(icon, holder)
		local name = ui.label(card, UDim2.fromOffset(4, 50), UDim2.new(1, -8, 0, 22), 20)
		local about = ui.label(card, UDim2.fromOffset(6, 73), UDim2.new(1, -12, 0, 40), 14)
		about.TextWrapped = true
		local button = panel("TextButton", "Buy", Config.Theme.Gold, UDim2.new(1, -16, 0, 38), UDim2.new(0, 8, 1, -46), card)
		style(button, 20)
		return card, name, about, button, holder
	end

	local itemGrid = ui.grid(list, 1, 2, 164)
	local ICONS = { DoubleCoins = "Coins", AutoCollect = "Bag", CoinPack = "CoinPackSm", LuckBoost = "Clover", StarterPack = "Duck", ServerLuck = "Clover" }
	local cards = {}
	for key, item in Config.Shop do
		local card, name, about, buy
		if key == "LuckBoost" then
			-- full width: its odds have to be readable next to the button
			card = ui.card(list, 2, 204)
			ui.chips(card, {
				{ Icon = "Luck", Text = "x" .. item.Multiplier .. " luck", Color = Color3.fromRGB(60, 200, 110) },
				{ Icon = "Egg", Text = "every egg", Color = Color3.fromRGB(50, 160, 255) },
				{ Icon = "Gifts", Text = item.Duration // 60 .. " min", Color = Color3.fromRGB(240, 130, 40) },
			}, UDim2.fromOffset(8, 52), UDim2.new(1, -16, 0, 56))
			local holder = Icons.holder(card, UDim2.fromOffset(30, 30), UDim2.fromOffset(40, 40))
			Icons.draw(ICONS[key], holder)
			name = ui.label(card, UDim2.fromOffset(58, 8), UDim2.new(0.64, -60, 0, 26), 21, Enum.TextXAlignment.Left)
			about = ui.label(card, UDim2.fromOffset(8, 112), UDim2.new(1, -16, 1, -116), 14, Enum.TextXAlignment.Left)
			about.TextWrapped = true
			about.TextYAlignment = Enum.TextYAlignment.Top
			about.LineHeight = 1.1
			make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2) }, about)
			buy = panel("TextButton", "Buy", Config.Theme.Gold, UDim2.new(0.34, -8, 0, 40), UDim2.new(0.66, 0, 0, 8), card)
			style(buy, 20)
		else
			local holder
			card, name, about, buy, holder = tile(itemGrid, item.Order + 1, ICONS[key])
			if key == "StarterPack" then
				holder.Visible = false
				local island = Config.Islands[item.Island]
				ui.chips(card, {
					{ Icon = "Duck", Text = Config.Tiers[item.Tier].Name, Color = Config.Tiers[item.Tier].Color },
					{ Icon = "Egg" .. island.Key, Text = island.Key, Color = island.Color },
					{ Icon = "CoinBoost", Text = item.CoinBoost // 60 .. "m 2x", Color = Color3.fromRGB(245, 190, 40) },
				}, UDim2.fromOffset(4, 3), UDim2.new(1, -8, 0, 47))
			end
		end
		name.Text = item.Name
		cards[key] = { frame = card, about = about, buy = buy, price = item.Price }
		buy.Activated:Connect(function()
			ui.pop(buy)
			actionRemote:FireServer("ShopBuy", key)
		end)
		-- once a real ID is in place, show the real price
		if item.Id > 0 then
			task.spawn(function()
				local infoType = if item.Kind == "Pass" then Enum.InfoType.GamePass else Enum.InfoType.Product
				local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, item.Id, infoType)
				if ok and info.PriceInRobux then
					cards[key].price = info.PriceInRobux
					ui.refresh()
				end
			end)
		end
	end
	cards.DoubleCoins.about.Text = "Every sale pays x" .. Config.Shop.DoubleCoins.Multiplier .. " coins. Forever."
	cards.AutoCollect.about.Text = "Orbs on your plot fly into your bag. Forever."
	cards.CoinPack.about.Text = Config.Shop.CoinPack.Coins .. " coins right now."
	local pack = Config.Shop.StarterPack
	cards.StarterPack.about.Text = Config.Islands[pack.Island].Key .. " " .. Config.Tiers[pack.Tier].Name .. " duck + 2x Coins. One time only."
	cards.ServerLuck.about.Text = "2x luck for EVERYONE, " .. Config.Boost.Seconds // 60 .. " min."

	local function describeBoost()
		local boost = Config.Shop.LuckBoost
		local rebirths = player:GetAttribute("Rebirths") or 0
		local bonus = player:GetAttribute("LuckBonus")
		local normal, lucky = Config.EggOdds(false, nil, rebirths, bonus), Config.EggOdds(true, nil, rebirths, bonus)
		local parts = {}
		for index = boost.MinTier, #Config.Tiers do
			table.insert(parts, Config.Tiers[index].Name .. " " .. percent(normal[index]) .. " → " .. percent(lucky[index]))
		end
		-- two tiers to a line, so it never breaks in the middle of one
		local lines = { "Rare+ chances on the basic egg now:" }
		for index = 1, #parts, 2 do
			table.insert(lines, parts[index] .. (if parts[index + 1] then "   ·   " .. parts[index + 1] else ""))
		end
		cards.LuckBoost.about.Text = table.concat(lines, "\n")
	end

	local oddsBox = ui.card(list, 10, 346)
	oddsBox.Name = "EggOdds"
	oddsBox.BackgroundColor3 = Config.Theme.Track
	local function text(parent, properties, maxSize)
		properties.BackgroundTransparency = 1
		properties.TextXAlignment = Enum.TextXAlignment.Left
		local label = make("TextLabel", properties, parent)
		style(label, maxSize)
		return label
	end
	local oddsTitle = text(oddsBox, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 24) }, 20)
	-- island pills: any egg's odds, from anywhere
	local picked -- nil = follow the egg the BUY button is selling
	local pills = {}
	for order, index in Config.OddsTabs do
		local column, row = (order - 1) % 3, (order - 1) // 3
		local pill = panel("TextButton", "Egg" .. index, Config.Theme.Grey, UDim2.new(1 / 3, -8, 0, 30), UDim2.new(column / 3, 6 - column * 2, 0, 32 + row * 34), oddsBox)
		pill:FindFirstChildOfClass("UIPadding"):Destroy()
		pill.Text = Config.Place(index).Key
		style(pill, 17)
		pill.Activated:Connect(function()
			ui.pop(pill)
			ui.play("Collect")
			picked = index
			ui.refresh()
		end)
		pills[index] = pill
	end
	local rows = {}
	for index, tier in Config.Tiers do
		rows[index] = text(oddsBox, { Position = UDim2.fromOffset(10, 76 + index * 24), Size = UDim2.new(1, -20, 0, 22) }, 18)
		rows[index].TextColor3 = tier.Color
	end
	text(oddsBox, { Position = UDim2.fromOffset(10, 248), Size = UDim2.new(1, -20, 0, 22), Text = "MUTATION CHANCE (every egg)" }, 18)
	local mutationRows = {}
	for index, mutation in Config.Mutations do
		local line = text(oddsBox, { Position = UDim2.fromOffset(10, 248 + index * 23), Size = UDim2.new(1, -20, 0, 21), Text = mutation.Name .. "  " .. percent(mutation.Chance) .. "   (sells x" .. mutation.Multiplier .. ")" }, 17)
		line.TextColor3 = mutation.Color
		mutationRows[index] = line
	end

	-- the coin backpack upgrade, first tile on the ITEMS tab
	local bagCard, bagTitle, bagAbout, bagBuy = tile(itemGrid, 0, "Bag")
	bagCard.Name = "Backpack"
	bagBuy.Activated:Connect(function()
		ui.pop(bagBuy)
		actionRemote:FireServer("BuyBag")
	end)

	-- the same odds on a board above the egg
	local hubCard = ui.eggCard("EggOddsBoard", Config.WorldText.OddsHeight)
	local board = hubCard.board
	task.spawn(function()
		board.Adornee = workspace:WaitForChild("World"):WaitForChild("CentralHub"):WaitForChild("EggPedestal"):WaitForChild("PlaceholderEgg")
	end)

	-- ---------- aura skins tab ----------
	local skinList = ui.scroller(window, "SkinList", top + 40)
	skinList.Visible = false
	local skinGrid = ui.grid(skinList, 1, 2, 156)
	local DuckBuilder = require(ReplicatedStorage:WaitForChild("DuckBuilder"))
	local function preview(card, key)
		local view = make("ViewportFrame", { Name = "View", Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -8, 0, 80), BackgroundTransparency = 1, Ambient = Color3.fromRGB(180, 180, 190), LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.4, -0.7, 1) }, card)
		ReplicatedStorage:WaitForChild("Assets"):WaitForChild("BaseDuck")
		local model = DuckBuilder.create()
		local box, size = model:GetBoundingBox()
		DuckBuilder.applySkin(model, key, box.Position.Y - size.Y / 2)
		model.Parent = view
		box, size = model:GetBoundingBox()
		local camera = make("Camera", { FieldOfView = 30 }, view)
		local distance = size.Magnitude / 2 / math.sin(math.rad(15)) * Config.IndexStyle.Zoom
		camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(0.55, 0.3, -1).Unit * distance, box.Position)
		view.CurrentCamera = camera
	end
	local skinButtons = {}
	local worn -- which skin is on; set up with the first refresh
	worn = ui.synced("Skin", "", function(key)
		actionRemote:FireServer("Skin", key)
	end, function()
		if ui.refresh then
			ui.refresh()
		end
	end)
	for key, skin in Config.Skins do
		local card = ui.card(skinGrid, skin.Order)
		card.Name = key
		task.spawn(preview, card, key)
		local name = ui.label(card, UDim2.fromOffset(4, 84), UDim2.new(1, -8, 0, 22), 19)
		name.Text = skin.Name
		name.TextColor3 = skin.Color:Lerp(Color3.new(1, 1, 1), 0.45)
		local use = panel("TextButton", "Use", Config.Theme.Gold, UDim2.new(1, -16, 0, 38), UDim2.new(0, 8, 1, -46), card)
		style(use, 19)
		use.Activated:Connect(function()
			ui.pop(use)
			if table.find(string.split(player:GetAttribute("Skins") or "", ","), key) then
				-- owned: wear it or take it off, shown at once
				worn.set(if worn.value() == key then "" else key)
			else
				actionRemote:FireServer("Skin", key)
			end
		end)
		skinButtons[key] = use
	end
	local function showTab(skins)
		list.Visible = not skins
		skinList.Visible = skins
		itemsTab.BackgroundColor3 = if skins then Config.Theme.Grey else Color3.fromRGB(235, 80, 130)
		skinsTab.BackgroundColor3 = if skins then Color3.fromRGB(235, 80, 130) else Config.Theme.Grey
	end
	itemsTab.Activated:Connect(function()
		showTab(false)
	end)
	skinsTab.Activated:Connect(function()
		showTab(true)
	end)
	showTab(false)

	local function refresh()
		local ownedSkins = string.split(player:GetAttribute("Skins") or "", ",")
		for key, use in skinButtons do
			local has = table.find(ownedSkins, key) ~= nil
			local on = worn.value() == key
			local skin = Config.Skins[key]
			use.Text = if on then "REMOVE" elseif has then "EQUIP" elseif skin.Unlock then skin.Unlock else skin.Price .. " coins"
			use.BackgroundColor3 = if on then Color3.fromRGB(255, 140, 30) elseif has then Color3.fromRGB(60, 150, 230) else Config.Theme.Gold
		end
		local left = player:GetAttribute("LuckSeconds") or 0
		local clock = string.format("%d:%02d", left // 60, left % 60)
		local lucky = Config.PlayerLuck(player)
		local boosted = lucky > 1
		local stack = "x" .. lucky
		shopButton.Text = if left > 0 then clock else "SHOP"
		shopButton:SetAttribute("Icon", if left > 0 then "Clover" else "Shop")
		describeBoost()
		local level = player:GetAttribute("BagLevel") or 0
		local size = player:GetAttribute("BagSize") or Config.Orbs.MaxCarried
		local cost = Config.Backpack.Costs[level + 1]
		bagTitle.Text = "Backpack " .. level .. "/" .. #Config.Backpack.Costs
		bagAbout.Text = if cost then "Carry " .. size .. " → " .. (size + Config.Backpack.PerLevel) .. " orbs. Kept on rebirth." else "Carry " .. size .. " orbs. Maxed!"
		bagBuy.Text = if cost then ui.short(cost) .. " coins" else "MAX"
		bagBuy.BackgroundColor3 = if cost and (player:GetAttribute("Coins") or 0) >= cost then Config.Theme.Emerald else Config.Theme.Grey
		local bonus = player:GetAttribute("LuckBonus")
		local odds = Config.EggOdds(lucky, nil, player:GetAttribute("Rebirths") or 0, bonus)
		-- the odds of the picked egg; until one is picked, the BUY button's egg
		local showing = picked or player:GetAttribute("BuyContext") or 0
		local island = Config.Islands[showing]
		local shown = if island then Config.EggOdds(lucky, island.Odds, player:GetAttribute("Rebirths") or 0, bonus) else odds
		local eggName = if island then string.upper(island.EggName) else "MEADOW EGG"
		for index, pill in pills do
			local on = index == showing
			local place = Config.Place(index)
			pill.BackgroundColor3 = if on then place.Color:Lerp(Color3.new(0, 0, 0), 0.25) else Config.Theme.Grey
			ui.edge(pill, if on then Color3.new(1, 1, 1) else Config.Popup.Slate, if on then 3 else 2)
		end
		oddsTitle.Text = eggName .. " ODDS" .. (if left > 0 then " (" .. stack .. " luck " .. clock .. ")" elseif boosted then " (server " .. stack .. " luck)" else "")
		for index, tier in Config.Tiers do
			rows[index].Text = tier.Name .. "  " .. percent(shown[index])
		end
		local perk = player:GetAttribute("PerkMutation")
		local chances = Config.MutationOdds(Config.MutationBoost(island and island.MutationBoost, perk))
		for index, mutation in Config.Mutations do
			mutationRows[index].Text = mutation.Name .. "  " .. percent(chances[index]) .. "   (sells x" .. mutation.Multiplier .. ")"
		end
		hubCard.set("Duck Egg  ·  " .. ui.short(player:GetAttribute("EggCost") or 0), if boosted then stack .. " luck is on!" else "Starter egg", odds, Config.MutationText(Config.MutationBoost(1, perk)))
		for key, card in cards do
			local item = Config.Shop[key]
			card.frame.Visible = not item.PaidRandom or player:GetAttribute("PaidRandomAllowed") == true
			local owned = player:GetAttribute("Has_" .. key) == true
			card.buy.Text = if owned then "✓ OWNED" else "R$ " .. card.price
			card.buy.BackgroundColor3 = if owned then Config.Popup.Owned else Config.Theme.Gold
		end
	end
	ui.refresh = refresh
	player.AttributeChanged:Connect(refresh)
	refresh()

	shopButton.Activated:Connect(function()
		ui.pop(shopButton)
		showTab(false)
		list.CanvasPosition = Vector2.zero
		ui.toggle(window)
	end)
	function ui.openOdds()
		picked = nil
		refresh()
		showTab(false)
		ui.setOpen(window, true)
		task.defer(function()
			list.CanvasPosition = Vector2.new(0, oddsBox.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y)
		end)
	end

	-- little orbs that fly from the plot to your character (Auto-Collect)
	local function fly(from, color)
		local ghost = make("Part", { Shape = Enum.PartType.Ball, Size = Vector3.one * Config.Orbs.Size, Material = Enum.Material.Neon, Color = color, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Position = from }, workspace)
		local started = os.clock()
		local connection
		connection = RunService.RenderStepped:Connect(function()
			local alpha = (os.clock() - started) / 0.45
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if alpha >= 1 or not root then
				connection:Disconnect()
				ghost:Destroy()
			else
				ghost.Position = from:Lerp(root.Position, alpha * alpha) + Vector3.new(0, math.sin(alpha * math.pi) * 4, 0)
			end
		end)
	end

	feedbackRemote.OnClientEvent:Connect(function(kind, amount, message, extra)
		if kind == "Skin" then
			ui.play("Purchase")
			ui.pop(shopButton)
			ui.showToast(message, Color3.fromRGB(150, 255, 160))
		elseif kind == "Magnet" then
			for _, orb in extra do
				fly(orb[1], orb[2])
			end
			ui.orbSound()
			ui.pop(gui.TopBar.Collected)
			ui.float("+" .. amount, Color3.fromRGB(150, 210, 255))
		elseif kind == "Purchase" then
			ui.play("Purchase")
			ui.pop(shopButton)
			ui.shake(shopButton)
			if amount > 0 then
				ui.float("+" .. amount .. " coins", Color3.fromRGB(255, 220, 60))
			end
			ui.showToast(message, Color3.fromRGB(150, 255, 160))
		end
	end)
end
