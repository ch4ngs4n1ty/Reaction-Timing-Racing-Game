-- LocalScript: StarterPlayerScripts/GameClient

local Players            = game:GetService("Players")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local UserInputService   = game:GetService("UserInputService")
local TweenService       = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

local LP         = Players.LocalPlayer
local PlayerGui  = LP:WaitForChild("PlayerGui")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local REFolder = ReplicatedStorage:WaitForChild("RemoteEvents", 30)
local EV = {
	FlashSignal   = REFolder:WaitForChild("FlashSignal"),
	PlayerTapped  = REFolder:WaitForChild("PlayerTapped"),
	FalseStart    = REFolder:WaitForChild("FalseStart"),
	UpdatePos     = REFolder:WaitForChild("UpdatePositions"),
	GameState     = REFolder:WaitForChild("GameStateChanged"),
	UseEliminator = REFolder:WaitForChild("UseEliminator"),
	UseDouble     = REFolder:WaitForChild("UseDoubleTrouble"),
	UseChaos      = REFolder:WaitForChild("UseChaosMode"),
	ShowRage      = REFolder:WaitForChild("ShowRagePopup"),
	ReqPurchase   = REFolder:WaitForChild("RequestPurchase"),
	AbilityResult = REFolder:WaitForChild("AbilityResult"),
}

-- ════════════════════════════════════════════════════════════
-- UI HELPERS
-- ════════════════════════════════════════════════════════════
local function corner(parent, scale)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0.1, 0)
	c.Parent = parent
end

local function addStroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color     = color     or Color3.fromRGB(80, 80, 200)
	s.Thickness = thickness or 1.5
	s.Parent    = parent
	return s
end

local function addGradient(parent, c0, c1, rotation)
	local g = Instance.new("UIGradient")
	g.Color    = ColorSequence.new(c0, c1)
	g.Rotation = rotation or 135
	g.Parent   = parent
	return g
end

local TWEEN_SNAP   = TweenInfo.new(0.13, Enum.EasingStyle.Quad,    Enum.EasingDirection.Out)
local TWEEN_BOUNCE = TweenInfo.new(0.28, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out)
local TWEEN_SINE   = TweenInfo.new(0.4,  Enum.EasingStyle.Sine)

-- Full color palette for every button state (3-layer system)
local BTN = {
	red = {
		bg   = Color3.fromRGB(138, 12, 12),
		ring = Color3.fromRGB(105,  7,  7),
		glow = Color3.fromRGB(180, 14, 14),
		strk = Color3.fromRGB(235, 52, 52),
		text = Color3.fromRGB(255, 100, 100),
		g0   = Color3.fromRGB(190, 22, 22),
		g1   = Color3.fromRGB(72,  4,  4),
	},
	amber = {
		bg   = Color3.fromRGB(155, 82,  4),
		ring = Color3.fromRGB(118, 60,  3),
		glow = Color3.fromRGB(200, 105, 5),
		strk = Color3.fromRGB(255, 158, 22),
		text = Color3.fromRGB(255, 195, 80),
		g0   = Color3.fromRGB(205, 105,  5),
		g1   = Color3.fromRGB(85,  38,  0),
	},
	green = {
		bg   = Color3.fromRGB(12, 148, 42),
		ring = Color3.fromRGB( 8, 115, 32),
		glow = Color3.fromRGB(18, 185, 55),
		strk = Color3.fromRGB(48, 255, 88),
		text = Color3.fromRGB(200, 255, 215),
		g0   = Color3.fromRGB(18, 200, 58),
		g1   = Color3.fromRGB( 6,  80, 22),
	},
	gold = {
		bg   = Color3.fromRGB(165, 132,  0),
		ring = Color3.fromRGB(130, 102,  0),
		glow = Color3.fromRGB(210, 168,  0),
		strk = Color3.fromRGB(255, 215, 45),
		text = Color3.fromRGB(255, 242, 160),
		g0   = Color3.fromRGB(215, 172,  0),
		g1   = Color3.fromRGB( 95,  72,  0),
	},
}

-- ════════════════════════════════════════════════════════════
-- SCREEN GUI
-- ════════════════════════════════════════════════════════════
local Gui = Instance.new("ScreenGui")
Gui.Name            = "TapRaceUI"
Gui.ResetOnSpawn    = false
Gui.ZIndexBehavior  = Enum.ZIndexBehavior.Sibling
Gui.IgnoreGuiInset  = true
Gui.Parent          = PlayerGui

-- White flash overlay (fires on flash signal)
local FlashOverlay = Instance.new("Frame")
FlashOverlay.Size                   = UDim2.new(1, 0, 1, 0)
FlashOverlay.BackgroundColor3       = Color3.fromRGB(255, 255, 210)
FlashOverlay.BackgroundTransparency = 1
FlashOverlay.ZIndex                 = 22
FlashOverlay.Parent                 = Gui

-- Red punishment overlay (fires on false start)
local FalseOverlay = Instance.new("Frame")
FalseOverlay.Size                   = UDim2.new(1, 0, 1, 0)
FalseOverlay.BackgroundColor3       = Color3.fromRGB(220, 0, 0)
FalseOverlay.BackgroundTransparency = 1
FalseOverlay.ZIndex                 = 21
FalseOverlay.Parent                 = Gui

-- ── Status bar (top-center pill) ──────────────────────────────
local StatusBar = Instance.new("Frame")
StatusBar.AnchorPoint      = Vector2.new(0.5, 0)
StatusBar.Size             = UDim2.new(0.48, 0, 0, 50)
StatusBar.Position         = UDim2.new(0.5, 0, 0.02, 0)
StatusBar.BackgroundColor3 = Color3.fromRGB(8, 8, 20)
StatusBar.BackgroundTransparency = 0.1
StatusBar.ZIndex           = 5
corner(StatusBar, 0.5)
addGradient(StatusBar, Color3.fromRGB(20, 20, 42), Color3.fromRGB(6, 6, 16), 90)
addStroke(StatusBar, Color3.fromRGB(55, 88, 215), 1.5)
StatusBar.Parent = Gui

local Status = Instance.new("TextLabel")
Status.Size                = UDim2.new(1, -24, 1, 0)
Status.Position            = UDim2.new(0, 12, 0, 0)
Status.BackgroundTransparency = 1
Status.TextColor3          = Color3.fromRGB(255, 255, 255)
Status.Text                = "Waiting for players..."
Status.TextScaled          = true
Status.Font                = Enum.Font.GothamBold
Status.ZIndex              = 6
Status.Parent              = StatusBar

-- ── Reaction hub (3-layer system, all centered at Y=0.67) ─────
-- All three circles share the same center point so size-tweens
-- expand/contract symmetrically without jumping.

-- Layer 1 — soft outer halo (largest, most transparent)
local TapGlow = Instance.new("Frame")
TapGlow.AnchorPoint            = Vector2.new(0.5, 0.5)
TapGlow.Size                   = UDim2.new(0, 278, 0, 278)
TapGlow.Position               = UDim2.new(0.5, 0, 0.67, 0)
TapGlow.BackgroundColor3       = BTN.red.glow
TapGlow.BackgroundTransparency = 0.88
TapGlow.Visible                = false
TapGlow.ZIndex                 = 4
corner(TapGlow, 0.5)
TapGlow.Parent = Gui

-- Layer 2 — pulse ring with stroke
local TapRing = Instance.new("Frame")
TapRing.AnchorPoint            = Vector2.new(0.5, 0.5)
TapRing.Size                   = UDim2.new(0, 232, 0, 232)
TapRing.Position               = UDim2.new(0.5, 0, 0.67, 0)
TapRing.BackgroundColor3       = BTN.red.ring
TapRing.BackgroundTransparency = 0.62
TapRing.Visible                = false
TapRing.ZIndex                 = 5
corner(TapRing, 0.5)
local ringStroke = addStroke(TapRing, BTN.red.strk, 2.5)
TapRing.Parent = Gui

-- Layer 3 — inner button (clickable)
local TapBtn = Instance.new("TextButton")
TapBtn.AnchorPoint      = Vector2.new(0.5, 0.5)
TapBtn.Size             = UDim2.new(0, 190, 0, 190)
TapBtn.Position         = UDim2.new(0.5, 0, 0.67, 0)
TapBtn.BackgroundColor3 = BTN.red.bg
TapBtn.TextColor3       = BTN.red.text
TapBtn.Text             = "WAIT"
TapBtn.TextScaled       = true
TapBtn.Font             = Enum.Font.GothamBold
TapBtn.Visible          = false
TapBtn.ZIndex           = 6
corner(TapBtn, 0.5)
local tapGrad   = addGradient(TapBtn, BTN.red.g0, BTN.red.g1, 135)
local tapStroke = addStroke(TapBtn, BTN.red.strk, 4)
TapBtn.Parent = Gui

-- Phase label (above button, shows state context)
local TapPhase = Instance.new("TextLabel")
TapPhase.AnchorPoint            = Vector2.new(0.5, 1)
TapPhase.Size                   = UDim2.new(0, 240, 0, 26)
TapPhase.Position               = UDim2.new(0.5, 0, 0.67, -118)
TapPhase.BackgroundTransparency = 1
TapPhase.TextColor3             = Color3.fromRGB(80, 80, 105)
TapPhase.Text                   = "STANDBY"
TapPhase.TextScaled             = true
TapPhase.Font                   = Enum.Font.Gotham
TapPhase.Visible                = false
TapPhase.ZIndex                 = 6
TapPhase.Parent                 = Gui

-- Keyboard hint (below button)
local TapHint = Instance.new("TextLabel")
TapHint.AnchorPoint            = Vector2.new(0.5, 0)
TapHint.Size                   = UDim2.new(0, 200, 0, 22)
TapHint.Position               = UDim2.new(0.5, 0, 0.67, 112)
TapHint.BackgroundTransparency = 1
TapHint.TextColor3             = Color3.fromRGB(62, 62, 82)
TapHint.Text                   = "SPACE  ·  F"
TapHint.TextScaled             = true
TapHint.Font                   = Enum.Font.Gotham
TapHint.Visible                = false
TapHint.ZIndex                 = 6
TapHint.Parent                 = Gui

-- ── Leaderboard (right) ───────────────────────────────────────
local LeaderPanel = Instance.new("Frame")
LeaderPanel.AnchorPoint      = Vector2.new(1, 0)
LeaderPanel.Size             = UDim2.new(0, 188, 0.52, 0)
LeaderPanel.Position         = UDim2.new(0.99, 0, 0.04, 0)
LeaderPanel.BackgroundColor3 = Color3.fromRGB(8, 8, 20)
LeaderPanel.BackgroundTransparency = 0.1
LeaderPanel.ZIndex           = 4
corner(LeaderPanel, 0.04)
addGradient(LeaderPanel, Color3.fromRGB(18, 18, 36), Color3.fromRGB(6, 6, 16), 90)
addStroke(LeaderPanel, Color3.fromRGB(55, 88, 215), 1.5)
LeaderPanel.Parent = Gui

local LeaderHeader = Instance.new("Frame")
LeaderHeader.Size             = UDim2.new(1, 0, 0, 38)
LeaderHeader.BackgroundColor3 = Color3.fromRGB(38, 58, 195)
LeaderHeader.BackgroundTransparency = 0.25
LeaderHeader.ZIndex           = 5
corner(LeaderHeader, 0.04)
LeaderHeader.Parent = LeaderPanel

local LeaderTitle = Instance.new("TextLabel")
LeaderTitle.Size               = UDim2.new(1, 0, 1, 0)
LeaderTitle.BackgroundTransparency = 1
LeaderTitle.Text               = "STANDINGS"
LeaderTitle.TextColor3         = Color3.fromRGB(255, 215, 0)
LeaderTitle.TextScaled         = true
LeaderTitle.Font               = Enum.Font.GothamBold
LeaderTitle.ZIndex             = 6
LeaderTitle.Parent             = LeaderHeader

local LeaderScroll = Instance.new("ScrollingFrame")
LeaderScroll.Size                 = UDim2.new(1, -8, 1, -46)
LeaderScroll.Position             = UDim2.new(0, 4, 0, 42)
LeaderScroll.BackgroundTransparency = 1
LeaderScroll.ScrollBarThickness   = 2
LeaderScroll.ScrollBarImageColor3 = Color3.fromRGB(80, 110, 230)
LeaderScroll.CanvasSize           = UDim2.new(0, 0, 0, 0)
LeaderScroll.ZIndex               = 5
LeaderScroll.Parent               = LeaderPanel

local LeaderLayout = Instance.new("UIListLayout")
LeaderLayout.SortOrder = Enum.SortOrder.LayoutOrder
LeaderLayout.Padding   = UDim.new(0, 4)
LeaderLayout.Parent    = LeaderScroll

-- ── Abilities panel (left) ────────────────────────────────────
local AbilPanel = Instance.new("Frame")
AbilPanel.AnchorPoint      = Vector2.new(0, 0)
AbilPanel.Size             = UDim2.new(0, 158, 0, 0)  -- height set below
AbilPanel.Position         = UDim2.new(0.015, 0, 0.04, 0)
AbilPanel.BackgroundColor3 = Color3.fromRGB(8, 8, 20)
AbilPanel.BackgroundTransparency = 0.1
AbilPanel.ZIndex           = 4
corner(AbilPanel, 0.04)
addGradient(AbilPanel, Color3.fromRGB(18, 18, 36), Color3.fromRGB(6, 6, 16), 90)
addStroke(AbilPanel, Color3.fromRGB(55, 88, 215), 1.5)
AbilPanel.Parent = Gui

local AbilHeader = Instance.new("Frame")
AbilHeader.Size             = UDim2.new(1, 0, 0, 38)
AbilHeader.BackgroundColor3 = Color3.fromRGB(38, 58, 195)
AbilHeader.BackgroundTransparency = 0.25
AbilHeader.ZIndex           = 5
corner(AbilHeader, 0.04)
AbilHeader.Parent = AbilPanel

local AbilTitle = Instance.new("TextLabel")
AbilTitle.Size               = UDim2.new(1, 0, 1, 0)
AbilTitle.BackgroundTransparency = 1
AbilTitle.Text               = "ABILITIES"
AbilTitle.TextColor3         = Color3.fromRGB(255, 215, 0)
AbilTitle.TextScaled         = true
AbilTitle.Font               = Enum.Font.GothamBold
AbilTitle.ZIndex             = 6
AbilTitle.Parent             = AbilHeader

local CDLabel = Instance.new("TextLabel")
CDLabel.AnchorPoint            = Vector2.new(0.5, 0)
CDLabel.Size                   = UDim2.new(0.88, 0, 0, 22)
CDLabel.BackgroundTransparency = 1
CDLabel.Text                   = ""
CDLabel.TextColor3             = Color3.fromRGB(255, 110, 80)
CDLabel.TextScaled             = true
CDLabel.Font                   = Enum.Font.Gotham
CDLabel.ZIndex                 = 5
CDLabel.Parent                 = AbilPanel -- positioned dynamically after buttons

local ABIL_DEFS = {
	{ label = "ELIMINATOR\n[E]",        key = "eliminator", c0 = Color3.fromRGB(190, 28, 28),  c1 = Color3.fromRGB(90, 8, 8)   },
	{ label = "DOUBLE\nTROUBLE  [R]",   key = "double",     c0 = Color3.fromRGB(115, 10, 200), c1 = Color3.fromRGB(55, 4, 110) },
	{ label = "CHAOS\nMODE  [T]",       key = "chaos",      c0 = Color3.fromRGB(210, 80, 0),   c1 = Color3.fromRGB(110, 35, 0) },
}
local abilBtns = {}
for i, def in ipairs(ABIL_DEFS) do
	local btn = Instance.new("TextButton")
	btn.Size             = UDim2.new(0.86, 0, 0, 50)
	btn.Position         = UDim2.new(0.07, 0, 0, 44 + (i - 1) * 58)
	btn.BackgroundColor3 = def.c0
	btn.TextColor3       = Color3.fromRGB(255, 255, 255)
	btn.Text             = def.label
	btn.TextScaled       = true
	btn.Font             = Enum.Font.GothamBold
	btn.ZIndex           = 5
	corner(btn, 0.14)
	addGradient(btn, def.c0, def.c1, 135)
	addStroke(btn, Color3.fromRGB(255, 255, 255), 0.8)
	btn.Parent = AbilPanel
	abilBtns[def.key] = btn
end

-- Size the panel to fit the three buttons + header + cd label
AbilPanel.Size = UDim2.new(0, 158, 0, 44 + #ABIL_DEFS * 58 + 28)
CDLabel.Position = UDim2.new(0.06, 0, 0, 44 + #ABIL_DEFS * 58 + 4)

-- ── Target picker modal ───────────────────────────────────────
local PickerFrame = Instance.new("Frame")
PickerFrame.Name             = "TargetPicker"
PickerFrame.AnchorPoint      = Vector2.new(0.5, 0.5)
PickerFrame.Size             = UDim2.new(0, 290, 0.5, 0)
PickerFrame.Position         = UDim2.new(0.5, 0, 0.5, 0)
PickerFrame.BackgroundColor3 = Color3.fromRGB(8, 8, 20)
PickerFrame.BackgroundTransparency = 0.05
PickerFrame.Visible          = false
PickerFrame.ZIndex           = 15
corner(PickerFrame, 0.04)
addGradient(PickerFrame, Color3.fromRGB(18, 18, 36), Color3.fromRGB(6, 6, 16), 90)
addStroke(PickerFrame, Color3.fromRGB(55, 88, 215), 2)
PickerFrame.Parent = Gui

local PickerTitle = Instance.new("TextLabel")
PickerTitle.Size               = UDim2.new(1, 0, 0, 44)
PickerTitle.BackgroundColor3   = Color3.fromRGB(175, 18, 18)
PickerTitle.BackgroundTransparency = 0.2
PickerTitle.Text               = "Select Target"
PickerTitle.TextColor3         = Color3.fromRGB(255, 255, 255)
PickerTitle.TextScaled         = true
PickerTitle.Font               = Enum.Font.GothamBold
PickerTitle.ZIndex             = 16
corner(PickerTitle, 0.04)
PickerTitle.Parent = PickerFrame

local PickerScroll = Instance.new("ScrollingFrame")
PickerScroll.Size               = UDim2.new(0.92, 0, 1, -100)
PickerScroll.Position           = UDim2.new(0.04, 0, 0, 50)
PickerScroll.BackgroundTransparency = 1
PickerScroll.ScrollBarThickness = 2
PickerScroll.ScrollBarImageColor3 = Color3.fromRGB(80, 110, 230)
PickerScroll.CanvasSize         = UDim2.new(0, 0, 0, 0)
PickerScroll.ZIndex             = 16
PickerScroll.Parent             = PickerFrame
local PickerLayout = Instance.new("UIListLayout")
PickerLayout.Padding = UDim.new(0, 5)
PickerLayout.Parent  = PickerScroll

local PickerCancel = Instance.new("TextButton")
PickerCancel.AnchorPoint      = Vector2.new(0.5, 1)
PickerCancel.Size             = UDim2.new(0.48, 0, 0, 34)
PickerCancel.Position         = UDim2.new(0.5, 0, 1, -10)
PickerCancel.BackgroundColor3 = Color3.fromRGB(50, 50, 72)
PickerCancel.TextColor3       = Color3.fromRGB(190, 190, 190)
PickerCancel.Text             = "Cancel"
PickerCancel.TextScaled       = true
PickerCancel.Font             = Enum.Font.Gotham
PickerCancel.ZIndex           = 16
corner(PickerCancel, 0.3)
addStroke(PickerCancel, Color3.fromRGB(90, 90, 140), 1)
PickerCancel.Parent = PickerFrame
PickerCancel.MouseButton1Click:Connect(function() PickerFrame.Visible = false end)

-- ── Rage popup modal ──────────────────────────────────────────
local RageFrame = Instance.new("Frame")
RageFrame.Name             = "RagePopup"
RageFrame.AnchorPoint      = Vector2.new(0.5, 0.5)
RageFrame.Size             = UDim2.new(0, 370, 0.55, 0)
RageFrame.Position         = UDim2.new(0.5, 0, 0.5, 0)
RageFrame.BackgroundColor3 = Color3.fromRGB(10, 3, 3)
RageFrame.BackgroundTransparency = 0.05
RageFrame.Visible          = false
RageFrame.ZIndex           = 18
corner(RageFrame, 0.04)
addGradient(RageFrame, Color3.fromRGB(22, 5, 5), Color3.fromRGB(7, 2, 2), 90)
addStroke(RageFrame, Color3.fromRGB(210, 28, 28), 2)
RageFrame.Parent = Gui

local RageHeader = Instance.new("Frame")
RageHeader.Size             = UDim2.new(1, 0, 0, 58)
RageHeader.BackgroundColor3 = Color3.fromRGB(175, 18, 18)
RageHeader.BackgroundTransparency = 0.18
RageHeader.ZIndex           = 19
corner(RageHeader, 0.04)
RageHeader.Parent = RageFrame

local RageTitle = Instance.new("TextLabel")
RageTitle.Size               = UDim2.new(1, 0, 1, 0)
RageTitle.BackgroundTransparency = 1
RageTitle.Text               = "SENT BACK!"
RageTitle.TextColor3         = Color3.fromRGB(255, 255, 255)
RageTitle.TextScaled         = true
RageTitle.Font               = Enum.Font.GothamBold
RageTitle.ZIndex             = 20
RageTitle.Parent             = RageHeader

local RageSub = Instance.new("TextLabel")
RageSub.Size               = UDim2.new(0.88, 0, 0, 42)
RageSub.Position           = UDim2.new(0.06, 0, 0, 64)
RageSub.BackgroundTransparency = 1
RageSub.Text               = ""
RageSub.TextColor3         = Color3.fromRGB(175, 175, 175)
RageSub.TextScaled         = true
RageSub.TextWrapped        = true
RageSub.Font               = Enum.Font.Gotham
RageSub.ZIndex             = 19
RageSub.Parent             = RageFrame

local RageOffers = Instance.new("Frame")
RageOffers.Size               = UDim2.new(0.88, 0, 0, 160)
RageOffers.Position           = UDim2.new(0.06, 0, 0, 112)
RageOffers.BackgroundTransparency = 1
RageOffers.ZIndex             = 19
RageOffers.Parent             = RageFrame
local RageLayout = Instance.new("UIListLayout")
RageLayout.Padding = UDim.new(0, 6)
RageLayout.Parent  = RageOffers

local RageClose = Instance.new("TextButton")
RageClose.AnchorPoint      = Vector2.new(0.5, 1)
RageClose.Size             = UDim2.new(0.4, 0, 0, 34)
RageClose.Position         = UDim2.new(0.5, 0, 1, -12)
RageClose.BackgroundColor3 = Color3.fromRGB(50, 50, 72)
RageClose.TextColor3       = Color3.fromRGB(155, 155, 155)
RageClose.Text             = "No thanks"
RageClose.TextScaled       = true
RageClose.Font             = Enum.Font.Gotham
RageClose.ZIndex           = 19
corner(RageClose, 0.3)
addStroke(RageClose, Color3.fromRGB(90, 90, 140), 1)
RageClose.Parent = RageFrame
RageClose.MouseButton1Click:Connect(function() RageFrame.Visible = false end)

-- ════════════════════════════════════════════════════════════
-- LOCAL STATE
-- ════════════════════════════════════════════════════════════
local canTap     = false
local isRacing   = false
local falseFired = false   -- one false-start penalty max per round
local roundId    = 0
local positions  = {}
local pendingTargets = {}

-- ════════════════════════════════════════════════════════════
-- HELPERS
-- ════════════════════════════════════════════════════════════
local function setStatus(text, color)
	Status.Text       = text
	Status.TextColor3 = color or Color3.fromRGB(255, 255, 255)
end

-- Apply a color state to all three layers instantly (snapped tween)
local function setBtn(state, label, phaseText, phaseColor)
	local c = BTN[state]
	TweenService:Create(TapBtn,  TWEEN_SNAP, { BackgroundColor3 = c.bg   }):Play()
	TweenService:Create(TapRing, TWEEN_SNAP, { BackgroundColor3 = c.ring }):Play()
	TweenService:Create(TapGlow, TWEEN_SNAP, { BackgroundColor3 = c.glow }):Play()
	tapStroke.Color  = c.strk
	ringStroke.Color = c.strk
	TapBtn.TextColor3 = c.text
	tapGrad.Color = ColorSequence.new(c.g0, c.g1)
	if label     then TapBtn.Text          = label     end
	if phaseText then TapPhase.Text        = phaseText end
	if phaseColor then TapPhase.TextColor3 = phaseColor end
end

-- ── Animation threads ─────────────────────────────────────────
local animThread = nil

local function stopAnim()
	if animThread then task.cancel(animThread) end
	animThread = nil
	-- Reset transparencies
	TapGlow.BackgroundTransparency = 0.88
	TapRing.BackgroundTransparency = 0.62
end

-- Slow idle heartbeat while in RED/waiting state
local function startIdlePulse()
	stopAnim()
	animThread = task.spawn(function()
		while TapBtn.Visible and not canTap do
			TweenService:Create(TapGlow, TweenInfo.new(1.1, Enum.EasingStyle.Sine),
				{ BackgroundTransparency = 0.78 }):Play()
			task.wait(1.1)
			if canTap or not TapBtn.Visible then break end
			TweenService:Create(TapGlow, TweenInfo.new(1.1, Enum.EasingStyle.Sine),
				{ BackgroundTransparency = 0.92 }):Play()
			task.wait(1.1)
		end
	end)
end

-- Accelerating amber pulse: builds tension as flash approaches
local function startReadyPulse()
	stopAnim()
	animThread = task.spawn(function()
		local t = 0.52
		while not canTap do
			t = math.max(0.11, t * 0.84)
			TweenService:Create(TapRing, TweenInfo.new(t, Enum.EasingStyle.Sine),
				{ BackgroundTransparency = 0.24 }):Play()
			TweenService:Create(TapGlow, TweenInfo.new(t, Enum.EasingStyle.Sine),
				{ BackgroundTransparency = 0.64 }):Play()
			task.wait(t)
			if canTap then break end
			TweenService:Create(TapRing, TweenInfo.new(t, Enum.EasingStyle.Sine),
				{ BackgroundTransparency = 0.68 }):Play()
			TweenService:Create(TapGlow, TweenInfo.new(t, Enum.EasingStyle.Sine),
				{ BackgroundTransparency = 0.88 }):Play()
			task.wait(t)
		end
	end)
end

-- Fast bright green pulse while waiting for tap
local function startGreenPulse()
	stopAnim()
	animThread = task.spawn(function()
		while canTap do
			TweenService:Create(TapGlow, TweenInfo.new(0.32, Enum.EasingStyle.Sine),
				{ BackgroundTransparency = 0.40 }):Play()
			TweenService:Create(TapRing, TweenInfo.new(0.32, Enum.EasingStyle.Sine),
				{ BackgroundTransparency = 0.18 }):Play()
			task.wait(0.32)
			if not canTap then break end
			TweenService:Create(TapGlow, TweenInfo.new(0.32, Enum.EasingStyle.Sine),
				{ BackgroundTransparency = 0.74 }):Play()
			TweenService:Create(TapRing, TweenInfo.new(0.32, Enum.EasingStyle.Sine),
				{ BackgroundTransparency = 0.58 }):Play()
			task.wait(0.32)
		end
		TapGlow.BackgroundTransparency = 0.88
		TapRing.BackgroundTransparency = 0.62
	end)
end

-- Elastic size bounce (called when button state changes dramatically)
local NORMAL_SIZE = UDim2.new(0, 190, 0, 190)
local function bounceBig()
	TapBtn.Size = UDim2.new(0, 215, 0, 215)
	TweenService:Create(TapBtn, TWEEN_BOUNCE, { Size = NORMAL_SIZE }):Play()
end
local function bounceSmall()
	TapBtn.Size = UDim2.new(0, 168, 0, 168)
	TweenService:Create(TapBtn, TWEEN_BOUNCE, { Size = NORMAL_SIZE }):Play()
end

-- ════════════════════════════════════════════════════════════
-- TAP + FALSE START LOGIC
-- ════════════════════════════════════════════════════════════
local function handleTap()
	-- False start: tapped before green
	if isRacing and not canTap then
		if falseFired then return end
		falseFired = true
		EV.FalseStart:FireServer()

		FalseOverlay.BackgroundTransparency = 0.48
		TweenService:Create(FalseOverlay,
			TweenInfo.new(0.6, Enum.EasingStyle.Quad),
			{ BackgroundTransparency = 1 }):Play()

		bounceSmall()
		setBtn("red", "FALSE!", "PENALIZED", Color3.fromRGB(255, 55, 55))
		task.delay(1, function()
			if not canTap and TapBtn.Visible then
				setBtn("red", "WAIT", "STANDBY", Color3.fromRGB(80, 80, 105))
				startIdlePulse()
			end
		end)
		return
	end

	if not canTap then return end
	canTap = false
	stopAnim()

	EV.PlayerTapped:FireServer()
	bounceBig()
	setBtn("gold", "DONE!", "REGISTERED", Color3.fromRGB(255, 215, 60))
	task.delay(0.45, function()
		if TapBtn.Visible then
			setBtn("red", "WAIT", "STANDBY", Color3.fromRGB(80, 80, 105))
			startIdlePulse()
		end
	end)
end

-- ════════════════════════════════════════════════════════════
-- FLASH SIGNAL
-- ════════════════════════════════════════════════════════════
EV.FlashSignal.OnClientEvent:Connect(function()
	roundId    += 1
	falseFired  = false
	local myRound = roundId

	-- White screen flash
	FlashOverlay.BackgroundTransparency = 0
	TweenService:Create(FlashOverlay,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }):Play()

	-- Button explodes to GREEN with a size bounce
	canTap = true
	setBtn("green", "TAP!", "REACT NOW!", Color3.fromRGB(55, 255, 100))
	bounceBig()
	startGreenPulse()

	local window = GameConfig.FLASH_WINDOW + GameConfig.FLASH_EXTRA_WINDOW + 0.2
	task.delay(window, function()
		if roundId ~= myRound then return end
		if canTap then
			canTap = false
			stopAnim()
			bounceSmall()
			setBtn("red", "SLOW!", "TOO SLOW", Color3.fromRGB(200, 60, 60))
			task.delay(0.9, function()
				if roundId == myRound and TapBtn.Visible then
					setBtn("red", "WAIT", "STANDBY", Color3.fromRGB(80, 80, 105))
					startIdlePulse()
				end
			end)
		end
	end)
end)

TapBtn.MouseButton1Click:Connect(handleTap)

UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.Space or k == Enum.KeyCode.F then
		handleTap()
	elseif k == Enum.KeyCode.E then
		openPicker("elim", 1)
	elseif k == Enum.KeyCode.R then
		openPicker("double", 2)
	elseif k == Enum.KeyCode.T then
		EV.UseChaos:FireServer()
	end
end)

-- ════════════════════════════════════════════════════════════
-- TARGET PICKER
-- ════════════════════════════════════════════════════════════
function openPicker(abilityType, maxTargets)
	for _, c in ipairs(PickerScroll:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end
	pendingTargets = {}
	PickerTitle.Text = maxTargets > 1 and "Pick 2 Targets" or "Pick a Target"

	local others = {}
	for uid, data in pairs(positions) do
		if tonumber(uid) ~= LP.UserId then
			table.insert(others, { uid = tonumber(uid), data = data })
		end
	end
	table.sort(others, function(a, b) return a.data.line > b.data.line end)
	if #others == 0 then return end

	for _, entry in ipairs(others) do
		local uid  = entry.uid
		local data = entry.data
		local btn  = Instance.new("TextButton")
		btn.Size             = UDim2.new(1, 0, 0, 40)
		btn.BackgroundColor3 = Color3.fromRGB(36, 36, 60)
		btn.Text             = data.name .. "  ·  Line " .. data.line
		btn.TextColor3       = Color3.fromRGB(225, 225, 225)
		btn.TextScaled       = true
		btn.Font             = Enum.Font.Gotham
		btn.ZIndex           = 17
		corner(btn, 0.14)
		addStroke(btn, Color3.fromRGB(65, 78, 165), 1)
		btn.Parent = PickerScroll

		btn.MouseButton1Click:Connect(function()
			local target = Players:GetPlayerByUserId(uid)
			if not target then return end

			if maxTargets == 1 then
				PickerFrame.Visible = false
				if abilityType == "elim" then
					EV.UseEliminator:FireServer(target)
				end
			else
				if not table.find(pendingTargets, target) then
					table.insert(pendingTargets, target)
					btn.BackgroundColor3 = Color3.fromRGB(95, 0, 165)
					btn.Text = "  " .. data.name
				end
				if #pendingTargets >= 2 then
					PickerFrame.Visible = false
					EV.UseDouble:FireServer(pendingTargets[1], pendingTargets[2])
					pendingTargets = {}
				end
			end
		end)
	end

	PickerScroll.CanvasSize = UDim2.new(0, 0, 0, PickerLayout.AbsoluteContentSize.Y + 6)
	PickerFrame.Visible = true
end

abilBtns["eliminator"].MouseButton1Click:Connect(function() openPicker("elim", 1) end)
abilBtns["double"].MouseButton1Click:Connect(function()     openPicker("double", 2) end)
abilBtns["chaos"].MouseButton1Click:Connect(function()      EV.UseChaos:FireServer() end)

-- ════════════════════════════════════════════════════════════
-- LEADERBOARD
-- ════════════════════════════════════════════════════════════
local RANK_COLORS = {
	Color3.fromRGB(255, 215, 0),
	Color3.fromRGB(192, 192, 192),
	Color3.fromRGB(205, 127, 50),
}

EV.UpdatePos.OnClientEvent:Connect(function(data)
	positions = data

	for _, c in ipairs(LeaderScroll:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end

	local sorted = {}
	for uid, info in pairs(data) do
		table.insert(sorted, { uid = tonumber(uid), name = info.name, line = info.line })
	end
	table.sort(sorted, function(a, b) return a.line > b.line end)

	for rank, entry in ipairs(sorted) do
		local isMe      = entry.uid == LP.UserId
		local rankColor = RANK_COLORS[rank] or Color3.fromRGB(170, 170, 195)

		local row = Instance.new("Frame")
		row.Size             = UDim2.new(1, 0, 0, 38)
		row.BackgroundColor3 = isMe
			and Color3.fromRGB(28, 52, 165)
			or  Color3.fromRGB(20, 20, 38)
		row.BackgroundTransparency = isMe and 0.12 or 0.42
		row.LayoutOrder      = rank
		row.ZIndex           = 5
		corner(row, 0.2)
		if isMe then addStroke(row, Color3.fromRGB(80, 130, 255), 1.5) end
		row.Parent = LeaderScroll

		-- Rank number
		local rankLbl = Instance.new("TextLabel")
		rankLbl.Size               = UDim2.new(0, 30, 1, 0)
		rankLbl.BackgroundTransparency = 1
		rankLbl.Text               = tostring(rank)
		rankLbl.TextColor3         = rankColor
		rankLbl.TextScaled         = true
		rankLbl.Font               = Enum.Font.GothamBold
		rankLbl.ZIndex             = 6
		rankLbl.Parent             = row

		-- Name
		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size               = UDim2.new(1, -65, 1, 0)
		nameLbl.Position           = UDim2.new(0, 30, 0, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text               = entry.name
		nameLbl.TextColor3         = isMe
			and Color3.fromRGB(110, 185, 255)
			or  Color3.fromRGB(205, 205, 205)
		nameLbl.TextXAlignment     = Enum.TextXAlignment.Left
		nameLbl.TextScaled         = true
		nameLbl.Font               = isMe and Enum.Font.GothamBold or Enum.Font.Gotham
		nameLbl.ZIndex             = 6
		nameLbl.Parent             = row

		-- Line badge
		local lineLbl = Instance.new("TextLabel")
		lineLbl.Size               = UDim2.new(0, 30, 1, -8)
		lineLbl.Position           = UDim2.new(1, -34, 0, 4)
		lineLbl.BackgroundColor3   = Color3.fromRGB(36, 56, 188)
		lineLbl.BackgroundTransparency = 0.28
		lineLbl.Text               = tostring(entry.line)
		lineLbl.TextColor3         = Color3.fromRGB(255, 255, 255)
		lineLbl.TextScaled         = true
		lineLbl.Font               = Enum.Font.GothamBold
		lineLbl.ZIndex             = 7
		corner(lineLbl, 0.28)
		lineLbl.Parent = row
	end

	LeaderScroll.CanvasSize = UDim2.new(0, 0, 0, LeaderLayout.AbsoluteContentSize.Y + 6)
end)

-- ════════════════════════════════════════════════════════════
-- GAME STATE
-- ════════════════════════════════════════════════════════════
EV.GameState.OnClientEvent:Connect(function(state, a, b)
	local function hideHub()
		stopAnim()
		TapBtn.Visible   = false
		TapRing.Visible  = false
		TapGlow.Visible  = false
		TapPhase.Visible = false
		TapHint.Visible  = false
	end

	if state == "waiting" then
		isRacing = false
		canTap   = false
		hideHub()
		setStatus("Waiting for players...  " .. a .. "/" .. b)

	elseif state == "intermission" then
		isRacing = false
		hideHub()
		setStatus("Next game in  " .. a .. "s", Color3.fromRGB(185, 185, 185))

	elseif state == "countdown" then
		hideHub()
		setStatus("Starting in  " .. a .. "...", Color3.fromRGB(255, 210, 0))

	elseif state == "race_start" then
		isRacing   = true
		falseFired = false
		canTap     = false
		setBtn("red", "WAIT", "STANDBY", Color3.fromRGB(80, 80, 105))
		TapBtn.Visible   = true
		TapRing.Visible  = true
		TapGlow.Visible  = true
		TapPhase.Visible = true
		TapHint.Visible  = true
		startIdlePulse()
		setStatus("GO!", Color3.fromRGB(55, 255, 110))
		task.delay(1.5, function() setStatus("Watch the button...") end)

	elseif state == "get_ready" then
		if not canTap then
			setBtn("amber", "READY", "GET READY!", Color3.fromRGB(255, 165, 30))
			startReadyPulse()
		end
		setStatus("Get ready...", Color3.fromRGB(255, 165, 30))

	elseif state == "advanced" then
		local who, line = a, b
		local isMe = who == LP.DisplayName
		setStatus(
			(isMe and "YOU" or who) .. "  moved to Line " .. line .. "!",
			isMe and Color3.fromRGB(80, 255, 130) or Color3.fromRGB(255, 210, 100)
		)
		task.delay(2, function() setStatus("Watch the button...") end)

	elseif state == "no_tap" then
		setStatus("Nobody tapped!", Color3.fromRGB(155, 155, 155))
		task.delay(1.5, function() setStatus("Watch the button...") end)

	elseif state == "game_over" then
		local winner = a
		isRacing = false
		canTap   = false
		hideHub()
		local isMe = winner == LP.DisplayName
		setStatus(
			isMe and "YOU WIN!  Entering VIP Room..." or (winner .. " wins!"),
			isMe and Color3.fromRGB(255, 215, 0) or Color3.fromRGB(200, 200, 200)
		)

	elseif state == "false_start" then
		setStatus("FALSE START!  Dropped to Line " .. a .. "!", Color3.fromRGB(255, 45, 45))
		task.delay(2.5, function() setStatus("Watch the button...") end)

	elseif state == "chaos_activated" then
		local who = a
		setStatus(
			(who == LP.DisplayName and "YOU" or who) .. " used Chaos Mode!",
			Color3.fromRGB(255, 120, 0)
		)
		task.delay(2.5, function() setStatus("Watch the button...") end)

	elseif state == "sent_back" then
		setStatus("Sent back to Line " .. a .. "!", Color3.fromRGB(255, 45, 45))

	elseif state == "shield_blocked" then
		setStatus("Immunity Shield blocked the attack!", Color3.fromRGB(80, 200, 255))
	end
end)

-- ════════════════════════════════════════════════════════════
-- ABILITY FEEDBACK
-- ════════════════════════════════════════════════════════════
EV.AbilityResult.OnClientEvent:Connect(function(result, a)
	if result == "cooldown" then
		task.spawn(function()
			for i = a, 1, -1 do
				CDLabel.Text = "CD:  " .. i .. "s"
				task.wait(1)
			end
			CDLabel.Text = ""
		end)
	elseif result == "elim_success" then
		setStatus("Eliminated  " .. a .. "!", Color3.fromRGB(255, 45, 45))
	elseif result == "blocked_by_shield" then
		setStatus(a .. "  blocked with their shield!", Color3.fromRGB(80, 200, 255))
	elseif result == "chaos_success" then
		setStatus("Chaos Mode activated!", Color3.fromRGB(255, 120, 0))
	elseif result == "double_result" then
		setStatus("Double Trouble: hit  " .. a .. " player(s)!", Color3.fromRGB(160, 0, 230))
	end
end)

EV.ReqPurchase.OnClientEvent:Connect(function(passId)
	MarketplaceService:PromptGamePassPurchase(LP, passId)
end)

-- ════════════════════════════════════════════════════════════
-- RAGE POPUP
-- ════════════════════════════════════════════════════════════
local function makeOfferBtn(parent, label, passId, c0, c1)
	local btn = Instance.new("TextButton")
	btn.Size             = UDim2.new(1, 0, 0, 46)
	btn.BackgroundColor3 = c0
	btn.TextColor3       = Color3.fromRGB(255, 255, 255)
	btn.Text             = label
	btn.TextScaled       = true
	btn.Font             = Enum.Font.GothamBold
	btn.ZIndex           = 20
	corner(btn, 0.12)
	addGradient(btn, c0, c1 or Color3.fromRGB(0, 0, 0), 135)
	addStroke(btn, Color3.fromRGB(255, 255, 255), 0.8)
	btn.Parent = parent
	btn.MouseButton1Click:Connect(function()
		RageFrame.Visible = false
		MarketplaceService:PromptGamePassPurchase(LP, passId)
	end)
end

EV.ShowRage.OnClientEvent:Connect(function(popupType, data)
	for _, c in ipairs(RageOffers:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end

	if popupType == "killed" then
		RageTitle.Text = "SENT BACK TO LINE 1!"
		RageSub.Text   = "Someone eliminated you. Want protection — or revenge?"
		makeOfferBtn(RageOffers, "Immunity Shield  —  Block 1 Kill  (150 R$)",
			data.IMMUNITY_SHIELD,
			Color3.fromRGB(22, 88, 210), Color3.fromRGB(8, 38, 120))
		makeOfferBtn(RageOffers, "Eliminator  —  Strike Back  (300 R$)",
			data.ELIMINATOR,
			Color3.fromRGB(175, 22, 22), Color3.fromRGB(85, 7, 7))

	elseif popupType == "losses" then
		local n = data.losses
		RageTitle.Text = n .. " LOSSES IN A ROW!"
		RageSub.Text   = "Stack the odds before the next game."
		makeOfferBtn(RageOffers, "Reflex Boost  —  React Faster  (50 R$)",
			data.REFLEX_BOOST,
			Color3.fromRGB(22, 148, 48), Color3.fromRGB(8, 78, 22))
		makeOfferBtn(RageOffers, "Eliminator  —  Send Them Back  (300 R$)",
			data.ELIMINATOR,
			Color3.fromRGB(175, 22, 22), Color3.fromRGB(85, 7, 7))
		makeOfferBtn(RageOffers, "Chaos Mode  —  Scramble All  (800 R$)",
			data.CHAOS_MODE,
			Color3.fromRGB(195, 78, 0), Color3.fromRGB(100, 32, 0))
	end

	RageFrame.Visible = true
	task.delay(14, function() RageFrame.Visible = false end)
end)
