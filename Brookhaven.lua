local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()
local Camera = Workspace.CurrentCamera
local GUI_NAME = "Brookhaven_Menu_Full"

pcall(function()
	if CoreGui:FindFirstChild(GUI_NAME) then
		CoreGui[GUI_NAME]:Destroy()
	end
end)
pcall(function()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if pg and pg:FindFirstChild(GUI_NAME) then
		pg[GUI_NAME]:Destroy()
	end
end)

local Theme = {
	Bg = Color3.fromRGB(16, 10, 26),
	Panel = Color3.fromRGB(24, 15, 38),
	Card = Color3.fromRGB(34, 21, 54),
	Accent = Color3.fromRGB(168, 85, 247),
	AccentSoft = Color3.fromRGB(216, 180, 254),
	AccentDark = Color3.fromRGB(88, 28, 135),
	Text = Color3.fromRGB(248, 246, 255),
	Muted = Color3.fromRGB(172, 162, 198),
	Border = Color3.fromRGB(76, 46, 122),
	Off = Color3.fromRGB(45, 36, 66),
	Danger = Color3.fromRGB(220, 38, 38),
}

local State = {
	Noclip = false,
	Fly = false,
	FlySpeed = 65,
	InfiniteJump = false,
	AntiSit = false,
	VoidProtect = true,
	CtrlClickTP = false,
	HouseUnban = false,
	EspPlayers = false,
	AntiAfk = false,
	FlingSpin = false,
	FlingRadius = 2,
	FlingSpeed = 1200,
	WalkSpeed = 16,
	JumpPower = 50,
	SelectedPlayer = nil,
	SavedCFrame = nil,
}

local LOCATIONS = {
	{ Name = "Praca / Centro", CFrame = CFrame.new(-6, 4, 8) },
	{ Name = "Banco", CFrame = CFrame.new(10, 4, -125) },
	{ Name = "Hospital", CFrame = CFrame.new(-285, 4, 95) },
	{ Name = "Delegacia", CFrame = CFrame.new(-125, 4, -15) },
	{ Name = "Escola", CFrame = CFrame.new(-305, 4, -75) },
	{ Name = "Posto / Oficina", CFrame = CFrame.new(135, 4, 45) },
	{ Name = "Praia / Porto", CFrame = CFrame.new(-95, 4, 295) },
	{ Name = "Agencia / Secret", CFrame = CFrame.new(175, -26, -155) },
	{ Name = "Casa Abandonada", CFrame = CFrame.new(985, 4, 65) },
}

local connections = {}
local savedCollide = {}
local disabledHouseParts = {}
local espCache = {}
local playerList = {}
local specActive = false
local antiAfkThread = nil
local flyBV = nil
local flyBG = nil
local flingAngle = 0

local espFolder = Instance.new("Folder")
espFolder.Name = "BH_ESP_Folder"
pcall(function()
	espFolder.Parent = CoreGui
end)
if not espFolder.Parent then
	espFolder.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local function trackConn(conn)
	table.insert(connections, conn)
	return conn
end

local function getChar(plr)
	local p = plr or LocalPlayer
	return p and p.Character or nil
end

local function getRoot(char)
	local c = char or getChar()
	if not c then return nil end
	return c:FindFirstChild("HumanoidRootPart")
		or c:FindFirstChild("Torso")
		or c:FindFirstChild("UpperTorso")
end

local function getHum(char)
	local c = char or getChar()
	return c and c:FindFirstChildOfClass("Humanoid") or nil
end

local function cleanVelocity(root)
	if not root then return end
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
end

local function resetCharImpact(char)
	local c = char or getChar()
	if not c then return end
	for _, part in ipairs(c:GetDescendants()) do
		if part:IsA("BasePart") then
			pcall(function()
				part.AssemblyLinearVelocity = Vector3.zero
				part.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end
end

local function tpToCFrame(targetCF)
	local root = getRoot(getChar())
	if not root or not targetCF then return end
	pcall(function()
		cleanVelocity(root)
		root.CFrame = targetCF + Vector3.new(0, 2.5, 0)
		cleanVelocity(root)
	end)
end
local function applyNoclip(active)
	local char = getChar()
	if not char then return end
	if active then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				if savedCollide[part] == nil then
					savedCollide[part] = part.CanCollide
				end
				pcall(function()
					part.CanCollide = false
				end)
			end
		end
	else
		for part, oldVal in pairs(savedCollide) do
			if part and part.Parent then
				pcall(function()
					part.CanCollide = oldVal
				end)
			end
		end
		table.clear(savedCollide)
	end
end

local function stopFly()
	if flyBV then
		pcall(function() flyBV:Destroy() end)
		flyBV = nil
	end
	if flyBG then
		pcall(function() flyBG:Destroy() end)
		flyBG = nil
	end
	local hum = getHum()
	if hum then
		pcall(function() hum.PlatformStand = false end)
	end
end

local function startFly()
	stopFly()
	local root = getRoot()
	local hum = getHum()
	if not root or not hum then return end

	flyBG = Instance.new("BodyGyro")
	flyBG.P = 9e4
	flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
	flyBG.CFrame = root.CFrame
	flyBG.Parent = root

	flyBV = Instance.new("BodyVelocity")
	flyBV.Velocity = Vector3.zero
	flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
	flyBV.Parent = root

	pcall(function()
		hum.PlatformStand = true
	end)
end

local HOUSE_BAN_KEYWORDS = {
	"banned", "banblock", "ban_block", "houseban", "noentry",
	"banzone", "banpart", "kickpart", "lotban", "plotban"
}

local function isHouseBanPart(inst)
	if not inst or not inst:IsA("BasePart") then return false end
	local n = inst.Name:lower()
	local pName = inst.Parent and inst.Parent.Name:lower() or ""
	for _, kw in ipairs(HOUSE_BAN_KEYWORDS) do
		if n:find(kw, 1, true) or pName:find(kw, 1, true) then
			return true
		end
	end
	return false
end

local function applyHouseUnban(active)
	if active then
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if isHouseBanPart(obj) then
				if not disabledHouseParts[obj] then
					disabledHouseParts[obj] = {
						CanCollide = obj.CanCollide,
						CanTouch = obj.CanTouch,
					}
				end
				pcall(function()
					obj.CanCollide = false
					obj.CanTouch = false
				end)
			end
		end
	else
		for part, oldProps in pairs(disabledHouseParts) do
			if part and part.Parent then
				pcall(function()
					part.CanCollide = oldProps.CanCollide
					part.CanTouch = oldProps.CanTouch
				end)
			end
		end
		table.clear(disabledHouseParts)
	end
end

trackConn(Workspace.DescendantAdded:Connect(function(obj)
	if State.HouseUnban and isHouseBanPart(obj) then
		if not disabledHouseParts[obj] then
			disabledHouseParts[obj] = {
				CanCollide = obj.CanCollide,
				CanTouch = obj.CanTouch,
			}
		end
		pcall(function()
			obj.CanCollide = false
			obj.CanTouch = false
		end)
	end
end))

local function copyTargetAvatar(targetPlr)
	if not targetPlr or targetPlr == LocalPlayer then return false end
	local myHum = getHum(getChar())
	local targetHum = getHum(getChar(targetPlr))
	if not myHum then return false end

	local ok = false
	if targetHum then
		ok = pcall(function()
			local desc = targetHum:GetAppliedDescription()
			myHum:ApplyDescription(desc)
		end)
	end
	if not ok then
		ok = pcall(function()
			local desc = Players:GetHumanoidDescriptionFromUserId(targetPlr.UserId)
			myHum:ApplyDescription(desc)
		end)
	end
	return ok
end

local function clearEspFor(plr)
	local e = espCache[plr]
	if e then
		if e.HL then pcall(function() e.HL:Destroy() end) end
		if e.BB then pcall(function() e.BB:Destroy() end) end
		espCache[plr] = nil
	end
end

local function clearAllEsp()
	for plr in pairs(espCache) do
		clearEspFor(plr)
	end
	for _, c in ipairs(espFolder:GetChildren()) do
		pcall(function() c:Destroy() end)
	end
end

local function updateEsp()
	if not State.EspPlayers then
		clearAllEsp()
		return
	end
	local myRoot = getRoot(getChar())
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local char = getChar(plr)
			local head = char and char:FindFirstChild("Head")
			local root = getRoot(char)
			local hum = getHum(char)
			if char and head and root and hum and hum.Health > 0 then
				local entry = espCache[plr]
				if not entry or entry.Adornee ~= char then
					clearEspFor(plr)
					local hl = Instance.new("Highlight")
					hl.Adornee = char
					hl.FillColor = Theme.Accent
					hl.OutlineColor = Theme.AccentSoft
					hl.FillTransparency = 0.6
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.Parent = espFolder

					local bb = Instance.new("BillboardGui")
					bb.Adornee = head
					bb.Size = UDim2.fromOffset(130, 28)
					bb.StudsOffset = Vector3.new(0, 2.3, 0)
					bb.AlwaysOnTop = true
					bb.Parent = espFolder

					local lbl = Instance.new("TextLabel")
					lbl.Size = UDim2.fromScale(1, 1)
					lbl.BackgroundTransparency = 0.35
					lbl.BackgroundColor3 = Theme.Bg
					lbl.TextColor3 = Theme.AccentSoft
					lbl.Font = Enum.Font.GothamBold
					lbl.TextSize = 10
					lbl.Parent = bb
					Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 5)

					entry = { Adornee = char, HL = hl, BB = bb, Lbl = lbl }
					espCache[plr] = entry
				end
				local dist = myRoot and math.floor((root.Position - myRoot.Position).Magnitude) or 0
				entry.Lbl.Text = string.format("%s (%dm)", plr.DisplayName, dist)
			else
				clearEspFor(plr)
			end
		end
	end
end

trackConn(RunService.Heartbeat:Connect(function(dt)
	local char = getChar()
	local root = getRoot(char)
	local hum = getHum(char)

	if hum then
		pcall(function()
			if State.WalkSpeed ~= 16 then
				hum.WalkSpeed = State.WalkSpeed
			end
			if State.JumpPower ~= 50 then
				hum.UseJumpPower = true
				hum.JumpPower = State.JumpPower
			end
			if State.AntiSit and hum.Sit then
				hum.Sit = false
			end
		end)
	end

	if State.VoidProtect and root and root.Position.Y < -95 then
		tpToCFrame(CFrame.new(-6, 8, 8))
	end

	if State.Noclip or State.FlingSpin then
		applyNoclip(true)
	end

	if State.FlingSpin and root and State.SelectedPlayer and State.SelectedPlayer.Parent then
		local tRoot = getRoot(getChar(State.SelectedPlayer))
		local tHum = getHum(getChar(State.SelectedPlayer))
		if tRoot and tHum and tHum.Health > 0 then
			flingAngle = (flingAngle + 28 * dt) % (math.pi * 2)
			local r = State.FlingRadius
			local orbitPos = tRoot.Position + Vector3.new(math.cos(flingAngle) * r, 0, math.sin(flingAngle) * r)
			local tangent = Vector3.new(-math.sin(flingAngle), 0.15, math.cos(flingAngle)).Unit
			pcall(function()
				root.CFrame = CFrame.lookAt(orbitPos, tRoot.Position)
				root.AssemblyLinearVelocity = tangent * State.FlingSpeed
				root.AssemblyAngularVelocity = Vector3.new(State.FlingSpeed * 2, State.FlingSpeed * 2, State.FlingSpeed * 2)
			end)
		end
	end

	if State.Fly and root and flyBV and flyBG then
		local moveDir = Vector3.zero
		local camCF = Camera.CFrame
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir += camCF.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir -= camCF.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir -= camCF.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir += camCF.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir += Vector3.new(0, 1, 0) end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then moveDir -= Vector3.new(0, 1, 0) end

		if moveDir.Magnitude == 0 and hum and hum.MoveDirection.Magnitude > 0 then
			moveDir = hum.MoveDirection
		end

		flyBG.CFrame = camCF
		flyBV.Velocity = (moveDir.Magnitude > 0) and (moveDir.Unit * State.FlySpeed) or Vector3.zero
	end

	updateEsp()
end))

trackConn(UserInputService.JumpRequest:Connect(function()
	if State.InfiniteJump then
		local hum = getHum()
		if hum then
			pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
		end
	end
end))

trackConn(Mouse.Button1Down:Connect(function()
	if not State.CtrlClickTP then return end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
		if Mouse.Hit then
			tpToCFrame(CFrame.new(Mouse.Hit.Position))
		end
	end
end))

trackConn(Players.PlayerRemoving:Connect(clearEspFor))
local parentGui = nil
pcall(function()
	CoreGui.Name = CoreGui.Name
	parentGui = CoreGui
end)
if not parentGui then
	parentGui = LocalPlayer:WaitForChild("PlayerGui")
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = GUI_NAME
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 80
pcall(function()
	screenGui.Parent = parentGui
end)
if not screenGui.Parent then
	screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local function makeDraggable(frame, handle)
	local dragging, dragStart, startPos = false, nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
end

local EXPANDED_SIZE = UDim2.fromOffset(278, 326)
local COLLAPSED_SIZE = UDim2.fromOffset(278, 34)
local isMinimized = false

local mainFrame = Instance.new("Frame")
mainFrame.Size = EXPANDED_SIZE
mainFrame.Position = UDim2.fromOffset(24, 100)
mainFrame.BackgroundColor3 = Theme.Bg
mainFrame.BorderSizePixel = 0
mainFrame.ClipsDescendants = true
mainFrame.Parent = screenGui
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 10)
local mainStroke = Instance.new("UIStroke", mainFrame)
mainStroke.Color = Theme.Accent
mainStroke.Thickness = 1.6

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 34)
header.BackgroundColor3 = Theme.Panel
header.BorderSizePixel = 0
header.Parent = mainFrame
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)
makeDraggable(mainFrame, header)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -68, 1, 0)
titleLbl.Position = UDim2.fromOffset(10, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "BROOKHAVEN MENU"
titleLbl.TextColor3 = Theme.Text
titleLbl.Font = Enum.Font.GothamBlack
titleLbl.TextSize = 10
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = header

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(24, 24)
minBtn.Position = UDim2.new(1, -56, 0.5, -12)
minBtn.BackgroundColor3 = Theme.AccentDark
minBtn.Text = "-"
minBtn.TextColor3 = Theme.Text
minBtn.Font = Enum.Font.GothamBlack
minBtn.TextSize = 15
minBtn.Parent = header
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(24, 24)
closeBtn.Position = UDim2.new(1, -28, 0.5, -12)
closeBtn.BackgroundColor3 = Theme.Danger
closeBtn.Text = "X"
closeBtn.TextColor3 = Theme.Text
closeBtn.Font = Enum.Font.GothamBlack
closeBtn.TextSize = 11
closeBtn.Parent = header
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

local contentArea = Instance.new("Frame")
contentArea.Size = UDim2.new(1, -12, 1, -40)
contentArea.Position = UDim2.fromOffset(6, 36)
contentArea.BackgroundTransparency = 1
contentArea.Parent = mainFrame

minBtn.MouseButton1Click:Connect(function()
	isMinimized = not isMinimized
	contentArea.Visible = not isMinimized
	mainFrame.Size = isMinimized and COLLAPSED_SIZE or EXPANDED_SIZE
	minBtn.Text = isMinimized and "+" or "-"
end)

local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, 0, 0, 24)
tabBar.BackgroundTransparency = 1
tabBar.Parent = contentArea

local pages = {}
local tabBtns = {}

local function makeTab(idx, text)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.238, 0, 1, 0)
	btn.Position = UDim2.new((idx - 1) * 0.254, 0, 0, 0)
	btn.BackgroundColor3 = Theme.Card
	btn.Text = text
	btn.TextColor3 = Theme.Muted
	btn.Font = Enum.Font.GothamBlack
	btn.TextSize = 8
	btn.Parent = tabBar
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

	local page = Instance.new("ScrollingFrame")
	page.Size = UDim2.new(1, 0, 1, -29)
	page.Position = UDim2.fromOffset(0, 29)
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 3
	page.ScrollBarImageColor3 = Theme.Accent
	page.CanvasSize = UDim2.fromOffset(0, 0)
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.Visible = false
	page.Parent = contentArea

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = page

	pages[idx] = page
	tabBtns[idx] = btn

	btn.MouseButton1Click:Connect(function()
		for i, p in ipairs(pages) do
			p.Visible = (i == idx)
			tabBtns[i].BackgroundColor3 = (i == idx) and Theme.AccentDark or Theme.Card
			tabBtns[i].TextColor3 = (i == idx) and Theme.Text or Theme.Muted
		end
	end)

	return page
end

local pGeral = makeTab(1, "GERAL")
local pMapa = makeTab(2, "MAPA")
local pPlayers = makeTab(3, "PLAYERS")
local pCasas = makeTab(4, "CASAS")

pages[1].Visible = true
tabBtns[1].BackgroundColor3 = Theme.AccentDark
tabBtns[1].TextColor3 = Theme.Text

local function addToggle(parent, order, text, initVal, onToggle)
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, -4, 0, 27)
	btn.BackgroundColor3 = Theme.Card
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = parent
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.73, 0, 1, 0)
	lbl.Position = UDim2.fromOffset(8, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = Theme.Text
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 10
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = btn

	local pill = Instance.new("TextLabel")
	pill.Size = UDim2.fromOffset(40, 17)
	pill.Position = UDim2.new(1, -46, 0.5, -8.5)
	pill.Font = Enum.Font.GothamBlack
	pill.TextSize = 9
	pill.Parent = btn
	Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 5)

	local function refresh(v)
		pill.Text = v and "ON" or "OFF"
		pill.BackgroundColor3 = v and Theme.Accent or Theme.Off
		pill.TextColor3 = v and Color3.fromRGB(255, 255, 255) or Theme.Muted
	end

	refresh(initVal)
	btn.MouseButton1Click:Connect(function()
		refresh(onToggle())
	end)
end

local function addInput(parent, order, text, defaultVal, minV, maxV, onApply)
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -4, 0, 27)
	row.BackgroundColor3 = Theme.Card
	row.BorderSizePixel = 0
	row.Parent = parent
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 7)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.68, 0, 1, 0)
	lbl.Position = UDim2.fromOffset(8, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = Theme.Text
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 10
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = row

	local box = Instance.new("TextBox")
	box.Size = UDim2.fromOffset(48, 19)
	box.Position = UDim2.new(1, -54, 0.5, -9.5)
	box.BackgroundColor3 = Theme.AccentDark
	box.TextColor3 = Theme.Text
	box.Font = Enum.Font.GothamBlack
	box.TextSize = 10
	box.Text = tostring(defaultVal)
	box.ClearTextOnFocus = false
	box.Parent = row
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 5)

	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n and n >= minV and n <= maxV then
			onApply(n)
		else
			box.Text = tostring(defaultVal)
		end
	end)
end

local function addButton(parent, order, text, bgCol, onClick)
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, -4, 0, 27)
	btn.BackgroundColor3 = bgCol or Theme.AccentDark
	btn.Text = text
	btn.TextColor3 = Theme.Text
	btn.Font = Enum.Font.GothamBlack
	btn.TextSize = 9
	btn.Parent = parent
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)
	btn.MouseButton1Click:Connect(onClick)
	return btn
end

addToggle(pGeral, 1, "Fly (Voar)", State.Fly, function()
	State.Fly = not State.Fly
	if State.Fly then startFly() else stopFly() end
	return State.Fly
end)

addToggle(pGeral, 2, "Noclip", State.Noclip, function()
	State.Noclip = not State.Noclip
	applyNoclip(State.Noclip)
	return State.Noclip
end)

addToggle(pGeral, 3, "Infinite Jump", State.InfiniteJump, function()
	State.InfiniteJump = not State.InfiniteJump
	return State.InfiniteJump
end)

addToggle(pGeral, 4, "Anti-Sit", State.AntiSit, function()
	State.AntiSit = not State.AntiSit
	return State.AntiSit
end)

addToggle(pGeral, 5, "Anti-AFK", State.AntiAfk, function()
	State.AntiAfk = not State.AntiAfk
	if State.AntiAfk and not antiAfkThread then
		antiAfkThread = task.spawn(function()
			while State.AntiAfk do
				task.wait(60)
				pcall(function()
					local vu = game:GetService("VirtualUser")
					vu:CaptureController()
					vu:ClickButton1(Vector2.zero)
				end)
			end
			antiAfkThread = nil
		end)
	end
	return State.AntiAfk
end)

addInput(pGeral, 6, "WalkSpeed (16-120)", State.WalkSpeed, 16, 120, function(v)
	State.WalkSpeed = v
	local hum = getHum()
	if hum then hum.WalkSpeed = v end
end)

addInput(pGeral, 7, "JumpPower (50-200)", State.JumpPower, 50, 200, function(v)
	State.JumpPower = v
	local hum = getHum()
	if hum then
		hum.UseJumpPower = true
		hum.JumpPower = v
	end
end)

addInput(pGeral, 8, "Fly Speed (20-200)", State.FlySpeed, 20, 200, function(v)
	State.FlySpeed = v
end)

addToggle(pMapa, 1, "Ctrl + Click TP", State.CtrlClickTP, function()
	State.CtrlClickTP = not State.CtrlClickTP
	return State.CtrlClickTP
end)

addToggle(pMapa, 2, "Void Protection", State.VoidProtect, function()
	State.VoidProtect = not State.VoidProtect
	return State.VoidProtect
end)

addButton(pMapa, 3, "MARCAR POSICAO ATUAL", Theme.AccentDark, function()
	local root = getRoot()
	if root then
		State.SavedCFrame = root.CFrame
	end
end)

addButton(pMapa, 4, "IR PARA POSICAO MARCADA", Theme.Card, function()
	if State.SavedCFrame then
		tpToCFrame(State.SavedCFrame)
	end
end)

for i, loc in ipairs(LOCATIONS) do
	addButton(pMapa, 4 + i, "TP: " .. loc.Name, Theme.Card, function()
		tpToCFrame(loc.CFrame)
	end)
end

addToggle(pPlayers, 1, "ESP Jogadores", State.EspPlayers, function()
	State.EspPlayers = not State.EspPlayers
	if not State.EspPlayers then clearAllEsp() end
	return State.EspPlayers
end)

addToggle(pPlayers, 2, "Fling Giro (2 Studs)", State.FlingSpin, function()
	State.FlingSpin = not State.FlingSpin
	if not State.FlingSpin then
		resetCharImpact(getChar())
		if not State.Noclip then
			applyNoclip(false)
		end
	end
	return State.FlingSpin
end)

local selBanner = Instance.new("TextLabel")
selBanner.LayoutOrder = 3
selBanner.Size = UDim2.new(1, -4, 0, 22)
selBanner.BackgroundColor3 = Theme.Panel
selBanner.Text = "Alvo: Nenhum"
selBanner.TextColor3 = Theme.AccentSoft
selBanner.Font = Enum.Font.GothamBold
selBanner.TextSize = 9
selBanner.TextTruncate = Enum.TextTruncate.AtEnd
selBanner.Parent = pPlayers
Instance.new("UICorner", selBanner).CornerRadius = UDim.new(0, 6)

addButton(pPlayers, 4, "TP ATE O JOGADOR", Theme.AccentDark, function()
	local target = State.SelectedPlayer
	if target and target.Character then
		local tRoot = getRoot(target.Character)
		if tRoot then tpToCFrame(tRoot.CFrame * CFrame.new(0, 0, 3)) end
	end
end)

local copyBtn
copyBtn = addButton(pPlayers, 5, "COPIAR AVATAR DO ALVO", Theme.AccentDark, function()
	if State.SelectedPlayer then
		local ok = copyTargetAvatar(State.SelectedPlayer)
		copyBtn.Text = ok and "AVATAR COPIADO!" or "FALHA AO COPIAR"
		task.delay(1.5, function()
			if copyBtn then copyBtn.Text = "COPIAR AVATAR DO ALVO" end
		end)
	end
end)

local specBtn
specBtn = addButton(pPlayers, 6, "SPECTATE: OFF", Theme.Off, function()
	specActive = not specActive
	specBtn.Text = specActive and "SPECTATE: ON" or "SPECTATE: OFF"
	specBtn.BackgroundColor3 = specActive and Theme.Accent or Theme.Off
	if specActive and State.SelectedPlayer and State.SelectedPlayer.Character then
		local hum = getHum(State.SelectedPlayer.Character)
		if hum then Camera.CameraSubject = hum end
	else
		local myHum = getHum()
		if myHum then Camera.CameraSubject = myHum end
	end
end)

local plrBox = Instance.new("Frame")
plrBox.LayoutOrder = 7
plrBox.Size = UDim2.new(1, -4, 0, 105)
plrBox.BackgroundColor3 = Theme.Panel
plrBox.BorderSizePixel = 0
plrBox.Parent = pPlayers
Instance.new("UICorner", plrBox).CornerRadius = UDim.new(0, 7)

local plrScroll = Instance.new("ScrollingFrame")
plrScroll.Size = UDim2.new(1, -4, 1, -4)
plrScroll.Position = UDim2.fromOffset(2, 2)
plrScroll.BackgroundTransparency = 1
plrScroll.BorderSizePixel = 0
plrScroll.ScrollBarThickness = 2
plrScroll.CanvasSize = UDim2.fromOffset(0, 0)
plrScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
plrScroll.Parent = plrBox

local plrLayout = Instance.new("UIListLayout")
plrLayout.Padding = UDim.new(0, 3)
plrLayout.SortOrder = Enum.SortOrder.LayoutOrder
plrLayout.Parent = plrScroll

local function refreshPlayersList()
	playerList = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			table.insert(playerList, plr)
		end
	end
	if #playerList == 0 then
		State.SelectedPlayer = nil
	elseif not State.SelectedPlayer or not State.SelectedPlayer.Parent then
		State.SelectedPlayer = playerList[1]
	end

	for _, c in ipairs(plrScroll:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end

	if State.SelectedPlayer then
		selBanner.Text = "Alvo: " .. State.SelectedPlayer.DisplayName .. " (@" .. State.SelectedPlayer.Name .. ")"
	else
		selBanner.Text = "Alvo: Nenhum"
	end

	for idx, plr in ipairs(playerList) do
		local item = Instance.new("TextButton")
		item.LayoutOrder = idx
		item.Size = UDim2.new(1, -2, 0, 21)
		item.BackgroundColor3 = (plr == State.SelectedPlayer) and Theme.Accent or Theme.Card
		item.Text = plr.DisplayName .. " (@" .. plr.Name .. ")"
		item.TextColor3 = Theme.Text
		item.Font = Enum.Font.GothamBold
		item.TextSize = 9
		item.TextTruncate = Enum.TextTruncate.AtEnd
		item.Parent = plrScroll
		Instance.new("UICorner", item).CornerRadius = UDim.new(0, 5)

		item.MouseButton1Click:Connect(function()
			State.SelectedPlayer = plr
			refreshPlayersList()
			if specActive and plr.Character then
				local hum = getHum(plr.Character)
				if hum then Camera.CameraSubject = hum end
			end
		end)
	end
end

refreshPlayersList()
trackConn(Players.PlayerAdded:Connect(function() task.wait(0.1) refreshPlayersList() end))
trackConn(Players.PlayerRemoving:Connect(refreshPlayersList))

addToggle(pCasas, 1, "Desbanir Casas (Auto)", State.HouseUnban, function()
	State.HouseUnban = not State.HouseUnban
	applyHouseUnban(State.HouseUnban)
	return State.HouseUnban
end)

addButton(pCasas, 2, "LIMPAR BARREIRAS AGORA (1 CLIQUE)", Theme.AccentDark, function()
	applyHouseUnban(true)
end)

local houseNote = Instance.new("TextLabel")
houseNote.LayoutOrder = 3
houseNote.Size = UDim2.new(1, -4, 0, 62)
houseNote.BackgroundColor3 = Theme.Panel
houseNote.TextWrapped = true
houseNote.Text = "Remove colisao e toque das barreiras locais de banimento das casas (BannedBlock / NoEntry) para voce atravessar portas e lotes."
houseNote.TextColor3 = Theme.Muted
houseNote.Font = Enum.Font.Gotham
houseNote.TextSize = 9
houseNote.Parent = pCasas
Instance.new("UICorner", houseNote).CornerRadius = UDim.new(0, 7)

closeBtn.MouseButton1Click:Connect(function()
	State.Noclip = false
	State.Fly = false
	State.InfiniteJump = false
	State.AntiSit = false
	State.CtrlClickTP = false
	State.HouseUnban = false
	State.EspPlayers = false
	State.AntiAfk = false
	State.FlingSpin = false
	specActive = false

	if antiAfkThread then
		task.cancel(antiAfkThread)
		antiAfkThread = nil
	end

	stopFly()
	resetCharImpact(getChar())
	applyNoclip(false)
	applyHouseUnban(false)
	clearAllEsp()

	local myHum = getHum()
	if myHum then
		pcall(function()
			Camera.CameraSubject = myHum
			myHum.WalkSpeed = 16
			myHum.UseJumpPower = true
			myHum.JumpPower = 50
		end)
	end

	for _, c in ipairs(connections) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(connections)

	pcall(function() espFolder:Destroy() end)
	pcall(function() screenGui:Destroy() end)
end)
