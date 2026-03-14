-- LeaderboardUI.lua  (redesigned dark professional theme)

local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local playerGui=player:WaitForChild("PlayerGui")
local Remotes=ReplicatedStorage:WaitForChild("Remotes")
local GetLeaderboardRF=Remotes:WaitForChild("GetLeaderboard")

local C={BG=Color3.fromRGB(14,14,20),PANEL=Color3.fromRGB(20,22,32),CARD=Color3.fromRGB(26,28,40),
	BORDER=Color3.fromRGB(45,50,75),BORDER_L=Color3.fromRGB(70,80,120),
	GOLD=Color3.fromRGB(212,175,55),GOLD_D=Color3.fromRGB(130,100,25),
	WHITE=Color3.fromRGB(230,228,245),MUTED=Color3.fromRGB(110,115,150),DIM=Color3.fromRGB(55,60,88),
	GREEN=Color3.fromRGB(55,185,100),RED=Color3.fromRGB(185,55,55),TEAL=Color3.fromRGB(45,185,165)}

local function Crn(p,r) local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 6) c.Parent=p end
local function Stk(p,col,t) local s=Instance.new("UIStroke") s.Color=col s.Thickness=t or 1 s.Parent=p return s end
local function Lbl(par,props) local l=Instance.new("TextLabel") l.BackgroundTransparency=1 for k,v in pairs(props) do l[k]=v end l.Parent=par return l end

local isOpen=false local isLoading=false

local sg=Instance.new("ScreenGui") sg.Name="LeaderboardUI" sg.ResetOnSpawn=false
sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling sg.DisplayOrder=10 sg.Parent=playerGui

local panel=Instance.new("Frame")
panel.Name="Top FloorsPanel"
panel.Size=UDim2.new(0,430,0,580) panel.Position=UDim2.new(0.5,-215,0,60)
panel.BackgroundColor3=C.PANEL panel.BorderSizePixel=0 panel.Visible=false panel.ZIndex=50 panel.Parent=sg
Crn(panel,10) Stk(panel,C.BORDER_L,1.5)

local tBar=Instance.new("Frame") tBar.Size=UDim2.new(1,0,0,52) tBar.BackgroundColor3=C.BG
tBar.BorderSizePixel=0 tBar.ZIndex=51 tBar.Parent=panel Crn(tBar,10) Stk(tBar,C.BORDER,1)
local acc=Instance.new("Frame") acc.Size=UDim2.new(0,3,0,28) acc.Position=UDim2.new(0,12,0.5,-14)
acc.BackgroundColor3=C.GOLD acc.BorderSizePixel=0 acc.ZIndex=52 acc.Parent=tBar Crn(acc,2)
Lbl(tBar,{Size=UDim2.new(1,-90,1,0),Position=UDim2.new(0,22,0,0),TextColor3=C.WHITE,
	TextScaled=true,Font=Enum.Font.GothamBold,Text="??  Top Floors",TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})

local refreshBtn=Instance.new("TextButton") refreshBtn.Size=UDim2.new(0,32,0,32)
refreshBtn.Position=UDim2.new(1,-78,0.5,-16) refreshBtn.BackgroundColor3=C.BG
refreshBtn.Text="R" refreshBtn.TextSize=16 refreshBtn.Font=Enum.Font.GothamBold
refreshBtn.TextColor3=C.MUTED refreshBtn.BorderSizePixel=0 refreshBtn.ZIndex=52 refreshBtn.Parent=tBar Crn(refreshBtn,6) Stk(refreshBtn,C.BORDER,1)

local closeBtn=Instance.new("TextButton") closeBtn.Size=UDim2.new(0,32,0,32)
closeBtn.Position=UDim2.new(1,-40,0.5,-16) closeBtn.BackgroundColor3=C.RED
closeBtn.Text="X" closeBtn.TextSize=13 closeBtn.Font=Enum.Font.GothamBold
closeBtn.TextColor3=Color3.new(1,1,1) closeBtn.BorderSizePixel=0 closeBtn.ZIndex=52 closeBtn.Parent=tBar Crn(closeBtn,6)

-- Column headers
local hdr=Instance.new("Frame") hdr.Size=UDim2.new(1,-16,0,28) hdr.Position=UDim2.new(0,8,0,56)
hdr.BackgroundColor3=C.BG hdr.BorderSizePixel=0 hdr.ZIndex=51 hdr.Parent=panel Crn(hdr,5) Stk(hdr,C.BORDER,1)
local function MkHdr(t,x,w) Lbl(hdr,{Size=UDim2.new(0,w,1,0),Position=UDim2.new(0,x,0,0),
	TextColor3=C.DIM,TextScaled=true,Font=Enum.Font.GothamBold,Text=t:upper(),
	TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52}) end
MkHdr("Rank",8,55) MkHdr("Player",68,220) MkHdr("Floor",292,90)

local listScroll=Instance.new("ScrollingFrame")
listScroll.Size=UDim2.new(1,-16,1,-94) listScroll.Position=UDim2.new(0,8,0,88)
listScroll.BackgroundTransparency=1 listScroll.BorderSizePixel=0
listScroll.ScrollBarThickness=4 listScroll.ScrollBarImageColor3=C.BORDER_L
listScroll.CanvasSize=UDim2.new(0,0,0,0) listScroll.AutomaticCanvasSize=Enum.AutomaticSize.Y
listScroll.ZIndex=51 listScroll.Parent=panel
local ll=Instance.new("UIListLayout") ll.SortOrder=Enum.SortOrder.LayoutOrder ll.Padding=UDim.new(0,3) ll.Parent=listScroll

local statusLbl=Lbl(listScroll,{Size=UDim2.new(1,0,0,50),TextColor3=C.DIM,TextScaled=true,Font=Enum.Font.Gotham,Text="Loading...",ZIndex=52,Visible=false})

local MEDALS={{col=Color3.fromRGB(255,210,50),sym="??"},{col=Color3.fromRGB(200,200,215),sym="??"},{col=Color3.fromRGB(205,127,50),sym="??"}}

local function MakeRow(rank,name,floor,isMe)
	local med=MEDALS[rank]
	local row=Instance.new("Frame") row.Size=UDim2.new(1,0,0,38)
	row.BackgroundColor3=isMe and Color3.fromRGB(22,26,42) or C.CARD
	row.BorderSizePixel=0 row.LayoutOrder=rank row.ZIndex=52 row.Parent=listScroll Crn(row,5)
	Stk(row,isMe and C.BORDER_L or (med and med.col or C.BORDER),isMe and 1.5 or (med and 1.5 or 1))
	Lbl(row,{Size=UDim2.new(0,55,1,0),Position=UDim2.new(0,6,0,0),
		TextColor3=med and med.col or C.MUTED,TextScaled=true,Font=Enum.Font.GothamBold,
		Text=med and med.sym or ("#"..rank),ZIndex=53})
	local nl=Instance.new("TextLabel") nl.Size=UDim2.new(0,220,1,0) nl.Position=UDim2.new(0,65,0,0)
	nl.BackgroundTransparency=1 nl.TextColor3=isMe and C.GOLD or C.WHITE nl.TextScaled=true
	nl.Font=isMe and Enum.Font.GothamBold or Enum.Font.Gotham
	nl.Text=name..(isMe and "  (You)" or "") nl.TextXAlignment=Enum.TextXAlignment.Left
	nl.TextTruncate=Enum.TextTruncate.AtEnd nl.ZIndex=53 nl.Parent=row
	Lbl(row,{Size=UDim2.new(0,90,1,0),Position=UDim2.new(0,288,0,0),
		TextColor3=C.TEAL,TextScaled=true,Font=Enum.Font.GothamBold,Text="Floor "..floor,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=53})
	return row
end

local nameCache={}
local function GetName(uid)
	if nameCache[uid] then return nameCache[uid] end
	local ok,n=pcall(function() return Players:GetNameFromUserIdAsync(tonumber(uid)) end)
	local dn=ok and n or ("User_"..tostring(uid):sub(-4)) nameCache[uid]=dn return dn
end

local function Clear() for _,ch in ipairs(listScroll:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end end

local function Load()
	if isLoading then return end isLoading=true
	Clear() statusLbl.Visible=true statusLbl.Text="Loading..." refreshBtn.Text="..."
	task.spawn(function()
		local ok,entries=pcall(function() return GetLeaderboardRF:InvokeServer(1000) end)
		statusLbl.Visible=false
		if not ok or not entries or #entries==0 then
			statusLbl.Visible=true statusLbl.Text="No entries yet." isLoading=false refreshBtn.Text="R" return
		end
		local myId=tostring(player.UserId)
		for _,e in ipairs(entries) do MakeRow(e.rank,GetName(e.userId),e.floor,e.userId==myId) end
		isLoading=false refreshBtn.Text="R"
	end)
end

closeBtn.Activated:Connect(function() isOpen=false panel.Visible=false
	local ef=playerGui:FindFirstChild("UIEvents") local cu=ef and ef:FindFirstChild("CloseUI") if cu then cu:Fire("LeaderboardUI") end end)
refreshBtn.Activated:Connect(function() if isOpen then Load() end end)
task.spawn(function() while true do task.wait(30) if isOpen then Load() end end end)
panel:GetPropertyChangedSignal("Visible"):Connect(function() if panel.Visible then isOpen=true Load() else isOpen=false end end)
