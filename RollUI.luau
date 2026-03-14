-- RollUI.lua  v3
-- Fixed: panel fits screen, title has no dice icon, chance chips scroll horizontally,
-- rarity-tier animations (Common=pop, Rare=border flash, Epic=screen flash,
-- Legendary=golden splash, Mythic/Divine/Transcendent=escalating full-screen reveals)

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes   = ReplicatedStorage:WaitForChild("Remotes")

local RollNPCRE    = Remotes:WaitForChild("RollNPC")
local PartySyncRE  = Remotes:WaitForChild("PartySync")
local UpdateGoldRE = Remotes:WaitForChild("UpdateGold")
local AddToPartyRE = Remotes:WaitForChild("AddToParty")

local C = {
	BG=Color3.fromRGB(14,14,20), PANEL=Color3.fromRGB(20,22,32), CARD=Color3.fromRGB(26,28,40),
	BDR=Color3.fromRGB(45,50,75), BDRL=Color3.fromRGB(70,80,120),
	GOLD=Color3.fromRGB(212,175,55), GOLDD=Color3.fromRGB(130,100,25),
	WHITE=Color3.fromRGB(230,228,245), MUTED=Color3.fromRGB(110,115,150),
	DIM=Color3.fromRGB(55,60,88), GREEN=Color3.fromRGB(55,185,100), RED=Color3.fromRGB(185,55,55),
}
local RARITY={
	Common      ={col=Color3.fromRGB(155,160,180),bg=Color3.fromRGB(30,33,50) },
	Uncommon    ={col=Color3.fromRGB(75,205,100), bg=Color3.fromRGB(15,48,25) },
	Rare        ={col=Color3.fromRGB(75,140,255), bg=Color3.fromRGB(12,35,95) },
	Epic        ={col=Color3.fromRGB(175,75,255), bg=Color3.fromRGB(50,12,90) },
	Legendary   ={col=Color3.fromRGB(255,195,40), bg=Color3.fromRGB(85,58,6)  },
	Mythic      ={col=Color3.fromRGB(35,220,255), bg=Color3.fromRGB(8,60,85)  },
	Divine      ={col=Color3.fromRGB(255,75,155), bg=Color3.fromRGB(88,10,45) },
	Transcendent={col=Color3.fromRGB(255,215,90), bg=Color3.fromRGB(75,48,5)  },
}
local RTIER={Common=1,Uncommon=2,Rare=3,Epic=4,Legendary=5,Mythic=6,Divine=7,Transcendent=8}
local CLASS_ICON={Swordsman="?",Archer="??",Mage="??",Tank="??",Healer="?",Assassin="?"}
local CLASS_COLOR={Swordsman=Color3.fromRGB(220,85,85),Archer=Color3.fromRGB(85,200,90),
	Mage=Color3.fromRGB(90,120,240),Tank=Color3.fromRGB(210,165,40),
	Healer=Color3.fromRGB(55,200,170),Assassin=Color3.fromRGB(175,55,220)}
local CHANCES={
	{t="COM 60%",  c=Color3.fromRGB(130,135,160)},{t="UNC 25%",  c=Color3.fromRGB(55,185,85) },
	{t="RAR 10%",  c=Color3.fromRGB(60,120,230) },{t="EPC 4%",   c=Color3.fromRGB(150,55,225)},
	{t="LEG 0.89%",c=Color3.fromRGB(212,175,55) },{t="MYT 0.05%",c=Color3.fromRGB(30,185,215)},
	{t="DIV 0.05%",c=Color3.fromRGB(220,55,130) },{t="TRN 0.01%",c=Color3.fromRGB(255,200,55)},
}

local function Crn(p,r) local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 6) c.Parent=p end
local function Stk(p,col,t) local s=Instance.new("UIStroke") s.Color=col s.Thickness=t or 1 s.Parent=p return s end
local function Lbl(par,props) local l=Instance.new("TextLabel") l.BackgroundTransparency=1 for k,v in pairs(props) do l[k]=v end l.Parent=par return l end
local function Compact(n) n=math.floor(n or 0) return n>=1000000 and string.format("%.1fM",n/1e6) or n>=1000 and string.format("%.1fK",n/1e3) or tostring(n) end
local function FmtNum(n) local s=tostring(math.floor(n or 0)) return s:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","") end

-- ScreenGui
local sg=Instance.new("ScreenGui") sg.Name="RollUI" sg.ResetOnSpawn=false
sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling sg.DisplayOrder=12 sg.Parent=playerGui

-- Full-screen overlay for rarity animations
local overlay=Instance.new("Frame") overlay.Size=UDim2.new(1,0,1,0)
overlay.BackgroundColor3=Color3.new(1,1,1) overlay.BackgroundTransparency=1
overlay.ZIndex=200 overlay.Visible=false overlay.BorderSizePixel=0 overlay.Parent=sg
local overlayTxt=Lbl(overlay,{Size=UDim2.new(1,0,1,0),TextColor3=Color3.new(1,1,1),
	TextScaled=true,Font=Enum.Font.GothamBold,Text="",TextTransparency=1,ZIndex=201})

-- Panel
local panel=Instance.new("Frame") panel.Name="RollPanel"
panel.Size=UDim2.new(0,400,0,598) panel.Position=UDim2.new(0.5,-200,0.5,-304)
panel.BackgroundColor3=C.PANEL panel.BorderSizePixel=0 panel.Visible=false panel.ZIndex=50 panel.Parent=sg
Crn(panel,10) Stk(panel,C.BDRL,1.5)

-- Title bar — NO dice icon, clean text only
local tBar=Instance.new("Frame") tBar.Size=UDim2.new(1,0,0,50)
tBar.BackgroundColor3=C.BG tBar.BorderSizePixel=0 tBar.ZIndex=51 tBar.Parent=panel Crn(tBar,10) Stk(tBar,C.BDR,1)
do
	local acc=Instance.new("Frame") acc.Size=UDim2.new(0,3,0,26) acc.Position=UDim2.new(0,12,0.5,-13)
	acc.BackgroundColor3=C.GOLD acc.BorderSizePixel=0 acc.ZIndex=52 acc.Parent=tBar Crn(acc,2)
	Lbl(tBar,{Size=UDim2.new(0.52,0,1,0),Position=UDim2.new(0,22,0,0),TextColor3=C.WHITE,
		TextScaled=true,Font=Enum.Font.GothamBold,Text="NPC Roll",
		TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})
	local gb=Instance.new("Frame") gb.Size=UDim2.new(0,84,0,28) gb.Position=UDim2.new(1,-124,0.5,-14)
	gb.BackgroundColor3=C.BG gb.BorderSizePixel=0 gb.ZIndex=52 gb.Parent=tBar Crn(gb,5) Stk(gb,C.GOLDD,1)
	local goldLbl=Lbl(gb,{Size=UDim2.new(1,0,1,0),TextColor3=C.GOLD,TextScaled=true,Font=Enum.Font.GothamBold,Text="G 0",ZIndex=53})
	UpdateGoldRE.OnClientEvent:Connect(function(g)
		local s=tostring(math.floor(g or 0)):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
		goldLbl.Text="G "..s
	end)
	local cb=Instance.new("TextButton") cb.Size=UDim2.new(0,30,0,30) cb.Position=UDim2.new(1,-38,0.5,-15)
	cb.BackgroundColor3=C.RED cb.Text="X" cb.TextSize=12 cb.Font=Enum.Font.GothamBold
	cb.TextColor3=Color3.new(1,1,1) cb.BorderSizePixel=0 cb.ZIndex=52 cb.Parent=tBar Crn(cb,5)
	cb.Activated:Connect(function() panel.Visible=false
		local ef=playerGui:FindFirstChild("UIEvents") local cu=ef and ef:FindFirstChild("CloseUI")
		if cu then cu:Fire("RollUI") end end)
end

-- Card display area
local cardArea=Instance.new("Frame") cardArea.Name="CardArea"
cardArea.Size=UDim2.new(1,-18,0,238) cardArea.Position=UDim2.new(0,9,0,56)
cardArea.BackgroundColor3=C.BG cardArea.BorderSizePixel=0 cardArea.ClipsDescendants=true
cardArea.ZIndex=51 cardArea.Parent=panel Crn(cardArea,8) Stk(cardArea,C.BDR,1)
local cardStroke=cardArea:FindFirstChildWhichIsA("UIStroke")

local phLbl=Lbl(cardArea,{Size=UDim2.new(1,0,1,0),TextColor3=C.DIM,TextScaled=true,
	Font=Enum.Font.Gotham,Text="Press ROLL to summon",ZIndex=52})

-- Recent rolls header + strip
Lbl(panel,{Size=UDim2.new(1,-18,0,15),Position=UDim2.new(0,9,0,300),
	TextColor3=C.MUTED,TextScaled=true,Font=Enum.Font.Gotham,
	Text="Recent rolls",TextXAlignment=Enum.TextXAlignment.Left,ZIndex=51})

local hist=Instance.new("ScrollingFrame") hist.Size=UDim2.new(1,-18,0,52)
hist.Position=UDim2.new(0,9,0,318) hist.BackgroundColor3=C.BG hist.BorderSizePixel=0
hist.ScrollBarThickness=0 hist.CanvasSize=UDim2.new(0,0,0,0) hist.AutomaticCanvasSize=Enum.AutomaticSize.X
hist.ScrollingDirection=Enum.ScrollingDirection.X hist.ZIndex=51 hist.Parent=panel Crn(hist,6) Stk(hist,C.BDR,1)
local hLL=Instance.new("UIListLayout") hLL.FillDirection=Enum.FillDirection.Horizontal
hLL.Padding=UDim.new(0,4) hLL.VerticalAlignment=Enum.VerticalAlignment.Center hLL.Parent=hist
local hP=Instance.new("UIPadding") hP.PaddingLeft=UDim.new(0,5) hP.PaddingRight=UDim.new(0,5) hP.Parent=hist

-- Chances strip (scrollable so all 8 chips always fit)
local cScroll=Instance.new("ScrollingFrame") cScroll.Size=UDim2.new(1,-18,0,36)
cScroll.Position=UDim2.new(0,9,0,376) cScroll.BackgroundTransparency=1 cScroll.BorderSizePixel=0
cScroll.ScrollBarThickness=0 cScroll.CanvasSize=UDim2.new(0,0,0,0) cScroll.AutomaticCanvasSize=Enum.AutomaticSize.X
cScroll.ScrollingDirection=Enum.ScrollingDirection.X cScroll.ZIndex=51 cScroll.Parent=panel
local cLL=Instance.new("UIListLayout") cLL.FillDirection=Enum.FillDirection.Horizontal
cLL.Padding=UDim.new(0,4) cLL.VerticalAlignment=Enum.VerticalAlignment.Center cLL.Parent=cScroll
local cP=Instance.new("UIPadding") cP.PaddingLeft=UDim.new(0,2) cP.Parent=cScroll
for _,ch in ipairs(CHANCES) do
	local f=Instance.new("Frame") f.Size=UDim2.new(0,0,0,28) f.AutomaticSize=Enum.AutomaticSize.X
	f.BackgroundColor3=C.CARD f.BorderSizePixel=0 f.ZIndex=52 f.Parent=cScroll Crn(f,4) Stk(f,ch.c,1)
	local l=Instance.new("TextLabel") l.Size=UDim2.new(0,0,1,0) l.AutomaticSize=Enum.AutomaticSize.X
	l.BackgroundTransparency=1 l.TextColor3=ch.c l.TextScaled=false l.TextSize=10
	l.Font=Enum.Font.GothamBold l.Text=ch.t l.ZIndex=53 l.Parent=f
	local p2=Instance.new("UIPadding") p2.PaddingLeft=UDim.new(0,6) p2.PaddingRight=UDim.new(0,6) p2.Parent=l
end

-- Add to Roster button
local addBtn=Instance.new("TextButton") addBtn.Size=UDim2.new(1,-18,0,40)
addBtn.Position=UDim2.new(0,9,0,420) addBtn.BackgroundColor3=C.DIM
addBtn.Text="Add to Roster" addBtn.TextSize=14 addBtn.Font=Enum.Font.GothamBold
addBtn.TextColor3=C.MUTED addBtn.BorderSizePixel=0 addBtn.Active=false addBtn.ZIndex=51 addBtn.Parent=panel
Crn(addBtn,7) Stk(addBtn,C.BDR,1)

-- Roll button
local rollBtn=Instance.new("TextButton") rollBtn.Size=UDim2.new(1,-18,0,50)
rollBtn.Position=UDim2.new(0,9,0,468) rollBtn.BackgroundColor3=Color3.fromRGB(95,55,195)
rollBtn.Text="ROLL  —  50 Gold" rollBtn.TextSize=16 rollBtn.Font=Enum.Font.GothamBold
rollBtn.TextColor3=Color3.new(1,1,1) rollBtn.BorderSizePixel=0 rollBtn.ZIndex=51 rollBtn.Parent=panel
Crn(rollBtn,8) Stk(rollBtn,Color3.fromRGB(135,85,255),1.5)

local pulseTw=TweenService:Create(rollBtn,TweenInfo.new(0.9,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
	{BackgroundColor3=Color3.fromRGB(120,75,245)})
pulseTw:Play()

-- --------------------------- ANIMATIONS --------------------
local function PlayRarityAnimation(rarityName)
	local rs=RARITY[rarityName] or RARITY.Common
	local tier=RTIER[rarityName] or 1
	if tier<3 then return end -- Common/Uncommon: just card pop, no extra

	-- Rare: border flash only
	if tier==3 then
		if cardStroke then
			cardStroke.Color=rs.col cardStroke.Thickness=3
			task.delay(0.5,function() TweenService:Create(cardStroke,TweenInfo.new(0.4),{Thickness=1,Color=C.BDR}):Play() end)
		end
		return
	end

	-- Epic+: screen flash
	overlay.BackgroundColor3=rs.col overlay.BackgroundTransparency=0.75 overlay.Visible=true
	TweenService:Create(overlay,TweenInfo.new(0.4,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{BackgroundTransparency=1}):Play()
	task.delay(0.45,function() overlay.Visible=false end)

	if tier<5 then return end -- Epic done

	-- Legendary+: text splash
	local splashes={[5]="? LEGENDARY ?",[6]="? MYTHIC ?",[7]="? DIVINE ?",[8]="? TRANSCENDENT ?"}
	overlayTxt.Text=splashes[tier] or "" overlayTxt.TextTransparency=0 overlayTxt.TextColor3=rs.col
	overlayTxt.TextScaled=true overlay.Visible=true
	overlay.BackgroundColor3=rs.col overlay.BackgroundTransparency=tier>=6 and 0.55 or 0.82

	if tier>=6 then -- extra flicker
		for i=1,2 do task.delay(0.12*i,function()
				overlay.BackgroundTransparency=0.3
				task.delay(0.06,function() overlay.BackgroundTransparency=0.7 end)
			end) end
	end

	TweenService:Create(overlayTxt,TweenInfo.new(0.65,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{TextTransparency=1}):Play()
	TweenService:Create(overlay,TweenInfo.new(0.65,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{BackgroundTransparency=1}):Play()
	task.delay(0.7,function() overlay.Visible=false overlayTxt.Text="" end)

	-- Transcendent: triple flash sequence after initial
	if tier==8 then
		for i=1,3 do task.delay(0.7+0.12*i,function()
				overlay.BackgroundColor3=rs.col overlay.BackgroundTransparency=0.15 overlay.Visible=true
				TweenService:Create(overlay,TweenInfo.new(0.15),{BackgroundTransparency=1}):Play()
				task.delay(0.18,function() overlay.Visible=false end)
			end) end
	end
end

-- --------------------------- BUILD CARD --------------------
local currentCard=nil local lastNPC=nil

local function BuildCard(npc)
	if currentCard then currentCard:Destroy() end
	phLbl.Visible=false
	local rs=RARITY[npc.rarityName] or RARITY.Common
	local cc=CLASS_COLOR[npc.className] or C.MUTED
	local isA=npc.role=="assassin" local isH=npc.role=="healer"

	local card=Instance.new("Frame") card.Size=UDim2.new(1,0,1,0)
	card.BackgroundTransparency=1 card.ZIndex=52 card.Parent=cardArea
	currentCard=card

	-- BG tint
	local bg=Instance.new("Frame") bg.Size=UDim2.new(1,0,1,0)
	bg.BackgroundColor3=rs.bg bg.BackgroundTransparency=0.3 bg.BorderSizePixel=0 bg.ZIndex=52 bg.Parent=card Crn(bg,8)
	-- Top strip
	local ts=Instance.new("Frame") ts.Size=UDim2.new(1,0,0,3) ts.BackgroundColor3=rs.col ts.BorderSizePixel=0 ts.ZIndex=54 ts.Parent=card

	-- Icon circle
	local ic=Instance.new("Frame") ic.Size=UDim2.new(0,72,0,72) ic.Position=UDim2.new(0,14,0,16)
	ic.BackgroundColor3=cc ic.BackgroundTransparency=0.5 ic.BorderSizePixel=0 ic.ZIndex=55 ic.Parent=card
	Crn(ic,36) Stk(ic,rs.col,2)
	Lbl(ic,{Size=UDim2.new(1,0,1,0),Text=CLASS_ICON[npc.className] or "?",
		TextColor3=Color3.new(1,1,1),TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=56})

	-- Roll badge
	local nb=Instance.new("Frame") nb.Size=UDim2.new(0,80,0,22) nb.Position=UDim2.new(0,8,0,94)
	nb.BackgroundColor3=rs.bg nb.BackgroundTransparency=0.1 nb.BorderSizePixel=0 nb.ZIndex=55 nb.Parent=card
	Crn(nb,4) Stk(nb,rs.col,1.5)
	Lbl(nb,{Size=UDim2.new(1,-4,1,0),Text=FmtNum(npc.rollNumber or 1),TextColor3=rs.col,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=56})
	Lbl(card,{Size=UDim2.new(0,80,0,14),Position=UDim2.new(0,8,0,120),
		Text="chance: "..(npc.dropChance or "?"),TextColor3=C.MUTED,TextScaled=true,Font=Enum.Font.Gotham,ZIndex=55})

	-- Name
	Lbl(card,{Size=UDim2.new(1,-104,0,26),Position=UDim2.new(0,100,0,10),
		Text=npc.className,TextColor3=C.WHITE,TextScaled=true,Font=Enum.Font.GothamBold,
		TextXAlignment=Enum.TextXAlignment.Left,ZIndex=55})
	-- Rarity chip
	local rc=Instance.new("Frame") rc.Size=UDim2.new(0,100,0,20) rc.Position=UDim2.new(0,100,0,40)
	rc.BackgroundColor3=rs.bg rc.BackgroundTransparency=0.1 rc.BorderSizePixel=0 rc.ZIndex=55 rc.Parent=card
	Crn(rc,4) Stk(rc,rs.col,1)
	Lbl(rc,{Size=UDim2.new(1,0,1,0),Text=(npc.rarityName or ""):upper(),TextColor3=rs.col,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=56})
	-- Drop chance
	Lbl(card,{Size=UDim2.new(1,-104,0,16),Position=UDim2.new(0,100,0,64),
		Text="Drop chance: "..(npc.dropChance or "?"),TextColor3=C.MUTED,TextScaled=true,Font=Enum.Font.Gotham,
		TextXAlignment=Enum.TextXAlignment.Left,ZIndex=55})

	-- Role badge
	if isA then
		local rb=Instance.new("Frame") rb.Size=UDim2.new(0,112,0,17) rb.Position=UDim2.new(0,100,0,84)
		rb.BackgroundColor3=Color3.fromRGB(68,8,108) rb.BackgroundTransparency=0.1
		rb.BorderSizePixel=0 rb.ZIndex=55 rb.Parent=card Crn(rb,4) Stk(rb,Color3.fromRGB(165,45,235),1)
		Lbl(rb,{Size=UDim2.new(1,0,1,0),Text="? FIRST STRIKE",TextColor3=Color3.fromRGB(210,115,255),TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=56})
	elseif isH then
		local hp=math.floor((npc.healPercent or 0.10)*100)
		local rb=Instance.new("Frame") rb.Size=UDim2.new(0,145,0,17) rb.Position=UDim2.new(0,100,0,84)
		rb.BackgroundColor3=Color3.fromRGB(8,62,50) rb.BackgroundTransparency=0.1
		rb.BorderSizePixel=0 rb.ZIndex=55 rb.Parent=card Crn(rb,4) Stk(rb,Color3.fromRGB(38,185,150),1)
		Lbl(rb,{Size=UDim2.new(1,0,1,0),Text=string.format("? HEALS %d%% / TURN",hp),TextColor3=Color3.fromRGB(65,215,175),TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=56})
	end

	-- 3 stat chips
	local sd={{l="ATK",v=npc.attack,c=Color3.fromRGB(240,120,50)},{l="DEF",v=npc.defense,c=Color3.fromRGB(80,140,240)},{l="HP",v=npc.maxHP,c=Color3.fromRGB(210,60,70)}}
	for i,s in ipairs(sd) do
		local sc=Instance.new("Frame") sc.Size=UDim2.new(0,86,0,30) sc.Position=UDim2.new(0,100+(i-1)*89,1,-38)
		sc.BackgroundColor3=C.BG sc.BackgroundTransparency=0 sc.BorderSizePixel=0 sc.ZIndex=55 sc.Parent=card Crn(sc,5) Stk(sc,s.c,1)
		Lbl(sc,{Size=UDim2.new(0,28,1,0),Position=UDim2.new(0,4,0,0),Text=s.l,TextColor3=s.c,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=56})
		Lbl(sc,{Size=UDim2.new(1,-32,1,0),Position=UDim2.new(0,30,0,0),Text=Compact(s.v),TextColor3=C.WHITE,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=56})
	end

	-- Pop animation
	card.GroupTransparency=1
	TweenService:Create(card,TweenInfo.new(0.28,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{GroupTransparency=0}):Play()
	PlayRarityAnimation(npc.rarityName or "Common")
end

local function AddHistory(npc)
	local rs=RARITY[npc.rarityName] or RARITY.Common
	local chip=Instance.new("Frame") chip.Size=UDim2.new(0,42,0,42)
	chip.BackgroundColor3=rs.bg chip.BackgroundTransparency=0.15 chip.BorderSizePixel=0 chip.ZIndex=52 chip.Parent=hist
	Crn(chip,5) Stk(chip,rs.col,1.5)
	Lbl(chip,{Size=UDim2.new(1,0,0.55,0),Text=CLASS_ICON[npc.className] or "?",
		TextColor3=rs.col,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=53})
	Lbl(chip,{Size=UDim2.new(1,0,0.38,0),Position=UDim2.new(0,0,0.62,0),
		Text=FmtNum(npc.rollNumber or 1),TextColor3=C.MUTED,TextScaled=false,TextSize=8,Font=Enum.Font.Gotham,ZIndex=53})
	local chips={} for _,ch in ipairs(hist:GetChildren()) do if ch:IsA("Frame") then table.insert(chips,ch) end end
	if #chips>25 then chips[1]:Destroy() end
	task.defer(function() hist.CanvasPosition=Vector2.new(hist.AbsoluteCanvasSize.X,0) end)
end

local rolling=false
local lastRosterCount=0  -- track roster size to detect new rolls

rollBtn.MouseButton1Click:Connect(function()
	if rolling then return end
	rolling=true
	pulseTw:Cancel()
	rollBtn.Text="Rolling..."
	rollBtn.BackgroundColor3=C.DIM
	addBtn.Active=false
	addBtn.BackgroundColor3=C.DIM
	addBtn.TextColor3=C.MUTED
	RollNPCRE:FireServer()
	-- Fallback unlock after 3s in case PartySync never fires
	task.delay(3, function()
		if rolling then
			rolling=false
			rollBtn.Text="ROLL  —  50 Gold"
			rollBtn.BackgroundColor3=Color3.fromRGB(95,55,195)
			pulseTw:Play()
		end
	end)
end)

PartySyncRE.OnClientEvent:Connect(function(p)
	if not p or not p.roster then return end
	local roster=p.roster
	-- Unlock roll button immediately when server confirms the new NPC arrived
	if rolling and #roster > lastRosterCount then
		rolling=false
		rollBtn.Text="ROLL  —  50 Gold"
		rollBtn.BackgroundColor3=Color3.fromRGB(95,55,195)
		pulseTw:Play()
	end
	lastRosterCount=#roster
	if #roster>0 then
		local n=roster[#roster] lastNPC=n BuildCard(n) AddHistory(n)
		addBtn.Active=true addBtn.BackgroundColor3=C.GREEN addBtn.TextColor3=Color3.new(1,1,1)
		local inP=false for _,m in ipairs(p.members or {}) do if m.uid==n.uid then inP=true break end end
		addBtn.Text=inP and "Already in Party" or "Add to Roster  ?"
	end
end)

addBtn.MouseButton1Click:Connect(function()
	if not lastNPC then return end
	AddToPartyRE:FireServer(lastNPC.uid)
	addBtn.Text="Added!" addBtn.BackgroundColor3=C.MUTED addBtn.Active=false
end)
