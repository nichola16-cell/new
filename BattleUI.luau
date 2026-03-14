-- BattleUI.lua
-- Card-based battle HUD: shows enemy cards on the right, party cards on the left,
-- animated HP bars, damage numbers floating up. Replaces the old combat log spam.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")
local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes   = ReplicatedStorage:WaitForChild("Remotes")

local CombatResultRE = Remotes:WaitForChild("CombatResult")
local FloorStartRE   = Remotes:WaitForChild("FloorStart")
local FloorCompleteRE= Remotes:WaitForChild("FloorComplete")
local PlayerDeathRE  = Remotes:WaitForChild("PlayerDied")
local MonsterDiedRE  = Remotes:WaitForChild("MonsterDied")
local PartySyncRE    = Remotes:WaitForChild("PartySync")
local HealEventRE    = Remotes:WaitForChild("HealEvent")

local C={
	BG=Color3.fromRGB(14,14,20), CARD=Color3.fromRGB(20,22,32), BDR=Color3.fromRGB(45,50,75),
	BDRL=Color3.fromRGB(70,80,120), WHITE=Color3.fromRGB(230,228,245),
	MUTED=Color3.fromRGB(110,115,150), DIM=Color3.fromRGB(55,60,88),
	RED=Color3.fromRGB(210,55,55), GREEN=Color3.fromRGB(55,185,100),
	GOLD=Color3.fromRGB(212,175,55), TEAL=Color3.fromRGB(45,185,165),
	HP_BAR=Color3.fromRGB(55,185,100), HP_LOW=Color3.fromRGB(210,80,55),
	NPC_HP=Color3.fromRGB(80,140,240),
}
local CLASS_ICON={Swordsman="?",Archer="??",Mage="??",Tank="??",Healer="?",Assassin="?"}
local CLASS_COL={Swordsman=Color3.fromRGB(220,85,85),Archer=Color3.fromRGB(85,200,90),
	Mage=Color3.fromRGB(90,120,240),Tank=Color3.fromRGB(210,165,40),
	Healer=Color3.fromRGB(55,200,170),Assassin=Color3.fromRGB(175,55,220),
	Enemy=Color3.fromRGB(200,60,60)}

local function Crn(p,r) local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 6) c.Parent=p end
local function Stk(p,col,t) local s=Instance.new("UIStroke") s.Color=col s.Thickness=t or 1 s.Parent=p return s end
local function Lbl(par,props) local l=Instance.new("TextLabel") l.BackgroundTransparency=1 for k,v in pairs(props) do l[k]=v end l.Parent=par return l end
local function Compact(n) n=math.floor(n or 0) return n>=1000 and string.format("%.1fK",n/1e3) or tostring(n) end

-- -- ScreenGui -------------------------------------------------
local sg=Instance.new("ScreenGui") sg.Name="BattleUI" sg.ResetOnSpawn=false
sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling sg.DisplayOrder=8 sg.Parent=playerGui

local battleFrame=Instance.new("Frame") battleFrame.Name="BattleFrame"
battleFrame.Size=UDim2.new(1,-20,0,0) battleFrame.Position=UDim2.new(0,10,0,52)
battleFrame.BackgroundTransparency=1 battleFrame.Visible=false battleFrame.ZIndex=20 battleFrame.Parent=sg

-- -- Floating damage number -------------------------------------
local function ShowDamageNum(parent, value, isHeal, screenPos)
	local lbl=Instance.new("TextLabel") lbl.Size=UDim2.new(0,80,0,28)
	-- Position relative to the parent frame if given, else centre-ish
	if screenPos then
		lbl.Position=UDim2.new(screenPos.X/sg.AbsoluteSize.X,-40,screenPos.Y/sg.AbsoluteSize.Y,-14)
	else
		lbl.Position=UDim2.new(0.5,-40,0.4,-14)
	end
	lbl.BackgroundTransparency=1
	lbl.TextColor3=isHeal and C.GREEN or C.RED
	lbl.TextScaled=true lbl.Font=Enum.Font.GothamBold
	lbl.Text=(isHeal and "+" or "-")..Compact(value)
	lbl.ZIndex=60 lbl.TextTransparency=0
	lbl.Parent=sg
	TweenService:Create(lbl,TweenInfo.new(0.9,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
		{Position=UDim2.new(lbl.Position.X.Scale,lbl.Position.X.Offset-20,lbl.Position.Y.Scale-0.08,lbl.Position.Y.Offset),
			TextTransparency=1}):Play()
	task.delay(1,function() lbl:Destroy() end)
end

-- -- HP bar builder ---------------------------------------------
local function MakeHPBar(parent, y, barCol)
	local bg=Instance.new("Frame") bg.Size=UDim2.new(1,-8,0,8) bg.Position=UDim2.new(0,4,0,y)
	bg.BackgroundColor3=Color3.fromRGB(20,20,30) bg.BorderSizePixel=0 bg.ZIndex=23 bg.Parent=parent Crn(bg,4)
	local fill=Instance.new("Frame") fill.Size=UDim2.new(1,0,1,0)
	fill.BackgroundColor3=barCol fill.BorderSizePixel=0 fill.ZIndex=24 fill.Parent=bg Crn(fill,4)
	return fill
end

-- -- State -----------------------------------------------------
local enemyCards  = {}  -- instanceId ? {frame, hpFill, hpLbl, maxHP}
local partyCards  = {}  -- uid ? {frame, hpFill, hpLbl, maxHP}
local playerCard  = nil -- {frame, hpFill, hpLbl, maxHP, curHP}

-- -- Build enemy card -------------------------------------------
local enemyRow=Instance.new("Frame") enemyRow.Size=UDim2.new(0.5,-5,0,0) enemyRow.Position=UDim2.new(0.5,5,0,0)
enemyRow.BackgroundTransparency=1 enemyRow.AutomaticSize=Enum.AutomaticSize.Y enemyRow.ZIndex=21 enemyRow.Parent=battleFrame
local eLL=Instance.new("UIListLayout") eLL.Padding=UDim.new(0,4) eLL.SortOrder=Enum.SortOrder.LayoutOrder eLL.Parent=enemyRow

local function MakeEnemyCard(enemy, order)
	local card=Instance.new("Frame") card.Size=UDim2.new(1,0,0,64)
	card.BackgroundColor3=C.CARD card.BorderSizePixel=0 card.LayoutOrder=order card.ZIndex=22 card.Parent=enemyRow
	Crn(card,6) Stk(card,Color3.fromRGB(180,45,45),1)

	local topStrip=Instance.new("Frame") topStrip.Size=UDim2.new(1,0,0,2) topStrip.BackgroundColor3=Color3.fromRGB(210,55,55)
	topStrip.BorderSizePixel=0 topStrip.ZIndex=23 topStrip.Parent=card

	local nameLbl=Lbl(card,{Size=UDim2.new(1,-60,0,20),Position=UDim2.new(0,8,0,4),
		Text=(enemy.isBoss and "? " or "")..tostring(enemy.name),
		TextColor3=enemy.isBoss and C.GOLD or C.WHITE,TextScaled=true,Font=Enum.Font.GothamBold,
		TextXAlignment=Enum.TextXAlignment.Left,ZIndex=23})

	local hpLbl=Lbl(card,{Size=UDim2.new(0,55,0,18),Position=UDim2.new(1,-58,0,4),
		Text=Compact(enemy.maxHP).."/"..Compact(enemy.maxHP),
		TextColor3=C.MUTED,TextScaled=true,Font=Enum.Font.Gotham,ZIndex=23})

	local hpFill=MakeHPBar(card, 26, enemy.isBoss and Color3.fromRGB(220,120,30) or C.HP_BAR)

	Lbl(card,{Size=UDim2.new(1,-8,0,14),Position=UDim2.new(0,4,0,40),
		Text="ATK "..Compact(enemy.attack).."  DEF "..Compact(enemy.defense or 0),
		TextColor3=C.DIM,TextScaled=true,Font=Enum.Font.Gotham,
		TextXAlignment=Enum.TextXAlignment.Left,ZIndex=23})

	enemyCards[enemy.instanceId]={frame=card,hpFill=hpFill,hpLbl=hpLbl,maxHP=enemy.maxHP,curHP=enemy.maxHP}
end

-- -- Build party card -------------------------------------------
local partyRow=Instance.new("Frame") partyRow.Size=UDim2.new(0.5,-5,0,0) partyRow.Position=UDim2.new(0,0,0,0)
partyRow.BackgroundTransparency=1 partyRow.AutomaticSize=Enum.AutomaticSize.Y partyRow.ZIndex=21 partyRow.Parent=battleFrame
local pLL=Instance.new("UIListLayout") pLL.Padding=UDim.new(0,4) pLL.SortOrder=Enum.SortOrder.LayoutOrder pLL.Parent=partyRow

local function MakePartyCard(npcData, order)
	local cc=CLASS_COL[npcData.className] or C.TEAL
	local card=Instance.new("Frame") card.Size=UDim2.new(1,0,0,64)
	card.BackgroundColor3=C.CARD card.BorderSizePixel=0 card.LayoutOrder=order card.ZIndex=22 card.Parent=partyRow
	Crn(card,6) Stk(card,cc,1)
	local ts=Instance.new("Frame") ts.Size=UDim2.new(1,0,0,2) ts.BackgroundColor3=cc ts.BorderSizePixel=0 ts.ZIndex=23 ts.Parent=card

	local icon=Lbl(card,{Size=UDim2.new(0,24,0,24),Position=UDim2.new(0,4,0,4),
		Text=CLASS_ICON[npcData.className] or "?",TextColor3=cc,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=23})

	Lbl(card,{Size=UDim2.new(1,-36,0,20),Position=UDim2.new(0,30,0,4),
		Text=npcData.name or npcData.className,TextColor3=C.WHITE,TextScaled=true,
		Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=23})

	local hpLbl=Lbl(card,{Size=UDim2.new(0,55,0,16),Position=UDim2.new(1,-58,0,6),
		Text=Compact(npcData.maxHP),TextColor3=C.MUTED,TextScaled=true,Font=Enum.Font.Gotham,ZIndex=23})

	local hpFill=MakeHPBar(card, 28, C.NPC_HP)

	Lbl(card,{Size=UDim2.new(1,-8,0,14),Position=UDim2.new(0,4,0,42),
		Text="ATK "..(npcData.attack or 0).."  DEF "..(npcData.defense or 0),
		TextColor3=C.DIM,TextScaled=true,Font=Enum.Font.Gotham,
		TextXAlignment=Enum.TextXAlignment.Left,ZIndex=23})

	partyCards[npcData.uid]={frame=card,hpFill=hpFill,hpLbl=hpLbl,maxHP=npcData.maxHP,curHP=npcData.maxHP}
end

-- Player card (below party)
local playerCardFrame=Instance.new("Frame") playerCardFrame.Size=UDim2.new(0.5,-5,0,64)
playerCardFrame.Position=UDim2.new(0,0,0,0) -- will be positioned after layout settles
playerCardFrame.BackgroundColor3=C.CARD playerCardFrame.BorderSizePixel=0
playerCardFrame.ZIndex=22 playerCardFrame.Visible=false playerCardFrame.Parent=battleFrame
Crn(playerCardFrame,6) Stk(playerCardFrame,C.GOLD,1.5)
local pts=Instance.new("Frame") pts.Size=UDim2.new(1,0,0,2) pts.BackgroundColor3=C.GOLD pts.BorderSizePixel=0 pts.ZIndex=23 pts.Parent=playerCardFrame

Lbl(playerCardFrame,{Size=UDim2.new(1,-8,0,20),Position=UDim2.new(0,8,0,4),
	Text="You",TextColor3=C.GOLD,TextScaled=true,Font=Enum.Font.GothamBold,
	TextXAlignment=Enum.TextXAlignment.Left,ZIndex=23})
local playerHPLbl=Lbl(playerCardFrame,{Size=UDim2.new(0,60,0,16),Position=UDim2.new(1,-64,0,6),
	Text="",TextColor3=C.MUTED,TextScaled=true,Font=Enum.Font.Gotham,ZIndex=23})
local playerHPFill=MakeHPBar(playerCardFrame,28,C.HP_BAR)

-- -- HP bar update helper ---------------------------------------
local function UpdateHPBar(fillFrame, cur, max)
	if not fillFrame or not fillFrame.Parent then return end
	local pct=math.clamp((cur or 0)/(math.max(max or 1, 1)),0,1)
	TweenService:Create(fillFrame,TweenInfo.new(0.25,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
		{Size=UDim2.new(pct,0,1,0)}):Play()
	local col=pct>0.5 and C.HP_BAR or pct>0.25 and C.GOLD or C.HP_LOW
	fillFrame.BackgroundColor3=col
end

-- Hard clear: destroys all battle cards immediately
local function HardClear()
	for _,ec in pairs(enemyCards) do
		if ec.frame and ec.frame.Parent then ec.frame:Destroy() end
	end
	for _,pc in pairs(partyCards) do
		if pc.frame and pc.frame.Parent then pc.frame:Destroy() end
	end
	enemyCards = {}
	partyCards  = {}
	for _,ch in ipairs(enemyRow:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	for _,ch in ipairs(partyRow:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	playerCardFrame.Visible = false
	playerHPFill.Size = UDim2.new(1,0,1,0)
	playerHPFill.BackgroundColor3 = C.HP_BAR
	playerHPLbl.Text = ""
	-- Destroy any floating damage labels still on screen
	for _,ch in ipairs(sg:GetChildren()) do
		if ch:IsA("TextLabel") then ch:Destroy() end
	end
	battleFrame.GroupTransparency = 0
	battleFrame.Visible = false
end

-- -- Floor start ------------------------------------------------
FloorStartRE.OnClientEvent:Connect(function(data)
	-- Always wipe previous floor state before building new one
	HardClear()

	-- Build enemy cards
	for i,e in ipairs(data.enemies or {}) do MakeEnemyCard(e,i) end

	-- Build party+player cards
	for i,m in ipairs(data.party and data.party.members or {}) do MakePartyCard(m,i) end

	-- Player card
	playerCardFrame.Visible=true
	playerCardFrame.LayoutOrder=99
	playerCardFrame.Parent=partyRow -- add to partyRow so it sits under NPC cards
	playerHPLbl.Text="" -- will be set by first combat event

	battleFrame.Visible=true
end)

-- -- Combat results ---------------------------------------------
CombatResultRE.OnClientEvent:Connect(function(res)
	if res.playerAttack then
		-- Player hit an enemy
		local ec=enemyCards[res.targetId]
		if ec then
			ec.curHP=math.max(0,res.targetHP or 0)
			UpdateHPBar(ec.hpFill,ec.curHP,ec.maxHP)
			ec.hpLbl.Text=Compact(ec.curHP)
		end
		-- floating number near enemy side
		ShowDamageNum(nil,res.damage or 0,false,nil)

	elseif res.npcAttack and not res.monsterAttack then
		-- NPC hit an enemy
		local ec=enemyCards[res.targetId]
		if ec then
			ec.curHP=math.max(0,res.targetHP or 0)
			UpdateHPBar(ec.hpFill,ec.curHP,ec.maxHP)
			ec.hpLbl.Text=Compact(ec.curHP)
		end

	elseif res.monsterAttack then
		-- Enemy hit player or NPC
		if res.npcUid then
			local pc=partyCards[res.npcUid]
			if pc then
				pc.curHP=math.max(0,res.npcHP or 0)
				UpdateHPBar(pc.hpFill,pc.curHP,pc.maxHP)
				pc.hpLbl.Text=Compact(pc.curHP)
				-- Flash card red
				if pc.frame then
					pc.frame.BackgroundColor3=Color3.fromRGB(80,20,20)
					task.delay(0.2,function() TweenService:Create(pc.frame,TweenInfo.new(0.3),{BackgroundColor3=C.CARD}):Play() end)
				end
			end
		end
		if res.playerHP then
			UpdateHPBar(playerHPFill,res.playerHP,res.playerMaxHP or 100)
			playerHPLbl.Text=Compact(res.playerHP).."/"..Compact(res.playerMaxHP or 100)
		end
	end
end)

-- Heal events
HealEventRE.OnClientEvent:Connect(function(res)
	if res.targetPlayer then
		UpdateHPBar(playerHPFill,res.playerHP,res.playerMaxHP or 100)
		playerHPLbl.Text=Compact(res.playerHP).."/"..Compact(res.playerMaxHP or 100)
	elseif res.targetUid then
		local pc=partyCards[res.targetUid]
		if pc then
			pc.curHP=res.targetHP pc.maxHP=res.targetMaxHP or pc.maxHP
			UpdateHPBar(pc.hpFill,pc.curHP,pc.maxHP)
		end
	end
	ShowDamageNum(nil,res.healAmount or 0,true,nil)
end)

-- Monster died: fade and remove card
MonsterDiedRE.OnClientEvent:Connect(function(res)
	local ec=enemyCards[res.instanceId]
	if ec and ec.frame then
		TweenService:Create(ec.frame,TweenInfo.new(0.35,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{BackgroundTransparency=1}):Play()
		task.delay(0.4,function() if ec.frame then ec.frame:Destroy() end end)
		enemyCards[res.instanceId]=nil
	end
end)

-- Party sync: update NPC HP bars
PartySyncRE.OnClientEvent:Connect(function(partyData)
	if not partyData then return end
	for _,m in ipairs(partyData.members or {}) do
		local pc=partyCards[m.uid]
		if pc then
			pc.curHP=m.currentHP or 0 pc.maxHP=m.maxHP or pc.maxHP
			UpdateHPBar(pc.hpFill,pc.curHP,pc.maxHP)
			pc.hpLbl.Text=Compact(pc.curHP)
		end
	end
end)

-- Floor complete / death: clear immediately then hide
FloorCompleteRE.OnClientEvent:Connect(function()
	task.delay(1.2, function() HardClear() end)
end)

PlayerDeathRE.OnClientEvent:Connect(function()
	task.delay(0.4, function() HardClear() end)
end)
