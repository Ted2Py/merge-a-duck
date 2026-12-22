-- Flat badge icons drawn from Frames, so they stay crisp at any size (no emoji
-- or uploaded images). Icons.draw(name, frame) fills a square frame; shape
-- coordinates below are percentages of that square.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))

local Icons = {}

local INK = Color3.fromRGB(40, 30, 60)
local WHITE = Color3.fromRGB(255, 255, 255)
local GOLD = Color3.fromRGB(255, 205, 40)
local AMBER = Color3.fromRGB(235, 150, 20)
local RED = Color3.fromRGB(235, 60, 70)
local GREEN = Color3.fromRGB(60, 200, 90)
local CREAM = Color3.fromRGB(255, 243, 214)
local BLUE = Color3.fromRGB(90, 160, 255)

-- x, y = centre; round = corner radius as a share of the short side
local function shape(holder, x, y, w, h, color, round, turn, outline)
	local part = Instance.new("Frame")
	part:SetAttribute("Plain", true) -- UIKit leaves it alone
	part.AnchorPoint = Vector2.new(0.5, 0.5)
	part.Position = UDim2.fromScale(x / 100, y / 100)
	part.Size = UDim2.fromScale(w / 100, h / 100)
	part.BackgroundColor3 = color
	part.BorderSizePixel = 0
	part.Rotation = turn or 0
	part.ZIndex = holder.ZIndex
	if round and round > 0 then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(round, 0)
		corner.Parent = part
	end
	if outline ~= false then
		local stroke = Instance.new("UIStroke")
		stroke.Color = INK
		stroke.Thickness = 1.5
		stroke.Parent = part
	end
	part.Parent = holder
	return part
end

local draw = {}

function draw.Shop(f) -- shopping bag with a coin
	shape(f, 50, 30, 36, 40, WHITE, 0.5, 0, false).BackgroundTransparency = 1
	local handle = f:GetChildren()[#f:GetChildren()]
	local ring = Instance.new("UIStroke")
	ring.Color, ring.Thickness = WHITE, 3
	ring.Parent = handle
	shape(f, 50, 62, 70, 60, WHITE, 0.16)
	shape(f, 50, 63, 34, 34, GOLD, 0.5)
	shape(f, 50, 63, 7, 17, AMBER, 0.3, 0, false)
end
function draw.Index(f) -- open book
	shape(f, 50, 55, 92, 70, AMBER, 0.14)
	shape(f, 30, 50, 38, 62, CREAM, 0.1, -4)
	shape(f, 70, 50, 38, 62, CREAM, 0.1, 4)
	for _, y in { 38, 50, 62 } do
		shape(f, 30, y, 24, 5, INK, 0.5, -4, false)
	end
	shape(f, 70, 47, 22, 22, GOLD, 0.5)
	shape(f, 82, 50, 12, 8, AMBER, 0.3)
end
function draw.Gifts(f)
	shape(f, 50, 65, 68, 52, RED, 0.1)
	shape(f, 50, 42, 84, 20, RED, 0.2)
	shape(f, 50, 59, 16, 64, GOLD, 0, 0, false)
	shape(f, 34, 22, 28, 20, GOLD, 0.5, 25)
	shape(f, 66, 22, 28, 20, GOLD, 0.5, -25)
	shape(f, 50, 28, 16, 16, AMBER, 0.5)
end
function draw.Quests(f) -- clipboard with ticks
	shape(f, 50, 54, 72, 84, AMBER, 0.14)
	shape(f, 50, 57, 56, 68, WHITE, 0.08)
	shape(f, 50, 14, 34, 18, CREAM, 0.3)
	for _, y in { 38, 57, 76 } do
		shape(f, 33, y, 13, 13, GREEN, 0.3)
		shape(f, 58, y, 28, 7, INK, 0.5, 0, false)
	end
end
function draw.Daily(f) -- calendar
	shape(f, 50, 55, 82, 76, WHITE, 0.14)
	shape(f, 50, 29, 82, 24, RED, 0.3)
	shape(f, 31, 18, 10, 24, CREAM, 0.5)
	shape(f, 69, 18, 10, 24, CREAM, 0.5)
	for row, y in { 54, 75 } do
		for column, x in { 28, 50, 72 } do
			local today = row == 2 and column == 2
			shape(f, x, y, if today then 20 else 13, if today then 20 else 13, if today then GOLD else INK, 0.3, 0, today)
		end
	end
end
function draw.Codes(f) -- ticket
	shape(f, 50, 50, 94, 60, GOLD, 0.16, -14)
	shape(f, 50, 50, 66, 34, CREAM, 0.12, -14, false)
	shape(f, 50, 50, 22, 22, RED, 0.15, -14)
	shape(f, 50, 50, 22, 22, RED, 0.15, 31, false)
end
function draw.Clover(f) -- shown while 2x Luck runs
	for _, leaf in { { 33, 33 }, { 67, 33 }, { 33, 65 }, { 67, 65 } } do
		shape(f, leaf[1], leaf[2], 40, 40, GREEN, 0.5)
	end
	shape(f, 50, 50, 18, 18, CREAM, 0.5)
end
function draw.Coins(f) -- two coins
	shape(f, 62, 40, 66, 66, AMBER, 0.5)
	shape(f, 42, 58, 72, 72, GOLD, 0.5)
	shape(f, 42, 58, 46, 46, AMBER, 0.5, 0, false)
	shape(f, 42, 58, 32, 32, GOLD, 0.5, 0, false)
	shape(f, 42, 58, 8, 22, CREAM, 0.5, 0, false)
end
function draw.Bag(f) -- the orb bag
	shape(f, 50, 62, 76, 66, CREAM, 0.4)
	shape(f, 50, 24, 40, 18, CREAM, 0.3)
	shape(f, 50, 33, 46, 10, AMBER, 0.5)
	shape(f, 50, 64, 30, 30, GOLD, 0.5)
end
local function egg(f, shell, spot) -- one shell, one spot colour
	shape(f, 50, 52, 70, 90, shell, 0.5)
	shape(f, 38, 40, 18, 18, spot, 0.5, 0, false)
	shape(f, 62, 57, 24, 24, spot, 0.5, 0, false)
	shape(f, 40, 73, 14, 14, spot, 0.5, 0, false)
end
function draw.Egg(f)
	egg(f, CREAM, GOLD)
end
function draw.Merge(f) -- two small ones join into a big one
	shape(f, 34, 60, 12, 38, WHITE, 0.5, 40)
	shape(f, 66, 60, 12, 38, WHITE, 0.5, -40)
	shape(f, 22, 76, 34, 34, CREAM, 0.5)
	shape(f, 78, 76, 34, 34, CREAM, 0.5)
	shape(f, 50, 32, 54, 54, GOLD, 0.5)
	shape(f, 50, 32, 28, 8, WHITE, 0.5, 0, false)
	shape(f, 50, 32, 8, 28, WHITE, 0.5, 0, false)
end
function draw.Rebirth(f) -- trophy
	for _, x in { 22, 78 } do
		local handle = shape(f, x, 32, 24, 28, GOLD, 0.5, 0, false)
		handle.BackgroundTransparency = 1
		local ring = Instance.new("UIStroke")
		ring.Color, ring.Thickness = GOLD, 3
		ring.Parent = handle
	end
	shape(f, 50, 66, 14, 24, AMBER, 0)
	shape(f, 50, 34, 56, 56, GOLD, 0.34)
	shape(f, 50, 84, 52, 16, GOLD, 0.3)
	shape(f, 50, 32, 18, 18, CREAM, 0.15, 45, false)
end
function draw.Duck(f) -- follow-duck switch
	shape(f, 52, 66, 72, 46, GOLD, 0.5)
	shape(f, 38, 36, 44, 44, GOLD, 0.5)
	shape(f, 14, 42, 24, 14, AMBER, 0.4)
	shape(f, 34, 31, 10, 10, INK, 0.5, 0, false)
	shape(f, 62, 66, 34, 20, AMBER, 0.5, 0, false)
end
-- the same speaker in both states: sound waves when on, a red cross when off
local function speaker(f)
	-- a dark silhouette first, then the white body on top, so it has one clean outline
	for _, layer in { { INK, 7 }, { WHITE, 0 } } do
		local color, grow = layer[1], layer[2]
		shape(f, 19, 50, 18 + grow, 30 + grow, color, 0.15, 0, false)
		for i = 0, 8 do
			shape(f, 29 + i * 2.6, 50, 4 + grow, 32 + i * 5 + grow, color, 0.3, 0, false)
		end
	end
end
function draw.SoundOn(f)
	speaker(f)
	-- two arcs made of overlapping dots
	for _, radius in { 17, 32 } do
		for angle = -44, 44, 5.5 do
			local turn = math.rad(angle)
			shape(f, 51 + math.cos(turn) * radius, 50 + math.sin(turn) * radius, 9, 9, WHITE, 0.5, 0, false)
		end
	end
end
function draw.SoundOff(f)
	speaker(f)
	for _, turn in { 45, -45 } do
		shape(f, 77, 50, 14, 46, INK, 0.5, turn, false)
		shape(f, 77, 50, 9, 41, RED, 0.5, turn, false)
	end
end
function draw.Sparkle(f)
	shape(f, 50, 50, 16, 100, WHITE, 0.5, 0, false)
	shape(f, 50, 50, 100, 16, WHITE, 0.5, 0, false)
	shape(f, 50, 50, 36, 36, WHITE, 0.2, 45, false)
end

-- drawing name -> GameConfig.HudImages name, where they differ
local ALIAS = { Coins = "Coin", Rebirth = "Trophy", Clover = "LuckBoost" }
-- what stands in while an icon has no uploaded art yet
local FALLBACK = { Gem = "Sparkle", Luck = "Clover", CoinBoost = "Coins", CoinPackSm = "Coins", CoinPackMd = "Coins", CoinPackLg = "Coins" }

-- Fills a square frame with the named icon, replacing what was there
function Icons.draw(name, holder)
	holder:ClearAllChildren()
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = holder
	-- uploaded art wins; the drawing below is the fallback
	if FALLBACK[name] and (Config.HudImages[name] or "") == "" then
		name = FALLBACK[name]
	end
	local key = ALIAS[name] or name
	local image = Config.HudImages[key]
	local tint, island
	if string.sub(key, 1, 3) == "Egg" then
		local which = if key == "Egg" then "Meadow" else string.sub(key, 4)
		for _, entry in Config.Islands do
			if entry.Key == which then
				island = entry
			end
		end
		image = Config.EggImages[which]
		if not image or image == "" then
			image = Config.HudImages.Egg
			tint = island and island.Color:Lerp(Color3.new(1, 1, 1), 0.2)
		end
	end
	if image and string.match(image, "^rbxassetid://%d+") then
		local picture = Instance.new("ImageLabel")
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.5)
		picture.Size = UDim2.fromScale(Config.HudImageZoom, Config.HudImageZoom)
		picture.BackgroundTransparency = 1
		picture.ScaleType = Enum.ScaleType.Fit
		picture.Image = image
		if tint then
			picture.ImageColor3 = tint
		end
		picture.ZIndex = holder.ZIndex
		picture.Parent = holder
		return
	end
	if island then
		egg(holder, island.Color, CREAM)
	else
		draw[name](holder)
	end
end

-- An empty, see-through frame to draw into
function Icons.holder(parent, position, size, zindex)
	local frame = Instance.new("Frame")
	frame.Name = "Icon"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = position
	frame.Size = size
	frame.BackgroundTransparency = 1
	frame.ZIndex = zindex or parent.ZIndex
	frame.Parent = parent
	return frame
end

return Icons
