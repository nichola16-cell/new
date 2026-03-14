-- BackgroundUI.lua  — Dungeon Atmosphere v3
-- Clean: dark stone base, slow drifting ember/dust particles that
-- climb upward, subtle vignette. No huge glowing blobs.
-- DisplayOrder=1 — always sits behind everything.

local Players      = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService   = game:GetService("RunService")
local player       = Players.LocalPlayer
local playerGui    = player:WaitForChild("PlayerGui")

math.randomseed(os.clock() * 10000)
local TI = TweenInfo.new

local sg = Instance.new("ScreenGui")
sg.Name="BackgroundUI" sg.ResetOnSpawn=false
sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
sg.DisplayOrder=1 sg.IgnoreGuiInset=true sg.Parent=playerGui

-- -- helpers --------------------------------------------------
local function Crn(p,r) local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r) c.Parent=p end
local function Frame(par,props)
	local f=Instance.new("Frame") f.BorderSizePixel=0
	for k,v in pairs(props) do f[k]=v end f.Parent=par return f
end
local function AlphaGrad(p,seq,rot)
	local g=Instance.new("UIGradient") g.Transparency=seq g.Rotation=rot or 90 g.Parent=p
end
local function ColorGrad(p,seq,rot)
	local g=Instance.new("UIGradient") g.Color=seq g.Rotation=rot or 90 g.Parent=p
end

-- ------------------------------------------------------------
-- BASE — very dark stone purple-black gradient
-- ------------------------------------------------------------
local base = Frame(sg, {
	Size=UDim2.new(1,0,1,0), ZIndex=1,
	BackgroundColor3=Color3.fromRGB(6,5,10),
})
ColorGrad(base, ColorSequence.new{
	ColorSequenceKeypoint.new(0,   Color3.fromRGB(9,6,16)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(6,5,12)),
	ColorSequenceKeypoint.new(1,   Color3.fromRGB(4,3,8)),
}, 160)

-- ------------------------------------------------------------
-- VIGNETTE — dark pressing-in from all edges
-- ------------------------------------------------------------
-- Horizontal vignette
local vigH = Frame(sg, {Size=UDim2.new(1,0,1,0), ZIndex=2,
	BackgroundColor3=Color3.fromRGB(0,0,0), BackgroundTransparency=1})
AlphaGrad(vigH, NumberSequence.new{
	NumberSequenceKeypoint.new(0,   0.0),
	NumberSequenceKeypoint.new(0.15, 0.5),
	NumberSequenceKeypoint.new(0.5, 1.0),
	NumberSequenceKeypoint.new(0.85, 0.5),
	NumberSequenceKeypoint.new(1,   0.0),
}, 0)
-- Vertical vignette
local vigV = Frame(sg, {Size=UDim2.new(1,0,1,0), ZIndex=2,
	BackgroundColor3=Color3.fromRGB(0,0,0), BackgroundTransparency=1})
AlphaGrad(vigV, NumberSequence.new{
	NumberSequenceKeypoint.new(0,   0.0),
	NumberSequenceKeypoint.new(0.1, 0.55),
	NumberSequenceKeypoint.new(0.45, 1.0),
	NumberSequenceKeypoint.new(0.9, 0.45),
	NumberSequenceKeypoint.new(1,   0.0),
}, 90)

-- ------------------------------------------------------------
-- SUBTLE FLOOR WARMTH — very faint amber glow at the bottom
-- Gives a hint that there are hot coals below, not a big blob
-- ------------------------------------------------------------
local floorWarm = Frame(sg, {
	Size=UDim2.new(1,0,0,80), Position=UDim2.new(0,0,1,-50),
	BackgroundColor3=Color3.fromRGB(140,55,8),
	BackgroundTransparency=0.88, ZIndex=3,
})
AlphaGrad(floorWarm, NumberSequence.new{
	NumberSequenceKeypoint.new(0,   1),
	NumberSequenceKeypoint.new(0.35, 0.3),
	NumberSequenceKeypoint.new(0.65, 0.3),
	NumberSequenceKeypoint.new(1,   1),
}, 90)

-- Slow pulse on floor warmth
task.spawn(function()
	while true do
		TweenService:Create(floorWarm, TI(2.2,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),
			{BackgroundTransparency=0.80}):Play()
		task.wait(2.2)
		TweenService:Create(floorWarm, TI(2.2,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),
			{BackgroundTransparency=0.92}):Play()
		task.wait(2.2)
	end
end)

-- ------------------------------------------------------------
-- SUBTLE TOP BLEED — very faint purple at the top (dungeon sky)
-- ------------------------------------------------------------
local topWarm = Frame(sg, {
	Size=UDim2.new(1,0,0,120), Position=UDim2.new(0,0,0,-20),
	BackgroundColor3=Color3.fromRGB(55,15,80),
	BackgroundTransparency=0.88, ZIndex=3,
})
AlphaGrad(topWarm, NumberSequence.new{
	NumberSequenceKeypoint.new(0,   0.2),
	NumberSequenceKeypoint.new(0.6, 0.7),
	NumberSequenceKeypoint.new(1,   1),
}, 90)

-- ------------------------------------------------------------
-- PARTICLE SYSTEM
-- Two types of particles share the same spawner:
--   • EMBER  — orange/red, small, rises faster, fades near top
--   • DUST   — blue-grey, tiny, rises slowly, very faint
-- Both start from the bottom and drift slightly sideways.
-- ------------------------------------------------------------
local particleCon = Frame(sg, {
	Size=UDim2.new(1,0,1,0), BackgroundTransparency=1, ZIndex=4,
	ClipsDescendants=false,
})

-- Pre-built particle configs
local PARTICLE_TYPES = {
	-- Embers
	{ col=Color3.fromRGB(255,130,20),  szMin=3, szMax=6,  alphaMin=0.15, alphaMax=0.45,
		durMin=4,  durMax=8,  riseDist=0.55, driftScale=0.08, weight=3 },
	{ col=Color3.fromRGB(255,70,10),   szMin=2, szMax=4,  alphaMin=0.2,  alphaMax=0.5,
		durMin=3,  durMax=6,  riseDist=0.45, driftScale=0.06, weight=2 },
	-- Sparks (tiny bright)
	{ col=Color3.fromRGB(255,220,100), szMin=2, szMax=3,  alphaMin=0.1,  alphaMax=0.35,
		durMin=2,  durMax=4,  riseDist=0.35, driftScale=0.10, weight=1 },
	-- Dust motes (blue-grey, very faint)
	{ col=Color3.fromRGB(100,90,140),  szMin=2, szMax=4,  alphaMin=0.55, alphaMax=0.80,
		durMin=6,  durMax=14, riseDist=0.30, driftScale=0.04, weight=3 },
	{ col=Color3.fromRGB(70,65,110),   szMin=1, szMax=3,  alphaMin=0.60, alphaMax=0.85,
		durMin=8,  durMax=16, riseDist=0.22, driftScale=0.03, weight=2 },
}

-- Build a weighted pool for fast random selection
local pool = {}
for _, pt in ipairs(PARTICLE_TYPES) do
	for _ = 1, pt.weight do table.insert(pool, pt) end
end

local function SpawnParticle()
	local pt  = pool[math.random(#pool)]
	local sz  = math.random(pt.szMin, pt.szMax)
	local startX = math.random() -- 0..1 across screen
	local drift  = (math.random() - 0.5) * pt.driftScale
	local dur    = pt.durMin + math.random() * (pt.durMax - pt.durMin)
	local startT = pt.alphaMin + math.random() * (pt.alphaMax - pt.alphaMin)
	-- Start slightly below the visible bottom
	local startY = 1.02 + math.random() * 0.08

	local p = Frame(particleCon, {
		Size             = UDim2.new(0, sz, 0, sz),
		Position         = UDim2.new(startX, 0, startY, 0),
		BackgroundColor3 = pt.col,
		BackgroundTransparency = startT,
		ZIndex           = 5,
	})
	Crn(p, sz)

	-- Rise upward, drift sideways, fade out
	local endY = startY - pt.riseDist
	local endX = startX + drift
	TweenService:Create(p, TI(dur, Enum.EasingStyle.Linear), {
		Position             = UDim2.new(endX, 0, endY, 0),
		BackgroundTransparency = 1,
		Size                 = UDim2.new(0, math.max(1, sz-1), 0, math.max(1, sz-1)),
	}):Play()

	task.delay(dur, function()
		if p and p.Parent then p:Destroy() end
	end)
end

-- ------------------------------------------------------------
-- SLOW DRIFT WISPS — very faint large shapes drifting across
-- Much smaller/dimmer than before, just adds depth
-- ------------------------------------------------------------
local function SpawnWisp()
	local fromLeft = math.random() < 0.5
	local sx = fromLeft and -0.08 or 1.06
	local ex = fromLeft and (0.4 + math.random() * 0.5) or (-0.1 - math.random() * 0.3)
	local yp = 0.3 + math.random() * 0.5
	local w  = 0.06 + math.random() * 0.10   -- much narrower than before
	local dur = 18 + math.random() * 14

	local wisp = Frame(sg, {
		Size             = UDim2.new(w, 0, 0, 28 + math.random(20)),
		Position         = UDim2.new(sx, 0, yp, 0),
		BackgroundColor3 = Color3.fromRGB(12, 8, 22),
		BackgroundTransparency = 0.78,
		ZIndex           = 3,
	})
	Crn(wisp, 14)

	-- Soft edges
	local ag = Instance.new("UIGradient")
	ag.Transparency = NumberSequence.new{
		NumberSequenceKeypoint.new(0,   1),
		NumberSequenceKeypoint.new(0.25, 0.4),
		NumberSequenceKeypoint.new(0.5,  0.25),
		NumberSequenceKeypoint.new(0.75, 0.4),
		NumberSequenceKeypoint.new(1,   1),
	}
	ag.Rotation = 0
	ag.Parent = wisp

	TweenService:Create(wisp, TI(dur, Enum.EasingStyle.Linear), {
		Position             = UDim2.new(ex, 0, yp - 0.03, 0),
		BackgroundTransparency = 1,
	}):Play()

	task.delay(dur, function()
		if wisp and wisp.Parent then wisp:Destroy() end
	end)
end

-- ------------------------------------------------------------
-- RUNTIME LOOP
-- ------------------------------------------------------------
local particleTimer = 0
local wispTimer     = 0

RunService.Heartbeat:Connect(function(dt)
	-- Spawn particles at ~8 per second
	particleTimer = particleTimer + dt
	if particleTimer > 0.125 then
		particleTimer = 0
		SpawnParticle()
		-- Occasionally spawn a second one for density variation
		if math.random() < 0.3 then SpawnParticle() end
	end

	-- Wisps every ~6s
	wispTimer = wispTimer + dt
	if wispTimer > 6 then
		wispTimer = 0
		SpawnWisp()
	end
end)

-- Seed a few wisps immediately so screen isn't empty on join
for i = 1, 3 do
	task.delay(i * 2, SpawnWisp)
end
