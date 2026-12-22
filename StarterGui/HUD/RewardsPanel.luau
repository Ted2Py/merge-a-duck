-- QUESTS and DAILY buttons and windows. HUDClient calls this once, after
-- ExtrasPanel (which provides ui.window and ui.dot).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local player = Players.LocalPlayer

local CARD = Config.Theme.Card

return function(ui)
	local gui, make, style, panel = ui.gui, ui.make, ui.style, ui.panel

	local function menuButton(name, color)
		-- position and size are set by the menu grid in UIKit
		local button = panel("TextButton", name, color, UDim2.fromOffset(56, 52), UDim2.fromOffset(0, 0), gui)
		style(button, 22)
		return button
	end
	local questsButton = menuButton("Quests", Color3.fromRGB(50, 175, 110))
	questsButton.Text = "QUESTS"
	local dailyButton = menuButton("Daily", Color3.fromRGB(225, 85, 75))
	dailyButton.Text = "DAILY"
	local questDot, dailyDot = ui.dot(questsButton), ui.dot(dailyButton)

	local Icons = require(script.Parent:WaitForChild("Icons"))
	local DuckView = require(script.Parent:WaitForChild("DuckView"))
	local LEFT = Enum.TextXAlignment.Left
	local YELLOW = Color3.fromRGB(255, 220, 90)

	-- ---------- quests ----------
	local questsWindow, questsList = ui.window("QuestsWindow", "QUESTS")
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, questsList)
	local rows = {}
	for index = 1, Config.Quests.Active do
		local frame = ui.card(questsList, index, 66)
		local icon = Icons.holder(frame, UDim2.fromOffset(28, 25), UDim2.fromOffset(34, 34))
		Icons.draw("Quests", icon)
		-- quests that pay a duck show that duck in place of the scroll
		local art = { icon = icon }
		local title = ui.label(frame, UDim2.fromOffset(52, 4), UDim2.new(0.68, -58, 0, 22), 19, LEFT)
		local reward = ui.label(frame, UDim2.fromOffset(52, 27), UDim2.new(0.68, -58, 0, 17), 15, LEFT)
		reward.TextColor3 = YELLOW
		local fill = ui.bar(frame, UDim2.fromOffset(12, 49), UDim2.new(0.68, -20, 0, 10))
		local claim = ui.claimButton(frame, UDim2.new(0.68, 0, 0, 9), UDim2.new(0.32, -8, 0, 48))
		claim.Activated:Connect(function()
			ui.pop(claim)
			ui.actionRemote:FireServer("ClaimQuest", index)
		end)
		rows[index] = { frame = frame, title = title, reward = reward, fill = fill, claim = claim, art = art }
	end

	local function refreshQuests()
		local list = HttpService:JSONDecode(player:GetAttribute("Quests") or "[]")
		local anyReady = false
		for index, row in rows do
			local quest = list[index]
			row.frame.Visible = quest ~= nil
			if quest then
				local done, goal = quest.progress or 0, quest.goal or 1
				local ready = done >= goal
				anyReady = anyReady or ready
				row.title.Text = quest.text
				local art = row.art
				if art.tier ~= quest.tier then
					art.tier = quest.tier
					if art.view then
						art.view:Destroy()
						art.view = nil
					end
					art.icon.Visible = quest.tier == nil
					if quest.tier then
						art.view = DuckView.create(row.frame, { Tier = quest.tier, Position = UDim2.fromOffset(6, 3), Size = UDim2.fromOffset(44, 44) }).view
					end
				end
				row.reward.Text = "Reward: " .. (if quest.tier then Config.Tiers[quest.tier].Name .. " duck" else quest.coins .. " coins")
				row.fill.Size = UDim2.fromScale(math.clamp(done / goal, 0, 1), 1)
				ui.claimState(row.claim, if ready then "ready" else "waiting", if ready then nil else done .. "/" .. goal)
			end
		end
		questDot.Visible = anyReady
	end

	-- ---------- daily streak ----------
	local dailyWindow, dailyList = ui.window("DailyWindow", "DAILY REWARDS")
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, dailyList)
	local top = ui.card(dailyList, 0, 74)
	top.Size = UDim2.new(1, -20, 0, 74)
	local status = ui.label(top, UDim2.fromOffset(12, 8), UDim2.new(0.66, -18, 0, 36), 20, LEFT)
	status.TextWrapped = true
	local streakFill = ui.bar(top, UDim2.fromOffset(12, 52), UDim2.new(0.66, -22, 0, 12))
	streakFill.BackgroundColor3 = Config.Theme.Gold
	local claim = ui.claimButton(top, UDim2.new(0.66, 0, 0, 12), UDim2.new(0.34, -8, 0, 50))
	claim.Activated:Connect(function()
		ui.pop(claim)
		ui.actionRemote:FireServer("ClaimDaily")
	end)
	local total = #Config.Daily.Rewards
	local dayGrid = ui.grid(dailyList, 1, 3, 112)
	local days = {}
	for day, reward in Config.Daily.Rewards do
		local finale = day == total
		local frame, tick
		if finale then
			-- the last day gets the whole width and a gold banner
			frame = ui.card(dailyList, 2, 132)
			frame.Size = UDim2.new(1, -20, 0, 132) -- lines up with the day tiles
			local heading = ui.label(frame, UDim2.fromOffset(8, 5), UDim2.new(1, -16, 0, 22), 20)
			heading.Text = "DAY " .. day .. "  ·  GRAND FINALE"
			heading.TextColor3 = Config.Theme.Gold
			ui.chips(frame, Config.RewardChips(reward), UDim2.fromOffset(6, 30), UDim2.new(1, -12, 1, -36))
			tick = ui.tickBadge(frame, UDim2.new(1, -18, 0, 16), 22) -- in the corner
		else
			frame = ui.card(dayGrid, day)
			ui.label(frame, UDim2.fromOffset(2, 4), UDim2.new(1, -4, 0, 18), 16).Text = "DAY " .. day
			ui.chips(frame, Config.RewardChips(reward), UDim2.fromOffset(3, 28), UDim2.new(1, -6, 1, -32))
			tick = ui.tickBadge(frame, UDim2.new(1, -13, 0, 13), 20) -- in the corner, clear of the chips
		end
		days[day] = { frame = frame, tick = tick, finale = finale }
	end

	-- which day is next, and can it be claimed now?
	local function streak()
		local today = math.floor(workspace:GetServerTimeNow() / Config.Daily.DayLength)
		local last, day = player:GetAttribute("DailyLastDay"), player:GetAttribute("DailyDay") or 0
		if not last then
			return false, 1, 0
		elseif last == today then
			return false, day % #days + 1, day
		elseif last == today - 1 then
			return true, day % #days + 1, day % #days
		end
		return true, 1, 0
	end

	local function refreshDaily()
		local ready, nextDay, claimed = streak()
		dailyDot.Visible = ready
		streakFill.Size = UDim2.fromScale(claimed / #days, 1)
		ui.claimState(claim, if ready then "ready" else "claimed")
		status.Text = if ready then "Day " .. nextDay .. " is ready!" else "Come back tomorrow for day " .. nextDay
		for day, tile in days do
			local done = day <= claimed
			local current = ready and day == nextDay
			tile.tick.Visible = done

			tile.frame.BackgroundColor3 = if current then Config.Theme.Emerald:Lerp(Config.Theme.Card, 0.35) elseif done then Config.Popup.Claimed else CARD
			ui.edge(tile.frame, if current then Config.Popup.Glow elseif tile.finale then Config.Theme.Gold else Config.Popup.Slate, if current or tile.finale then 3.5 else 2.5)
		end
	end

	questsButton.Activated:Connect(function()
		ui.pop(questsButton)
		ui.toggle(questsWindow)
	end)
	dailyButton.Activated:Connect(function()
		ui.pop(dailyButton)
		ui.toggle(dailyWindow)
	end)

	player.AttributeChanged:Connect(function(name)
		if name == "Quests" then
			refreshQuests()
		elseif name == "DailyLastDay" or name == "DailyDay" then
			refreshDaily()
		end
	end)
	refreshQuests()
	task.spawn(function()
		while true do
			refreshDaily() -- the day can roll over while playing
			task.wait(5)
		end
	end)

	-- pop up once for returning players; new players see the island first
	task.spawn(function()
		while not player:GetAttribute("DailyLastDay") do
			player.AttributeChanged:Wait()
		end
		task.wait(Config.Daily.PopupDelay)
		if (player:GetAttribute("DailyLastDay") or 0) == 0 or not streak() then
			return
		end
		for _, child in gui:GetChildren() do
			if child.Name:match("Window$") and child.Visible then
				return
			end
		end
		refreshDaily()
		ui.setOpen(dailyWindow, true)
	end)

	ui.feedbackRemote.OnClientEvent:Connect(function(kind, amount, message)
		if kind == "QuestReady" then
			ui.play("Unlock")
			ui.pop(questsButton)
			ui.shake(questsButton)
			ui.showToast(message, Color3.fromRGB(150, 255, 160))
		elseif kind == "Quest" or kind == "Daily" then
			local button = if kind == "Quest" then questsButton else dailyButton
			ui.play("Gift")
			ui.pop(button)
			ui.shake(button)
			ui.float(if amount > 0 then "+" .. amount .. " coins" else "REWARD!", Color3.fromRGB(255, 220, 60))
			ui.showToast(message, Color3.fromRGB(255, 200, 120))
		end
	end)
end
