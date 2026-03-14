-- ShopUI.lua  (redesigned dark professional theme)

local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local playerGui=player:WaitForChild("PlayerGui")
local Remotes=ReplicatedStorage:WaitForChild("Remotes")

local OpenShopRF=Remotes:WaitForChild("OpenShop")
local BuyItemRE=Remotes:WaitForChild("BuyItem")
local ShopRefreshedRE=Remotes:WaitForChild("ShopRefreshed")
local ShopTimerRE=Remotes:WaitForChild("ShopTimer")
local UpdateGoldRE=Remotes:WaitForChild("UpdateGold")

local C={BG=Color3.fromRGB(14,14,20),PANEL=Color3.fromRGB(20,22,32),CARD=Color3.fromRGB(26,28,40),
	BORDER=Color3.fromRGB(45,50,75),BORDER_L=Color3.fromRGB(70,80,120),
	GOLD=Color3.fromRGB(212,175,55),GOLD_D=Color3.fromRGB(130,100,25),
	WHITE=Color3.fromRGB(230,228,245),MUTED=Color3.fromRGB(110,115,150),DIM=Color3.fromRGB(55,60,88),
	GREEN=Color3.fromRGB(55,185,100),RED=Color3.fromRGB(185,55,55),TEAL=Color3.fromRGB(45,185,165)}

local TIER_COL={Common=Color3.fromRGB(155,160,180),Uncommon=Color3.fromRGB(75,205,100),
	Rare=Color3.fromRGB(75,140,255),Epic=Color3.fromRGB(175,75,255),
	Legendary=Color3.fromRGB(255,195,40)}
local TIER_BG={Common=Color3.fromRGB(30,33,50),Uncommon=Color3.fromRGB(15,48,25),
	Rare=Color3.fromRGB(12,35,95),Epic=Color3.fromRGB(50,12,90),Legendary=Color3.fromRGB(85,58,6)}

local function Crn(p,r) local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 6) c.Parent=p end
local function Stk(p,col,t) local s=Instance.new("UIStroke") s.Color=col s.Thickness=t or 1 s.Parent=p end
local function Lbl(par,props) local l=Instance.new("TextLabel") l.BackgroundTransparency=1 for k,v in pairs(props) do l[k]=v end l.Parent=par return l end

local isOpen=false local goldAmt=0 local lastStock={}

local sg=Instance.new("ScreenGui") sg.Name="ShopUI" sg.ResetOnSpawn=false
sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling sg.DisplayOrder=10 sg.Parent=playerGui

local panel=Instance.new("Frame")
panel.Name="ShopPanel"
panel.Size=UDim2.new(0,540,0,530) panel.Position=UDim2.new(0.5,-270,0,60)
panel.BackgroundColor3=C.PANEL panel.BorderSizePixel=0 panel.Visible=false panel.ZIndex=50 panel.Parent=sg
Crn(panel,10) Stk(panel,C.BORDER_L,1.5)

local tBar=Instance.new("Frame") tBar.Size=UDim2.new(1,0,0,52) tBar.BackgroundColor3=C.BG
tBar.BorderSizePixel=0 tBar.ZIndex=51 tBar.Parent=panel Crn(tBar,10) Stk(tBar,C.BORDER,1)
local acc=Instance.new("Frame") acc.Size=UDim2.new(0,3,0,28) acc.Position=UDim2.new(0,12,0.5,-14)
acc.BackgroundColor3=C.GOLD acc.BorderSizePixel=0 acc.ZIndex=52 acc.Parent=tBar Crn(acc,2)
Lbl(tBar,{Size=UDim2.new(0.4,0,1,0),Position=UDim2.new(0,22,0,0),TextColor3=C.WHITE,
	TextScaled=true,Font=Enum.Font.GothamBold,Text="??  Shop",TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})

local goldFrame=Instance.new("Frame") goldFrame.Size=UDim2.new(0,110,0,28)
goldFrame.Position=UDim2.new(1,-150,0.5,-14) goldFrame.BackgroundColor3=Color3.fromRGB(22,18,8)
goldFrame.BorderSizePixel=0 goldFrame.ZIndex=52 goldFrame.Parent=tBar Crn(goldFrame,5)
local gs=Instance.new("UIStroke") gs.Color=C.GOLD_D gs.Thickness=1 gs.Parent=goldFrame
-- Coin icon
local goldIcon=Instance.new("TextLabel") goldIcon.Size=UDim2.new(0,30,1,0)
goldIcon.BackgroundTransparency=1 goldIcon.TextColor3=C.GOLD goldIcon.TextScaled=true
goldIcon.Font=Enum.Font.GothamBold goldIcon.Text="Gold" goldIcon.ZIndex=53 goldIcon.Parent=goldFrame
-- Amount
local goldLbl=Instance.new("TextLabel") goldLbl.Size=UDim2.new(1,-34,1,0) goldLbl.Position=UDim2.new(0,32,0,0)
goldLbl.BackgroundTransparency=1 goldLbl.TextColor3=Color3.fromRGB(230,228,248) goldLbl.TextScaled=true
goldLbl.Font=Enum.Font.GothamBold goldLbl.Text="0" goldLbl.ZIndex=53
goldLbl.TextXAlignment=Enum.TextXAlignment.Left goldLbl.Parent=goldFrame

local closeBtn=Instance.new("TextButton") closeBtn.Size=UDim2.new(0,32,0,32)
closeBtn.Position=UDim2.new(1,-40,0.5,-16) closeBtn.BackgroundColor3=C.RED
closeBtn.Text="X" closeBtn.TextSize=13 closeBtn.Font=Enum.Font.GothamBold
closeBtn.TextColor3=Color3.new(1,1,1) closeBtn.BorderSizePixel=0 closeBtn.ZIndex=52 closeBtn.Parent=tBar Crn(closeBtn,6)

-- Timer bar
local timerBg=Instance.new("Frame") timerBg.Size=UDim2.new(1,-16,0,18)
timerBg.Position=UDim2.new(0,8,0,56) timerBg.BackgroundColor3=C.BG
timerBg.BorderSizePixel=0 timerBg.ZIndex=51 timerBg.Parent=panel Crn(timerBg,4) Stk(timerBg,C.BORDER,1)
local timerFill=Instance.new("Frame") timerFill.Size=UDim2.new(1,0,1,0)
timerFill.BackgroundColor3=C.TEAL timerFill.BorderSizePixel=0 timerFill.ZIndex=52 timerFill.Parent=timerBg Crn(timerFill,4)
local timerLbl=Lbl(timerBg,{Size=UDim2.new(1,0,1,0),TextColor3=C.WHITE,TextScaled=true,Font=Enum.Font.GothamBold,Text="Refreshes in 5:00",ZIndex=53})

-- Grid
local grid=Instance.new("ScrollingFrame")
grid.Size=UDim2.new(1,-16,1,-82) grid.Position=UDim2.new(0,8,0,78)
grid.BackgroundTransparency=1 grid.BorderSizePixel=0 grid.ScrollBarThickness=4
grid.ScrollBarImageColor3=C.BORDER_L grid.CanvasSize=UDim2.new(0,0,0,0)
grid.AutomaticCanvasSize=Enum.AutomaticSize.Y grid.ZIndex=51 grid.Parent=panel

local gl=Instance.new("UIGridLayout") gl.CellSize=UDim2.new(0,118,0,148)
gl.CellPadding=UDim2.new(0,7,0,7) gl.SortOrder=Enum.SortOrder.LayoutOrder gl.Parent=grid
local gp=Instance.new("UIPadding") gp.PaddingTop=UDim.new(0,6) gp.PaddingLeft=UDim.new(0,4) gp.Parent=grid

local function MakeCard(item,idx)
	local tc=TIER_COL[item.tier] or C.MUTED
	local tb=TIER_BG[item.tier] or C.CARD
	local afford=goldAmt>=(item.price or 0)

	local card=Instance.new("Frame") card.Size=UDim2.new(0,118,0,148)
	card.BackgroundColor3=C.CARD card.BorderSizePixel=0 card.LayoutOrder=idx card.ZIndex=52 card.Parent=grid
	Crn(card,8) Stk(card,tc,1)

	local ts=Instance.new("Frame") ts.Size=UDim2.new(1,0,0,3) ts.BackgroundColor3=tc
	ts.BorderSizePixel=0 ts.ZIndex=53 ts.Parent=card

	local chip=Instance.new("Frame") chip.Size=UDim2.new(1,-8,0,18) chip.Position=UDim2.new(0,4,0,6)
	chip.BackgroundColor3=tb chip.BackgroundTransparency=0.15 chip.BorderSizePixel=0 chip.ZIndex=53 chip.Parent=card Crn(chip,3)
	Lbl(chip,{Size=UDim2.new(1,0,1,0),TextColor3=tc,TextScaled=true,Font=Enum.Font.GothamBold,Text=(item.tier or ""):upper(),ZIndex=54})

	Lbl(card,{Size=UDim2.new(1,-6,0,38),Position=UDim2.new(0,3,0,28),TextColor3=C.WHITE,
		TextScaled=true,Font=Enum.Font.GothamBold,TextWrapped=true,Text=item.name or "Item",ZIndex=53})

	local atk=(item.attackBonus and item.attackBonus>0) and "+ATK "..item.attackBonus or ""
	local def=(item.defenseBonus and item.defenseBonus>0) and "+DEF "..item.defenseBonus or ""
	local st=(atk~="" and def~="") and atk.."\n"..def or (atk~="" and atk or def)
	Lbl(card,{Size=UDim2.new(1,-6,0,30),Position=UDim2.new(0,3,0,68),TextColor3=C.TEAL,
		TextScaled=true,Font=Enum.Font.Gotham,Text=st,ZIndex=53})

	Lbl(card,{Size=UDim2.new(1,-6,0,18),Position=UDim2.new(0,3,0,99),TextColor3=C.GOLD,
		TextScaled=true,Font=Enum.Font.GothamBold,Text="G "..(item.price or 0),ZIndex=53})

	local buyBtn=Instance.new("TextButton") buyBtn.Size=UDim2.new(1,-8,0,26)
	buyBtn.Position=UDim2.new(0,4,1,-30) buyBtn.BackgroundColor3=afford and C.GREEN or C.DIM
	buyBtn.TextColor3=afford and Color3.new(1,1,1) or C.MUTED
	buyBtn.TextScaled=true buyBtn.Font=Enum.Font.GothamBold
	buyBtn.Text=afford and "Buy" or "Need G" buyBtn.BorderSizePixel=0 buyBtn.ZIndex=53 buyBtn.Parent=card Crn(buyBtn,5)

	local ci=item.shopIndex or idx local cp=item.price or 0
	buyBtn.MouseButton1Click:Connect(function() if goldAmt>=cp then BuyItemRE:FireServer(ci) end end)
	return card
end

local function Populate(stock)
	lastStock=stock or {}
	for _,ch in ipairs(grid:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	for i,item in ipairs(lastStock) do MakeCard(item,i) end
end

local function OpenShop()
	local ok,stock=pcall(function() return OpenShopRF:InvokeServer() end)
	if ok and stock then Populate(stock) end
	panel.Visible=true isOpen=true
end

closeBtn.Activated:Connect(function()
	isOpen=false panel.Visible=false
	local ef=playerGui:FindFirstChild("UIEvents") local cu=ef and ef:FindFirstChild("CloseUI")
	if cu then cu:Fire("ShopUI") end
end)
UpdateGoldRE.OnClientEvent:Connect(function(g)
	goldAmt=g or 0
	local s=tostring(math.floor(goldAmt)):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
	goldLbl.Text=s
	if isOpen then Populate(lastStock) end
end)
ShopRefreshedRE.OnClientEvent:Connect(function(s) if s then Populate(s) end timerFill.Size=UDim2.new(1,0,1,0) timerFill.BackgroundColor3=C.TEAL timerLbl.Text="Refreshes in 5:00" end)
panel:GetPropertyChangedSignal("Visible"):Connect(function() if panel.Visible then OpenShop() end end)
ShopTimerRE.OnClientEvent:Connect(function(left)
	local pct=math.clamp(left/300,0,1)
	timerFill.Size=UDim2.new(pct,0,1,0)
	timerFill.BackgroundColor3=pct>0.5 and C.TEAL or pct>0.25 and C.GOLD or C.RED
	timerLbl.Text=string.format("Refreshes in %d:%02d",math.floor(left/60),left%60)
end)
