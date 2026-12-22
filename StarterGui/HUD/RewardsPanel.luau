-- QUESTS and DAILY buttons and windows. HUDClient calls this once, after
-- ExtrasPanel (which provides ui.window and ui.dot).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local player = Players.LocalPlayer

local GREEN = Config.Theme.Emerald
local GREY = Config.Theme.Grey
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

	local function label(parent, position, size, maxSize)
		local text = make("TextLabel", { Position = position, Size = size, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left }, parent)
		style(text, maxSize)
		return text
	end
	local function card(list, order, height)
		local frame = make("Frame", { Size = UDim2.new(1, -10, 0, height), BackgroundColor3 = CARD, BorderSizePixel = 0, LayoutOrder = order }, list)
		make("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
		return frame
	end
	local function claimButton(parent, y)
		local button = panel("TextButton", "Claim", GREEN, UDim2.new(0.3, 0, 0, 44), UDim2.new(0.68, 0, 0, y), parent)
		style(button, 20)
		return button
	end

	-- ---------- quests ----------
	local questsWindow, questsList = ui.window("QuestsWindow", "QUESTS")
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, questsList)
	local rows = {}
	for index = 1, Config.Quests.Active do
		local frame = card(questsList, index, 62)
		local title = label(frame, UDim2.fromOffset(10, 4), UDim2.new(0.66, -14, 0, 22), 19)
		local reward = label(frame, UDim2.fromOffset(10, 27), UDim2.new(0.66, -14, 0, 14), 14)
		reward.TextColor3 = Color3.fromRGB(255, 220, 90)
		local track = make("Frame", { Position = UDim2.fromOffset(10, 45), Size = UDim2.new(0.66, -14, 0, 11), BackgroundColor3 = Config.Theme.Track, BorderSizePixel = 0 }, frame)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
		local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 }, track)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
		local claim = claimButton(frame, 9)
		claim.Activated:Connect(function()
			ui.pop(claim)
			ui.actionRemote:FireServer("ClaimQuest", index)
		end)
		rows[index] = { frame = frame, title = title, reward = reward, fill = fill, claim = claim }
	end

	local function refreshQuests()
		local list = HttpService:JSONDecode(player:GetAttribute("Quests") or "[]")
		local anyReady = false
		for index, row in rows do
			local quest = list[index]
			row.frame.Visible = quest ~= nil
			if quest then
				local ready = quest.progress >= quest.goal
				anyReady = anyReady or ready
				row.title.Text = quest.text
				row.reward.Text = "Reward: " .. (if quest.tier then Config.Tiers[quest.tier].Name .. " duck" else quest.coins .. " coins")
				row.fill.Size = UDim2.fromScale(quest.progress / quest.goal, 1)
				row.claim.Text = if ready then "CLAIM" else quest.progress .. "/" .. quest.goal
				row.claim.BackgroundColor3 = if ready then GREEN else GREY
			end
		end
		questDot.Visible = anyReady
	end

	-- ---------- daily streak ----------
	local dailyWindow, dailyList = ui.window("DailyWindow", "DAILY REWARDS")
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, dailyList)
	local top = card(dailyList, 0, 68)
	local status = label(top, UDim2.fromOffset(12, 8), UDim2.new(0.66, -16, 0, 30), 20)
	local streakTrack = make("Frame", { Position = UDim2.fromOffset(12, 46), Size = UDim2.new(0.66, -20, 0, 11), BackgroundColor3 = Config.Theme.Track, BorderSizePixel = 0 }, top)
	streakTrack:SetAttribute("Plain", true)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, streakTrack)
	local streakFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Config.Theme.Gold, BorderSizePixel = 0 }, streakTrack)
	streakFill:SetAttribute("Plain", true)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, streakFill)
	status.TextWrapped = true
	local claim = claimButton(top, 12)
	claim.Activated:Connect(function()
		ui.pop(claim)
		ui.actionRemote:FireServer("ClaimDaily")
	end)
	local days = {}
	for day, reward in Config.Daily.Rewards do
		local frame = card(dailyList, day, 40)
		local what = if reward.Coins then reward.Coins .. " coins" elseif reward.LuckSeconds then "2x luck, " .. reward.LuckSeconds // 60 .. " min" else "FREE " .. string.upper(Config.Tiers[reward.Tier].Name) .. " DUCK"
		local text = label(frame, UDim2.fromOffset(10, 6), UDim2.new(1, -20, 1, -12), 18)
		days[day] = { frame = frame, text = text, what = "Day " .. day .. ":  " .. what }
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
		claim.Text = if ready then "CLAIM" else "CLAIMED"
		streakFill.Size = UDim2.fromScale(claimed / #days, 1)
		claim.BackgroundColor3 = if ready then GREEN else GREY
		status.Text = if ready then "Day " .. nextDay .. " is ready!" else "Come back tomorrow for day " .. nextDay
		for day, row in days do
			local done = day <= claimed
			row.text.Text = row.what .. (if done then "  ✔" else "")
			row.frame.BackgroundColor3 = if ready and day == nextDay then Config.Theme.Gold elseif done then Config.Theme.Emerald:Lerp(Config.Theme.Card, 0.45) else CARD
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
