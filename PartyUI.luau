-- PartyUI.lua
-- Redesigned: dark professional UI matching reference aesthetic

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes   = ReplicatedStorage:WaitForChild("Remotes")

local AddToPartyRE      = Remotes:WaitForChild("AddToParty")
local RemoveFromPartyRE = Remotes:WaitForChild("RemoveFromParty")
local PartySyncRE       = Remotes:WaitForChild("PartySync")
local SellNPCRE         = Remotes:WaitForChild("SellNPC")
local SellAllNPCsRE     = Remotes:WaitForChild("SellAllNPCs")
local ToggleLockNPCRE   = Remotes:WaitForChild("ToggleLockNPC")

local C = {
	BG       = Color3.fromRGB(14,14,20),
	PANEL    = Color3.fromRGB(20,22,32),
	CARD     = Color3.fromRGB(26,28,40),
	CARD2    = Color3.fromRGB(22,24,36),
	BORDER   = Color3.fromRGB(45,50,75),
	BORDER_L = Color3.fromRGB(70,80,120),
	GOLD     = Color3.fromRGB(212,175,55),
	GOLD_D   = Color3.fromRGB(130,100,25),
	WHITE    = Color3.fromRGB(230,228,245),
	MUTED    = Color3.fromRGB(110,115,150),
	DIM      = Color3.fromRGB(55,60,88),
	GREEN    = Color3.fromRGB(55,185,100),
	RED      = Color3.fromRGB(185,55,55),
	TEAL     = Color3.fromRGB(45,185,165),
}

local RARITY = {
	Common       = { col=Color3.fromRGB(160,165,185), bg=Color3.fromRGB(35,38,55)  },
	Uncommon     = { col=Color3.fromRGB(80,210,105),  bg=Color3.fromRGB(18,52,28)  },
	Rare         = { col=Color3.fromRGB(80,145,255),  bg=Color3.fromRGB(15,38,100) },
	Epic         = { col=Color3.fromRGB(180,80,255),  bg=Color3.fromRGB(55,15,100) },
	Legendary    = { col=Color3.fromRGB(255,195,40),  bg=Color3.fromRGB(90,62,8)   },
	Mythic       = { col=Color3.fromRGB(40,225,255),  bg=Color3.fromRGB(8,65,90)   },
	Divine       = { col=Color3.fromRGB(255,80,160),  bg=Color3.fromRGB(90,12,48)  },
	Transcendent = { col=Color3.fromRGB(255,220,100), bg=Color3.fromRGB(80,50,5)   },
}
local CLASS_ICON  = { Swordsman="?",Archer="??",Mage="??",Tank="??",Healer="?",Assassin="?" }
local CLASS_COLOR = { Swordsman=Color3.fromRGB(220,85,85), Archer=Color3.fromRGB(85,200,90),
	Mage=Color3.fromRGB(90,120,240), Tank=Color3.fromRGB(210,165,40),
	Healer=Color3.fromRGB(60,205,175), Assassin=Color3.fromRGB(175,55,220) }
local CHANCE_MAP = { Common="60%",Uncommon="25%",Rare="10%",Epic="4%",
	Legendary="0.89%",Mythic="0.05%",Divine="0.05%",Transcendent="0.01%" }

local function Crn(p,r) local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 6) c.Parent=p end
local function Stk(p,col,t) local s=Instance.new("UIStroke") s.Color=col s.Thickness=t or 1 s.Parent=p return s end
local function Lbl(parent,props)
	local l=Instance.new("TextLabel") l.BackgroundTransparency=1
	for k,v in pairs(props) do l[k]=v end l.Parent=parent return l
end
local function FormatNum(n)
	local s=tostring(math.floor(n or 0))
	return s:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
end
local function Compact(n)
	n=math.floor(n or 0)
	if n>=1000000 then return string.format("%.2fM",n/1e6)
	elseif n>=1000 then return string.format("%.1fK",n/1e3)
	else return tostring(n) end
end
local function RS(npc) return RARITY[npc.rarityName or "Common"] or RARITY.Common end
local function Score(npc) return (npc.attack or 0)+(npc.defense or 0)+math.floor((npc.maxHP or 0)/5) end

local isOpen       = false
local currentParty = nil
local currentTab   = "active"
local currentSort  = "stats"

-- -- Screen & panel -------------------------------------------
local sg = Instance.new("ScreenGui")
sg.Name="PartyUI" sg.ResetOnSpawn=false
sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling sg.DisplayOrder=10 sg.Parent=playerGui

local panel = Instance.new("Frame")
panel.Name="PartyPanel"
panel.Size=UDim2.new(0,480,0,660)
panel.Position=UDim2.new(1,-494,0,60)
panel.BackgroundColor3=C.PANEL panel.BorderSizePixel=0
panel.Visible=false panel.ZIndex=50 panel.Parent=sg
Crn(panel,10) Stk(panel,C.BORDER_L,1.5)

-- Title bar
local tBar=Instance.new("Frame")
tBar.Size=UDim2.new(1,0,0,52) tBar.BackgroundColor3=C.BG
tBar.BorderSizePixel=0 tBar.ZIndex=51 tBar.Parent=panel Crn(tBar,10) Stk(tBar,C.BORDER,1)

local acc=Instance.new("Frame") acc.Size=UDim2.new(0,3,0,28) acc.Position=UDim2.new(0,12,0.5,-14)
acc.BackgroundColor3=C.GOLD acc.BorderSizePixel=0 acc.ZIndex=52 acc.Parent=tBar Crn(acc,2)

local titleLbl=Lbl(tBar,{Size=UDim2.new(1,-90,1,0),Position=UDim2.new(0,22,0,0),
	TextColor3=C.WHITE,TextScaled=true,Font=Enum.Font.GothamBold,
	Text="?  Party  (0/3)",TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})

local closeBtn=Instance.new("TextButton")
closeBtn.Size=UDim2.new(0,32,0,32) closeBtn.Position=UDim2.new(1,-40,0.5,-16)
closeBtn.BackgroundColor3=C.RED closeBtn.Text="X" closeBtn.TextSize=13
closeBtn.Font=Enum.Font.GothamBold closeBtn.TextColor3=Color3.new(1,1,1)
closeBtn.BorderSizePixel=0 closeBtn.ZIndex=52 closeBtn.Parent=tBar Crn(closeBtn,6)

-- Tabs
local tabRow=Instance.new("Frame")
tabRow.Size=UDim2.new(1,-16,0,34) tabRow.Position=UDim2.new(0,8,0,56)
tabRow.BackgroundTransparency=1 tabRow.ZIndex=51 tabRow.Parent=panel

local function MakeTab(text,xOff)
	local btn=Instance.new("TextButton")
	btn.Size=UDim2.new(0.5,-4,1,0) btn.Position=UDim2.new(xOff,xOff==0 and 0 or 4,0,0)
	btn.BackgroundColor3=C.DIM btn.Text=text btn.TextSize=13
	btn.Font=Enum.Font.GothamBold btn.TextColor3=C.MUTED
	btn.BorderSizePixel=0 btn.ZIndex=52 btn.Parent=tabRow Crn(btn,6)
	local st=Stk(btn,C.BORDER,1) return btn,st
end
local tabActiveBtn,tabActiveSt = MakeTab("Active Party",0)
local tabRosterBtn,tabRosterSt = MakeTab("Roster",0.5)

-- Sell All (roster only)
local sellAllBtn=Instance.new("TextButton")
sellAllBtn.Size=UDim2.new(1,-16,0,28) sellAllBtn.Position=UDim2.new(0,8,0,94)
sellAllBtn.BackgroundColor3=Color3.fromRGB(80,38,8) sellAllBtn.Text="Sell All Unlocked  (20g each)"
sellAllBtn.TextSize=12 sellAllBtn.Font=Enum.Font.GothamBold
sellAllBtn.TextColor3=C.GOLD sellAllBtn.BorderSizePixel=0
sellAllBtn.Visible=false sellAllBtn.ZIndex=52 sellAllBtn.Parent=panel
Crn(sellAllBtn,5) Stk(sellAllBtn,C.GOLD_D,1)

-- Sort bar
local sortRow=Instance.new("Frame")
sortRow.Size=UDim2.new(1,-16,0,28) sortRow.Position=UDim2.new(0,8,0,126)
sortRow.BackgroundTransparency=1 sortRow.ZIndex=52 sortRow.Parent=panel

local sortLL=Instance.new("UIListLayout") sortLL.FillDirection=Enum.FillDirection.Horizontal
sortLL.Padding=UDim.new(0,4) sortLL.VerticalAlignment=Enum.VerticalAlignment.Center sortLL.Parent=sortRow

Lbl(sortRow,{Size=UDim2.new(0,36,1,0),TextColor3=C.DIM,TextScaled=true,Font=Enum.Font.Gotham,Text="Sort:",ZIndex=53})

local function MakeSort(label)
	local btn=Instance.new("TextButton")
	btn.Size=UDim2.new(0,80,1,0) btn.BackgroundColor3=C.BG
	btn.Text=label btn.TextSize=11 btn.Font=Enum.Font.GothamBold
	btn.TextColor3=C.MUTED btn.BorderSizePixel=0 btn.ZIndex=53 btn.Parent=sortRow Crn(btn,4)
	local st=Stk(btn,C.BORDER,1) return btn,st
end
local sortStatBtn,sortStatSt   = MakeSort("Stats")
local sortRarBtn, sortRarSt    = MakeSort("Rarity")
local sortClassBtn,sortClassSt = MakeSort("Class")

-- Scroll area
local scroll=Instance.new("ScrollingFrame")
scroll.Size=UDim2.new(1,-16,1,-162) scroll.Position=UDim2.new(0,8,0,160)
scroll.BackgroundTransparency=1 scroll.BorderSizePixel=0
scroll.ScrollBarThickness=4 scroll.ScrollBarImageColor3=C.BORDER_L
scroll.CanvasSize=UDim2.new(0,0,0,0) scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y
scroll.ZIndex=51 scroll.Parent=panel

local scrollLL=Instance.new("UIListLayout") scrollLL.Padding=UDim.new(0,5)
scrollLL.SortOrder=Enum.SortOrder.LayoutOrder scrollLL.Parent=scroll
local scrollPad=Instance.new("UIPadding")
scrollPad.PaddingTop=UDim.new(0,3) scrollPad.PaddingBottom=UDim.new(0,6) scrollPad.Parent=scroll

-- -- NPC Card -------------------------------------------------
local function MakeCard(npcData, inParty, order)
	local rs      = RS(npcData)
	local classC  = CLASS_COLOR[npcData.className] or C.MUTED
	local locked  = npcData.locked == true
	local healer  = npcData.role=="healer"
	local assassin= npcData.role=="assassin"
	local chance  = npcData.dropChance or CHANCE_MAP[npcData.rarityName or "Common"] or "?"

	local card=Instance.new("Frame")
	card.Size=UDim2.new(1,0,0,122) card.BackgroundColor3=locked and Color3.fromRGB(22,20,12) or C.CARD
	card.BorderSizePixel=0 card.LayoutOrder=order or 1 card.ZIndex=53 card.Parent=scroll
	Crn(card,7) Stk(card,locked and C.GOLD_D or rs.col,locked and 2 or 1.5)

	-- Top rarity strip
	local ts=Instance.new("Frame") ts.Size=UDim2.new(1,0,0,2)
	ts.BackgroundColor3=rs.col ts.BorderSizePixel=0 ts.ZIndex=54 ts.Parent=card

	-- Left class strip
	local ls=Instance.new("Frame") ls.Size=UDim2.new(0,3,1,-8) ls.Position=UDim2.new(0,0,0,4)
	ls.BackgroundColor3=classC ls.BorderSizePixel=0 ls.ZIndex=54 ls.Parent=card Crn(ls,2)

	-- Class icon
	local ic=Instance.new("Frame") ic.Size=UDim2.new(0,52,0,52) ic.Position=UDim2.new(0,10,0,8)
	ic.BackgroundColor3=classC ic.BackgroundTransparency=0.55 ic.BorderSizePixel=0 ic.ZIndex=54 ic.Parent=card
	Crn(ic,26) Stk(ic,rs.col,1.5)
	Lbl(ic,{Size=UDim2.new(1,0,1,0),Text=CLASS_ICON[npcData.className] or "?",
		TextColor3=Color3.new(1,1,1),TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=55})

	-- Roll number badge
	local nb=Instance.new("Frame") nb.Size=UDim2.new(0,68,0,22) nb.Position=UDim2.new(0,6,0,64)
	nb.BackgroundColor3=rs.bg nb.BackgroundTransparency=0.1
	nb.BorderSizePixel=0 nb.ZIndex=55 nb.Parent=card Crn(nb,4) Stk(nb,rs.col,1)
	Lbl(nb,{Size=UDim2.new(1,-4,1,0),Text=FormatNum(npcData.rollNumber or 1),
		TextColor3=rs.col,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=56})

	-- Chance label under badge
	Lbl(card,{Size=UDim2.new(0,72,0,14),Position=UDim2.new(0,6,0,90),
		Text="chance: "..chance,TextColor3=C.DIM,TextScaled=true,Font=Enum.Font.Gotham,ZIndex=55})

	-- Name
	Lbl(card,{Size=UDim2.new(0,190,0,22),Position=UDim2.new(0,82,0,6),
		Text=npcData.className,TextColor3=C.WHITE,TextScaled=true,
		Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=54})

	-- Rarity chip + chance chip
	local rc=Instance.new("Frame") rc.Size=UDim2.new(0,95,0,19) rc.Position=UDim2.new(0,82,0,30)
	rc.BackgroundColor3=rs.bg rc.BackgroundTransparency=0.1 rc.BorderSizePixel=0 rc.ZIndex=54 rc.Parent=card
	Crn(rc,4) Stk(rc,rs.col,1)
	Lbl(rc,{Size=UDim2.new(1,0,1,0),Text=(npcData.rarityName or "Common"):upper(),
		TextColor3=rs.col,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=55})

	-- Role badge
	if assassin then
		local rb=Instance.new("Frame") rb.Size=UDim2.new(0,110,0,16) rb.Position=UDim2.new(0,82,0,52)
		rb.BackgroundColor3=Color3.fromRGB(70,8,110) rb.BackgroundTransparency=0.1
		rb.BorderSizePixel=0 rb.ZIndex=54 rb.Parent=card Crn(rb,4)
		Stk(rb,Color3.fromRGB(170,50,240),1)
		Lbl(rb,{Size=UDim2.new(1,0,1,0),Text="? FIRST STRIKE",
			TextColor3=Color3.fromRGB(210,120,255),TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=55})
	elseif healer then
		local healPct=math.floor((npcData.healPercent or 0.10)*100)
		local rb=Instance.new("Frame") rb.Size=UDim2.new(0,145,0,16) rb.Position=UDim2.new(0,82,0,52)
		rb.BackgroundColor3=Color3.fromRGB(8,65,52) rb.BackgroundTransparency=0.1
		rb.BorderSizePixel=0 rb.ZIndex=54 rb.Parent=card Crn(rb,4)
		Stk(rb,Color3.fromRGB(40,190,155),1)
		Lbl(rb,{Size=UDim2.new(1,0,1,0),Text=string.format("? HEALS %d%% HP / ROUND",healPct),
			TextColor3=Color3.fromRGB(70,220,180),TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=55})
	end

	-- 3 stat chips
	local defs={{l="ATK",v=npcData.attack,c=Color3.fromRGB(240,120,50)},
		{l="DEF",v=npcData.defense,c=Color3.fromRGB(80,140,240)},
		{l="HP", v=npcData.maxHP,  c=Color3.fromRGB(210,60,70)}}
	for i,d in ipairs(defs) do
		local sc=Instance.new("Frame") sc.Size=UDim2.new(0,78,0,26) sc.Position=UDim2.new(0,82+(i-1)*82,0,72)
		sc.BackgroundColor3=C.BG sc.BackgroundTransparency=0 sc.BorderSizePixel=0 sc.ZIndex=54 sc.Parent=card
		Crn(sc,4) Stk(sc,d.c,1)
		Lbl(sc,{Size=UDim2.new(0,26,1,0),Position=UDim2.new(0,3,0,0),
			Text=d.l,TextColor3=d.c,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=55})
		Lbl(sc,{Size=UDim2.new(1,-28,1,0),Position=UDim2.new(0,27,0,0),
			Text=Compact(d.v),TextColor3=C.WHITE,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=55})
	end

	-- Buttons (right column)
	local lockBtn=Instance.new("TextButton")
	lockBtn.Size=UDim2.new(0,28,0,26) lockBtn.Position=UDim2.new(1,-34,0,6)
	lockBtn.BackgroundColor3=locked and Color3.fromRGB(140,100,8) or C.BG
	lockBtn.Text=locked and "??" or "??" lockBtn.TextSize=13
	lockBtn.Font=Enum.Font.Gotham lockBtn.TextColor3=Color3.new(1,1,1)
	lockBtn.BorderSizePixel=0 lockBtn.ZIndex=56 lockBtn.Parent=card Crn(lockBtn,5)
	Stk(lockBtn,locked and C.GOLD_D or C.BORDER,1)

	local actBtn=Instance.new("TextButton")
	actBtn.Size=UDim2.new(0,82,0,28) actBtn.Position=UDim2.new(1,-90,0,36)
	actBtn.BackgroundColor3=inParty and C.RED or C.TEAL
	actBtn.Text=inParty and "Remove" or "Add"
	actBtn.TextSize=13 actBtn.Font=Enum.Font.GothamBold
	actBtn.TextColor3=Color3.new(1,1,1) actBtn.BorderSizePixel=0 actBtn.ZIndex=56 actBtn.Parent=card Crn(actBtn,5)

	local sellBtn=Instance.new("TextButton")
	sellBtn.Size=UDim2.new(0,82,0,24) sellBtn.Position=UDim2.new(1,-90,1,-28)
	sellBtn.BackgroundColor3=locked and C.DIM or Color3.fromRGB(95,45,8)
	sellBtn.Text=locked and "Locked" or "Sell 20g"
	sellBtn.TextSize=11 sellBtn.Font=Enum.Font.GothamBold
	sellBtn.TextColor3=locked and C.MUTED or C.GOLD
	sellBtn.BorderSizePixel=0 sellBtn.ZIndex=56 sellBtn.Parent=card Crn(sellBtn,4)

	local uid=npcData.uid local lk=locked
	lockBtn.MouseButton1Click:Connect(function() ToggleLockNPCRE:FireServer(uid) end)
	actBtn.Activated:Connect(function()
		if inParty then RemoveFromPartyRE:FireServer(uid)
		else AddToPartyRE:FireServer(uid) end
	end)
	sellBtn.Activated:Connect(function() if not lk then SellNPCRE:FireServer(uid) end end)
	return card
end

local function Empty(msg,order)
	local f=Instance.new("Frame") f.Size=UDim2.new(1,0,0,48)
	f.BackgroundColor3=C.BG f.BackgroundTransparency=0.3 f.BorderSizePixel=0
	f.LayoutOrder=order or 99 f.ZIndex=53 f.Parent=scroll Crn(f,6)
	Lbl(f,{Size=UDim2.new(1,0,1,0),TextColor3=C.DIM,TextScaled=true,Font=Enum.Font.Gotham,Text=msg,ZIndex=54})
end

local RORDER={Transcendent=8,Divine=7,Mythic=6,Legendary=5,Epic=4,Rare=3,Uncommon=2,Common=1}
local function SortList(list)
	local copy={} for _,v in ipairs(list) do table.insert(copy,v) end
	if currentSort=="stats" then table.sort(copy,function(a,b) return Score(a)>Score(b) end)
	elseif currentSort=="rarity" then
		table.sort(copy,function(a,b)
			local ra=RORDER[a.rarityName or "Common"] or 1
			local rb=RORDER[b.rarityName or "Common"] or 1
			return ra~=rb and ra>rb or Score(a)>Score(b)
		end)
	elseif currentSort=="class" then
		local CO={Assassin=1,Healer=2,Swordsman=3,Mage=4,Archer=5,Tank=6}
		table.sort(copy,function(a,b)
			local ca=CO[a.className] or 9 local cb=CO[b.className] or 9
			return ca~=cb and ca<cb or Score(a)>Score(b)
		end)
	end
	return copy
end

local function SetTabStyle()
	local act = currentTab=="active"
	tabActiveBtn.BackgroundColor3=act and C.CARD or C.BG
	tabActiveBtn.TextColor3=act and C.GOLD or C.MUTED
	tabActiveSt.Color=act and C.GOLD_D or C.BORDER tabActiveSt.Thickness=act and 1.5 or 1
	tabRosterBtn.BackgroundColor3=(not act) and C.CARD or C.BG
	tabRosterBtn.TextColor3=(not act) and C.GOLD or C.MUTED
	tabRosterSt.Color=(not act) and C.GOLD_D or C.BORDER tabRosterSt.Thickness=(not act) and 1.5 or 1
	sellAllBtn.Visible = not act
end

local function SetSortStyle()
	for _,p in ipairs({{sortStatBtn,sortStatSt,"stats"},{sortRarBtn,sortRarSt,"rarity"},{sortClassBtn,sortClassSt,"class"}}) do
		local active = p[3]==currentSort
		p[1].BackgroundColor3=active and C.CARD or C.BG
		p[1].TextColor3=active and C.GOLD or C.MUTED
		p[2].Color=active and C.GOLD_D or C.BORDER p[2].Thickness=active and 1.5 or 1
	end
end

local renderPending = false
local function Render(party)
	if not party then return end
	-- Clear immediately
	for _,ch in ipairs(scroll:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	titleLbl.Text="?  Party  ("..#party.members.."/3)"

	-- Build list async so opening the panel doesn't hitch the frame
	if renderPending then return end
	renderPending = true
	task.spawn(function()
		renderPending = false
		local inParty={} for _,m in ipairs(party.members) do inParty[m.uid]=true end

		if currentTab=="active" then
			if #party.members==0 then Empty("No NPCs in active party.  Add from Roster.",1)
			else
				local s=SortList(party.members)
				for i,m in ipairs(s) do
					MakeCard(m,true,i)
					task.wait() -- yield between cards so UI stays responsive
				end
			end
		else
			local roster={}
			for _,n in ipairs(party.roster) do if not inParty[n.uid] then table.insert(roster,n) end end
			if #roster==0 then Empty("Roster empty.  Roll for NPCs!",1)
			else
				local s=SortList(roster)
				for i,n in ipairs(s) do
					MakeCard(n,false,i)
					task.wait()
				end
			end
		end
	end)
end

PartySyncRE.OnClientEvent:Connect(function(p) currentParty=p if isOpen then Render(p) end end)
tabActiveBtn.Activated:Connect(function() currentTab="active"  SetTabStyle() if currentParty then Render(currentParty) end end)
tabRosterBtn.Activated:Connect(function() currentTab="roster"  SetTabStyle() if currentParty then Render(currentParty) end end)
sortStatBtn.Activated:Connect(function()  currentSort="stats"  SetSortStyle() if currentParty then Render(currentParty) end end)
sortRarBtn.Activated:Connect(function()   currentSort="rarity" SetSortStyle() if currentParty then Render(currentParty) end end)
sortClassBtn.Activated:Connect(function() currentSort="class"  SetSortStyle() if currentParty then Render(currentParty) end end)
sellAllBtn.MouseButton1Click:Connect(function() SellAllNPCsRE:FireServer() end)
closeBtn.Activated:Connect(function()
	panel.Visible=false
	local ef=playerGui:FindFirstChild("UIEvents") local cu=ef and ef:FindFirstChild("CloseUI")
	if cu then cu:Fire("PartyUI") end
end)
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	if panel.Visible then isOpen=true SetTabStyle() SetSortStyle() if currentParty then Render(currentParty) end
	else isOpen=false end
end)
