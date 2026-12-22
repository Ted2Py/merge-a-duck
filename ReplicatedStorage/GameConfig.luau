-- Every tunable gameplay number lives here (CLAUDE.md rule 1).
local GameConfig = {}

GameConfig.StartingCoins = 50 -- enough for the first egg straight away
GameConfig.StarterDuckTier = 1

-- ============ SHORT NUMBERS ============
-- 9999, then 10.0K, 1.0M, 2.08B, 1.00T, 1.00Qa
GameConfig.Numbers = {
	From = 1e4, -- smaller numbers are written out
	Suffixes = { "K", "M", "B", "T", "Qa", "Qi" },
	Decimals = { 1, 1, 2, 2, 2, 2 },
}
function GameConfig.Short(number)
	local look = GameConfig.Numbers
	if number < look.From then
		return tostring(math.floor(number))
	end
	local value, step = number / 1000, 1
	-- move up as soon as rounding would print 1000 of the smaller unit
	while step < #look.Suffixes and value >= 1000 - 0.5 / 10 ^ look.Decimals[step] do
		value /= 1000
		step += 1
	end
	return string.format("%." .. look.Decimals[step] .. "f", value) .. look.Suffixes[step]
end

-- Eggs: price = BaseCost * CostGrowth ^ (eggs bought since the last rebirth), rounded
GameConfig.Egg = {
	BaseCost = 50,
	CostGrowth = 1.22,
	BuyCooldown = 0.6,
	PromptDistance = 10,
}

-- Orb sell value = BaseSellValue * tier Multiplier * rebirth multiplier
GameConfig.BaseSellValue = 5

-- ============ LOCKED ISLANDS ============
-- The position in this list is stored on each duck hatched there, so only add
-- new islands at the END. Odds are percents per tier and must add up to 100;
-- a 0 means that rarity never comes out of the egg.
-- CoinMultiplier: ducks from this egg drop orbs worth this many times more.
GameConfig.Islands = {
	{ Key = "Volcano",
		Accessories = { "Horns", "LavaTail" }, Name = "Volcano Island", EggName = "Volcano Egg", RebirthsRequired = 1,
		EggCost = 1500, CostGrowth = 1.28, CoinMultiplier = 2,
		Odds = { 0, 62, 27, 8.5, 2, 0.5 }, Promise = "NO COMMONS!", CrystalValue = 30, Color = Color3.fromRGB(255, 110, 30), Tint = Color3.fromRGB(255, 225, 200) },
	{ Key = "Galaxy",
		Accessories = { "SaturnRing", "OrbitStars" }, Name = "Galaxy Island", EggName = "Galaxy Egg", RebirthsRequired = 3,
		EggCost = 20000, CostGrowth = 1.28, CoinMultiplier = 4,
		Odds = { 0, 0, 72, 20, 6.5, 1.5 }, Promise = "RARE OR BETTER!", CrystalValue = 100, Color = Color3.fromRGB(180, 100, 255), Tint = Color3.fromRGB(210, 195, 255) },
	-- MutationBoost multiplies every mutation chance for eggs hatched here
	{ Key = "Cloud",
		Accessories = { "Wings", "Halo" }, Name = "Cloud Island", EggName = "Heaven Egg", RebirthsRequired = 6,
		EggCost = 200000, CostGrowth = 1.3, CoinMultiplier = 8, MutationBoost = 2,
		Odds = { 0, 0, 0, 82, 15, 3 }, Promise = "EPIC OR BETTER!", CrystalValue = 400, Color = Color3.fromRGB(255, 215, 100), Tint = Color3.fromRGB(232, 220, 184) },
	{ Key = "Frozen",
		Accessories = { "IceCrown" }, Name = "Frozen Island", EggName = "Glacier Egg", RebirthsRequired = 2,
		EggCost = 6000, CostGrowth = 1.28, CoinMultiplier = 3,
		Odds = { 0, 45, 40, 12, 2.4, 0.6 }, Promise = "NO COMMONS!", CrystalValue = 60, Color = Color3.fromRGB(140, 220, 255), Tint = Color3.fromRGB(215, 238, 255) },
	{ Key = "Jungle",
		Accessories = { "LeafCrest" }, Name = "Jungle Island", EggName = "Ancient Egg", RebirthsRequired = 4,
		EggCost = 60000, CostGrowth = 1.29, CoinMultiplier = 6,
		Odds = { 0, 0, 50, 38, 9.5, 2.5 }, Promise = "RARE OR BETTER!", CrystalValue = 200, Color = Color3.fromRGB(50, 205, 110), Tint = Color3.fromRGB(220, 250, 215) },
}

-- The always-open island that holds the basic egg. It is not in the list above:
-- its ducks count as hub ducks (origin 0) and pay x1.
GameConfig.Meadow = { Key = "Meadow", Name = "Meadow Island", RebirthsRequired = 0, CrystalValue = 8, Color = Color3.fromRGB(120, 225, 90), Tint = Color3.fromRGB(245, 255, 235) }

-- an island by its number; 0 is the Meadow
function GameConfig.Place(index)
	return if index == 0 then GameConfig.Meadow else GameConfig.Islands[index]
end

-- The ONE place island locks are decided. islandId is the island's Key ("Meadow",
-- "Volcano", ...). Every script asks these two; none compares numbers itself.
function GameConfig.GetIslandRequiredRebirths(islandId)
	if islandId == GameConfig.Meadow.Key then
		return GameConfig.Meadow.RebirthsRequired
	end
	for _, island in GameConfig.Islands do
		if island.Key == islandId then
			return island.RebirthsRequired
		end
	end
	error("unknown island " .. tostring(islandId))
end

function GameConfig.IsIslandUnlocked(rebirths, islandId)
	return rebirths >= GameConfig.GetIslandRequiredRebirths(islandId)
end

-- A locked island pushes you back only on the island itself or on its bridge past
-- the gate. Margin / BridgeMargin: studs beyond the edge that still count.
GameConfig.IslandLock = { Margin = 1.5, BridgeMargin = 2, PastGate = 1.5 }

-- how far along the game an island is (0 = hub or Meadow)
function GameConfig.OriginRank(origin)
	local island = GameConfig.Islands[origin]
	return if island then island.RebirthsRequired else 0
end

-- locked teaser arch behind Cloud Island
GameConfig.World2 = { Text = "WORLD 2 — COMING SOON" }

-- ============ ISLAND CRYSTALS ============
-- Walk up to one and it bursts into orbs only you can collect. Each orb is
-- worth the island's CrystalValue (above) before the rebirth multiplier.
GameConfig.Crystals = {
	PerIsland = 4,
	Distance = 16, -- studs from the island centre
	TriggerRadius = 6,
	Cooldown = 30, -- seconds, per player and crystal
	Orbs = 6,
	Scatter = 4.5,
	Lifetime = 20, -- uncollected orbs vanish
	PickupDelay = 0.8, -- so you see the burst before picking it up
}

-- ============ FOLLOWER DUCK ============
GameConfig.Follower = {
	Scale = 0.85, -- size compared with the same duck on a plot
	Back = 4.5, -- studs behind the player
	Side = 2,
	Sharpness = 6, -- higher follows more tightly
	SnapDistance = 40, -- farther than this it jumps to you
	HopHeight = 0.7,
	HopSpeed = 9,
}

-- ============ PLOT FLOCK ============
GameConfig.Flock = {
	Speed = 1.7, -- studs per second
	PauseMin = 0.8,
	PauseMax = 3.5,
	Margin = 2.2, -- never closer than this to the plot edge
	Spacing = 2.8, -- ducks push apart inside this distance
	TurnSharpness = 8,
	WaddleDegrees = 9,
	WaddleSpeed = 9,
	HopHeight = 1.2,
	HopTime = 0.45,
	QuackChance = 0.3, -- share of orb drops that get a hop and a pop-up
	QuackGap = 0.7, -- at least this long between two pop-ups
	OrbFlyTime = 0.3,
}

-- ============ REBIRTH REWARDS ============
-- On top of the coin multiplier (GameConfig.Rebirth). Duck slots are in GameConfig.Ducks.
GameConfig.RebirthBonus = {
	SpeedPerRebirth = 0.10, -- +10% walk speed
	LuckPerRebirth = 0.05, -- +5% on the rarer tiers of every egg
	-- badge above the head; the last entry reached is used
	Badges = {
		{ Rebirths = 1, Color = Color3.fromRGB(235, 160, 90) },
		{ Rebirths = 3, Color = Color3.fromRGB(150, 230, 255) },
		{ Rebirths = 6, Color = Color3.fromRGB(255, 210, 50) },
	},
}

-- ============ MUTATIONS ============
-- Rolled once on every egg hatch, on top of rarity. Chance is a percent; the
-- chances are exclusive (a duck has at most one). The position in this list is
-- stored on the duck, so only add new mutations at the END, best last: merging
-- keeps the best mutation of the ducks used.
GameConfig.Mutations = {
	{ Name = "Golden", Short = "G", Accent = "Crown", Chance = 10, Multiplier = 2, Color = Color3.fromRGB(255, 196, 20) },
	{ Name = "Shiny", Short = "S", Accent = "Twinkle", Chance = 3, Multiplier = 3.5, Color = Color3.fromRGB(150, 240, 255) },
	{ Name = "Rainbow", Short = "R", Accent = "Rainbow", Chance = 0.5, Multiplier = 6, Color = Color3.fromRGB(255, 90, 200),
		Rainbow = true, Announce = true },
}
GameConfig.MutationLook = { RingRadius = 0.72, Stars = 3, OrbitSpeed = 1.4, RainbowSpeed = 0.35, ParticleRate = 3 }

-- ============ ISLAND EGG MODELS ============
-- Colours of each island's 3D egg (built by DuckBuilder.islandEgg)
GameConfig.EggLooks = {
	Volcano = { Shell = Color3.fromRGB(38, 26, 32), Glow = Color3.fromRGB(255, 120, 20), Ember = Color3.fromRGB(255, 70, 20), Rock = Color3.fromRGB(55, 38, 40) },
	Frozen = { Shell = Color3.fromRGB(150, 215, 255), Material = Enum.Material.Ice, Crystal = Color3.fromRGB(120, 205, 255), Frost = Color3.fromRGB(235, 250, 255) },
	Galaxy = { Shell = Color3.fromRGB(46, 18, 92), Ring = Color3.fromRGB(255, 205, 70), Glow = Color3.fromRGB(205, 120, 255) },
	Jungle = { Shell = Color3.fromRGB(20, 140, 92), Vine = Color3.fromRGB(52, 105, 40), Leaf = Color3.fromRGB(245, 195, 50) },
	Cloud = { Shell = Color3.fromRGB(250, 246, 235), Feather = Color3.fromRGB(255, 255, 255), Tip = Color3.fromRGB(255, 232, 160), Halo = Color3.fromRGB(214, 172, 60) },
}

-- ============ PASS 14: HUB, EVENTS, ONBOARDING ============
GameConfig.HubReach = 12 -- extra studs the server allows beyond a monument's prompt
GameConfig.MergeFX = {
	Seconds = 0.75, -- the vortex, before the new duck appears
	Turns = 1.5,
	Lift = 3, -- studs the ducks rise while they swirl in
	Text = "+POWER!",
	RingSize = 16, -- shockwave diameter
}
-- 5 ducks of one rarity and finish make 1 of the next finish (Golden, Shiny, Rainbow)
-- The two machines stand side by side in an alcove at the back of the hub, clear
-- of every plot entrance. PromptOffset is where the button floats: up and in front.
GameConfig.Alcove = { Center = Vector3.new(0, 0, -12), Size = Vector3.new(23, 0.12, 12),
	Color = Color3.fromRGB(58, 66, 96), Trim = Color3.fromRGB(255, 196, 40) }
GameConfig.Fusion = { Required = 5, Cooldown = 1.5, Position = Vector3.new(-5.7, 0, -12), PromptDistance = 12,
	PromptOffset = Vector3.new(0, 3.5, 6), SignHeight = 12.4 }
GameConfig.Boost = {
	Gems = 3,
	Seconds = 5 * 60,
	Cooldown = 2,
	Position = Vector3.new(5.7, 0, -12),
	PromptDistance = 12,
	PromptOffset = Vector3.new(0, 3.5, 5),
	SignHeight = 12.4, -- level with the Fusion Machine's
	Multiplier = 2,
	Kinds = {
		Luck = { Name = "2x LUCK", Color = Color3.fromRGB(80, 235, 140) },
		Coins = { Name = "2x COINS", Color = Color3.fromRGB(255, 205, 60) },
	},
}
GameConfig.Chase = {
	EveryMin = 3 * 60,
	EveryMax = 4 * 60,
	Lifetime = 60, -- the duck leaves if nobody catches it
	Speed = 15,
	DashSpeed = 28, -- after being hit
	MinRadius = 8, -- runs around the hub between these distances from the middle
	MaxRadius = 34,
	MinRun = 18,
	Height = 3.4, -- studs
	Hits = 3,
	HitGap = 0.8, -- seconds between counted hits
	TouchRadius = 5,
	TapRange = 60,
	Orbs = 14,
	MinOrbValue = 30,
	ValueTimes = 3, -- orb value = best unlocked island's crystal value x this
	GemChance = 0.10,
}
-- collecting, crystals and quacking build a sell bonus that fades when idle
GameConfig.Combo = {
	Max = 1.5,
	Show = 1.1, -- the badge appears from here
	PerOrb = 0.01,
	PerCrystal = 0.06,
	PerQuack = 0.004,
	IdleSeconds = 4,
	DecayPerSecond = 0.04,
}
GameConfig.Tutorial = {
	Steps = {
		{ Key = "Egg", Text = "Hatch an Egg", Hint = "Tap BUY EGG" },
		{ Key = "Collect", Text = "Collect Coins or Crystals", Hint = "Walk over the orbs on your plot" },
		{ Key = "Merge", Text = "Merge 3 Ducks", Hint = "Get 3 alike, then tap MERGE" },
		-- Optional = seconds before it ticks itself off; keep it last
		{ Key = "Explore", Text = "Check INDEX or REBIRTH", Hint = "Optional: take a peek to finish", Optional = 20 },
	},
	-- shown on the Hatch and Merge steps while the next egg is out of reach
	SellHint = "Step on SELL to get coins",
	EarnHint = "Grab orbs, then SELL them for coins",
	SellAt = 6, -- orbs carried before the arrow points at SELL
	Reward = { Coins = 750, Tier = 3 },
	Gold = Color3.fromRGB(255, 200, 40),
}

-- true while a server-wide boost from the Totem is running
function GameConfig.ServerBoost(kind)
	local ends = game:GetService("ReplicatedStorage"):GetAttribute("Boost" .. kind .. "EndsAt")
	return (ends or 0) > workspace:GetServerTimeNow()
end

-- the player's own luck boost and the server's add up: 2x + 2x = 3x
function GameConfig.LuckFactor(personal, server)
	return 1 + (if personal then GameConfig.Shop.LuckBoost.Multiplier - 1 else 0)
		+ (if server then GameConfig.Boost.Multiplier - 1 else 0)
end

function GameConfig.PlayerLuck(player)
	return GameConfig.LuckFactor((player:GetAttribute("LuckSeconds") or 0) > 0, GameConfig.ServerBoost("Luck"))
end

-- ============ EVENTS AND RETENTION ============
GameConfig.GoldenEvent = {
	Every = 10 * 60, -- seconds between event starts
	Duration = 60,
	OrbMultiplier = 3,
	Tint = Color3.fromRGB(255, 240, 190), -- screen colour while it runs
}
-- the pill at the top of the screen while the Golden Event runs
GameConfig.GoldenBanner = {
	Text = "GOLDEN EVENT  ·  %dx ORBS",
	Width = 270, -- pixels; narrower screens shrink it
	Height = 34,
	Color = Color3.fromRGB(15, 23, 42),
	Trim = Color3.fromRGB(255, 200, 60),
	Slide = 0.3, -- seconds to slide in and out
	Drop = 22, -- pixels it slides down from
}
-- the "Travel" button and its drop-down list; 0 is the Hub, -1 the Meadow,
-- the rest are numbers in GameConfig.Islands
GameConfig.TravelMenu = {
	Order = { 0, -1, 1, 4, 2, 5, 3 },
	HubName = "Hub / Plot",
	Width = 116,
	Height = 26,
	ListWidth = 156,
	RowHeight = 28,
	Gap = 3,
}
GameConfig.Announce = {
	MinTier = 5, -- Legendary and up, and mutations marked Announce, go to the whole server
	Seconds = 3.5,
	Confetti = 40,
}
-- Free gifts for time played this visit (the timer restarts each visit).
-- A reward is any mix of: Coins, Gems, LuckSeconds (2x luck), CoinSeconds
-- (2x coins), Tier (a duck of that rarity, with Mutation for its finish),
-- Egg (a free hatch of that island's egg) and Skin. GameConfig.RewardText
-- writes the words for it. Daily rewards below use the same fields.
GameConfig.Gifts = {
	{ Minutes = 2, Coins = 150 },
	{ Minutes = 5, LuckSeconds = 3 * 60 },
	{ Minutes = 10, Coins = 1000 },
	{ Minutes = 15, Tier = 3 },
	{ Minutes = 20, CoinSeconds = 5 * 60 },
	{ Minutes = 30, Gems = 1 },
	{ Minutes = 40, Coins = 5000 },
	{ Minutes = 50, LuckSeconds = 10 * 60 },
	{ Minutes = 60, Egg = 1 }, -- number in GameConfig.Islands; free even if still locked
	{ Minutes = 75, Gems = 2 },
	{ Minutes = 90, Tier = 4, Gems = 3 },
}

-- ============ GAME FEEL ============
GameConfig.Bob = { Height = 0.22, Speed = 2.6, TiltDegrees = 5, MaxDistance = 160 }
-- every hatch plays in front of the camera: the island's own egg shakes harder
-- and harder, bursts in the rarity colour and the duck pops in. Rare ducks use
-- GameConfig.Showcase for a longer, bigger version.
GameConfig.HatchSeconds = 1.4
GameConfig.Hatch = { Burst = 0.6, Distance = 7, Scale = 0.42, EggHeight = 3.4, Beams = 6 }
-- sounds that may overlap themselves get this many players, used in turn
GameConfig.SoundPool = { Quack = 8 }
-- Background music. Swap the Id to change the track.
GameConfig.Music = { Id = 1841885938, Volume = 0.18 }

-- ============ LOOKS ============
GameConfig.Clouds = { DegreesPerSecond = 0.7, BobHeight = 0.6 }
GameConfig.UIStyle = {
	BorderThickness = 2.5,
	BorderColor = Color3.fromRGB(28, 24, 48),
	Shade = 0.72, -- bottom of each button is this much as bright as the top
	PressScale = 0.92,
	ShadowDrop = 4, -- pixels the drop shadow sits below a button
	ShadowTransparency = 0.55,
	ShineEvery = 3.2, -- seconds between shimmer sweeps on the main buttons
	ShineTime = 0.7,
}

-- Duck aura skins, bought once with coins and worn by every duck on your plot
GameConfig.Skins = {
	Golden = { Order = 1, Name = "Golden Glow", Price = 2500, Color = Color3.fromRGB(255, 200, 40),
		Reflectance = 0.25, ParticleRate = 2 },
	Cyber = { Order = 2, Name = "Cyber", Price = 7500, Color = Color3.fromRGB(40, 230, 255),
		ParticleRate = 0, PulseSpeed = 4 },
	Lava = { Order = 3, Name = "Lava", Price = 20000, Color = Color3.fromRGB(255, 90, 20),
		ParticleRate = 3, Rise = 3 },
	Galaxy = { Order = 4, Name = "Galaxy", Price = 50000, Color = Color3.fromRGB(215, 90, 255),
		ParticleRate = 2, Stars = 3, OrbitSpeed = 2.2 },
	-- not for sale: the last Index milestone gives it
	Crowned = { Order = 5, Name = "Crowned Gold", Price = 0, Milestone = 24, Unlock = "Index 24", Color = Color3.fromRGB(255, 225, 90),
		Reflectance = 0.4, ParticleRate = 3 },
	-- hats and gear (shapes in DuckBuilder); none are for sale
	Pirate = { Order = 6, Name = "Pirate", Price = 0, Milestone = 8, Unlock = "Index 8", Color = Color3.fromRGB(215, 45, 55), ParticleRate = 0 },
	Ninja = { Order = 7, Name = "Ninja", Price = 0, Milestone = 12, Unlock = "Index 12", Color = Color3.fromRGB(70, 75, 100), ParticleRate = 0 },
	Astronaut = { Order = 8, Name = "Astronaut", Price = 0, Milestone = 18, Unlock = "Index 18", Color = Color3.fromRGB(215, 230, 245), ParticleRate = 0 },
	Wizard = { Order = 9, Name = "Wizard", Price = 0, Unlock = "Daily Day 7", Color = Color3.fromRGB(125, 70, 220), ParticleRate = 2 },
	Crystal = { Order = 10, Name = "Crystal", Price = 0, Unlock = "Fuse once", Color = Color3.fromRGB(100, 235, 255), ParticleRate = 2 },
}
GameConfig.FusionSkin = "Crystal" -- given with a player's first fusion

-- ============ REBIRTH PERKS ============
-- Each rebirth earns tokens (counted from all rebirths so far).
GameConfig.TokensPerRebirth = 2
GameConfig.Perks = {
	Speed = { Order = 1, Name = "+WalkSpeed", About = "+2 walk speed", Cost = 1, MaxLevel = 5, PerLevel = 2 },
	Slot = { Order = 2, Name = "+1 Duck Slot", About = "one more duck", Cost = 1, MaxLevel = 5, PerLevel = 1 },
	Magnet = { Order = 3, Name = "Magnet Radius", About = "+1.5 pickup reach", Cost = 1, MaxLevel = 4, PerLevel = 1.5 },
	-- every mutation chance x (1 + level x PerLevel)
	Mutation = { Order = 4, Name = "Mutation Luck", About = "+15% mutations", Cost = 2, MaxLevel = 5, PerLevel = 0.15 },
	-- raises GameConfig.Combo.Max: x1.5 up to x2.0
	Combo = { Order = 5, Name = "Combo Cap", About = "+0.1 max combo", Cost = 2, MaxLevel = 5, PerLevel = 0.1 },
}

function GameConfig.PerkBonus(key, level)
	return (level or 0) * GameConfig.Perks[key].PerLevel
end

-- an island's mutation boost with the Mutation Luck perk on top
function GameConfig.MutationBoost(islandBoost, perkLevel)
	return (islandBoost or 1) * (1 + GameConfig.PerkBonus("Mutation", perkLevel))
end
GameConfig.BaseWalkSpeed = 16

-- ============ LEADERBOARDS ============
GameConfig.Leaderboard = {
	Refresh = 3, -- seconds between board updates
	Rows = 6,
	-- all-time scores, written when a player saves
	GlobalCoinsStore = "DuckSimTopCoins_v1",
	GlobalRebirthsStore = "DuckSimTopRebirths_v1",
	GlobalIndexStore = "DuckSimTopIndex_v1",
	GlobalTimeStore = "DuckSimTopTime_v1", -- seconds played
	-- each board's frame and title colour
	Accents = {
		Coins = Color3.fromRGB(250, 185, 35),
		Rebirths = Color3.fromRGB(45, 190, 255),
		Index = Color3.fromRGB(40, 205, 125),
		Time = Color3.fromRGB(200, 95, 255),
	},
	GlobalRefresh = 90, -- seconds between all-time reads
	-- two boards each side of the hub, all turned towards FaceTo (the spawn)
	Spots = {
		Coins = Vector3.new(-19, 0, 7),
		Index = Vector3.new(-18, 0, -9),
		Rebirths = Vector3.new(19, 0, 7),
		Time = Vector3.new(18, 0, -9),
	},
	FaceTo = Vector3.new(0, 0, 26),
	Titles = { Index = "TOP INDEX", Time = "TOP TIME PLAYED" }, -- the boards built from a copy
}

-- "3h 12m" or "12m"
function GameConfig.PlayTime(seconds)
	local minutes = math.floor(seconds / 60)
	return if minutes >= 60 then minutes // 60 .. "h " .. minutes % 60 .. "m" else minutes .. "m"
end

-- ============ QUESTS ============
-- Three are active at once. A claimed quest is replaced by the next one in this
-- list; after the last it starts over with Goal and Coins grown by CycleGrowth.
-- Stat: Hatch (eggs bought), Merge, Sell (coins earned), Collect (orbs picked up),
-- Rebirth (total rebirths, not counted per quest). Once = never comes back.
GameConfig.Quests = {
	Active = 5,
	CycleGrowth = 0.5,
	-- Island = only offered once that island is unlocked (number in GameConfig.Islands).
	-- The first number in Text is replaced by the goal.
	Pool = {
		{ Key = "Eggs", Text = "Hatch 5 eggs", Stat = "Hatch", Goal = 5, Coins = 150 },
		{ Key = "Merges", Text = "Merge 2 times", Stat = "Merge", Goal = 2, Coins = 250 },
		{ Key = "Mutant", Text = "Trigger mutations: 1", Stat = "Mutation", Goal = 1, Coins = 400 },
		{ Key = "Sales", Text = "Sell 200 coins of orbs", Stat = "Sell", Goal = 200, Coins = 100 },
		{ Key = "Volcano", Text = "Unlock Volcano Island", Stat = "Rebirth", Goal = 1, Coins = 1000, Once = true },
		{ Key = "VolcanoEggs", Text = "Hatch 3 Volcano eggs", Stat = "HatchVolcano", Island = 1, Goal = 3, Coins = 1500 },
		{ Key = "Orbs", Text = "Collect 50 orbs", Stat = "Collect", Goal = 50, Coins = 150 },
		{ Key = "Crystals", Text = "Harvest 3 island crystals", Stat = "Crystal", Island = 1, Goal = 3, Coins = 1200 },
		{ Key = "GalaxyEggs", Text = "Hatch 3 Galaxy eggs", Stat = "HatchGalaxy", Island = 2, Goal = 3, Coins = 15000 },
		{ Key = "BigMerges", Text = "Merge 5 times", Stat = "Merge", Goal = 5, Coins = 900 },
		{ Key = "CloudEggs", Text = "Hatch 3 Cloud eggs", Stat = "HatchCloud", Island = 3, Goal = 3, Coins = 150000 },
		{ Key = "FrozenEggs", Text = "Hatch 3 Glacier eggs", Stat = "HatchFrozen", Island = 4, Goal = 3, Coins = 5000 },
		{ Key = "JungleEggs", Text = "Hatch 3 Ancient eggs", Stat = "HatchJungle", Island = 5, Goal = 3, Coins = 45000 },
		{ Key = "BigSales", Text = "Sell 2000 coins of orbs", Stat = "Sell", Goal = 2000, Coins = 0, Tier = 3 },
	},
}

-- ============ DAILY LOGIN STREAK ============
-- One claim per day (days change at midnight UTC). Missing a day restarts at day 1.
-- The last day is the finale and gets its own big card.
GameConfig.Daily = {
	DayLength = 24 * 60 * 60,
	PopupDelay = 3, -- seconds after joining, returning players only
	Rewards = {
		{ Coins = 750 },
		{ Coins = 1000, LuckSeconds = 10 * 60 },
		{ Tier = 3, Coins = 1500 },
		{ Gems = 2, CoinSeconds = 10 * 60 },
		{ Coins = 5000, LuckSeconds = 15 * 60 },
		{ Tier = 4, Gems = 2 },
		{ Tier = 5, Mutation = 3, Gems = 5, LuckSeconds = 15 * 60, CoinSeconds = 15 * 60, Skin = "Wizard" },
	},
}

-- the words for a reward, one part per line unless `joiner` is given
function GameConfig.RewardText(reward, joiner)
	local parts = {}
	if reward.Tier then
		local mutation = GameConfig.Mutations[reward.Mutation or 0]
		table.insert(parts, (if mutation then mutation.Name .. " " else "") .. GameConfig.Tiers[reward.Tier].Name .. " duck")
	end
	if reward.Egg then
		table.insert(parts, "Free " .. GameConfig.Islands[reward.Egg].EggName)
	end
	if reward.Gems then
		table.insert(parts, reward.Gems .. (if reward.Gems == 1 then " Gem" else " Gems"))
	end
	if reward.Coins then
		local amount = tostring(reward.Coins):reverse():gsub("%d%d%d", "%0,"):reverse():gsub("^,", "")
		table.insert(parts, amount .. " coins")
	end
	if reward.LuckSeconds and reward.LuckSeconds == reward.CoinSeconds then
		table.insert(parts, reward.LuckSeconds // 60 .. "m 2x luck+coins")
	else
		if reward.LuckSeconds then
			table.insert(parts, reward.LuckSeconds // 60 .. "m 2x luck")
		end
		if reward.CoinSeconds then
			table.insert(parts, reward.CoinSeconds // 60 .. "m 2x coins")
		end
	end
	if reward.Skin then
		table.insert(parts, GameConfig.Skins[reward.Skin].Name .. " skin")
	end
	return table.concat(parts, joiner or "\n")
end

-- one picture chip per part of a reward: { Icon, Text, Color }
function GameConfig.RewardChips(reward)
	local chips = {}
	local function add(icon, text, color)
		table.insert(chips, { Icon = icon, Text = text, Color = color })
	end
	-- duck rewards carry what to draw as a live 3D picture
	if reward.Tier then
		local mutation = GameConfig.Mutations[reward.Mutation or 0]
		local tier = GameConfig.Tiers[reward.Tier]
		local last = if reward.Skin then GameConfig.Skins[reward.Skin].Name else tier.Name
		add("Duck", (if mutation then mutation.Name .. " " else "") .. last, if mutation then mutation.Color else tier.Color)
		chips[#chips].Duck = { Tier = reward.Tier, Mutation = reward.Mutation, Skin = reward.Skin }
	end
	if reward.Egg then
		local island = GameConfig.Islands[reward.Egg]
		add("Egg" .. island.Key, island.Key .. " egg", island.Color)
	end
	if reward.Gems then
		add("Gem", "x" .. reward.Gems, Color3.fromRGB(150, 100, 255))
	end
	if reward.Coins then
		add("Coins", GameConfig.Short(reward.Coins), Color3.fromRGB(240, 170, 30))
	end
	if reward.LuckSeconds then
		add("Luck", reward.LuckSeconds // 60 .. "m luck", Color3.fromRGB(60, 200, 110))
	end
	if reward.CoinSeconds then
		add("CoinBoost", reward.CoinSeconds // 60 .. "m 2x", Color3.fromRGB(245, 190, 40))
	end
	if reward.Skin and not reward.Tier then
		add("Duck", GameConfig.Skins[reward.Skin].Name .. " skin", GameConfig.Skins[reward.Skin].Color)
		chips[#chips].Duck = { Tier = 1, Skin = reward.Skin }
	end
	return chips
end

-- the HUD icon that stands for a reward (its most exciting part)
function GameConfig.RewardIcon(reward)
	return if reward.Egg then "Egg" .. GameConfig.Islands[reward.Egg].Key elseif reward.Tier then "Duck" elseif reward.Gems then "Gem"
		elseif reward.Coins then "Coins" elseif reward.LuckSeconds then "Clover" else "Coins"
end

-- ============ HUD LAYOUT AND PANEL MOTION ============
GameConfig.Menu = {
	Order = { "Shop", "Index", "Gifts", "Quests", "Daily", "Codes" }, -- 2 per row
	-- the follow-duck switch sits under the hide arrow
	CellOfHeight = 0.16, CellOfWidth = 0.15, MinCell = 46, MaxCell = 72, Gap = 6,
	ToggleSize = 36, -- the little arrows that hide each side bar
	Left = 10, TopLandscape = 0.16, TopPortrait = 0.31, MinTop = 52,
}
GameConfig.PanelMotion = { Open = 0.22, Close = 0.12, Scale = 0.85, Slide = 0.05, Backdrop = 0.55 }
GameConfig.ActionsHeight = { Landscape = 0.5, Portrait = 0.42 } -- Buy Egg / Merge / Rebirth column

-- ============ MAP EDGES ============
-- there are no edge walls: anyone who drops below FallY is put back at spawn
GameConfig.Bounds = { FallY = -5 }

-- ============ HATCH STRIP ============
-- Egg Odds, Auto and the x1/x2/x3 pills beside the BUY EGG column (pixels)
GameConfig.ActionStrip = { Width = 60, Row = 34, Pill = 26, Gap = 3 }
GameConfig.StripToggle = 22 -- height of the arrow that folds the strip away

-- ============ TOGGLES ============
-- Buttons flip at once and send the latest choice at most every Send seconds;
-- the server applies at most one per Apply seconds and never drops the last.
-- After Give seconds without agreement the button shows the server's value.
GameConfig.Toggle = { Send = 0.25, Apply = 0.2, Give = 3 }

-- ============ BUFF BAR ============
-- one square per running boost, in the top-right corner (pixels)
GameConfig.BuffBar = {
	Size = 44, Gap = 6, Margin = 8, Top = 6,
	PlayerListSpace = 240, -- kept clear on PC, where the player list sits
	TipWidth = 268,
	TapSeconds = 3, -- a tapped tooltip stays this long
	Buffs = {
		Luck = { Order = 1, Icon = "Luck", Name = "Luck", Color = Color3.fromRGB(80, 235, 140) },
		Coins = { Order = 2, Icon = "CoinBoost", Name = "Coins", Color = Color3.fromRGB(255, 205, 60) },
	},
}
-- island pills in the Egg Odds card: 0 = Meadow, others number GameConfig.Islands
GameConfig.OddsTabs = { 0, 1, 4, 2, 5, 3 }

-- ============ PLOT NAMEPLATES ============
GameConfig.Nameplate = {
	Width = 12, -- studs
	Height = 2.2,
	Up = 8.5, -- studs above the plot floor
	MaxDistance = 110, -- farther nameplates are hidden
	OnTop = true, -- the floating name draws over water and scenery
	Owned = Color3.fromRGB(255, 255, 255),
	OwnMark = "★ ", -- in front of your own plot's name, on your screen
	Neutral = Color3.fromRGB(150, 158, 176), -- borders of an empty plot
	Empty = Color3.fromRGB(255, 255, 255),
	Plaque = Color3.fromRGB(15, 23, 42), -- backing of the sign and nameplate
	PlaqueTransparency = 0,
	BillboardTrim = 2.5, -- edge of the floating pill, pixels
	Trim = Color3.fromRGB(250, 195, 50), -- gold edge (Own colour on your plot)
	TextEdge = 2, -- black outline on the wooden sign's text, pixels
	BillboardEdge = 0.07, -- same on the floating name, share of the text size
	TrimThickness = 8, -- sign edge, pixels of its 50-per-stud canvas
	SignSize = Vector3.new(6.4, 2.8, 0.4),
}

-- ============ SIGN PILLS ============
-- dark backing for the other floating signs, so sky and water never wash them out
GameConfig.SignPill = {
	Color = Color3.fromRGB(15, 23, 42),
	Transparency = 0,
	Trim = Color3.fromRGB(250, 195, 50),
	OpenTrim = Color3.fromRGB(60, 220, 120), -- an unlocked gate
	Edge = 2.5, -- border, pixels
	HubSize = Vector2.new(9, 2.2), -- studs, Fusion Machine and Boost Totem
	GateSize = Vector2.new(11, 3.6), -- bridge signs
	HubDistance = 60,
	GateDistance = 65,
	LandmarkDistance = 110, -- EGGS, SELL and the World 2 sign
}

-- ============ WORLD TEXT ============
-- One look for every floating label and sign in the 3D world
GameConfig.WorldText = {
	MaxDistance = 130, -- farther labels are hidden
	Stroke = 0.1, -- outline thickness as a share of the text height
	Padding = 0.04,
	OddsHeight = 8, -- hub egg odds board, studs above the egg (clears the EGGS sign)
}

-- ============ DUCK INDEX LOOK ============
GameConfig.IndexStyle = {
	-- card colour per tier, in the same order as GameConfig.Tiers
	Cards = {
		Color3.fromRGB(255, 190, 30), Color3.fromRGB(50, 205, 85), Color3.fromRGB(30, 150, 255),
		Color3.fromRGB(165, 70, 255), Color3.fromRGB(255, 125, 20), Color3.fromRGB(255, 45, 125),
	},
	Unknown = Color3.fromRGB(52, 58, 92),
	Zoom = 0.82, -- camera distance; smaller makes the duck bigger
	Card = Color3.fromRGB(38, 48, 76), -- card behind a discovered duck
	SwingDegrees = 28, -- discovered ducks turn gently from side to side
	SwingSpeed = 1.6,
}

-- ============ NEW PLAYER GUIDES ============
-- Sparkling markers at the Sell Ring, Eggs and both bridges, plus a trail to your plot.
GameConfig.Guides = {
	HideAfterRebirths = 1,
	ArrowSize = Vector2.new(4, 3), -- studs
	ArrowGap = 0.4, -- clearance above the sign under it, at the lowest point of the bob
	ArrowBob = 0.8,
	SparkleRate = 6,
	TrailReach = 10, -- the plot trail disappears this close to your plot
}

-- ============ ROBUX SHOP ============
-- PASTE YOUR REAL IDS HERE after publishing (Creator Hub > Monetization).
-- Id = 0 means "not set up yet": the button shows but nothing can be bought.
-- Price is only shown while Id is 0; after that the real Creator Hub price is shown,
-- so set the same price there.
-- PaidRandom = true: hidden from players whose region restricts paid random items
-- (it is, or affects, currency or luck used on eggs).
GameConfig.Shop = {
	-- Game passes (bought once)
	DoubleCoins = { Kind = "Pass", Id = 2130168703, Price = 149, Order = 1, PaidRandom = true,
		Name = "2x Coins", Multiplier = 2 },
	AutoCollect = { Kind = "Pass", Id = 2129500584, Price = 199, Order = 2, PaidRandom = false,
		Name = "Auto-Collect", Interval = 0.5, OrbsPerPull = 4 },
	-- Developer products (repeatable)
	CoinPack = { Kind = "Product", Id = 3749740512, Price = 25, Order = 3, PaidRandom = true,
		Name = "Small Coin Pack", Coins = 500 },
	LuckBoost = { Kind = "Product", Id = 3749740631, Price = 49, Order = 4, PaidRandom = true,
		Name = "2x Luck Boost", Duration = 15 * 60, Multiplier = 2, MinTier = 3 },
		StarterPack = { Kind = "Product", Id = 3749867693, Price = 39, Order = 5, PaidRandom = true,
		Name = "Starter Duck Pack", Once = true, Tier = 3, Island = 1, CoinBoost = 15 * 60, Multiplier = 2 },
	ServerLuck = { Kind = "Product", Id = 3749867791, Price = 59, Order = 6, PaidRandom = true,
		Name = "Server 2x Luck" },
}
GameConfig.ShopCooldown = 1
-- how often a just-bought game pass is checked for ownership, and the gap (seconds)
GameConfig.PassCheck = { Tries = 4, Wait = 2 }
GameConfig.ReceiptHistory = 100 -- purchase ids remembered per player

-- Odds are relative weights (they add up to 100, so they read as percentages).
-- Each Multiplier is more than 3x the one below, so a 3-to-1 merge always earns more.
-- Tint nil = the duck keeps its original baked texture untouched (Common).
GameConfig.Tiers = {
	{ Name = "Common",    Odds = 60,  Multiplier = 1,   DropInterval = 3.0, Scale = 1.00, Color = Color3.fromRGB(255, 255, 255),
		Accessories = {}, Particles = 0 },
	{ Name = "Uncommon",  Odds = 25,  Multiplier = 3.5, DropInterval = 3.0, Scale = 1.10, Color = Color3.fromRGB(90, 230, 90), Accessories = { "Bowtie" }, Particles = 0 },
	{ Name = "Rare",      Odds = 10,  Multiplier = 12,  DropInterval = 3.0, Scale = 1.20, Color = Color3.fromRGB(50, 160, 255), Accessories = { "Shades" }, Particles = 2 },
	{ Name = "Epic",      Odds = 4,   Multiplier = 42,  DropInterval = 2.8, Scale = 1.30, Color = Color3.fromRGB(175, 80, 255), Accessories = { "Tufts", "Gem" }, Particles = 3 },
	{ Name = "Legendary", Odds = 0.9, Multiplier = 150, DropInterval = 2.6, Scale = 1.42, Color = Color3.fromRGB(255, 190, 20), Accessories = { "Crown", "Bowtie" }, Particles = 5 },
	{ Name = "Mythic",    Odds = 0.1, Multiplier = 550, DropInterval = 2.4, Scale = 1.55, Color = Color3.fromRGB(255, 50, 110), Accessories = { "Crown", "Shades", "Tufts", "Flames" }, Particles = 6 },
}

GameConfig.Ducks = {
	StartSlots = 8, -- duck slots before any rebirth
	SlotsPerRebirth = 1,
	MaxPerPlot = 25, -- the most rebirths can give (the slot perk adds to this)
	GridColumns = 5,
	GridSpacing = 3.4,
	Height = 2.6, -- studs, before the tier Scale
}

GameConfig.Collision = { Ducks = "Ducks", Orbs = "Orbs", Players = "Players" }

GameConfig.Orbs = {
	MaxPerPlot = 50, -- orbs drawn on one plot; past this, old ones melt together
	-- Holds = how many duck drops one merged orb is made of (their value is added up)
	Silver = { Holds = 5, Size = 1.6, Color = Color3.fromRGB(205, 225, 255), LightRange = 6 },
	Gold = { Holds = 10, Size = 2.1, Color = Color3.fromRGB(255, 190, 0), LightRange = 9 },
	MaxCarried = 60,
	CollectRadius = 5,
	Scatter = 2.2,
	Size = 1.1,
}

GameConfig.Sell = {
	Cooldown = 0.5,
}

-- the "GIFT CLAIMED" card in the middle of the screen
GameConfig.Celebrate = { Width = 340, Height = 178, Seconds = 3, Confetti = 34 }

GameConfig.Merge = {
	Required = 3, -- 3 ducks of one tier make 1 of the next
	Cooldown = 1,
}

-- One code per video. Each player can redeem each code once.
-- Note: ReplicatedStorage is readable by clients, so treat codes as public.
GameConfig.Codes = {
	DUCK1 = { Coins = 150, Tier = 3 },
	QUACK = { Coins = 150, Tier = 3 },
	SECRET = { Coins = 150, Tier = 3 },
}
-- Creator codes. Add a creator with one line, using their handle in CAPITALS:
--   ["DUCKY"] = { Type = "Creator", Coins = 500, Eggs = 1 },
-- Anything a line leaves out comes from CreatorTier.
GameConfig.CreatorTier = { Type = "Creator", Coins = 500, Eggs = 1, MinTier = 3 } -- 3 = the free egg is Rare or better
GameConfig.CreatorCodes = {
	CREATOR1 = {},
	CREATOR2 = {},
	CREATOR3 = {},
	CREATOR4 = {},
	CREATOR5 = {},
	-- ["DUCKY"] = { Type = "Creator", Coins = 500, Eggs = 1 },
}
GameConfig.CreatorOnePerPlayer = true -- false lets one player redeem every creator code
for code, entry in GameConfig.CreatorCodes do
	local reward = table.clone(GameConfig.CreatorTier)
	for key, value in entry do
		reward[key] = value
	end
	GameConfig.Codes[string.upper(code)] = reward
end

-- What "/grantcreator <UserId>" gives, on top of the Starter Pack
GameConfig.CreatorGrant = { Gems = 25 }

-- Playing in the same server as a friend
GameConfig.Friends = {
	CoinBonus = 0.10,
	Label = "+ INVITE",
	ActiveLabel = "FRIENDS +10%",
	Notice = "Invite a friend to play for +10% Coins!", -- shown once per player
	NoticeDelay = 15,
	NoticeSeconds = 6,
	ActiveNotice = "Friend boost on: +10% Coins!",
	Unavailable = "Invites aren't available on this device",
	Width = 112,
	Color = Color3.fromRGB(70, 140, 255),
	ActiveColor = Color3.fromRGB(60, 190, 90),
}
function GameConfig.FriendFactor(hasFriend)
	return if hasFriend then 1 + GameConfig.Friends.CoinBonus else 1
end

GameConfig.CodeCooldown = 2
GameConfig.CodeMaxLength = 20

GameConfig.Rebirth = {
	BaseCost = 3500,
	CostGrowth = 2.8,
	MultiplierPerRebirth = 1.0, -- +100% sell value per rebirth
	Cooldown = 1,
}

GameConfig.Server = {
	Tick = 0.2,
}

GameConfig.Data = {
	StoreName = "DuckSimData_v1",
	CodeStatsStore = "DuckSimCodeStats_v1", -- redemption totals per code
	GrantStore = "DuckSimCreatorGrants_v1", -- creators waiting for /grantcreator
	AutoSaveInterval = 60,
	Retries = 3,
	RetryDelay = 2,
}

-- Creator Store audio (free). Swap IDs here.
GameConfig.Sounds = {
	-- an Id of 0 is simply silent
	Collect = { Id = 4612375802, Volume = 0.35, Speed = 1.2 },
	Sell = { Id = 90531793028786, Volume = 0.7, Speed = 1 },
	Purchase = { Id = 90531793028786, Volume = 0.8, Speed = 1.4 },
	Hatch = { Id = 106984966606682, Volume = 0.8, Speed = 1 }, -- hatch pop
	Reveal = { Id = 85343009717356, Volume = 0.7, Speed = 1 }, -- rare duck chime
	Merge = { Id = 9120009750, Volume = 0.6, Speed = 1.4 }, -- whoosh and boom
	Crystal = { Id = 139826391278483, Volume = 0.6, Speed = 1.1 },
	Code = { Id = 90531793028786, Volume = 0.7, Speed = 1.2 },
	Rebirth = { Id = 124020670395643, Volume = 0.8, Speed = 1 }, -- fanfare
	Error = { Id = 134383970285022, Volume = 0.5, Speed = 0.55 },
	Crack = { Id = 9113959343, Volume = 0.8, Speed = 1 }, -- egg shell
	Unlock = { Id = 1169806635, Volume = 0.9, Speed = 1.1 },
	Announce = { Id = 90531793028786, Volume = 0.8, Speed = 0.85 },
	Gift = { Id = 90531793028786, Volume = 0.7, Speed = 1.6 },
	Quack = { Id = 9068554227, Volume = 0.5, Speed = 1 },
}
-- each orb picked up in a row plays a little higher
GameConfig.OrbPitch = { Step = 0.06, Max = 1.1, Reset = 1.2 }

function GameConfig.EggCost(eggsBought)
	return math.floor(GameConfig.Egg.BaseCost * GameConfig.Egg.CostGrowth ^ eggsBought + 0.5)
end

-- lucky: the boost multiplier from LuckFactor (true counts as one 2x boost)
-- however lucky you are, an egg's lowest rarity keeps at least this percent, so
-- it never drops off the list and the sign's "RARE OR BETTER!" stays true
GameConfig.LuckKeepsLowest = 10

-- Egg odds in percent for each tier. Luck (rebirths, and the boosts) raises
-- the tiers from LuckBoost.MinTier up, or everything above the egg's lowest tier
-- if that is higher; the rest shrink so the total stays 100.
-- bonus: the player's permanent luck (GameConfig.LuckBonus), 1 = none
function GameConfig.EggOdds(lucky, weights, rebirths, bonus)
	if not weights then
		weights = {}
		for index, tier in GameConfig.Tiers do
			weights[index] = tier.Odds
		end
	end
	local boost = GameConfig.Shop.LuckBoost
	local total, floor = 0, nil
	for index, weight in weights do
		total += weight
		if weight > 0 and not floor then
			floor = index
		end
	end
	local first = math.max(boost.MinTier, floor + 1)
	local high = 0
	for index = first, #weights do
		high += weights[index]
	end
	local boosted = if type(lucky) == "number" then lucky elseif lucky then boost.Multiplier else 1
	local factor = boosted * (1 + (rebirths or 0) * GameConfig.RebirthBonus.LuckPerRebirth) * (bonus or 1)
	local most = total / high
	if total > high then
		local keep = math.min(GameConfig.LuckKeepsLowest, weights[floor] / total * 100)
		most = (total - keep / 100 * total * (total - high) / weights[floor]) / high
	end
	factor = math.min(factor, most)
	local odds = {}
	for index, weight in weights do
		local percent = weight / total * 100
		if index >= first then
			percent *= factor
		elseif total > high then
			percent *= (total - high * factor) / (total - high)
		end
		odds[index] = percent
	end
	return odds
end

-- A saved duck is one number: tier + 10 x the island it hatched on (0 = hub)
-- + 100 x its mutation (0 = none)
function GameConfig.MaxDucks(data)
	return GameConfig.BaseSlots(data.rebirths) + (data.perks.Slot or 0) * GameConfig.Perks.Slot.PerLevel
		+ GameConfig.MilestoneTotal(data, "Slots")
end
function GameConfig.BaseSlots(rebirths)
	return math.min(GameConfig.Ducks.MaxPerPlot, GameConfig.Ducks.StartSlots + rebirths * GameConfig.Ducks.SlotsPerRebirth)
end
function GameConfig.DuckTier(duck)
	return duck % 10
end
function GameConfig.DuckOrigin(duck)
	return (duck // 10) % 10
end
function GameConfig.DuckMutation(duck)
	return duck // 100
end
function GameConfig.MakeDuck(tier, origin, mutation)
	mutation = mutation or 0 -- the Starter Pack passes none
	origin = origin or 0
	return tier + 10 * origin + 100 * mutation
end
function GameConfig.DuckName(tier, mutation)
	local info = GameConfig.Mutations[mutation]
	return (if info then info.Name .. " " else "") .. GameConfig.Tiers[tier].Name
end
-- percent chance of each mutation; boost comes from the island
function GameConfig.MutationOdds(boost)
	local odds = {}
	for index, mutation in GameConfig.Mutations do
		odds[index] = mutation.Chance * (boost or 1)
	end
	return odds
end
function GameConfig.MutationText(boost)
	local parts = {}
	for index, chance in GameConfig.MutationOdds(boost) do
		parts[index] = GameConfig.Mutations[index].Name .. " " .. GameConfig.Percent(chance)
	end
	return table.concat(parts, "  ")
end
function GameConfig.IslandEggCost(island, eggsBought)
	return math.floor(island.EggCost * island.CostGrowth ^ eggsBought + 0.5)
end

function GameConfig.RebirthCost(rebirths)
	return math.floor(GameConfig.Rebirth.BaseCost * GameConfig.Rebirth.CostGrowth ^ rebirths + 0.5)
end

function GameConfig.WalkSpeed(rebirths, perkLevel)
	local base = GameConfig.BaseWalkSpeed + perkLevel * GameConfig.Perks.Speed.PerLevel
	return base * (1 + rebirths * GameConfig.RebirthBonus.SpeedPerRebirth)
end

function GameConfig.RebirthMultiplier(rebirths)
	return 1 + rebirths * GameConfig.Rebirth.MultiplierPerRebirth
end

-- every percentage on screen goes through here: whole, or one decimal at most
function GameConfig.Percent(value)
	if value > 0 and value < 0.1 then
		return "<0.1%"
	end
	local text = string.format("%.1f", value):gsub("%.0$", "")
	return text .. "%"
end

-- the dark card floating over each egg (size in studs)
GameConfig.EggCard = {
	Width = 8.4,
	Height = 5,
	MaxDistance = 34,
	Color = Color3.fromRGB(15, 23, 42),
	Transparency = 0,
	Edge = 0.75, -- outline transparency
}
-- where the hatch button floats: this far in front of the egg, and this far up
GameConfig.EggPrompt = { Out = 1.8, Up = 1 }

-- the BUY EGG button follows the player: within IslandRadius studs of an island
-- centre it sells that island's egg
GameConfig.BuyButton = { IslandRadius = 27, CheckEvery = 0.25 }

-- moving accessories: galaxy star specks and shiny twinkles
GameConfig.DuckMotion = { OrbitSpeed = 1.6, TwinkleSpeed = 3.5 }

-- ============ REBIRTH UNLOCKS ============
-- the number is how many rebirths it takes
GameConfig.Unlocks = {
	FastTravel = 1,
	Magnet = 1,
	AutoHatch = 2,
	MultiHatch = { { Rebirths = 3, Count = 2 }, { Rebirths = 5, Count = 3 } }, -- best last
	MagnetRadius = 5, -- extra pickup studs once Magnet is unlocked
	AutoInterval = 1.2, -- seconds between automatic hatches
	TravelCooldown = 2,
	ArriveDistance = 14, -- studs from an island centre, on the bridge side
	-- shown on the Rebirth card as "NEW", by rebirth number
	Names = {
		[1] = "Fast Travel + Magnet + Volcano",
		[2] = "Auto-Hatch + Frozen",
		[3] = "Hatch x2 + Galaxy",
		[4] = "Jungle Island",
		[5] = "Hatch x3",
		[6] = "Cloud Island",
	},
}

function GameConfig.CollectRadius(rebirths, perkLevel)
	local extra = if rebirths >= GameConfig.Unlocks.Magnet then GameConfig.Unlocks.MagnetRadius else 0
	return GameConfig.Orbs.CollectRadius + extra + GameConfig.PerkBonus("Magnet", perkLevel)
end

-- the most eggs one press can hatch
function GameConfig.MaxHatch(rebirths)
	local count = 1
	for _, step in GameConfig.Unlocks.MultiHatch do
		if rebirths >= step.Rebirths then
			count = step.Count
		end
	end
	return count
end

-- panel colours: dark navy windows, slate cards, gold and emerald actions
GameConfig.Theme = {
	Window = Color3.fromRGB(22, 30, 54),
	Card = Color3.fromRGB(42, 54, 86),
	CardEdge = Color3.fromRGB(96, 120, 178),
	Track = Color3.fromRGB(14, 18, 34),
	Gold = Color3.fromRGB(245, 176, 30),
	Emerald = Color3.fromRGB(34, 190, 108),
	Grey = Color3.fromRGB(84, 94, 122),
}

-- ============ POPUP WINDOWS ============
GameConfig.Popup = {
	ScrollGutter = 14, -- clear space right of every list, so the scrollbar hides nothing
	Size = Vector2.new(0.6, 0.86), -- share of the screen
	Min = Vector2.new(290, 230), -- pixels
	Max = Vector2.new(480, 500),
	HeaderHeight = 42,
	Slate = Color3.fromRGB(62, 74, 110), -- card and window borders
	Claimed = Color3.fromRGB(50, 58, 86),
	Owned = Color3.fromRGB(34, 197, 94), -- the Shop's OWNED pill
	Glow = Color3.fromRGB(175, 255, 205), -- pulses round a ready CLAIM! button
	GlowSeconds = 0.55,
	Headers = {
		Shop = Color3.fromRGB(235, 80, 130), Index = Color3.fromRGB(100, 110, 220), Gifts = Color3.fromRGB(240, 130, 40),
		Quests = Color3.fromRGB(50, 175, 110), Daily = Color3.fromRGB(225, 85, 75), Rebirth = Color3.fromRGB(170, 90, 230),
		Merge = Color3.fromRGB(255, 140, 30),
	},
}

-- ============ HUD ART ============
-- Paste the uploaded PNG ids here ("rbxassetid://123"). An empty string keeps
-- the drawn icon.
-- the uploaded PNGs have a wide empty margin; this enlarges them to fill their spot
GameConfig.HudImageZoom = 1.5
GameConfig.HudImages = {
	Shop = "rbxassetid://76008375001029", Index = "rbxassetid://92020010283262", Gifts = "rbxassetid://92492973898530", Quests = "rbxassetid://137602054576060", Daily = "rbxassetid://136597020320595", Codes = "rbxassetid://121023187079775",
	Coin = "rbxassetid://97341677141406", Bag = "rbxassetid://77010165768924", Egg = "rbxassetid://78782356806038", Merge = "rbxassetid://135147466785824", Trophy = "rbxassetid://83446509727158",
	LuckBoost = "rbxassetid://110344190270629",
	-- Pass 16 art (icons_pass16/). Empty = the drawn or older icon is used.
	Gem = "rbxassetid://106526315242398", -- gem.png
	Luck = "rbxassetid://119466065658359", -- luck_icon.png, the buff bar clover
	CoinBoost = "rbxassetid://100072056200936", -- coin_boost.png
	CoinPackSm = "rbxassetid://109655352388316", -- coin_pack_sm.png, the Small Coin Pack card
	CoinPackMd = "rbxassetid://85006779127210", -- coin_pack_md.png, for a future bigger pack
	CoinPackLg = "rbxassetid://89623499006050", -- coin_pack_lg.png, for a future biggest pack

}

-- The picture on the BUY EGG button, by island. Paste an uploaded id to give an
-- island its own egg; while empty, HudImages.Egg is tinted with the island colour.
GameConfig.EggImages = {
	Meadow = "rbxassetid://75618011866895", Volcano = "rbxassetid://103906010077824", Frozen = "rbxassetid://109357795420317",
	Galaxy = "rbxassetid://73712004000056", Jungle = "rbxassetid://77880235645102", Cloud = "rbxassetid://121006739274092",
}

-- where the middle of the BUY / MERGE / REBIRTH column sits (share of screen
-- height); lower in portrait so the message banners fit above it
GameConfig.ActionsCentre = { Landscape = 0.42, Portrait = 0.505 }

-- ============ INDEX MILESTONES ============
-- A "discovery" is one rarity + island + mutation combination ever owned.
-- Rewards are permanent and add up.
GameConfig.Milestones = {
	{ Count = 4, Luck = 0.10, Text = "+10% hatch luck" },
	{ Count = 8, Slots = 1, Skin = "Pirate", Text = "+1 duck slot + Pirate skin" },
	{ Count = 12, Coins = 0.25, Skin = "Ninja", Text = "+25% coins + Ninja skin" },
	{ Count = 18, Slots = 1, Luck = 0.20, Skin = "Astronaut", Text = "+slot, +luck + Astronaut skin" },
	{ Count = 24, LuckTimes = 2, Skin = "Crowned", Text = "Crowned skin + 2x luck" },
}

-- ============ REBIRTH GEMS ============
-- Each rebirth gives Base + floor(rebirths / Every) Gems.
GameConfig.Gems = { Base = 1, Every = 2 }
GameConfig.GemUpgrades = {
	Luck = { Order = 1, Name = "Egg Luck", About = "+10% luck", MaxLevel = 5, Cost = 1, PerLevel = 0.10 },
	Hatch = { Order = 2, Name = "Hatch Speed", About = "-10% egg wait", MaxLevel = 5, Cost = 1, PerLevel = 0.10 },
	-- slower than the Auto-Collect pass at every level, so the pass stays better
	Collect = { Order = 3, Name = "Auto-Collect", About = "plot orbs", MaxLevel = 3, Cost = 2,
		Levels = { { Interval = 3, Orbs = 2 }, { Interval = 2, Orbs = 3 }, { Interval = 1.2, Orbs = 4 } } },
	Value = { Order = 4, Name = "Orb Value", About = "+20% coins", MaxLevel = 5, Cost = 1, PerLevel = 0.20 },
	Bag = { Order = 5, Name = "Backpack", About = "+10 orb bag", MaxLevel = 5, Cost = 1, PerLevel = 10 },
}

-- ============ BACKPACK ============
-- The coin upgrade in the Shop. It is kept through rebirths and adds up with
-- the Backpack Gem upgrade above. The starting size is GameConfig.Orbs.MaxCarried.
GameConfig.Backpack = {
	PerLevel = 10, -- more orbs carried per level
	Costs = { 500, 2000, 8000, 30000, 100000 }, -- coins for level 1, 2, 3...
}

-- orbs the player can carry before selling
function GameConfig.BagSize(data)
	return GameConfig.Orbs.MaxCarried
		+ (data.bag or 0) * GameConfig.Backpack.PerLevel
		+ GameConfig.UpgradeLevel(data, "Bag") * GameConfig.GemUpgrades.Bag.PerLevel
end

-- ============ QUACK FRENZY ============
GameConfig.Frenzy = {
	PerPress = 4, -- percent of the meter
	PressGap = 0.12, -- faster presses are ignored
	Seconds = 15,
	DropSpeed = 2, -- ducks drop coins this many times as fast
	BounceSpeed = 2.2,
	BounceHeight = 2.5,
	PopEvery = 0.45, -- seconds between "Quack!" pop-ups
	ButtonSize = Vector2.new(120, 46),
	Landscape = 0.9, -- bottom edge of the button, share of screen height
	Portrait = 0.8,
}

-- ============ GIANT MEGA COIN ============
GameConfig.MegaCoin = {
	Every = 150, -- seconds
	Lifetime = 100, -- disappears after this
	Size = 8, -- studs across
	-- it lands anywhere flat and clear on the island
	IslandRadius = 26,
	EdgeMargin = 1, -- kept between the coin and the cliff
	EggClearance = 9, -- from the island centre (egg pedestal)
	CrystalClearance = 3, -- gap to a crystal
	PropClearance = 1, -- gap to trees, rocks and portals
	Tries = 60,
	Beam = { Height = 90, Width = 1.6, Color = Color3.fromRGB(255, 200, 40), Transparency = 0.7 },
	Radius = 7, -- walk this close to burst it
	Orbs = 15,
	ValueTimes = 2, -- each orb is worth the island's CrystalValue times this
	Scatter = 8,
	OrbLifetime = 30,
	SpinSpeed = 2.5,
}

-- ============ DUCK STAT CARD ============
-- hover (mouse) or tap (touch) a duck on a plot or in the Index
GameConfig.DuckCard = {
	Width = 238, -- the card grows downwards to fit everything on it
	Reach = 60, -- studs from the camera
	Pick = 46, -- how close to the duck the pointer must be, pixels
	TapSeconds = 4,
	CheckEvery = 0.1,
}

-- the glossy pill for Mega Coin and Golden Duck news (pixels)
GameConfig.Notice = { Width = 380, MaxScreen = 0.34, Height = 54, Seconds = 4.5 }

-- ============ RARE HATCH SHOWCASE ============
GameConfig.Showcase = {
	MinTier = 4, -- Epic and up, or any mutation
	Seconds = 2.2,
	Burst = 0.55, -- share of the time the egg shakes before bursting
	Distance = 14, -- studs in front of the camera
	Beams = 8,
}

function GameConfig.IsShowcase(tier, mutation)
	return tier >= GameConfig.Showcase.MinTier or (mutation or 0) > 0
end

function GameConfig.MilestoneTotal(data, field)
	local count, total = #(data.dex or {}), 0
	for _, step in GameConfig.Milestones do
		if count >= step.Count then
			total += step[field] or 0
		end
	end
	return total
end

function GameConfig.UpgradeLevel(data, key)
	return data.upgrades and data.upgrades[key] or 0
end

local function upgraded(data, key)
	return GameConfig.UpgradeLevel(data, key) * GameConfig.GemUpgrades[key].PerLevel
end

function GameConfig.LuckBonus(data)
	local bonus = 1 + GameConfig.MilestoneTotal(data, "Luck") + upgraded(data, "Luck")
	for _, step in GameConfig.Milestones do
		if step.LuckTimes and #(data.dex or {}) >= step.Count then
			bonus *= step.LuckTimes
		end
	end
	return bonus
end

function GameConfig.CoinBonus(data)
	return (1 + GameConfig.MilestoneTotal(data, "Coins")) * (1 + upgraded(data, "Value"))
end

function GameConfig.HatchWait(data)
	return 1 - upgraded(data, "Hatch")
end

function GameConfig.GemReward(rebirths)
	return GameConfig.Gems.Base + rebirths // GameConfig.Gems.Every
end

-- "a Rare", "an Epic": the word with its article in front
function GameConfig.A(word)
	return (if string.match(word, "^[AEIOUaeiou]") then "an " else "a ") .. word
end

-- ============ STUDIO TESTING ============
-- true: every Play in Studio uses a new empty save, so you start as a brand-new
-- player. Set false to load your real save. The published game ignores this.
GameConfig.StudioFreshSave = true

if GameConfig.StudioFreshSave and game:GetService("RunService"):IsStudio() then
	local tag = "_S" .. os.time()
	GameConfig.Data.StoreName ..= tag
	GameConfig.Data.CodeStatsStore ..= tag
	GameConfig.Data.GrantStore ..= tag
	for _, key in { "GlobalCoinsStore", "GlobalRebirthsStore", "GlobalIndexStore", "GlobalTimeStore" } do
		GameConfig.Leaderboard[key] ..= tag
	end
end

return GameConfig
