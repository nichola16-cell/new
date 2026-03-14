-- AttributeUI.lua  (redesigned dark professional theme, no upgrade references)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local SpendAttributeRE = Remotes:WaitForChild("SpendAttribute")
local AttributeSyncRE  = Remotes:WaitForChild("AttributeSync")
local SacrificeSyncRE  = Remotes:WaitForChild("SacrificeSync")

local BASE_HP=100 local HP_PER=10
local currentData=nil local sacrificedHP=0 local isOpen=false

local C={BG=Color3.fromRGB(14,14,20),PANEL=Color3.fromRGB(20,22,32),CARD=Color3.fromRGB(26,28,40),
	BORDER=Color3.fromRGB(45,50,75),BORDER_L=Color3.fromRGB(70,80,120),
	GOLD=Color3.fromRGB(212,175,55),GOLD_D=Color3.fromRGB(130,100,25),
	WHITE=Color3.fromRGB(230,228,245),MUTED=Color3.fromRGB(110,115,150),DIM=Color3.fromRGB(55,60,88),
	GREEN=Color3.fromRGB(55,185,100),RED=Color3.fromRGB(185,55,55),TEAL=Color3.fromRGB(45,185,165)}

local STAT_DEF={
	{name="HP",     icon="?", col=Color3.fromRGB(210,60,70),  desc="+10 Max HP per point"},
	{name="Attack", icon="?", col=Color3.fromRGB(240,130,50), desc="+1 Attack per point"},
	{name="Defense",icon="??",col=Color3.fromRGB(80,140,240), desc="+1 Defense per point"},
}

local function Crn(p,r) local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 6) c.Parent=p end
local function Stk(p,col,t) local s=Instance.new("UIStroke") s.Color=col s.Thickness=t or 1 s.Parent=p return s end
local function Lbl(par,props) local l=Instance.new("TextLabel") l.BackgroundTransparency=1 for k,v in pairs(props) do l[k]=v end l.Parent=par return l end

local sg=Instance.new("ScreenGui") sg.Name="AttributeUI" sg.ResetOnSpawn=false
sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling sg.DisplayOrder=10 sg.Parent=playerGui

local panel=Instance.new("Frame")
panel.Name="AttributesPanel"
panel.Size=UDim2.new(0,320,0,420) panel.Position=UDim2.new(0,10,0,60)
panel.BackgroundColor3=C.PANEL panel.BorderSizePixel=0 panel.Visible=false panel.ZIndex=50 panel.Parent=sg
Crn(panel,10) Stk(panel,C.BORDER_L,1.5)

local tBar=Instance.new("Frame") tBar.Size=UDim2.new(1,0,0,52) tBar.BackgroundColor3=C.BG
tBar.BorderSizePixel=0 tBar.ZIndex=51 tBar.Parent=panel Crn(tBar,10) Stk(tBar,C.BORDER,1)
local acc=Instance.new("Frame") acc.Size=UDim2.new(0,3,0,28) acc.Position=UDim2.new(0,12,0.5,-14)
acc.BackgroundColor3=C.GOLD acc.BorderSizePixel=0 acc.ZIndex=52 acc.Parent=tBar Crn(acc,2)
Lbl(tBar,{Size=UDim2.new(1,-90,1,0),Position=UDim2.new(0,22,0,0),TextColor3=C.WHITE,
	TextScaled=true,Font=Enum.Font.GothamBold,Text="?  Attributes",
	TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})
local closeBtn=Instance.new("TextButton") closeBtn.Size=UDim2.new(0,32,0,32)
closeBtn.Position=UDim2.new(1,-38,0.5,-16) closeBtn.BackgroundColor3=C.RED
closeBtn.Text="X" closeBtn.TextSize=13 closeBtn.Font=Enum.Font.GothamBold
closeBtn.TextColor3=Color3.new(1,1,1) closeBtn.BorderSizePixel=0 closeBtn.ZIndex=52 closeBtn.Parent=tBar Crn(closeBtn,6)

-- Points banner
local ptsBanner=Instance.new("Frame") ptsBanner.Size=UDim2.new(1,-16,0,36)
ptsBanner.Position=UDim2.new(0,8,0,56) ptsBanner.BackgroundColor3=C.BG
ptsBanner.BorderSizePixel=0 ptsBanner.ZIndex=51 ptsBanner.Parent=panel Crn(ptsBanner,6) Stk(ptsBanner,C.BORDER,1)
local ptsLbl=Lbl(ptsBanner,{Name="AvailablePoints",Size=UDim2.new(1,-12,1,0),Position=UDim2.new(0,10,0,0),
	TextColor3=C.TEAL,TextScaled=true,Font=Enum.Font.GothamBold,
	Text="Points Available: 0",TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})

-- Stat rows
local statRows={}
for i,sd in ipairs(STAT_DEF) do
	local y=96+(i-1)*100
	local row=Instance.new("Frame") row.Size=UDim2.new(1,-16,0,90)
	row.Position=UDim2.new(0,8,0,y) row.BackgroundColor3=C.CARD
	row.BorderSizePixel=0 row.ZIndex=51 row.Parent=panel Crn(row,7) Stk(row,C.BORDER,1)

	-- Left colour strip
	local ls=Instance.new("Frame") ls.Size=UDim2.new(0,3,0.7,0) ls.Position=UDim2.new(0,0,0.15,0)
	ls.BackgroundColor3=sd.col ls.BorderSizePixel=0 ls.ZIndex=52 ls.Parent=row Crn(ls,2)

	-- Icon
	local ic=Instance.new("Frame") ic.Size=UDim2.new(0,40,0,40) ic.Position=UDim2.new(0,10,0.5,-20)
	ic.BackgroundColor3=sd.col ic.BackgroundTransparency=0.65 ic.BorderSizePixel=0 ic.ZIndex=52 ic.Parent=row
	Crn(ic,20) Stk(ic,sd.col,1)
	Lbl(ic,{Size=UDim2.new(1,0,1,0),Text=sd.icon,TextColor3=sd.col,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=53})

	local valLbl=Lbl(row,{Name="Val",Size=UDim2.new(1,-70,0,26),Position=UDim2.new(0,58,0,8),
		TextColor3=sd.col,TextScaled=true,Font=Enum.Font.GothamBold,
		Text=sd.name..": 0",TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})

	Lbl(row,{Size=UDim2.new(1,-70,0,18),Position=UDim2.new(0,58,0,36),
		TextColor3=C.MUTED,TextScaled=true,Font=Enum.Font.Gotham,
		Text=sd.desc,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})

	-- Spend button
	local spendBtn=Instance.new("TextButton") spendBtn.Size=UDim2.new(0,50,0,50)
	spendBtn.Position=UDim2.new(1,-58,0.5,-25) spendBtn.BackgroundColor3=C.GREEN
	spendBtn.Text="+" spendBtn.TextSize=24 spendBtn.Font=Enum.Font.GothamBold
	spendBtn.TextColor3=Color3.new(1,1,1) spendBtn.BorderSizePixel=0 spendBtn.ZIndex=52 spendBtn.Parent=row Crn(spendBtn,8)
	Stk(spendBtn,Color3.fromRGB(70,210,100),1)

	local capName=sd.name
	spendBtn.Activated:Connect(function() SpendAttributeRE:FireServer(capName) end)
	statRows[sd.name]={val=valLbl,btn=spendBtn}
end

local function Render(data)
	if not data then return end
	local avail=data.availablePoints or 0
	ptsLbl.Text = avail>0 and ("?  "..avail.." Point"..(avail==1 and "" or "s").." Available") or "No Points Available"
	ptsLbl.TextColor3 = avail>0 and C.TEAL or C.DIM
	for _,sd in ipairs(STAT_DEF) do
		local spent=data.attributes and data.attributes[sd.name] or 0
		if sd.name=="HP" then
			local total=BASE_HP+(spent*HP_PER)+sacrificedHP
			statRows[sd.name].val.Text = sacrificedHP>0
				and string.format("HP: %d pts  ·  %d total (+%d sacrifice)",spent,total,sacrificedHP)
				or string.format("HP: %d pts  ·  %d total",spent,total)
		else
			statRows[sd.name].val.Text=sd.name..": "..spent.." pts"
		end
		local can=avail>0
		statRows[sd.name].btn.BackgroundColor3=can and C.GREEN or C.DIM
		statRows[sd.name].btn.TextColor3=can and Color3.new(1,1,1) or C.MUTED
	end
end

AttributeSyncRE.OnClientEvent:Connect(function(d) currentData=d if isOpen then Render(d) end end)
SacrificeSyncRE.OnClientEvent:Connect(function(d)
	if d and d.sacrificedHP~=nil then sacrificedHP=d.sacrificedHP if isOpen and currentData then Render(currentData) end end
end)
closeBtn.Activated:Connect(function()
	panel.Visible=false
	local ef=playerGui:FindFirstChild("UIEvents") local cu=ef and ef:FindFirstChild("CloseUI")
	if cu then cu:Fire("AttributeUI") end
end)
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	if panel.Visible then isOpen=true if currentData then Render(currentData) end else isOpen=false end
end)
