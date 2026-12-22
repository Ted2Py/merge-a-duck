-- The Duck Index window: every island's four finishes, the rarity cards and the
-- milestone rewards. HUDClient calls this once, after ExtrasPanel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local player = Players.LocalPlayer
local Icons = require(script.Parent:WaitForChild("Icons"))

local BLUE = Color3.fromRGB(100, 110, 220)
local FINISHES = #Config.Mutations + 1 -- Normal plus each mutation
local SLOTS = #Config.OddsTabs * FINISHES

return function(ui)
	local gui, make, style, panel = ui.gui, ui.make, ui.style, ui.panel
	local percent = Config.Percent
	local indexButton = gui:WaitForChild("Index")

	local window, rarityList = ui.window("IndexWindow", "DUCK INDEX")
	window.Size = UDim2.fromScale(Config.Popup.Size.X, 0.96)
	indexButton.Activated:Connect(function()
		ui.pop(indexButton)
		ui.toggle(window)
	end)
	rarityList.Name = "Rarities"

	local under = Config.Popup.HeaderHeight + 4
	local tabs, lists = {}, {}
	local shownTab = "Islands"
	local progressTop = under + 32
	local listTop = progressTop + 58
	lists.Rarities = rarityList
	lists.Islands = ui.scroller(window, "Islands", listTop)
	lists.Rewards = ui.scroller(window, "Rewards", listTop)
	rarityList.Position = UDim2.fromOffset(0, listTop)
	rarityList.Size = UDim2.new(1, 0, 1, -listTop)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(126, 170), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, rarityList)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, lists.Islands)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, lists.Rewards)

	-- ---------- progress bar above the lists ----------
	local progress = make("Frame", { Name = "Milestones", Position = UDim2.fromOffset(4, progressTop), Size = UDim2.new(1, -8, 0, 54), BackgroundColor3 = Config.Theme.Card, BorderSizePixel = 0 }, window)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, progress)
	ui.edge(progress, Config.Popup.Slate, 2.5)
	local progressText = ui.label(progress, UDim2.fromOffset(8, 3), UDim2.new(1, -16, 0, 20), 18)
	local nextText = ui.label(progress, UDim2.fromOffset(8, 36), UDim2.new(1, -16, 0, 16), 14)
	nextText.TextColor3 = Color3.fromRGB(255, 215, 90)
	local fill = ui.bar(progress, UDim2.new(0, 12, 0, 24), UDim2.new(1, -30, 0, 11))
	local last = Config.Milestones[#Config.Milestones].Count
	local marks = {}
	for i, step in Config.Milestones do
		local mark = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(step.Count / last, 0.5), Size = UDim2.fromOffset(16, 16), BorderSizePixel = 0 }, fill.Parent)
		mark:SetAttribute("Plain", true)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, mark)
		make("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1) }, mark)
		marks[i] = mark
	end

	-- ---------- milestone rewards ----------
	local rewards = {}
	for i, step in Config.Milestones do
		local row = ui.card(lists.Rewards, i, 56)
		local need = ui.label(row, UDim2.fromOffset(10, 6), UDim2.new(0.66, -12, 0, 18), 16, Enum.TextXAlignment.Left)
		need.Text = "Discover " .. step.Count .. " ducks"
		local what = ui.label(row, UDim2.fromOffset(10, 27), UDim2.new(0.66, -12, 0, 22), 17, Enum.TextXAlignment.Left)
		what.Text = step.Text
		what.TextColor3 = Color3.fromRGB(255, 215, 90)
		local state = ui.label(row, UDim2.new(0.66, 0, 0, 10), UDim2.new(0.34, -8, 0, 36), 17)
		state:SetAttribute("Plain", true)
		make("UICorner", { CornerRadius = UDim.new(0, 10) }, state)
		rewards[i] = { state = state, row = row }
	end

	-- ---------- duck pictures ----------
	local DuckBuilder = require(ReplicatedStorage:WaitForChild("DuckBuilder"))
	local function duckView(parent, height, tier, known, mutation, origin)
		local view = make("ViewportFrame", { Name = "View", Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1, Ambient = Color3.fromRGB(190, 190, 200), LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.4, -0.7, 1), ZIndex = 2 }, parent)
		ReplicatedStorage:WaitForChild("Assets"):WaitForChild("BaseDuck")
		local model = DuckBuilder.create(tier)
		if known then
			DuckBuilder.decorate(model, tier, 0, true, origin)
			if mutation and mutation > 0 then
				DuckBuilder.mutate(model, mutation, tier, 0)
			end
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
		-- turned about the middle of the picture, so it never wobbles sideways
		local middle = CFrame.new(box.Position)
		return { view = view, model = model, middle = middle, offset = middle:ToObjectSpace(model:GetPivot()) }
	end

	-- an unseen button over a picture: hover or tap for the duck's stat card
	local function hotspot(parent, current)
		local button = make("TextButton", { Name = "Stats", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 4 }, parent)
		button:SetAttribute("Plain", true)
		local function show(seconds)
			local code = current()
			if code then
				ui.duckCard(code, button.AbsolutePosition + button.AbsoluteSize / 2, player, seconds)
			end
		end
		button.MouseEnter:Connect(function()
			show()
		end)
		button.MouseLeave:Connect(function()
			ui.hideDuckCard()
		end)
		button.Activated:Connect(function()
			show(Config.DuckCard.TapSeconds)
		end)
	end

	-- ---------- island slots: Normal, Golden, Shiny, Rainbow ----------
	local islands = {}
	for order, index in Config.OddsTabs do
		local place = Config.Place(index)
		local card = ui.card(lists.Islands, order, 158)
		local title = ui.label(card, UDim2.fromOffset(8, 4), UDim2.new(1, -16, 0, 20), 18, Enum.TextXAlignment.Left)
		title.TextColor3 = place.Color:Lerp(Color3.new(1, 1, 1), 0.35)
		local count = ui.label(card, UDim2.new(1, -60, 0, 4), UDim2.fromOffset(52, 20), 18, Enum.TextXAlignment.Right)
		local slots = {}
		for finish = 0, FINISHES - 1 do
			local slot = make("Frame", { Name = "Slot" .. finish, Position = UDim2.new(finish / FINISHES, 4, 0, 27), Size = UDim2.new(1 / FINISHES, -8, 0, 125), BackgroundColor3 = Config.IndexStyle.Card, BorderSizePixel = 0 }, card)
			slot:SetAttribute("Plain", true)
			make("UICorner", { CornerRadius = UDim.new(0, 8) }, slot)
			local color = if finish == 0 then Color3.fromRGB(235, 235, 245) else Config.Mutations[finish].Color
			local rim = make("UIStroke", { Name = "Border", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 2, Color = color }, slot)
			local name = ui.label(slot, UDim2.fromOffset(2, 62), UDim2.new(1, -4, 0, 18), 15)
			name.Text = if finish == 0 then "Normal" else Config.Mutations[finish].Name
			name.TextColor3 = color
			local hint = ui.label(slot, UDim2.fromOffset(3, 81), UDim2.new(1, -6, 0, 41), 13)
			hint.TextWrapped = true
			local entry = { frame = slot, rim = rim, hint = hint }
			hotspot(slot, function()
				return entry.code
			end)
			slots[finish] = entry
		end
		islands[order] = { index = index, place = place, title = title, count = count, slots = slots }
	end

	-- ---------- rarity cards ----------
	local cards = {}
	for index, tier in Config.Tiers do
		local card = make("Frame", { Name = tier.Name, BackgroundColor3 = Color3.fromRGB(150, 160, 195), BorderSizePixel = 0, LayoutOrder = index }, rarityList)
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
		local name = ui.label(card, UDim2.fromOffset(0, 92), UDim2.new(1, 0, 0, 24), 20)
		local odds = ui.label(card, UDim2.fromOffset(0, 118), UDim2.new(1, 0, 0, 20), 15)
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
		local entry = { frame = card, name = name, odds = odds, border = border, glows = glows, sparkles = sparkles, badges = badges }
		hotspot(card, function()
			return entry.code
		end)
		cards[index] = entry
	end

	-- ---------- filling it in ----------
	local function numbers(attribute)
		local list = {}
		for _, value in string.split(player:GetAttribute(attribute) or "", ",") do
			if tonumber(value) then
				table.insert(list, tonumber(value))
			end
		end
		return list
	end
	-- the best rarity owned for each island and finish
	local function collection()
		local best, found = {}, 0
		for _, duck in numbers("Dex") do
			local key = Config.DuckOrigin(duck) .. "." .. Config.DuckMutation(duck)
			if not best[key] then
				found += 1
			end
			best[key] = math.max(best[key] or 0, Config.DuckTier(duck))
		end
		return best, found
	end

	local function refreshProgress()
		local count = player:GetAttribute("DexCount") or 0
		local _, found = collection()
		local upcoming
		for i, step in Config.Milestones do
			local done = count >= step.Count
			marks[i].BackgroundColor3 = if done then Config.Theme.Gold else Config.Theme.Grey
			if not upcoming and not done then
				upcoming = step
			end
			local state = rewards[i].state
			state.Text = if done then "✓ CLAIMED" else count .. " / " .. step.Count
			state.BackgroundColor3 = if done then Config.Popup.Owned else Config.Theme.Grey
			state.BackgroundTransparency = 0
			ui.edge(rewards[i].row, if done then Config.Popup.Owned else Config.Popup.Slate, if done then 3.5 else 2.5)
		end
		local islandsTab = shownTab == "Islands"
		for _, mark in marks do
			mark.Visible = not islandsTab
		end
		if islandsTab then
			fill.Size = UDim2.fromScale(found / SLOTS, 1)
			progressText.Text = "Island collection " .. found .. "/" .. SLOTS
			nextText.Text = if found < SLOTS then (SLOTS - found) .. " finishes still to find" else "Every finish found!"
		else
			fill.Size = UDim2.fromScale(math.clamp(count / last, 0, 1), 1)
			progressText.Text = "Reward progress " .. math.min(count, last) .. "/" .. last .. " discoveries"
			nextText.Text = if upcoming then "At " .. upcoming.Count .. ": " .. upcoming.Text else "All rewards claimed!"
		end
	end

	local function refreshIslands()
		local best = collection()
		local rebirths = player:GetAttribute("Rebirths") or 0
		local perk = player:GetAttribute("PerkMutation")
		for _, island in islands do
			local place, have = island.place, 0
			local locked = rebirths < place.Rebirths
			local egg = place.EggName or "Meadow Egg"
			local odds = Config.MutationOdds(Config.MutationBoost(place.MutationBoost, perk))
			for finish, slot in island.slots do
				local tier = best[island.index .. "." .. finish]
				have += if tier then 1 else 0
				slot.code = if tier then Config.MakeDuck(tier, island.index, finish) else nil
				local key = tostring(slot.code)
				if slot.key ~= key then
					slot.key = key
					if slot.duck then
						slot.duck.view:Destroy()
					end
					slot.duck = duckView(slot.frame, 62, tier or 1, tier ~= nil, finish, island.index)
				end
				slot.rim.Transparency = if tier then 0 else 0.55
				slot.frame.BackgroundColor3 = if tier then Config.IndexStyle.Card else Config.IndexStyle.Unknown
				if tier then
					slot.hint.Text = "Best: " .. Config.Tiers[tier].Name
					slot.hint.TextColor3 = Config.Tiers[tier].Color
				else
					slot.hint.Text = if locked
						then "🔒 Rebirth " .. place.Rebirths
						elseif finish == 0 then "Hatch " .. Config.A(egg)
						else percent(odds[finish]) .. " from " .. egg
					slot.hint.TextColor3 = Color3.fromRGB(200, 205, 225)
				end
			end
			island.title.Text = string.upper(place.Name)
			island.count.Text = have .. "/" .. FINISHES
		end
	end

	local function refreshRarities()
		local known = numbers("Discovered")
		local found = numbers("Mutations")
		local odds = Config.EggOdds(Config.PlayerLuck(player), nil, player:GetAttribute("Rebirths") or 0, player:GetAttribute("LuckBonus"))
		for index, card in cards do
			for number, badge in card.badges do
				local owned = table.find(found, index + 10 * number) ~= nil
				local mutation = Config.Mutations[number]
				badge.label.BackgroundColor3 = if owned then mutation.Color else Config.IndexStyle.Unknown
				badge.label.TextTransparency = if owned then 0 else 0.5
				badge.rim.Color = if owned then Color3.new(1, 1, 1) else mutation.Color
			end
			local has = table.find(known, index) ~= nil
			card.code = if has then index else nil
			if card.shown ~= has then
				card.shown = has
				if card.duck then
					card.duck.view:Destroy()
				end
				card.duck = duckView(card.frame, 92, index, has)
			end
			card.name.Text = if has then Config.Tiers[index].Name else "???"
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

	-- only what is on screen is rebuilt
	local function refresh()
		if not window.Visible then
			return
		end
		refreshProgress()
		if shownTab == "Islands" then
			refreshIslands()
		elseif shownTab == "Rarities" then
			refreshRarities()
		end
	end

	local function showTab(name)
		shownTab = name
		for key, list in lists do
			list.Visible = key == name
			tabs[key].BackgroundColor3 = if key == name then BLUE else Config.Theme.Grey
		end
		ui.hideDuckCard()
		refresh()
	end
	for order, name in { "Islands", "Rarities", "Rewards" } do
		local button = panel("TextButton", name .. "Tab", Config.Theme.Grey, UDim2.new(1 / 3, -5, 0, 28), UDim2.new((order - 1) / 3, 3, 0, under), window)
		button.Text = string.upper(name)
		style(button, 18)
		tabs[name] = button
		button.Activated:Connect(function()
			ui.pop(button)
			ui.play("Collect")
			showTab(name)
		end)
	end
	showTab(shownTab)

	window:GetPropertyChangedSignal("Visible"):Connect(function()
		if not window.Visible then
			ui.hideDuckCard()
		end
		refresh()
	end)
	local watched = { Dex = true, DexCount = true, Discovered = true, Mutations = true, Rebirths = true, LuckBonus = true, BoostTick = true, LuckSeconds = true, PerkMutation = true }
	player.AttributeChanged:Connect(function(name)
		if watched[name] then
			refresh()
		end
	end)

	ui.feedbackRemote.OnClientEvent:Connect(function(kind, amount, message)
		if kind == "Milestone" then
			ui.play("Unlock")
			ui.pop(indexButton)
			ui.shake(indexButton)
			ui.float(amount .. " DUCKS FOUND!", Color3.fromRGB(255, 220, 60))
			ui.showToast("Index reward: " .. message, Color3.fromRGB(255, 220, 90))
		end
	end)

	-- discovered ducks sway and sparkle while the Index is open
	local clock = 0
	RunService.RenderStepped:Connect(function(dt)
		if not window.Visible then
			return
		end
		clock += math.min(dt, 0.1) * Config.IndexStyle.SwingSpeed
		local swing = math.rad(Config.IndexStyle.SwingDegrees)
		local function turn(duck, phase)
			duck.model:PivotTo(duck.middle * CFrame.Angles(0, swing * math.sin(clock + phase), 0) * duck.offset)
		end
		if shownTab == "Islands" then
			for order, island in islands do
				for finish, slot in island.slots do
					if slot.code and slot.duck then
						turn(slot.duck, order + finish * 0.7)
					end
				end
			end
		elseif shownTab == "Rarities" then
			for index, card in cards do
				if card.shown then
					turn(card.duck, index)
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
		end
	end)
end
