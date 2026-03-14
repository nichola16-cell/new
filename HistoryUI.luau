-- HistoryUI.lua
-- Shows the player's floor death history (last 20 runs)
-- Panel name = "HistoryPanel" (matches UIManager lookup)

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes   = ReplicatedStorage:WaitForChild("Remotes")

local FloorHistoryRE = Remotes:WaitForChild("FloorHistory")

local C={
	BG=Color3.fromRGB(14,14,20), PANEL=Color3.fromRGB(20,22,32), CARD=Color3.fromRGB(26,28,40),
	BDR=Color3.fromRGB(45,50,75), BDRL=Color3.fromRGB(70,80,120),
	GOLD=Color3.fromRGB(212,175,55), GOLDD=Color3.fromRGB(130,100,25),
	WHITE=Color3.fromRGB(230,228,245), MUTED=Color3.fromRGB(110,115,150),
	DIM=Color3.fromRGB(55,60,88), RED=Color3.fromRGB(185,55,55),
	GREEN=Color3.fromRGB(55,185,100),
}

local function Crn(p,r) local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 6) c.Parent=p end
local function Stk(p,col,t) local s=Instance.new("UIStroke") s.Color=col s.Thickness=t or 1 s.Parent=p return s end
local function Lbl(par,props) local l=Instance.new("TextLabel") l.BackgroundTransparency=1 for k,v in pairs(props) do l[k]=v end l.Parent=par return l end

local function FormatTime(ts)
	if not ts then return "Unknown" end
	local diff=os.time()-ts
	if diff<60 then return diff.."s ago"
	elseif diff<3600 then return math.floor(diff/60).."m ago"
	elseif diff<86400 then return math.floor(diff/3600).."h ago"
	else return math.floor(diff/86400).."d ago" end
end

local sg=Instance.new("ScreenGui") sg.Name="HistoryUI" sg.ResetOnSpawn=false
sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling sg.DisplayOrder=10 sg.Parent=playerGui

local panel=Instance.new("Frame")
panel.Name="HistoryPanel"
panel.Size=UDim2.new(0,400,0,540) panel.Position=UDim2.new(0.5,-200,0,60)
panel.BackgroundColor3=C.PANEL panel.BorderSizePixel=0 panel.Visible=false panel.ZIndex=50 panel.Parent=sg
Crn(panel,10) Stk(panel,C.BDRL,1.5)

-- Title bar
local tBar=Instance.new("Frame") tBar.Size=UDim2.new(1,0,0,52) tBar.BackgroundColor3=C.BG
tBar.BorderSizePixel=0 tBar.ZIndex=51 tBar.Parent=panel Crn(tBar,10) Stk(tBar,C.BDR,1)
local acc=Instance.new("Frame") acc.Size=UDim2.new(0,3,0,26) acc.Position=UDim2.new(0,12,0.5,-13)
acc.BackgroundColor3=C.GOLD acc.BorderSizePixel=0 acc.ZIndex=52 acc.Parent=tBar Crn(acc,2)
Lbl(tBar,{Size=UDim2.new(1,-90,1,0),Position=UDim2.new(0,22,0,0),TextColor3=C.WHITE,
	TextScaled=true,Font=Enum.Font.GothamBold,Text="??  Floor History",
	TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})

local closeBtn=Instance.new("TextButton") closeBtn.Size=UDim2.new(0,30,0,30)
closeBtn.Position=UDim2.new(1,-36,0.5,-15) closeBtn.BackgroundColor3=C.RED
closeBtn.Text="X" closeBtn.TextSize=12 closeBtn.Font=Enum.Font.GothamBold
closeBtn.TextColor3=Color3.new(1,1,1) closeBtn.BorderSizePixel=0 closeBtn.ZIndex=52 closeBtn.Parent=tBar Crn(closeBtn,5)
closeBtn.Activated:Connect(function()
	panel.Visible=false
	local ef=playerGui:FindFirstChild("UIEvents") local cu=ef and ef:FindFirstChild("CloseUI")
	if cu then cu:Fire("HistoryUI") end
end)

-- Column headers
local hdr=Instance.new("Frame") hdr.Size=UDim2.new(1,-16,0,26) hdr.Position=UDim2.new(0,8,0,56)
hdr.BackgroundColor3=C.BG hdr.BorderSizePixel=0 hdr.ZIndex=51 hdr.Parent=panel Crn(hdr,5) Stk(hdr,C.BDR,1)
Lbl(hdr,{Size=UDim2.new(0,55,1,0),Position=UDim2.new(0,6,0,0),TextColor3=C.DIM,TextScaled=true,Font=Enum.Font.GothamBold,Text="FLOOR",TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})
Lbl(hdr,{Size=UDim2.new(0,160,1,0),Position=UDim2.new(0,65,0,0),TextColor3=C.DIM,TextScaled=true,Font=Enum.Font.GothamBold,Text="KILLED BY",TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})
Lbl(hdr,{Size=UDim2.new(0,90,1,0),Position=UDim2.new(1,-100,0,0),TextColor3=C.DIM,TextScaled=true,Font=Enum.Font.GothamBold,Text="WHEN",TextXAlignment=Enum.TextXAlignment.Left,ZIndex=52})

-- Scroll list
local scroll=Instance.new("ScrollingFrame") scroll.Size=UDim2.new(1,-16,1,-92) scroll.Position=UDim2.new(0,8,0,86)
scroll.BackgroundTransparency=1 scroll.BorderSizePixel=0 scroll.ScrollBarThickness=4
scroll.ScrollBarImageColor3=C.BDRL scroll.CanvasSize=UDim2.new(0,0,0,0) scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y
scroll.ZIndex=51 scroll.Parent=panel
local ll=Instance.new("UIListLayout") ll.Padding=UDim.new(0,4) ll.SortOrder=Enum.SortOrder.LayoutOrder ll.Parent=scroll
local sp=Instance.new("UIPadding") sp.PaddingTop=UDim.new(0,3) sp.Parent=scroll

local emptyLbl=Lbl(scroll,{Size=UDim2.new(1,0,0,50),TextColor3=C.DIM,TextScaled=true,
	Font=Enum.Font.Gotham,Text="No history yet. Start a floor!",ZIndex=52,Visible=true})

local function Populate(history)
	for _,ch in ipairs(scroll:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	emptyLbl.Visible = not history or #history==0
	if not history or #history==0 then return end

	for i,entry in ipairs(history) do
		local isBoss=entry.killedBy and entry.killedBy:sub(1,5)=="BOSS:"
		local row=Instance.new("Frame") row.Size=UDim2.new(1,0,0,44)
		row.BackgroundColor3=C.CARD row.BorderSizePixel=0 row.LayoutOrder=i row.ZIndex=52 row.Parent=scroll Crn(row,6)
		Stk(row,isBoss and C.GOLD or C.BDR, isBoss and 1.5 or 1)

		-- Floor number badge
		local fb=Instance.new("Frame") fb.Size=UDim2.new(0,46,0,28) fb.Position=UDim2.new(0,6,0.5,-14)
		fb.BackgroundColor3=C.BG fb.BorderSizePixel=0 fb.ZIndex=53 fb.Parent=row Crn(fb,5)
		Stk(fb,isBoss and C.GOLD or C.BDRL,1)
		Lbl(fb,{Size=UDim2.new(1,0,1,0),Text=tostring(entry.floor or "?"),
			TextColor3=isBoss and C.GOLD or C.WHITE,TextScaled=true,Font=Enum.Font.GothamBold,ZIndex=54})

		-- Killed by
		Lbl(row,{Size=UDim2.new(0,175,0,20),Position=UDim2.new(0,58,0,4),
			Text=tostring(entry.killedBy or "Unknown"),TextColor3=C.RED,
			TextScaled=true,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=53})
		Lbl(row,{Size=UDim2.new(0,175,0,16),Position=UDim2.new(0,58,0,24),
			Text=isBoss and "? Boss Kill" or "Floor wipe",TextColor3=C.DIM,
			TextScaled=true,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=53})

		-- Time
		Lbl(row,{Size=UDim2.new(0,100,1,0),Position=UDim2.new(1,-106,0,0),
			Text=FormatTime(entry.timestamp),TextColor3=C.MUTED,
			TextScaled=true,Font=Enum.Font.Gotham,ZIndex=53})
	end
end

-- Receive history from server
FloorHistoryRE.OnClientEvent:Connect(function(history)
	Populate(history)
end)

-- Also request history when panel opens (DataService sends it on join,
-- but player may open panel before first death)
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	if panel.Visible then
		-- History was sent on join; if we have nothing show empty state
	end
end)
