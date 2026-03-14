--[[
+--------------------------------------------------------------+
¦  ENDLESS DUNGEON — UIManager (Main HUD)                     ¦
¦  Place as: StarterGui > MainHUD (LocalScript)               ¦
+--------------------------------------------------------------+

PLACEMENT:
  StarterGui
  +-- MainHUD  (ScreenGui, ResetOnSpawn=false, DisplayOrder=5)
      +-- (all UI built by this script)
--]]

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes   = ReplicatedStorage:WaitForChild("Remotes")

local UpdateGoldRE      = Remotes:WaitForChild("UpdateGold")
local FloorStartRE      = Remotes:WaitForChild("FloorStart")
local FloorCompleteRE   = Remotes:WaitForChild("FloorComplete")
local RequestStartFloor = Remotes:WaitForChild("RequestStartFloor")
local FloorHistoryRE    = Remotes:WaitForChild("FloorHistory")
local PartySyncRE       = Remotes:WaitForChild("PartySync")

-- -- Design tokens ---------------------------------------------
local C = {
	-- Backgrounds
	BG        = Color3.fromRGB(10,  11, 16),
	NAV       = Color3.fromRGB(12,  13, 20),
	CARD      = Color3.fromRGB(18,  20, 30),
	CARD2     = Color3.fromRGB(22,  25, 38),

	-- Borders
	BDR       = Color3.fromRGB(38,  42, 65),
	BDRL      = Color3.fromRGB(65,  72,115),

	-- Accents
	GOLD      = Color3.fromRGB(212,175, 55),
	GOLDD     = Color3.fromRGB(130,100, 22),
	GOLDL     = Color3.fromRGB(255,220, 90),
	PURPLE    = Color3.fromRGB( 90, 45,170),
	PURPLED   = Color3.fromRGB( 50, 22, 95),
	PURPLEL   = Color3.fromRGB(140, 80,255),

	-- Text
	WHITE     = Color3.fromRGB(230,228,248),
	MUTED     = Color3.fromRGB(105,110,148),
	DIM       = Color3.fromRGB( 55, 60, 92),

	-- State
	GREEN     = Color3.fromRGB( 50,185, 95),
	GREEND    = Color3.fromRGB( 25, 95, 48),
	RED       = Color3.fromRGB(185, 50, 50),
	TEAL      = Color3.fromRGB( 45,185,165),
}

-- Per-tab accent colours
local TAB_ACCENT = {
	Attributes  = Color3.fromRGB( 80,145,255),
	History     = Color3.fromRGB(175, 75,255),
	Inventory   = Color3.fromRGB( 50,185,130),
	["Top Floors"]=Color3.fromRGB(212,175, 55),
	Party       = Color3.fromRGB(175, 55,220),
	Roll        = Color3.fromRGB(100, 55,210),
	Sacrifice   = Color3.fromRGB(215, 55, 55),
	Shop        = Color3.fromRGB( 50,175, 95),
}

-- Tab definitions  (no Upgrade)
local TABS = {
	{name="Attributes",  icon="?"},
	{name="History",     icon="??"},
	{name="Inventory",   icon="??"},
	{name="Top Floors",  icon="??"},
	{name="Party",       icon="?"},
	{name="Roll",        icon="??"},
	{name="Sacrifice",   icon="??"},
	{name="Shop",        icon="??"},
}

-- Panel name map  (tab name ? exact Frame.Name in that panel's ScreenGui)
local PANEL_NAMES = {
	Attributes    = "AttributesPanel",
	History       = "HistoryPanel",
	Inventory     = "InventoryPanel",
	["Top Floors"]= "Top FloorsPanel",
	Party         = "PartyPanel",
	Roll          = "RollPanel",
	Sacrifice     = "SacrificePanel",
	Shop          = "ShopPanel",
}

-- -- Helpers ---------------------------------------------------
local TI = TweenInfo.new

local function Crn(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = p
end
local function Stk(p, col, t)
	local s = Instance.new("UIStroke")
	s.Color = col  s.Thickness = t or 1.5
	s.Parent = p  return s
end
local function Grad(p, c0, c1, rot)
	local g = Instance.new("UIGradient")
	g.Color    = ColorSequence.new(c0, c1)
	g.Rotation = rot or 90
	g.Parent   = p
end
local function Lbl(par, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	for k,v in pairs(props) do l[k]=v end
	l.Parent = par  return l
end
local function Btn(par, props)
	local b = Instance.new("TextButton")
	b.BorderSizePixel = 0
	for k,v in pairs(props) do b[k]=v end
	b.Parent = par  return b
end

-- Bounce animation: scale up then back, simulated via Size tween
local function BounceBtn(btn, origSize)
	local mid = UDim2.new(
		origSize.X.Scale, origSize.X.Offset*0.93,
		origSize.Y.Scale, origSize.Y.Offset*0.93
	)
	TweenService:Create(btn, TI(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Size=mid}):Play()
	task.delay(0.09, function()
		TweenService:Create(btn, TI(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size=origSize}):Play()
	end)
end

-- Find a panel Frame across all ScreenGuis
-- Search once across all current ScreenGuis
local function SearchForPanel(panelName)
	for _, gui in ipairs(playerGui:GetChildren()) do
		if gui:IsA("ScreenGui") then
			local p = gui:FindFirstChild(panelName)
			if p and p:IsA("Frame") then return p end
			for _, ch in ipairs(gui:GetChildren()) do
				if ch:IsA("Frame") and ch.Name == panelName then return ch end
			end
		end
	end
	return nil
end

-- Cache of already-found panels so we don't re-search every click
local panelCache = {}

-- FindPanel: checks cache first, then searches existing GUIs,
-- then waits up to 5 seconds for the panel to be created
local function FindPanel(panelName)
	-- Return cached result if we already found it
	if panelCache[panelName] and panelCache[panelName].Parent then
		return panelCache[panelName]
	end

	-- Try an immediate search first
	local found = SearchForPanel(panelName)
	if found then
		panelCache[panelName] = found
		return found
	end

	-- Panel not ready yet — wait for it (LocalScripts load async)
	-- Poll every 0.05s for up to 5 seconds
	local deadline = tick() + 5
	while tick() < deadline do
		task.wait(0.05)
		found = SearchForPanel(panelName)
		if found then
			panelCache[panelName] = found
			return found
		end
	end

	warn("[MainHUD] Timed out waiting for panel: " .. tostring(panelName))
	return nil
end

-- ------------------------------------------------------------
-- SCREEN GUI
-- ------------------------------------------------------------
local sg = Instance.new("ScreenGui")
sg.Name            = "MainHUD"
sg.ResetOnSpawn    = false
sg.ZIndexBehavior  = Enum.ZIndexBehavior.Sibling
sg.DisplayOrder    = 5
sg.IgnoreGuiInset  = false
sg.Parent          = playerGui

-- ------------------------------------------------------------
-- TOP NAV BAR
-- (glass-style, subtle gradient, per-tab accent underlines)
-- ------------------------------------------------------------
local nav = Instance.new("Frame")
nav.Name             = "NavBar"
nav.Size             = UDim2.new(1, 0, 0, 50)
nav.Position         = UDim2.new(0, 0, 0, 0)
nav.BackgroundColor3 = C.NAV
nav.BorderSizePixel  = 0
nav.ZIndex           = 100
nav.Parent           = sg
-- Bottom glass line
local navLine = Instance.new("Frame")
navLine.Size             = UDim2.new(1, 0, 0, 1)
navLine.Position         = UDim2.new(0, 0, 1, -1)
navLine.BackgroundColor3 = C.BDRL
navLine.BackgroundTransparency = 0.5
navLine.BorderSizePixel  = 0
navLine.ZIndex           = 101
navLine.Parent           = nav

-- Very subtle gradient on nav bar
Grad(nav, Color3.fromRGB(14,16,26), Color3.fromRGB(10,11,18), 180)

-- -- Gold display (far right) ----------------------------------
local goldBox = Instance.new("Frame")
goldBox.Size             = UDim2.new(0, 118, 0, 32)
goldBox.Position         = UDim2.new(1, -126, 0.5, -16)
goldBox.BackgroundColor3 = Color3.fromRGB(22, 18, 8)
goldBox.BorderSizePixel  = 0
goldBox.ZIndex           = 102
goldBox.Parent           = nav
Crn(goldBox, 7)
Stk(goldBox, C.GOLDD, 1.5)
Grad(goldBox, Color3.fromRGB(30,22,8), Color3.fromRGB(18,14,5), 180)

-- "Gold" label on left
local goldIcon = Lbl(goldBox, {
	Size=UDim2.new(0,38,1,0), Position=UDim2.new(0,4,0,0),
	Text="Gold", TextScaled=true, Font=Enum.Font.GothamBold,
	TextColor3=C.GOLD, ZIndex=103,
})

local goldAmt = Lbl(goldBox, {
	Name="GoldAmt",
	Size=UDim2.new(1,-44,1,0), Position=UDim2.new(0,42,0,0),
	Text="0", TextScaled=true, Font=Enum.Font.GothamBold,
	TextColor3=C.WHITE, ZIndex=103,
	TextXAlignment=Enum.TextXAlignment.Left,
})

-- Gold bounce when it updates
local prevGold = 0
UpdateGoldRE.OnClientEvent:Connect(function(g)
	g = math.floor(g or 0)
	local s = tostring(g):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
	goldAmt.Text = s

	if g > prevGold then
		-- brief gold glow
		TweenService:Create(goldAmt, TI(0.12), {TextColor3=C.GOLDL}):Play()
		task.delay(0.15, function()
			TweenService:Create(goldAmt, TI(0.3), {TextColor3=C.WHITE}):Play()
		end)
		BounceBtn(goldBox, goldBox.Size)
	end
	prevGold = g
end)

-- -- Button container (centered in nav) ------------------------
local btnCon = Instance.new("Frame")
btnCon.Size             = UDim2.new(1, -140, 1, 0)
btnCon.BackgroundTransparency = 1
btnCon.BorderSizePixel  = 0
btnCon.ZIndex           = 101
btnCon.Parent           = nav

local btnLayout = Instance.new("UIListLayout")
btnLayout.FillDirection      = Enum.FillDirection.Horizontal
btnLayout.HorizontalAlignment= Enum.HorizontalAlignment.Center
btnLayout.VerticalAlignment  = Enum.VerticalAlignment.Center
btnLayout.Padding            = UDim.new(0, 3)
btnLayout.Parent             = btnCon

-- Tab state
local activeTab = nil
local navBtns   = {}

local function SetActive(name, active)
	local btn = navBtns[name]
	if not btn then return end
	local accent = TAB_ACCENT[name] or C.GOLD
	if active then
		TweenService:Create(btn, TI(0.15), {
			BackgroundColor3 = Color3.fromRGB(22,24,38),
			TextColor3       = C.WHITE,
		}):Play()
		local u = btn:FindFirstChild("Underline")
		if u then TweenService:Create(u, TI(0.15), {BackgroundTransparency=0}):Play() end
	else
		TweenService:Create(btn, TI(0.15), {
			BackgroundColor3 = C.NAV,
			TextColor3       = C.MUTED,
		}):Play()
		local u = btn:FindFirstChild("Underline")
		if u then TweenService:Create(u, TI(0.15), {BackgroundTransparency=1}):Play() end
	end
end

local function CloseAll()
	for name,_ in pairs(PANEL_NAMES) do
		-- Use the instant search (no waiting) for closing — if it's not found it's already hidden
		local p = panelCache[PANEL_NAMES[name]] or SearchForPanel(PANEL_NAMES[name])
		if p then p.Visible = false end
		SetActive(name, false)
	end
	activeTab = nil
end

local function OpenTab(name)
	if activeTab == name then CloseAll() return end
	CloseAll()
	-- Run in a separate thread because FindPanel may yield while waiting
	-- for the panel's LocalScript to finish building the Frame
	task.spawn(function()
		local p = FindPanel(PANEL_NAMES[name] or "")
		if p then
			p.Visible = true
			activeTab = name
			SetActive(name, true)
		else
			warn("[MainHUD] Panel not found for tab: "..tostring(name))
		end
	end)
end

-- Build nav buttons
for _, tab in ipairs(TABS) do
	local accent = TAB_ACCENT[tab.name] or C.GOLD

	local btn = Btn(btnCon, {
		Name             = tab.name,
		Size             = UDim2.new(0, 0, 0, 36),
		AutomaticSize    = Enum.AutomaticSize.X,
		BackgroundColor3 = C.NAV,
		Font             = Enum.Font.GothamBold,
		TextSize         = 12,
		TextColor3       = C.MUTED,
		Text             = tab.icon .. "  " .. tab.name,
		ZIndex           = 102,
	})
	Crn(btn, 6)
	Stk(btn, C.BDR, 1)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft  = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = btn

	-- Accent underline
	local ul = Instance.new("Frame")
	ul.Name             = "Underline"
	ul.Size             = UDim2.new(1, 0, 0, 2)
	ul.Position         = UDim2.new(0, 0, 1, -2)
	ul.BackgroundColor3 = accent
	ul.BorderSizePixel  = 0
	ul.BackgroundTransparency = 1
	ul.ZIndex           = 103
	ul.Parent           = btn

	navBtns[tab.name] = btn
	local capName = tab.name

	btn.MouseButton1Click:Connect(function()
		BounceBtn(btn, btn.Size)
		OpenTab(capName)
	end)
	btn.MouseEnter:Connect(function()
		if activeTab ~= capName then
			TweenService:Create(btn, TI(0.12), {
				BackgroundColor3 = Color3.fromRGB(18,20,32),
				TextColor3       = C.WHITE,
			}):Play()
		end
	end)
	btn.MouseLeave:Connect(function()
		if activeTab ~= capName then
			TweenService:Create(btn, TI(0.12), {
				BackgroundColor3 = C.NAV,
				TextColor3       = C.MUTED,
			}):Play()
		end
	end)
end

-- ------------------------------------------------------------
-- FLOOR REMOTE LISTENERS  (update existing FloorUI elements)
-- Start button + auto toggles live in the original FloorUI script
-- ------------------------------------------------------------
local inFloor = false

FloorStartRE.OnClientEvent:Connect(function(data)
	inFloor = true
end)

FloorCompleteRE.OnClientEvent:Connect(function(data)
	inFloor = false
end)

-- ------------------------------------------------------------
-- UI ENTRANCE ANIMATION  (on join)
-- ------------------------------------------------------------
task.spawn(function()
	nav.Position = UDim2.new(0, 0, 0, -55)
	task.wait(0.3)
	TweenService:Create(nav, TI(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0,0,0,0),
	}):Play()
end)

-- ------------------------------------------------------------
-- UIEvents folder + CloseUI BindableEvent
-- ------------------------------------------------------------
local evf = Instance.new("Folder")
evf.Name   = "UIEvents"
evf.Parent = playerGui

local cue = Instance.new("BindableEvent")
cue.Name   = "CloseUI"
cue.Parent = evf

cue.Event:Connect(function(panelName)
	for name, pn in pairs(PANEL_NAMES) do
		if panelName:find(pn) or panelName:find(name:gsub(" ","")) then
			SetActive(name, false)
			if activeTab == name then activeTab = nil end
		end
	end
end)

return {}
