-- Hyper Realistic Ragdoll
-- Clean Matte Dark UI (Mobile + PC Supported, 4-Corner Resizable, No Hub Branding)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Cleanup existing UI if re-executed
local UI_NAME = "HyperRealisticRagdoll_UI"
pcall(function()
    local old = (gethui and gethui():FindFirstChild(UI_NAME)) or PlayerGui:FindFirstChild(UI_NAME) or game:GetService("CoreGui"):FindFirstChild(UI_NAME)
    if old then old:Destroy() end
end)

-- State Table
local State = {
    AutoKOFarm = false,
    SuperPush = false,
    AntiRagdollGod = false,
    ESP = false,
    FlyEnabled = false,
    InfJump = false,
    WalkSpeedEnabled = false,
    WalkSpeedValue = 50,
}

-- Helpers
local function getHRP()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

-- Dynamic Remote Finder & Invoker
local RemoteCache = {}
local function findRemotes(keywords)
    local key = table.concat(keywords, "|")
    if RemoteCache[key] then return RemoteCache[key] end
    local found = {}
    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local lower = obj.Name:lower()
            for _, kw in ipairs(keywords) do
                if lower:find(kw, 1, true) then
                    table.insert(found, obj)
                    break
                end
            end
        end
    end
    RemoteCache[key] = found
    return found
end

local function fireRemotes(keywords, ...)
    local args = { ... }
    for _, rem in ipairs(findRemotes(keywords)) do
        pcall(function()
            if rem:IsA("RemoteEvent") then
                rem:FireServer(table.unpack(args))
            elseif rem:IsA("RemoteFunction") then
                rem:InvokeServer(table.unpack(args))
            end
        end)
    end
end

-- Helper: Get all NPC Dummies in Workspace
local function getDummies()
    local list = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Humanoid") and obj.Health > 0 and obj.Parent and obj.Parent:IsA("Model") then
            local model = obj.Parent
            if not Players:GetPlayerFromCharacter(model) then
                local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso") or model:FindFirstChildWhichIsA("BasePart")
                if root then
                    table.insert(list, { Model = model, Humanoid = obj, Root = root })
                end
            end
        end
    end
    return list
end

-- Helper: Equip best available Tool
local function equipBestTool()
    local char = LocalPlayer.Character
    if not char then return nil end
    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") then return t end
    end
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if bp then
        local tool = bp:FindFirstChildOfClass("Tool")
        if tool then
            local hum = getHumanoid()
            if hum then hum:EquipTool(tool) end
            return tool
        end
    end
    return nil
end

-- ==================== GUI CREATION (UI 1 MATTE DARK, NO HUB NAME, MOBILE + 4-CORNER RESIZE) ====================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = UI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.IgnoreGuiInset = true

local guiParent = (gethui and gethui()) or pcall(function() return game:GetService("CoreGui") end) and game:GetService("CoreGui") or PlayerGui
pcall(function() ScreenGui.Parent = guiParent end)
if not ScreenGui.Parent then ScreenGui.Parent = PlayerGui end

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 245, 0, 230)
MainFrame.Position = UDim2.new(0.5, -122, 0.5, -115)
MainFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 17)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(35, 35, 42)
MainStroke.Thickness = 1
MainStroke.Parent = MainFrame

-- Mobile Auto-Scale
local UIScale = Instance.new("UIScale")
UIScale.Parent = MainFrame

local function updateResponsiveScale()
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local vp = cam.ViewportSize
    local scaleX = (vp.X * 0.92) / 245
    local scaleY = (vp.Y * 0.85) / 230
    UIScale.Scale = math.max(0.7, math.min(1, scaleX, scaleY))
end
updateResponsiveScale()
if Workspace.CurrentCamera then
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
end

-- Header (Game Name ONLY)
local Header = Instance.new("Frame")
Header.Name = "Header"
Header.Size = UDim2.new(1, 0, 0, 36)
Header.BackgroundTransparency = 1
Header.Active = true
Header.Parent = MainFrame

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -44, 1, 0)
TitleLabel.Position = UDim2.new(0, 12, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "HYPER REALISTIC RAGDOLL"
TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 11
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.TextTruncate = Enum.TextTruncate.AtEnd
TitleLabel.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 26, 0, 26)
CloseBtn.Position = UDim2.new(1, -32, 0.5, -13)
CloseBtn.BackgroundTransparency = 1
CloseBtn.Text = "x"
CloseBtn.TextColor3 = Color3.fromRGB(170, 170, 185)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 15
CloseBtn.Parent = Header

local Divider = Instance.new("Frame")
Divider.Size = UDim2.new(1, -20, 0, 1)
Divider.Position = UDim2.new(0, 10, 0, 36)
Divider.BackgroundColor3 = Color3.fromRGB(35, 35, 42)
Divider.BorderSizePixel = 0
Divider.Parent = MainFrame

-- Floating Reopen Pill
local ReopenBtn = Instance.new("TextButton")
ReopenBtn.Size = UDim2.new(0, 96, 0, 30)
ReopenBtn.Position = UDim2.new(0, 14, 0, 60)
ReopenBtn.BackgroundColor3 = Color3.fromRGB(15, 15, 17)
ReopenBtn.Text = "OPEN MENU"
ReopenBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ReopenBtn.Font = Enum.Font.GothamBold
ReopenBtn.TextSize = 11
ReopenBtn.Visible = false
ReopenBtn.Active = true
ReopenBtn.Parent = ScreenGui

local ReopenCorner = Instance.new("UICorner")
ReopenCorner.CornerRadius = UDim.new(0, 8)
ReopenCorner.Parent = ReopenBtn

local ReopenStroke = Instance.new("UIStroke")
ReopenStroke.Color = Color3.fromRGB(45, 45, 55)
ReopenStroke.Thickness = 1
ReopenStroke.Parent = ReopenBtn

CloseBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = false
    ReopenBtn.Visible = true
end)

ReopenBtn.MouseButton1Click:Connect(function()
    MainFrame.Visible = true
    ReopenBtn.Visible = false
end)

-- Universal Touch + Mouse Dragging
local function makeDraggable(dragHandle, targetFrame)
    local dragging = false
    local dragInput, dragStart, startPos

    dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = targetFrame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    dragHandle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            targetFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

makeDraggable(Header, MainFrame)
makeDraggable(ReopenBtn, ReopenBtn)

-- 4-Corner Drag-to-Resize
local MIN_W, MIN_H = 190, 150
local MAX_W, MAX_H = 450, 450

local function addCornerResizer(name, pos, anchor, dirX, dirY, showGrip)
    local handle = Instance.new("TextButton")
    handle.Name = name
    handle.Size = UDim2.new(0, 20, 0, 20)
    handle.Position = pos
    handle.AnchorPoint = anchor
    handle.BackgroundTransparency = 1
    handle.Text = showGrip and "◢" or ""
    handle.TextColor3 = Color3.fromRGB(90, 90, 105)
    handle.Font = Enum.Font.GothamBold
    handle.TextSize = 11
    handle.ZIndex = 10
    handle.Active = true
    handle.Parent = MainFrame

    local resizing = false
    local resizeInput, startTouchPos, startSize, startPos

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            resizing = true
            startTouchPos = input.Position
            startSize = MainFrame.Size
            startPos = MainFrame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    resizing = false
                end
            end)
        end
    end)

    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            resizeInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if input == resizeInput and resizing then
            local sc = UIScale.Scale > 0 and UIScale.Scale or 1
            local delta = (input.Position - startTouchPos) / sc

            local newW = math.clamp(startSize.X.Offset + (delta.X * dirX), MIN_W, MAX_W)
            local newH = math.clamp(startSize.Y.Offset + (delta.Y * dirY), MIN_H, MAX_H)

            local posOffX = startPos.X.Offset
            local posOffY = startPos.Y.Offset
            if dirX < 0 then posOffX = startPos.X.Offset + (startSize.X.Offset - newW) end
            if dirY < 0 then posOffY = startPos.Y.Offset + (startSize.Y.Offset - newH) end

            MainFrame.Size = UDim2.new(0, newW, 0, newH)
            MainFrame.Position = UDim2.new(startPos.X.Scale, posOffX, startPos.Y.Scale, posOffY)
        end
    end)
end

addCornerResizer("ResizeBR", UDim2.new(1, 0, 1, 0), Vector2.new(1, 1), 1, 1, true)
addCornerResizer("ResizeBL", UDim2.new(0, 0, 1, 0), Vector2.new(0, 1), -1, 1, false)
addCornerResizer("ResizeTR", UDim2.new(1, 0, 0, 0), Vector2.new(1, 0), 1, -1, false)
addCornerResizer("ResizeTL", UDim2.new(0, 0, 0, 0), Vector2.new(0, 0), -1, -1, false)

-- Scrollable Content
local ScrollFrame = Instance.new("ScrollingFrame")
ScrollFrame.Size = UDim2.new(1, -16, 1, -46)
ScrollFrame.Position = UDim2.new(0, 8, 0, 42)
ScrollFrame.BackgroundTransparency = 1
ScrollFrame.BorderSizePixel = 0
ScrollFrame.ScrollBarThickness = 3
ScrollFrame.ScrollBarImageColor3 = Color3.fromRGB(60, 60, 72)
ScrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ScrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
ScrollFrame.Parent = MainFrame

local ListLayout = Instance.new("UIListLayout")
ListLayout.Padding = UDim.new(0, 6)
ListLayout.SortOrder = Enum.SortOrder.LayoutOrder
ListLayout.Parent = ScrollFrame

local ListPad = Instance.new("UIPadding")
ListPad.PaddingLeft = UDim.new(0, 4)
ListPad.PaddingRight = UDim.new(0, 4)
ListPad.PaddingTop = UDim.new(0, 2)
ListPad.PaddingBottom = UDim.new(0, 6)
ListPad.Parent = ScrollFrame

-- UI Builder Helpers
local function addActionButton(text, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 28)
    btn.BackgroundColor3 = Color3.fromRGB(27, 27, 32)
    btn.Text = text
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 12
    btn.TextTruncate = Enum.TextTruncate.AtEnd
    btn.AutoButtonColor = false
    btn.Parent = ScrollFrame

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = btn

    local s = Instance.new("UIStroke")
    s.Color = Color3.fromRGB(45, 45, 55)
    s.Thickness = 1
    s.Parent = btn

    btn.MouseButton1Click:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.1), { BackgroundColor3 = Color3.fromRGB(45, 45, 55) }):Play()
        task.delay(0.12, function()
            TweenService:Create(btn, TweenInfo.new(0.15), { BackgroundColor3 = Color3.fromRGB(27, 27, 32) }):Play()
        end)
        pcall(callback)
    end)
    return btn
end

local function addToggleRow(labelText, defaultVal, callback)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 26)
    row.BackgroundTransparency = 1
    row.Parent = ScrollFrame

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -30, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = labelText
    lbl.TextColor3 = Color3.fromRGB(240, 240, 245)
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Parent = row

    local box = Instance.new("TextButton")
    box.Size = UDim2.new(0, 20, 0, 20)
    box.Position = UDim2.new(1, -20, 0.5, -10)
    box.BackgroundColor3 = Color3.fromRGB(27, 27, 32)
    box.Text = ""
    box.AutoButtonColor = false
    box.Parent = row

    local bc = Instance.new("UICorner")
    bc.CornerRadius = UDim.new(0, 5)
    bc.Parent = box

    local bs = Instance.new("UIStroke")
    bs.Color = Color3.fromRGB(45, 45, 55)
    bs.Thickness = 1
    bs.Parent = box

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(0, 12, 0, 12)
    fill.Position = UDim2.new(0.5, -6, 0.5, -6)
    fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    fill.Visible = defaultVal
    fill.Parent = box

    local fc = Instance.new("UICorner")
    fc.CornerRadius = UDim.new(0, 3)
    fc.Parent = fill

    local active = defaultVal
    box.MouseButton1Click:Connect(function()
        active = not active
        fill.Visible = active
        pcall(callback, active)
    end)
end

-- ==================== BUILD CONTROLS ====================
-- 1. Unlock All Weapons / Tools
addActionButton("Unlock All Weapons / Tools", function()
    fireRemotes({ "unlock", "tool", "weapon", "give", "equip", "item" })
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if not bp then return end
    local owned = {}
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") then owned[t.Name] = true end
    end
    if LocalPlayer.Character then
        for _, t in ipairs(LocalPlayer.Character:GetChildren()) do
            if t:IsA("Tool") then owned[t.Name] = true end
        end
    end
    for _, container in ipairs({ ReplicatedStorage, Lighting, Workspace }) do
        for _, obj in ipairs(container:GetDescendants()) do
            if obj:IsA("Tool") and not owned[obj.Name] then
                local clone = obj:Clone()
                clone.Parent = bp
                owned[obj.Name] = true
            end
        end
    end
end)

-- 2. Main Toggles
addToggleRow("Auto KO Farm", false, function(v) State.AutoKOFarm = v end)
addToggleRow("Super Push / Push Aura", false, function(v) State.SuperPush = v end)
addToggleRow("Anti-Ragdoll / God Mode", false, function(v) State.AntiRagdollGod = v end)

addToggleRow("Dummy / Player ESP", false, function(v)
    State.ESP = v
    if not v then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj.Name == "HRR_ESP" then obj:Destroy() end
        end
    end
end)

-- Fly Mode State & Helper
local flyBV, flyBG
local function stopFly()
    if flyBV then flyBV:Destroy() flyBV = nil end
    if flyBG then flyBG:Destroy() flyBG = nil end
    local hum = getHumanoid()
    if hum then hum.PlatformStand = false end
end

local function startFly()
    stopFly()
    local hrp = getHRP()
    local hum = getHumanoid()
    if not hrp or not hum then return end
    hum.PlatformStand = true

    flyBV = Instance.new("BodyVelocity")
    flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    flyBV.Velocity = Vector3.zero
    flyBV.Parent = hrp

    flyBG = Instance.new("BodyGyro")
    flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
    flyBG.P = 9e4
    flyBG.CFrame = hrp.CFrame
    flyBG.Parent = hrp
end

addToggleRow("Fly Mode", false, function(v)
    State.FlyEnabled = v
    if v then startFly() else stopFly() end
end)

addToggleRow("Infinite Jump", false, function(v) State.InfJump = v end)

-- 3. WalkSpeed Row
do
    local wsRow = Instance.new("Frame")
    wsRow.Size = UDim2.new(1, 0, 0, 28)
    wsRow.BackgroundTransparency = 1
    wsRow.Parent = ScrollFrame

    local wsLbl = Instance.new("TextLabel")
    wsLbl.Size = UDim2.new(1, -135, 1, 0)
    wsLbl.BackgroundTransparency = 1
    wsLbl.Text = "WalkSpeed"
    wsLbl.TextColor3 = Color3.fromRGB(240, 240, 245)
    wsLbl.Font = Enum.Font.Gotham
    wsLbl.TextSize = 13
    wsLbl.TextXAlignment = Enum.TextXAlignment.Left
    wsLbl.TextTruncate = Enum.TextTruncate.AtEnd
    wsLbl.Parent = wsRow

    local pill = Instance.new("Frame")
    pill.Size = UDim2.new(0, 105, 0, 24)
    pill.Position = UDim2.new(1, -130, 0.5, -12)
    pill.BackgroundColor3 = Color3.fromRGB(27, 27, 32)
    pill.Parent = wsRow

    local pc = Instance.new("UICorner")
    pc.CornerRadius = UDim.new(0, 6)
    pc.Parent = pill

    local ps = Instance.new("UIStroke")
    ps.Color = Color3.fromRGB(45, 45, 55)
    ps.Thickness = 1
    ps.Parent = pill

    local minusBtn = Instance.new("TextButton")
    minusBtn.Size = UDim2.new(0, 28, 1, 0)
    minusBtn.BackgroundTransparency = 1
    minusBtn.Text = "-"
    minusBtn.TextColor3 = Color3.fromRGB(220, 220, 230)
    minusBtn.Font = Enum.Font.GothamBold
    minusBtn.TextSize = 14
    minusBtn.Parent = pill

    local valLbl = Instance.new("TextLabel")
    valLbl.Size = UDim2.new(1, -56, 1, 0)
    valLbl.Position = UDim2.new(0, 28, 0, 0)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(State.WalkSpeedValue)
    valLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
    valLbl.Font = Enum.Font.GothamBold
    valLbl.TextSize = 12
    valLbl.Parent = pill

    local plusBtn = Instance.new("TextButton")
    plusBtn.Size = UDim2.new(0, 28, 1, 0)
    plusBtn.Position = UDim2.new(1, -28, 0, 0)
    plusBtn.BackgroundTransparency = 1
    plusBtn.Text = "+"
    plusBtn.TextColor3 = Color3.fromRGB(220, 220, 230)
    plusBtn.Font = Enum.Font.GothamBold
    plusBtn.TextSize = 14
    plusBtn.Parent = pill

    minusBtn.MouseButton1Click:Connect(function()
        State.WalkSpeedValue = math.max(16, State.WalkSpeedValue - 5)
        valLbl.Text = tostring(State.WalkSpeedValue)
    end)

    plusBtn.MouseButton1Click:Connect(function()
        State.WalkSpeedValue = math.min(300, State.WalkSpeedValue + 5)
        valLbl.Text = tostring(State.WalkSpeedValue)
    end)

    local wsBox = Instance.new("TextButton")
    wsBox.Size = UDim2.new(0, 20, 0, 20)
    wsBox.Position = UDim2.new(1, -20, 0.5, -10)
    wsBox.BackgroundColor3 = Color3.fromRGB(27, 27, 32)
    wsBox.Text = ""
    wsBox.AutoButtonColor = false
    wsBox.Parent = wsRow

    local wbc = Instance.new("UICorner")
    wbc.CornerRadius = UDim.new(0, 5)
    wbc.Parent = wsBox

    local wbs = Instance.new("UIStroke")
    wbs.Color = Color3.fromRGB(45, 45, 55)
    wbs.Thickness = 1
    wbs.Parent = wsBox

    local wsFill = Instance.new("Frame")
    wsFill.Size = UDim2.new(0, 12, 0, 12)
    wsFill.Position = UDim2.new(0.5, -6, 0.5, -6)
    wsFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    wsFill.Visible = false
    wsFill.Parent = wsBox

    local wfc = Instance.new("UICorner")
    wfc.CornerRadius = UDim.new(0, 3)
    wfc.Parent = wsFill

    wsBox.MouseButton1Click:Connect(function()
        State.WalkSpeedEnabled = not State.WalkSpeedEnabled
        wsFill.Visible = State.WalkSpeedEnabled
        if not State.WalkSpeedEnabled then
            local hum = getHumanoid()
            if hum then hum.WalkSpeed = 16 end
        end
    end)
end

-- ==================== AUTOMATION ENGINES ====================
-- Infinite Jump
UserInputService.JumpRequest:Connect(function()
    if State.InfJump then
        local hum = getHumanoid()
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

-- WalkSpeed, Anti-Ragdoll/God Mode, & Fly Loop
RunService.Heartbeat:Connect(function()
    local hum = getHumanoid()
    local hrp = getHRP()

    if State.WalkSpeedEnabled and hum and hum.WalkSpeed ~= State.WalkSpeedValue then
        hum.WalkSpeed = State.WalkSpeedValue
    end

    if State.AntiRagdollGod and hum and LocalPlayer.Character then
        pcall(function()
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
            hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
            if hum.PlatformStand and not State.FlyEnabled then
                hum.PlatformStand = false
            end
            if hum.Health < hum.MaxHealth then
                hum.Health = hum.MaxHealth
            end
            for _, d in ipairs(LocalPlayer.Character:GetDescendants()) do
                if (d:IsA("BoolValue") and d.Name:lower():find("ragdoll")) then
                    d.Value = false
                end
            end
        end)
    end

    if State.FlyEnabled and hrp and hum then
        local cam = Workspace.CurrentCamera
        if cam then
            if not flyBV or not flyBG or flyBV.Parent ~= hrp then
                startFly()
            end
            local speed = State.WalkSpeedEnabled and State.WalkSpeedValue or 60
            local moveDir = hum.MoveDirection
            local flyVec = Vector3.zero
            if moveDir.Magnitude > 0.05 then
                local camCF = cam.CFrame
                local flatForward = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
                local flatRight = Vector3.new(camCF.RightVector.X, 0, camCF.RightVector.Z)
                local fwdAmt = flatForward.Magnitude > 0 and moveDir:Dot(flatForward.Unit) or 0
                local rightAmt = flatRight.Magnitude > 0 and moveDir:Dot(flatRight.Unit) or 0
                flyVec = (camCF.LookVector * fwdAmt + camCF.RightVector * rightAmt)
                if flyVec.Magnitude > 0 then flyVec = flyVec.Unit * speed end
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                flyVec = flyVec + Vector3.new(0, speed * 0.7, 0)
            elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
                flyVec = flyVec - Vector3.new(0, speed * 0.7, 0)
            end
            if flyBV then flyBV.Velocity = flyVec end
            if flyBG then flyBG.CFrame = cam.CFrame end
        end
    end
end)

LocalPlayer.CharacterAdded:Connect(function()
    if State.FlyEnabled then
        task.wait(0.5)
        if State.FlyEnabled then startFly() end
    end
end)

-- Auto KO Farm Loop
task.spawn(function()
    while task.wait(0.2) do
        if State.AutoKOFarm then
            pcall(function()
                local hrp = getHRP()
                if not hrp then return end
                local tool = equipBestTool()
                local dummies = getDummies()
                for _, target in ipairs(dummies) do
                    if not State.AutoKOFarm then break end
                    if target.Model and target.Model.Parent and target.Humanoid.Health > 0 then
                        local tCF = target.Root.CFrame
                        hrp.CFrame = tCF * CFrame.new(0, 0, 3.5)
                        for _ = 1, 3 do
                            if not State.AutoKOFarm or target.Humanoid.Health <= 0 then break end
                            if tool then tool:Activate() end
                            fireRemotes({ "hit", "damage", "ko", "attack", "punch", "melee", "ragdoll" }, target.Model, target.Humanoid, target.Root)
                            VirtualUser:Button1Down(Vector2.new(0, 0))
                            task.wait(0.05)
                            VirtualUser:Button1Up(Vector2.new(0, 0))
                            task.wait(0.08)
                        end
                    end
                end
            end)
        end
    end
end)

-- Super Push / Push Aura Loop (Physics Impulse + Remotes)
task.spawn(function()
    while task.wait(0.15) do
        if State.SuperPush then
            pcall(function()
                local hrp = getHRP()
                if not hrp then return end
                for _, target in ipairs(getDummies()) do
                    local dist = (target.Root.Position - hrp.Position).Magnitude
                    if dist <= 25 then
                        local dir = (target.Root.Position - hrp.Position).Unit
                        local pushVel = dir * 160 + Vector3.new(0, 75, 0)
                        for _, part in ipairs(target.Model:GetDescendants()) do
                            if part:IsA("BasePart") and not part.Anchored then
                                part.AssemblyLinearVelocity = pushVel
                            end
                        end
                        fireRemotes({ "push", "ragdoll", "fling", "knockback" }, target.Model, pushVel)
                    end
                end
            end)
        end
    end
end)

-- Dummy / Player ESP Loop
task.spawn(function()
    while task.wait(1.2) do
        if State.ESP then
            pcall(function()
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("Humanoid") and obj.Parent and obj.Parent:IsA("Model") then
                        local model = obj.Parent
                        if model ~= LocalPlayer.Character and not model:FindFirstChild("HRR_ESP") then
                            local isPlayer = Players:GetPlayerFromCharacter(model) ~= nil
                            local hl = Instance.new("Highlight")
                            hl.Name = "HRR_ESP"
                            hl.FillColor = isPlayer and Color3.fromRGB(0, 220, 255) or Color3.fromRGB(255, 140, 0)
                            hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                            hl.FillTransparency = 0.45
                            hl.Parent = model
                        end
                    end
                end
            end)
        end
    end
end)
