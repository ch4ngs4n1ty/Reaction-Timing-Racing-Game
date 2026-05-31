-- Script: ServerScriptService/GameServer
-- Authoritative game server: track, race loop, abilities, badges, VIP room.

local Players          = game:GetService("Players")
local ReplicatedStorage= game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local BadgeService     = game:GetService("BadgeService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

-- ══════════════════════════════════════════════════════════
-- REMOTE EVENTS  (created here so client can WaitForChild)
-- ══════════════════════════════════════════════════════════
local function makeEvent(folder, name)
	local e = folder:FindFirstChild(name) or Instance.new("RemoteEvent")
	e.Name   = name
	e.Parent = folder
	return e
end

local REFolder = ReplicatedStorage:FindFirstChild("RemoteEvents") or Instance.new("Folder")
REFolder.Name   = "RemoteEvents"
REFolder.Parent = ReplicatedStorage

local EV = {
	FlashSignal   = makeEvent(REFolder, "FlashSignal"),    -- S→All : fire the flash
	PlayerTapped  = makeEvent(REFolder, "PlayerTapped"),   -- C→S   : player reacted
	UpdatePos     = makeEvent(REFolder, "UpdatePositions"),-- S→All : leaderboard sync
	GameState     = makeEvent(REFolder, "GameStateChanged"),--S→All/C: phase messages
	UseEliminator = makeEvent(REFolder, "UseEliminator"),  -- C→S
	UseDouble     = makeEvent(REFolder, "UseDoubleTrouble"),-- C→S
	UseChaos      = makeEvent(REFolder, "UseChaosMode"),   -- C→S
	FalseStart    = makeEvent(REFolder, "FalseStart"),     -- C→S   : player tapped early
	ShowRage      = makeEvent(REFolder, "ShowRagePopup"),  -- S→C
	ReqPurchase   = makeEvent(REFolder, "RequestPurchase"),-- S→C
	AbilityResult = makeEvent(REFolder, "AbilityResult"),  -- S→C   : feedback
}

-- ══════════════════════════════════════════════════════════
-- TRACK BUILDER
-- ══════════════════════════════════════════════════════════
local Track = { lineZ = {}, laneX = {}, lobbyZ = 0 }

local function makePart(parent, name, size, pos, color, material)
	local p        = Instance.new("Part")
	p.Name         = name
	p.Size         = size
	p.Position     = pos
	p.Anchored     = true
	p.Color        = color
	p.Material     = material or Enum.Material.SmoothPlastic
	p.Parent       = parent
	return p
end

local function buildTrack()
	local old = workspace:FindFirstChild("TapRaceTrack")
	if old then old:Destroy() end

	local root = Instance.new("Folder")
	root.Name   = "TapRaceTrack"
	root.Parent = workspace

	local lineSpacing = GameConfig.TRACK_LENGTH / (GameConfig.NUM_LINES - 1)
	local trackW      = GameConfig.MAX_PLAYERS * GameConfig.LANE_SPACING + 10
	local totalWidth  = (GameConfig.MAX_PLAYERS - 1) * GameConfig.LANE_SPACING

	for i = 1, GameConfig.NUM_LINES do
		Track.lineZ[i] = GameConfig.TRACK_START_Z + (i - 1) * lineSpacing
	end
	for i = 1, GameConfig.MAX_PLAYERS do
		Track.laneX[i] = -totalWidth / 2 + (i - 1) * GameConfig.LANE_SPACING
	end

	local startZ   = Track.lineZ[1]
	local finishZ  = Track.lineZ[GameConfig.NUM_LINES]
	local midZ     = startZ + GameConfig.TRACK_LENGTH / 2
	local halfW    = trackW / 2

	-- Lobby geometry
	local lobbyDepth  = 38
	local lobbyFrontZ = startZ - 9
	local lobbyBackZ  = lobbyFrontZ - lobbyDepth
	local lobbyCenterZ = (lobbyFrontZ + lobbyBackZ) / 2
	local lobbyW      = trackW + 8
	Track.lobbyZ      = lobbyCenterZ + 4   -- pod row, slightly forward of center

	-- ══════════════════════════════════════════════════════════
	-- WAITING LOBBY
	-- ══════════════════════════════════════════════════════════

	-- Dark floor mat (CanCollide=false, sits on baseplate)
	local lobbyMat = makePart(root, "LobbyMat",
		Vector3.new(lobbyW, 0.08, lobbyDepth),
		Vector3.new(0, 0.04, lobbyCenterZ),
		Color3.fromRGB(13, 13, 24))
	lobbyMat.CanCollide = false

	-- Back wall
	makePart(root, "LobbyBackWall",
		Vector3.new(lobbyW + 2, 22, 1),
		Vector3.new(0, 10.5, lobbyBackZ),
		Color3.fromRGB(9, 9, 20))

	-- Side walls
	for _, xs in ipairs({ -lobbyW / 2 - 0.5, lobbyW / 2 + 0.5 }) do
		makePart(root, "LobbySideWall",
			Vector3.new(1, 22, lobbyDepth + 1),
			Vector3.new(xs, 10.5, lobbyCenterZ),
			Color3.fromRGB(9, 9, 20))
	end

	-- Roof slab
	makePart(root, "LobbyRoof",
		Vector3.new(lobbyW + 2, 0.8, lobbyDepth + 1),
		Vector3.new(0, 21, lobbyCenterZ),
		Color3.fromRGB(7, 7, 16))

	-- Corner pillars (4) with glowing caps
	for _, xs in ipairs({ -lobbyW / 2, lobbyW / 2 }) do
		for _, zs in ipairs({ lobbyBackZ + 1, lobbyFrontZ - 0.5 }) do
			makePart(root, "LobbyPillar",
				Vector3.new(2.2, 22, 2.2),
				Vector3.new(xs, 10.5, zs),
				Color3.fromRGB(12, 12, 26))
			local cap = makePart(root, "PillarCap",
				Vector3.new(2.8, 0.5, 2.8),
				Vector3.new(xs, 21.25, zs),
				Color3.fromRGB(50, 110, 255), Enum.Material.Neon)
			cap.CanCollide = false
			local capLow = makePart(root, "PillarCapLow",
				Vector3.new(2.8, 0.4, 2.8),
				Vector3.new(xs, 1.7, zs),
				Color3.fromRGB(120, 0, 255), Enum.Material.Neon)
			capLow.CanCollide = false
		end
	end

	-- Neon strips: back wall (bottom + top)
	for _, y in ipairs({ 1.4, 19.5 }) do
		local c = y < 5 and Color3.fromRGB(50, 110, 255) or Color3.fromRGB(120, 0, 255)
		local strip = makePart(root, "LobbyBackStrip",
			Vector3.new(lobbyW - 6, 0.35, 0.25),
			Vector3.new(0, y, lobbyBackZ + 0.6),
			c, Enum.Material.Neon)
		strip.CanCollide = false
	end

	-- Neon strips: side walls
	for _, xs in ipairs({ -lobbyW / 2 + 0.6, lobbyW / 2 - 0.6 }) do
		for _, y in ipairs({ 1.4, 19.5 }) do
			local c = y < 5 and Color3.fromRGB(50, 110, 255) or Color3.fromRGB(120, 0, 255)
			local strip = makePart(root, "LobbySideStrip",
				Vector3.new(0.25, 0.35, lobbyDepth - 5),
				Vector3.new(xs, y, lobbyCenterZ),
				c, Enum.Material.Neon)
			strip.CanCollide = false
		end
	end

	-- Big title sign on back wall
	local titleSign = makePart(root, "LobbyTitle",
		Vector3.new(lobbyW - 12, 5.5, 0.5),
		Vector3.new(0, 14.5, lobbyBackZ + 0.6),
		Color3.fromRGB(10, 10, 22))
	titleSign.CanCollide = false
	do
		local sg  = Instance.new("SurfaceGui")
		sg.Face   = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize  = Vector2.new(900, 200)
		local lbl = Instance.new("TextLabel")
		lbl.Size         = UDim2.new(1, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text         = "REACTION TIME RACE"
		lbl.TextColor3   = Color3.fromRGB(88, 195, 255)
		lbl.TextScaled   = true
		lbl.Font         = Enum.Font.GothamBold
		lbl.Parent       = sg
		sg.Parent        = titleSign
	end

	-- Sub-title sign
	local subSign = makePart(root, "LobbySubTitle",
		Vector3.new(lobbyW - 20, 2, 0.5),
		Vector3.new(0, 10.5, lobbyBackZ + 0.6),
		Color3.fromRGB(10, 10, 22))
	subSign.CanCollide = false
	do
		local sg  = Instance.new("SurfaceGui")
		sg.Face   = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize  = Vector2.new(900, 80)
		local lbl = Instance.new("TextLabel")
		lbl.Size         = UDim2.new(1, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text         = "WAITING AREA  —  GAME STARTING SOON"
		lbl.TextColor3   = Color3.fromRGB(170, 170, 200)
		lbl.TextScaled   = true
		lbl.Font         = Enum.Font.Gotham
		lbl.Parent       = sg
		sg.Parent        = subSign
	end

	-- Player pods (one per lane, aligned with track lanes)
	for i = 1, GameConfig.MAX_PLAYERS do
		local x        = Track.laneX[i]
		local podColor = Color3.fromHSV((i - 1) / GameConfig.MAX_PLAYERS, 0.88, 1)
		local podZ     = Track.lobbyZ

		-- Glowing platform
		local pod = makePart(root, "Pod" .. i,
			Vector3.new(GameConfig.LANE_SPACING - 2.5, 0.18, 4.5),
			Vector3.new(x, 0.09, podZ),
			podColor, Enum.Material.Neon)
		pod.CanCollide = false

		-- Backrest slab
		local backrest = makePart(root, "Backrest" .. i,
			Vector3.new(GameConfig.LANE_SPACING - 2.5, 3, 0.4),
			Vector3.new(x, 1.6, podZ - 2.1),
			Color3.fromRGB(14, 14, 28))

		-- Thin neon accent on top of backrest
		local accentTop = makePart(root, "BackrestAccent" .. i,
			Vector3.new(GameConfig.LANE_SPACING - 2.5, 0.25, 0.25),
			Vector3.new(x, 3.1, podZ - 2.1),
			podColor, Enum.Material.Neon)
		accentTop.CanCollide = false

		-- Numbered label on backrest (facing front)
		do
			local sg  = Instance.new("SurfaceGui")
			sg.Face   = Enum.NormalId.Front
			sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			sg.CanvasSize  = Vector2.new(100, 120)
			local lbl = Instance.new("TextLabel")
			lbl.Size         = UDim2.new(1, 0, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text         = tostring(i)
			lbl.TextColor3   = podColor
			lbl.TextScaled   = true
			lbl.Font         = Enum.Font.GothamBold
			lbl.Parent       = sg
			sg.Parent        = backrest
		end
	end

	-- Lobby entrance arch (open front face, between lobby and track)
	for _, xs in ipairs({ -halfW + 2, halfW - 2 }) do
		makePart(root, "LobbyArchPillar",
			Vector3.new(2, 16, 2),
			Vector3.new(xs, 8, lobbyFrontZ),
			Color3.fromRGB(12, 12, 26))
		local archNeon = makePart(root, "LobbyArchPillarNeon",
			Vector3.new(0.35, 16, 0.35),
			Vector3.new(xs, 8, lobbyFrontZ),
			Color3.fromRGB(50, 110, 255), Enum.Material.Neon)
		archNeon.CanCollide = false
	end
	local archTop = makePart(root, "LobbyArchTop",
		Vector3.new(trackW, 1.2, 2),
		Vector3.new(0, 16.5, lobbyFrontZ),
		Color3.fromRGB(12, 12, 26))
	local archTopNeon = makePart(root, "LobbyArchTopNeon",
		Vector3.new(trackW - 4, 0.3, 0.3),
		Vector3.new(0, 16, lobbyFrontZ),
		Color3.fromRGB(50, 110, 255), Enum.Material.Neon)
	archTopNeon.CanCollide = false

	-- Spawn location inside lobby
	local spawn        = Instance.new("SpawnLocation")
	spawn.Size         = Vector3.new(trackW, 0.05, 10)
	spawn.Position     = Vector3.new(0, 0.025, lobbyBackZ + 8)
	spawn.Anchored     = true
	spawn.Neutral      = true
	spawn.Duration     = 0
	spawn.Transparency = 1
	spawn.Parent       = root

	-- ══════════════════════════════════════════════════════════
	-- TRACK
	-- ══════════════════════════════════════════════════════════

	-- Lane floor strips (subtle alternating tones)
	for i = 1, GameConfig.MAX_PLAYERS do
		local shade = (i % 2 == 0) and Color3.fromRGB(17, 17, 36) or Color3.fromRGB(21, 21, 44)
		local ls = makePart(root, "LaneStrip" .. i,
			Vector3.new(GameConfig.LANE_SPACING - 0.15, 0.07, GameConfig.TRACK_LENGTH),
			Vector3.new(Track.laneX[i], 0.035, midZ),
			shade)
		ls.CanCollide = false
	end

	-- Lane dividers
	for i = 0, GameConfig.MAX_PLAYERS do
		local lx  = -totalWidth / 2 - GameConfig.LANE_SPACING / 2 + i * GameConfig.LANE_SPACING
		local div = makePart(root, "LaneDiv" .. i,
			Vector3.new(0.12, 0.06, GameConfig.TRACK_LENGTH),
			Vector3.new(lx, 0.03, midZ),
			Color3.fromRGB(50, 50, 80), Enum.Material.Neon)
		div.CanCollide = false
	end

	-- Line markers with labels
	for i = 1, GameConfig.NUM_LINES do
		local z      = Track.lineZ[i]
		local isLast = i == GameConfig.NUM_LINES
		local line   = makePart(root, "Line" .. i,
			Vector3.new(trackW, 0.1, 0.55),
			Vector3.new(0, 0.05, z),
			isLast and Color3.fromRGB(255, 210, 0) or Color3.fromRGB(180, 180, 255),
			Enum.Material.Neon)
		line.CanCollide = false

		local bb  = Instance.new("BillboardGui")
		bb.Size   = UDim2.new(0, 72, 0, 38)
		bb.StudsOffset = Vector3.new(0, 4.5, 0)
		bb.AlwaysOnTop = false
		bb.Parent = line
		local lbl = Instance.new("TextLabel")
		lbl.Size  = UDim2.new(1, 0, 1, 0)
		lbl.BackgroundColor3 = isLast
			and Color3.fromRGB(160, 118, 0)
			or  Color3.fromRGB(12, 12, 28)
		lbl.BackgroundTransparency = 0.08
		lbl.Text       = isLast and "FINISH" or tostring(i)
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.TextScaled = true
		lbl.Font       = Enum.Font.GothamBold
		lbl.Parent     = bb
		Instance.new("UICorner", lbl).CornerRadius = UDim.new(0.25, 0)
	end

	-- Overhead lighting rigs at lines 3 and 7
	for _, lineIdx in ipairs({ 3, 7 }) do
		if lineIdx <= GameConfig.NUM_LINES then
			local z = Track.lineZ[lineIdx]
			-- Cross beam
			local bar = makePart(root, "LightBar",
				Vector3.new(trackW + 6, 0.6, 0.6),
				Vector3.new(0, 21.3, z),
				Color3.fromRGB(11, 11, 22))
			bar.CanCollide = false
			-- Side drop supports
			for _, xs in ipairs({ -halfW - 1.2, halfW + 1.2 }) do
				local sup = makePart(root, "LightSupport",
					Vector3.new(0.4, 4.8, 0.4),
					Vector3.new(xs, 19, z),
					Color3.fromRGB(11, 11, 22))
				sup.CanCollide = false
			end
			-- Bulbs above each lane divider
			for j = 0, GameConfig.MAX_PLAYERS do
				local lx = -totalWidth / 2 - GameConfig.LANE_SPACING / 2 + j * GameConfig.LANE_SPACING
				local bulb = makePart(root, "Bulb",
					Vector3.new(0.6, 0.6, 0.6),
					Vector3.new(lx, 20.6, z),
					Color3.fromRGB(255, 245, 210), Enum.Material.Neon)
				bulb.CanCollide = false
			end
		end
	end

	-- ══════════════════════════════════════════════════════════
	-- START GATE
	-- ══════════════════════════════════════════════════════════

	-- Energy gate: posts at every lane boundary + beam connecting them
	local gateColor = Color3.fromRGB(0, 215, 255)
	for i = 0, GameConfig.MAX_PLAYERS do
		local lx = -totalWidth / 2 - GameConfig.LANE_SPACING / 2 + i * GameConfig.LANE_SPACING

		-- Vertical post (dark body)
		makePart(root, "GatePost" .. i,
			Vector3.new(0.45, 4.8, 0.45),
			Vector3.new(lx, 2.4, startZ),
			Color3.fromRGB(12, 12, 26))

		-- Glowing cap on top of post
		local cap = makePart(root, "GateCap" .. i,
			Vector3.new(1, 0.55, 1),
			Vector3.new(lx, 5.05, startZ),
			gateColor, Enum.Material.Neon)
		cap.CanCollide = false

		-- Horizontal energy beam between this post and the next
		if i < GameConfig.MAX_PLAYERS then
			local beam = makePart(root, "GateBeam" .. i,
				Vector3.new(GameConfig.LANE_SPACING - 0.5, 0.2, 0.2),
				Vector3.new(lx + GameConfig.LANE_SPACING / 2, 4.2, startZ),
				gateColor, Enum.Material.Neon)
			beam.CanCollide = false
		end
	end

	-- White launch pads on the floor of each lane (flat, subtle)
	for i = 1, GameConfig.MAX_PLAYERS do
		local pad = makePart(root, "LaunchPad" .. i,
			Vector3.new(GameConfig.LANE_SPACING - 1, 0.07, 3.5),
			Vector3.new(Track.laneX[i], 0.035, startZ + 0.8),
			Color3.fromRGB(195, 200, 215))
		pad.CanCollide = false
	end

	-- Gate pillars
	for _, xs in ipairs({ -halfW + 2, halfW - 2 }) do
		makePart(root, "GatePillar",
			Vector3.new(2.2, 14, 2.2),
			Vector3.new(xs, 7, startZ - 1),
			Color3.fromRGB(11, 11, 24))
		local pillarNeon = makePart(root, "GatePillarNeon",
			Vector3.new(0.4, 14, 0.4),
			Vector3.new(xs, 7, startZ - 1),
			Color3.fromRGB(50, 120, 255), Enum.Material.Neon)
		pillarNeon.CanCollide = false
	end

	-- Gate crossbar
	local gateBar = makePart(root, "GateBar",
		Vector3.new(trackW - 2, 1.8, 1.5),
		Vector3.new(0, 14.8, startZ - 1),
		Color3.fromRGB(11, 11, 24))
	do
		local sg  = Instance.new("SurfaceGui")
		sg.Face   = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize  = Vector2.new(900, 120)
		local lbl = Instance.new("TextLabel")
		lbl.Size         = UDim2.new(1, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text         = "STARTING LINE"
		lbl.TextColor3   = Color3.fromRGB(88, 195, 255)
		lbl.TextScaled   = true
		lbl.Font         = Enum.Font.GothamBold
		lbl.Parent       = sg
		sg.Parent        = gateBar
	end
	local gateNeon = makePart(root, "GateBarNeon",
		Vector3.new(trackW - 4, 0.35, 0.35),
		Vector3.new(0, 13.9, startZ - 1),
		Color3.fromRGB(50, 120, 255), Enum.Material.Neon)
	gateNeon.CanCollide = false

	-- ══════════════════════════════════════════════════════════
	-- SIDE WALLS  (three-stripe neon treatment)
	-- ══════════════════════════════════════════════════════════
	local wallLen = GameConfig.TRACK_LENGTH + 22
	for _, xs in ipairs({ -halfW - 1.5, halfW + 1.5 }) do
		local dir = xs > 0 and -1 or 1

		makePart(root, "Wall",
			Vector3.new(2.5, 22, wallLen),
			Vector3.new(xs, 10.5, midZ),
			Color3.fromRGB(10, 10, 20))

		-- Blue base strip
		local s1 = makePart(root, "WallStrip1",
			Vector3.new(0.3, 0.35, wallLen),
			Vector3.new(xs + dir * 1.15, 1.5, midZ),
			Color3.fromRGB(50, 110, 255), Enum.Material.Neon)
		s1.CanCollide = false

		-- Purple mid strip
		local s2 = makePart(root, "WallStrip2",
			Vector3.new(0.3, 0.3, wallLen),
			Vector3.new(xs + dir * 1.15, 8.5, midZ),
			Color3.fromRGB(120, 0, 255), Enum.Material.Neon)
		s2.CanCollide = false

		-- Cyan top strip
		local s3 = makePart(root, "WallStrip3",
			Vector3.new(0.3, 0.3, wallLen),
			Vector3.new(xs + dir * 1.15, 18.5, midZ),
			Color3.fromRGB(0, 210, 255), Enum.Material.Neon)
		s3.CanCollide = false
	end

	-- ══════════════════════════════════════════════════════════
	-- FINISH LINE
	-- ══════════════════════════════════════════════════════════

	-- Checkered strips (alternating per lane)
	for j = 0, GameConfig.MAX_PLAYERS - 1 do
		local x  = -totalWidth / 2 + j * GameConfig.LANE_SPACING
		local ch = makePart(root, "Checker" .. j,
			Vector3.new(GameConfig.LANE_SPACING, 0.09, 4.5),
			Vector3.new(x, 0.045, finishZ),
			j % 2 == 0 and Color3.fromRGB(225, 225, 225) or Color3.fromRGB(8, 8, 8))
		ch.CanCollide = false
	end

	-- Finish arch pillars
	for _, xs in ipairs({ -halfW + 2, halfW - 2 }) do
		makePart(root, "FinishPillar",
			Vector3.new(2.2, 16, 2.2),
			Vector3.new(xs, 8, finishZ + 1.5),
			Color3.fromRGB(12, 10, 0))
		local fn = makePart(root, "FinishPillarNeon",
			Vector3.new(0.4, 16, 0.4),
			Vector3.new(xs, 8, finishZ + 1.5),
			Color3.fromRGB(255, 210, 0), Enum.Material.Neon)
		fn.CanCollide = false
	end

	-- Finish crossbar + FINISH sign
	local finBar = makePart(root, "FinishBar",
		Vector3.new(trackW - 2, 2, 1.5),
		Vector3.new(0, 17, finishZ + 1.5),
		Color3.fromRGB(28, 22, 0))
	do
		local sg  = Instance.new("SurfaceGui")
		sg.Face   = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize  = Vector2.new(900, 130)
		local lbl = Instance.new("TextLabel")
		lbl.Size         = UDim2.new(1, 0, 1, 0)
		lbl.BackgroundColor3 = Color3.fromRGB(180, 135, 0)
		lbl.Text         = "FINISH"
		lbl.TextColor3   = Color3.fromRGB(255, 255, 255)
		lbl.TextScaled   = true
		lbl.Font         = Enum.Font.GothamBold
		lbl.Parent       = sg
		sg.Parent        = finBar
	end
	local finNeon = makePart(root, "FinishBarNeon",
		Vector3.new(trackW - 4, 0.4, 0.4),
		Vector3.new(0, 16, finishZ + 1.5),
		Color3.fromRGB(255, 210, 0), Enum.Material.Neon)
	finNeon.CanCollide = false

	-- ══════════════════════════════════════════════════════════
	-- VIP ROOM
	-- ══════════════════════════════════════════════════════════

	-- Gold floor mat
	local vipMat = makePart(root, "VIPMat",
		Vector3.new(trackW, 0.09, 36),
		Vector3.new(0, 0.045, finishZ + 19),
		Color3.fromRGB(80, 54, 4))
	vipMat.CanCollide = false

	-- 3-step winner podium (center=1st, left=2nd, right=3rd)
	local PODIUM = {
		{ rank = 1, x =  0, h = 3.8, c = Color3.fromRGB(200, 158, 0) },
		{ rank = 2, x = -7, h = 2.6, c = Color3.fromRGB(155, 155, 170) },
		{ rank = 3, x =  7, h = 1.6, c = Color3.fromRGB(155, 95, 30) },
	}
	for _, p in ipairs(PODIUM) do
		local pod = makePart(root, "Podium" .. p.rank,
			Vector3.new(5.5, p.h, 5.5),
			Vector3.new(p.x, p.h / 2, finishZ + 26),
			p.c)
		do
			local sg  = Instance.new("SurfaceGui")
			sg.Face   = Enum.NormalId.Front
			sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			sg.CanvasSize  = Vector2.new(120, 120)
			local lbl = Instance.new("TextLabel")
			lbl.Size         = UDim2.new(1, 0, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text         = tostring(p.rank)
			lbl.TextColor3   = Color3.fromRGB(255, 255, 255)
			lbl.TextScaled   = true
			lbl.Font         = Enum.Font.GothamBold
			lbl.Parent       = sg
			sg.Parent        = pod
		end
	end

	-- VIP back wall + side walls
	makePart(root, "VIPBackWall",
		Vector3.new(trackW + 4, 22, 1),
		Vector3.new(0, 10.5, finishZ + 37.5),
		Color3.fromRGB(14, 10, 2))

	for _, xs in ipairs({ -halfW - 1.5, halfW + 1.5 }) do
		makePart(root, "VIPSideWall",
			Vector3.new(2.5, 22, 37),
			Vector3.new(xs, 10.5, finishZ + 19),
			Color3.fromRGB(14, 10, 2))
	end

	-- Gold neon strips in VIP room
	for _, y in ipairs({ 1.4, 18.5 }) do
		local gs = makePart(root, "VIPStrip",
			Vector3.new(trackW - 6, 0.35, 0.3),
			Vector3.new(0, y, finishZ + 37),
			Color3.fromRGB(255, 190, 0), Enum.Material.Neon)
		gs.CanCollide = false
	end

	-- VIP sign
	local vipSign = makePart(root, "VIPSign",
		Vector3.new(trackW - 12, 5.5, 0.5),
		Vector3.new(0, 13, finishZ + 37.2),
		Color3.fromRGB(200, 155, 0), Enum.Material.Neon)
	do
		local sg  = Instance.new("SurfaceGui")
		sg.Face   = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize  = Vector2.new(900, 150)
		local sl  = Instance.new("TextLabel")
		sl.Size         = UDim2.new(1, 0, 1, 0)
		sl.BackgroundColor3 = Color3.fromRGB(195, 150, 0)
		sl.Text         = "★  VIP WINNERS ROOM  ★"
		sl.TextColor3   = Color3.fromRGB(0, 0, 0)
		sl.TextScaled   = true
		sl.Font         = Enum.Font.GothamBold
		sl.Parent       = sg
		sg.Parent       = vipSign
	end

	-- Glass wall separating VIP from track
	local glass = makePart(root, "GlassWall",
		Vector3.new(trackW + 4, 22, 0.5),
		Vector3.new(0, 10.5, finishZ + 6),
		Color3.fromRGB(90, 170, 255), Enum.Material.Glass)
	glass.Transparency = 0.4
	glass.CastShadow   = false
end

local function getSpawnCFrame(lineNum, laneIdx)
	local z = Track.lineZ[lineNum] or GameConfig.TRACK_START_Z
	local x = Track.laneX[laneIdx] or 0
	return CFrame.new(x, 3.5, z)
end

local function moveTo(player, lineNum, laneIdx)
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	hrp.CFrame = getSpawnCFrame(lineNum, laneIdx)
end

local function moveToLobby(player)
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local plrs = Players:GetPlayers()
	local idx  = 1
	for i, p in ipairs(plrs) do
		if p == player then idx = i break end
	end
	local x = Track.laneX[math.min(idx, GameConfig.MAX_PLAYERS)] or 0
	hrp.CFrame = CFrame.new(x, 3.5, Track.lobbyZ)
end

-- ══════════════════════════════════════════════════════════
-- GAME STATE
-- ══════════════════════════════════════════════════════════
local G = {
	phase         = "waiting",
	activePlayers = {},         -- ordered list for this game
	positions     = {},         -- [userId] = lineNum
	wasKilled     = {},         -- [userId] = bool
	noAbility     = {},         -- [userId] = true until they use an ability
	immunity      = {},         -- [userId] = true if shield active this game
	elimCD        = {},         -- [userId] = tick() of last Eliminator use
	flashTime     = 0,
	roundTaps     = {},         -- [userId] = tick() received server-side this round
	consLosses    = {},         -- [userId] = consecutive loss count (persists)
	trollKills    = {},         -- [userId] = lifetime troll-kill count (persists)
	passCache     = {},         -- [userId][passKey] = bool, refreshed each game
}

-- ══════════════════════════════════════════════════════════
-- HELPERS
-- ══════════════════════════════════════════════════════════
local function ownsPass(userId, passKey)
	local id = GameConfig.GAMEPASSES[passKey]
	if not id or id <= 0 then return false end
	local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, userId, id)
	return ok and has
end

local function cachePasses(player)
	local uid   = player.UserId
	local cache = {}
	for key in pairs(GameConfig.GAMEPASSES) do
		cache[key] = ownsPass(uid, key)
	end
	G.passCache[uid] = cache
end

local function hasPass(player, passKey)
	local c = G.passCache[player.UserId]
	return c and c[passKey] == true
end

local function giveBadge(player, badgeKey)
	local id = GameConfig.BADGES[badgeKey]
	if not id or id <= 0 then return end
	pcall(BadgeService.AwardBadge, BadgeService, player.UserId, id)
end

local function laneOf(player)
	for i, p in ipairs(G.activePlayers) do
		if p == player then return i end
	end
	return 1
end

local function broadcastPositions()
	local data = {}
	for uid, line in pairs(G.positions) do
		local p = Players:GetPlayerByUserId(uid)
		if p then
			data[tostring(uid)] = { name = p.DisplayName, line = line }
		end
	end
	EV.UpdatePos:FireAllClients(data)
end

local function promptBuy(player, passKey)
	local id = GameConfig.GAMEPASSES[passKey]
	if id and id > 0 then
		EV.ReqPurchase:FireClient(player, id)
	end
end

-- ══════════════════════════════════════════════════════════
-- SEND A PLAYER TO A SPECIFIC LINE
-- Returns true if movement happened, false if shield blocked.
-- ══════════════════════════════════════════════════════════
local function sendToLine(target, lineNum, attacker)
	local tid = target.UserId
	if not G.positions[tid] then return false end

	-- Immunity Shield check
	if G.immunity[tid] then
		G.immunity[tid] = false
		giveBadge(target, "UNKILLABLE")
		EV.GameState:FireClient(target, "shield_blocked")
		if attacker then
			EV.AbilityResult:FireClient(attacker, "blocked_by_shield", target.DisplayName)
		end
		return false
	end

	G.positions[tid] = lineNum
	G.wasKilled[tid] = true
	moveTo(target, lineNum, laneOf(target))
	broadcastPositions()

	if attacker and lineNum == 1 then
		local aid = attacker.UserId
		G.trollKills[aid] = (G.trollKills[aid] or 0) + 1
		if G.trollKills[aid] >= 10 then
			giveBadge(attacker, "THE_MENACE")
		end
	end

	EV.GameState:FireClient(target, "sent_back", lineNum)

	task.delay(1.5, function()
		if target.Parent then
			EV.ShowRage:FireClient(target, "killed", {
				IMMUNITY_SHIELD = GameConfig.GAMEPASSES.IMMUNITY_SHIELD,
				ELIMINATOR      = GameConfig.GAMEPASSES.ELIMINATOR,
			})
		end
	end)

	return true
end

-- ══════════════════════════════════════════════════════════
-- ABILITY EVENT HANDLERS
-- ══════════════════════════════════════════════════════════
EV.UseEliminator.OnServerEvent:Connect(function(player, target)
	if G.phase ~= "racing" then return end
	if not (target and target:IsA("Player") and target ~= player) then return end
	if not G.positions[target.UserId] then return end

	if not hasPass(player, "ELIMINATOR") then
		promptBuy(player, "ELIMINATOR")
		return
	end

	local uid = player.UserId
	local now = tick()
	local cd  = G.elimCD[uid] or 0
	if now - cd < GameConfig.ELIMINATOR_COOLDOWN then
		EV.AbilityResult:FireClient(player, "cooldown", math.ceil(GameConfig.ELIMINATOR_COOLDOWN - (now - cd)))
		return
	end

	G.elimCD[uid]  = now
	G.noAbility[uid] = false

	if sendToLine(target, 1, player) then
		EV.AbilityResult:FireClient(player, "elim_success", target.DisplayName)
	end
end)

EV.UseDouble.OnServerEvent:Connect(function(player, t1, t2)
	if G.phase ~= "racing" then return end

	if not hasPass(player, "DOUBLE_TROUBLE") then
		promptBuy(player, "DOUBLE_TROUBLE")
		return
	end

	G.noAbility[player.UserId] = false
	local count = 0

	for _, target in ipairs({ t1, t2 }) do
		if target and target:IsA("Player") and target ~= player and G.positions[target.UserId] then
			if sendToLine(target, 1, player) then count += 1 end
		end
	end

	EV.AbilityResult:FireClient(player, "double_result", count)
end)

EV.UseChaos.OnServerEvent:Connect(function(player)
	if G.phase ~= "racing" then return end

	if not hasPass(player, "CHAOS_MODE") then
		promptBuy(player, "CHAOS_MODE")
		return
	end

	G.noAbility[player.UserId] = false

	-- Collect & Fisher-Yates shuffle all positions
	local uids  = {}
	local lines = {}
	for uid, line in pairs(G.positions) do
		if Players:GetPlayerByUserId(uid) then
			table.insert(uids,  uid)
			table.insert(lines, line)
		end
	end
	for i = #lines, 2, -1 do
		local j = math.random(1, i)
		lines[i], lines[j] = lines[j], lines[i]
	end
	for i, uid in ipairs(uids) do
		G.positions[uid] = lines[i]
		local p = Players:GetPlayerByUserId(uid)
		if p then moveTo(p, lines[i], laneOf(p)) end
	end

	broadcastPositions()
	EV.GameState:FireAllClients("chaos_activated", player.DisplayName)
	EV.AbilityResult:FireClient(player, "chaos_success")
end)

EV.PlayerTapped.OnServerEvent:Connect(function(player)
	if G.phase ~= "racing" then return end
	local uid = player.UserId
	if not G.positions[uid] then return end
	if not G.roundTaps[uid] then
		G.roundTaps[uid] = tick()
	end
end)

EV.FalseStart.OnServerEvent:Connect(function(player)
	if G.phase ~= "racing" then return end
	local uid = player.UserId
	if not G.positions[uid] then return end
	-- Penalty: drop one line (floor at 1)
	local newLine = math.max((G.positions[uid] or 1) - 1, 1)
	G.positions[uid] = newLine
	moveTo(player, newLine, laneOf(player))
	broadcastPositions()
	EV.GameState:FireClient(player, "false_start", newLine)
end)

-- ══════════════════════════════════════════════════════════
-- END GAME
-- ══════════════════════════════════════════════════════════
local function endGame(winner)
	G.phase = "ended"
	EV.GameState:FireAllClients("game_over", winner and winner.DisplayName or nil)

	if not winner then return end

	local wid = winner.UserId
	giveBadge(winner, "ROOKIE_TAPPER")
	if G.wasKilled[wid]  then giveBadge(winner, "COMEBACK_KING") end
	if G.noAbility[wid]  then giveBadge(winner, "PURE_REFLEXES") end

	G.consLosses[wid] = 0

	-- Teleport winner into VIP room
	task.delay(2, function()
		if winner.Character then
			local hrp = winner.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				hrp.CFrame = CFrame.new(0, 3.5, Track.lineZ[GameConfig.NUM_LINES] + 20)
			end
		end
	end)

	-- Rage popup for persistent losers
	for _, p in ipairs(G.activePlayers) do
		if p == winner or not p.Parent then continue end
		local pid = p.UserId
		G.consLosses[pid] = (G.consLosses[pid] or 0) + 1
		if G.consLosses[pid] >= 3 then
			task.delay(3, function()
				if p.Parent then
					EV.ShowRage:FireClient(p, "losses", {
						losses    = G.consLosses[pid],
						REFLEX_BOOST   = GameConfig.GAMEPASSES.REFLEX_BOOST,
						ELIMINATOR     = GameConfig.GAMEPASSES.ELIMINATOR,
						CHAOS_MODE     = GameConfig.GAMEPASSES.CHAOS_MODE,
					})
				end
			end)
		end
	end
end

-- ══════════════════════════════════════════════════════════
-- MAIN GAME LOOP
-- ══════════════════════════════════════════════════════════
local function runGame()
	-- Wait for minimum players
	while #Players:GetPlayers() < GameConfig.MIN_PLAYERS do
		EV.GameState:FireAllClients("waiting", #Players:GetPlayers(), GameConfig.MIN_PLAYERS)
		task.wait(2)
	end

	-- Intermission countdown
	for t = GameConfig.INTERMISSION_TIME, 1, -1 do
		EV.GameState:FireAllClients("intermission", t)
		task.wait(1)
		if #Players:GetPlayers() < GameConfig.MIN_PLAYERS then return end
	end

	-- Snapshot players & cache their passes (async; do in parallel)
	G.activePlayers = Players:GetPlayers()
	G.positions     = {}
	G.wasKilled     = {}
	G.noAbility     = {}
	G.immunity      = {}
	G.roundTaps     = {}
	G.passCache     = {}
	G.phase         = "countdown"

	-- Cache passes concurrently
	local threads = {}
	for _, p in ipairs(G.activePlayers) do
		table.insert(threads, task.spawn(cachePasses, p))
	end
	for _, t in ipairs(threads) do task.wait() end -- yield once to let them run

	for idx, p in ipairs(G.activePlayers) do
		local uid = p.UserId
		G.positions[uid] = 1
		G.wasKilled[uid] = false
		G.noAbility[uid] = true
		G.immunity[uid]  = hasPass(p, "IMMUNITY_SHIELD")
		moveTo(p, 1, idx)
	end
	broadcastPositions()

	-- Countdown
	for i = GameConfig.COUNTDOWN_TIME, 1, -1 do
		EV.GameState:FireAllClients("countdown", i)
		task.wait(1)
	end

	G.phase = "racing"
	EV.GameState:FireAllClients("race_start")

	-- ── Race rounds ───────────────────────────────────────
	while G.phase == "racing" do
		-- Drop disconnected players
		for uid in pairs(G.positions) do
			if not Players:GetPlayerByUserId(uid) then
				G.positions[uid] = nil
			end
		end
		if not next(G.positions) then G.phase = "ended" break end

		-- Random base wait, then a separately randomized gap after "get ready"
		-- so players can't time the flash by counting from the amber warning
		local waitBase = GameConfig.FLASH_MIN_DELAY
			+ math.random() * (GameConfig.FLASH_MAX_DELAY - GameConfig.FLASH_MIN_DELAY)
		task.wait(waitBase)
		if G.phase ~= "racing" then break end

		EV.GameState:FireAllClients("get_ready")

		-- 0.3 – 2.2 s unpredictable gap before the actual flash
		task.wait(0.3 + math.random() * 1.9)
		if G.phase ~= "racing" then break end

		-- ── FLASH ────────────────────────────────────────
		G.roundTaps = {}
		G.flashTime = tick()
		EV.FlashSignal:FireAllClients()   -- simultaneous broadcast to ALL clients

		-- Determine window: extend if any Reflex Boost player is active
		local window = GameConfig.FLASH_WINDOW
		for _, p in ipairs(G.activePlayers) do
			if G.positions[p.UserId] and hasPass(p, "REFLEX_BOOST") then
				window = GameConfig.FLASH_WINDOW + GameConfig.FLASH_EXTRA_WINDOW
				break
			end
		end
		task.wait(window)
		if G.phase ~= "racing" then break end

		-- ── Pick winner of this flash round ──────────────
		local bestTime   = math.huge
		local bestPlayer = nil

		for uid, tapTime in pairs(G.roundTaps) do
			-- Reject taps that arrived before the flash (cheaters / extreme jitter)
			if tapTime < G.flashTime - 0.05 then continue end

			local p = Players:GetPlayerByUserId(uid)
			if not p or not G.positions[uid] then continue end

			-- Respect per-player window
			local playerWindow = GameConfig.FLASH_WINDOW
			if hasPass(p, "REFLEX_BOOST") then
				playerWindow = GameConfig.FLASH_WINDOW + GameConfig.FLASH_EXTRA_WINDOW
			end
			if tapTime > G.flashTime + playerWindow then continue end

			if tapTime < bestTime then
				bestTime   = tapTime
				bestPlayer = p
			end
		end

		if bestPlayer then
			local uid     = bestPlayer.UserId
			local newLine = math.min((G.positions[uid] or 1) + 1, GameConfig.NUM_LINES)
			G.positions[uid] = newLine
			moveTo(bestPlayer, newLine, laneOf(bestPlayer))
			broadcastPositions()
			EV.GameState:FireAllClients("advanced", bestPlayer.DisplayName, newLine)

			if newLine >= GameConfig.NUM_LINES then
				endGame(bestPlayer)
				break
			end
		else
			EV.GameState:FireAllClients("no_tap")
		end
	end

	-- Brief gap then restart
	task.wait(8)
	runGame()
end

-- ══════════════════════════════════════════════════════════
-- PLAYER LIFECYCLE
-- ══════════════════════════════════════════════════════════
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		if G.phase == "racing" and G.positions[player.UserId] then
			moveTo(player, G.positions[player.UserId], laneOf(player))
		else
			moveToLobby(player)
		end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	local uid = player.UserId
	G.positions[uid]  = nil
	G.passCache[uid]  = nil
	for i = #G.activePlayers, 1, -1 do
		if G.activePlayers[i] == player then
			table.remove(G.activePlayers, i)
		end
	end
end)

-- ══════════════════════════════════════════════════════════
-- INIT
-- ══════════════════════════════════════════════════════════
buildTrack()
task.spawn(runGame)
