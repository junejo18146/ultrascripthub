-- Chop a Tree and Grow an Egg
-- Clean Matte Dark UI (Mobile + PC Supported, 4-Corner Resizable, No Hub Branding)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Cleanup existing UI if re-executed
local UI_NAME = "ChopATreeGrowEgg_UI"
pcall(function()
    local old = (gethui and gethui():FindFirstChild(UI_NAME)) or PlayerGui:FindFirstChild(UI_NAME) or game:GetService("CoreGui"):FindFirstChild(UI_NAME)
    if old then old:Destroy() end
end)

-- State Table
local State = {
    AutoChopAll = false,
    AutoFruit = false,
    AutoHatch = false,
    AutoTrain = false,
    AutoUpgrade = false,
    AutoBuyAxe = false,
    HammerPower = false,
    FruitESP = false,
    InfJump = false,
    WalkSpeedEnabled = false,
    WalkSpeedValue = 50,
}

-- Helper: Character & Root
local function getChar()
    return LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
end

local function getHRP()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

-- Helper: Safe Teleport
local function tpTo(cf)
    local hrp = getHRP()
    if hrp and cf then
        hrp.CFrame = cf + Vector3.new(0, 4, 0)
    end
end

-- Helper: Find Remotes dynamically by keyword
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

-- Helper: Trigger ProximityPrompt safely
local function firePrompt(prompt)
    if not prompt or not prompt:IsA("ProximityPrompt") then return end
    pcall(function()
        if fireproximityprompt then
            fireproximityprompt(prompt)
        else
            prompt:InputHoldBegin()
            task.wait(0.05)
            prompt:InputHoldEnd()
        end
    end)
end

-- Helper: Deep Base / Plot / Pedestal Finder
local function isOwnedByMe(obj)
    -- Check Attributes
    for _, attrName in ipairs({ "Owner", "OwnerId", "UserId", "Player", "PlayerId" }) do
        local v = obj:GetAttribute(attrName)
        if v == LocalPlayer.Name or v == LocalPlayer.DisplayName or v == LocalPlayer.UserId or v == tostring(LocalPlayer.UserId) then
            return true
        end
    end
    -- Check Child ValueBases
    for _, child in ipairs(obj:GetChildren()) do
        if child:IsA("ObjectValue") and child.Value == LocalPlayer then
            return true
        elseif (child:IsA("StringValue") or child:IsA("IntValue") or child:IsA("NumberValue")) then
            local cn = child.Name:lower()
            if cn:find("owner") or cn:find("player") or cn:find("user") then
                if child.Value == LocalPlayer.Name or child.Value == LocalPlayer.DisplayName or child.Value == LocalPlayer.UserId or child.Value == tostring(LocalPlayer.UserId) then
                    return true
                end
            end
        end
    end
    return false
end

local function findBaseObject()
    -- 1. Check Player attribute/ObjectValue directly
    for _, attrName in ipairs({ "Plot", "Base", "Tycoon", "Island" }) do
        local v = LocalPlayer:GetAttribute(attrName)
        if typeof(v) == "Instance" then return v end
    end
    for _, child in ipairs(LocalPlayer:GetChildren()) do
        if child:IsA("ObjectValue") and child.Value and (child.Name:lower():find("plot") or child.Name:lower():find("base")) then
            return child.Value
        end
    end
    -- 2. Deep scan Workspace for owned plot/base/egg/pedestal
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if (obj:IsA("Model") or obj:IsA("Folder") or obj:IsA("BasePart")) and isOwnedByMe(obj) then
            return obj
        end
    end
    -- 3. Check SurfaceGui / BillboardGui TextLabels matching player name on bases
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Text then
            local txt = obj.Text:lower()
            if txt:find(LocalPlayer.Name:lower(), 1, true) or txt:find(LocalPlayer.DisplayName:lower(), 1, true) then
                local model = obj:FindFirstAncestorOfClass("Model")
                if model and not model:IsDescendantOf(LocalPlayer.Character or Workspace) then
                    return model
                end
            end
        end
    end
    return nil
end

local function findBaseCFrame()
    local baseObj = findBaseObject()
    if baseObj then
        if baseObj:IsA("Model") then
            return baseObj:GetPivot()
        elseif baseObj:IsA("BasePart") then
            return baseObj.CFrame
        else
            local p = baseObj:FindFirstChildWhichIsA("BasePart", true)
            if p then return p.CFrame end
        end
    end
    local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
    return spawn and spawn.CFrame or nil
end

-- Helper: Find Best / Rare Tree in Workspace
local RARITY_SCORES = {
    divine = 1000, celestial = 900, mythic = 800, secret = 750,
    rainbow = 700, diamond = 600, crystal = 550, volcanic = 500,
    gold = 400, giant = 350, rare = 300, epic = 250,
    electric = 200, shiny = 150,
}

local function getAllTrees()
    local trees = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") then
            local n = obj.Name:lower()
            if (n:find("tree") or n:find("trunk") or n:find("apple") or n:find("banana") or n:find("crystal") or n:find("palace")) and obj:FindFirstChildWhichIsA("BasePart") then
                local hasWoodOrPrompt = obj:FindFirstChildOfClass("ProximityPrompt", true)
                    or obj:GetAttribute("Health") or obj:GetAttribute("MaxHealth")
                    or obj:FindFirstChild("Health") or obj:FindFirstChild("Trunk")
                    or n:find("tree")
                if hasWoodOrPrompt then
                    table.insert(trees, obj)
                end
            end
        end
    end
    return trees
end

local function findBestTreeCFrame()
    local trees = getAllTrees()
    local bestTree = nil
    local bestScore = -1
    local baseCF = findBaseCFrame()
    local origin = baseCF and baseCF.Position or Vector3.new(0, 0, 0)

    for _, tree in ipairs(trees) do
        local n = tree.Name:lower()
        local score = 0
        for kw, val in pairs(RARITY_SCORES) do
            if n:find(kw, 1, true) then
                score = math.max(score, val)
            end
        end
        local hp = tree:GetAttribute("MaxHealth") or tree:GetAttribute("Health") or (tree:FindFirstChild("Health") and tree.Health:IsA("NumberValue") and tree.Health.Value) or 0
        score = score + (tonumber(hp) or 0) * 0.01
        local dist = (tree:GetPivot().Position - origin).Magnitude
        score = score + math.min(dist * 0.05, 250)

        if score > bestScore then
            bestScore = score
            bestTree = tree
        end
    end
    return bestTree and bestTree:GetPivot() or nil
end

-- Helper: Equip Axe / Hammer Tool
local function equipTool()
    local char = LocalPlayer.Character
    if not char then return nil end
    for _, tool in ipairs(char:GetChildren()) do
        if tool:IsA("Tool") then
            local n = tool.Name:lower()
            if n:find("axe") or n:find("hammer") or n:find("chop") or n:find("tool") then
                return tool
            end
        end
    end
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if bp then
        for _, tool in ipairs(bp:GetChildren()) do
            if tool:IsA("Tool") then
                local n = tool.Name:lower()
                if n:find("axe") or n:find("hammer") or n:find("chop") or n:find("tool") then
                    local hum = getHumanoid()
                    if hum then hum:EquipTool(tool) end
                    return tool
                end
            end
        end
    end
    return nil
end

-- ==================== GUI CREATION (UI 1 MATTE DARK, NO HUB NAME, MOBILE + CORNER RESIZE) ====================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = UI_NAME
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.IgnoreGuiInset = true

local guiParent = (gethui and gethui()) or pcall(function() return game:GetService("CoreGui") end) and game:GetService("CoreGui") or PlayerGui
pcall(function() ScreenGui.Parent = guiParent end)
if not ScreenGui.Parent then ScreenGui.Parent = PlayerGui end

-- Main Container (Compact default 245x230, corner-resizable for mobile & PC)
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
    local finalScale = math.min(1, scaleX, scaleY)
    UIScale.Scale = math.max(0.7, finalScale)
end
updateResponsiveScale()
if Workspace.CurrentCamera then
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
end

-- Header Bar (Game Name ONLY, No Hub Name)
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
TitleLabel.Text = "CHOP A TREE AND GROW AN EGG"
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

-- 4-Corner Drag-to-Resize (Mouse + Touch Supported)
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
            if dirX < 0 then
                posOffX = startPos.X.Offset + (startSize.X.Offset - newW)
            end
            if dirY < 0 then
                posOffY = startPos.Y.Offset + (startSize.Y.Offset - newH)
            end

            MainFrame.Size = UDim2.new(0, newW, 0, newH)
            MainFrame.Position = UDim2.new(startPos.X.Scale, posOffX, startPos.Y.Scale, posOffY)
        end
    end)
end

addCornerResizer("ResizeBR", UDim2.new(1, 0, 1, 0), Vector2.new(1, 1), 1, 1, true)
addCornerResizer("ResizeBL", UDim2.new(0, 0, 1, 0), Vector2.new(0, 1), -1, 1, false)
addCornerResizer("ResizeTR", UDim2.new(1, 0, 0, 0), Vector2.new(1, 0), 1, -1, false)
addCornerResizer("ResizeTL", UDim2.new(0, 0, 0, 0), Vector2.new(0, 0), -1, -1, false)

-- Scrollable Content Area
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
-- 1. Action Buttons
addActionButton("Teleport to Base", function()
    fireRemotes({ "base", "home", "return", "teleportbase" })
    local cf = findBaseCFrame()
    if cf then tpTo(cf) end
end)

addActionButton("Teleport to Best / Rare Tree", function()
    local cf = findBestTreeCFrame()
    if cf then tpTo(cf) end
end)

addActionButton("Redeem All Codes", function()
    local codes = { "BOB", "GIANTEGG", "200FRUITS", "CHOCOTRADE", "RELEASE", "CHRISTMAS" }
    for _, code in ipairs(codes) do
        fireRemotes({ "code", "redeem" }, code)
        task.wait(0.15)
    end
end)

-- 2. Automation Toggles
addToggleRow("Auto Chop All Trees", false, function(v) State.AutoChopAll = v end)
addToggleRow("Auto Collect & Feed Fruit", false, function(v) State.AutoFruit = v end)
addToggleRow("Auto Hatch / Evolve Egg", false, function(v) State.AutoHatch = v end)
addToggleRow("Auto Train Strength", false, function(v) State.AutoTrain = v end)
addToggleRow("Auto Upgrade", false, function(v) State.AutoUpgrade = v end)
addToggleRow("Auto Buy Best Axe", false, function(v) State.AutoBuyAxe = v end)
addToggleRow("Increase Hammer Power", false, function(v) State.HammerPower = v end)

-- 3. Visuals & Movement
addToggleRow("Mutated Fruit ESP", false, function(v)
    State.FruitESP = v
    if not v then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj.Name == "FruitESP_Tag" then obj:Destroy() end
        end
    end
end)

addToggleRow("Infinite Jump", false, function(v) State.InfJump = v end)

-- 4. WalkSpeed Row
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

-- WalkSpeed Loop
RunService.Heartbeat:Connect(function()
    if State.WalkSpeedEnabled then
        local hum = getHumanoid()
        if hum and hum.WalkSpeed ~= State.WalkSpeedValue then
            hum.WalkSpeed = State.WalkSpeedValue
        end
    end
end)

-- Auto Chop All Trees (Cycles through all trees, teleports & hits with axe/hammer/remotes/prompts)
task.spawn(function()
    while task.wait(0.2) do
        if State.AutoChopAll then
            pcall(function()
                local tool = equipTool()
                local trees = getAllTrees()
                if #trees == 0 then
                    if tool then tool:Activate() end
                    fireRemotes({ "chop", "swing", "hit", "tree" })
                    return
                end
                for _, tree in ipairs(trees) do
                    if not State.AutoChopAll then break end
                    if tree and tree.Parent then
                        local hrp = getHRP()
                        local tPos = tree:GetPivot().Position
                        if hrp and (hrp.Position - tPos).Magnitude > 14 then
                            hrp.CFrame = CFrame.new(tPos + Vector3.new(0, 3, 5), tPos)
                        end
                        for _ = 1, 3 do
                            if not State.AutoChopAll or not tree.Parent then break end
                            if tool then tool:Activate() end
                            fireRemotes({ "chop", "tree", "swing", "hit", "damage" }, tree)
                            local prompt = tree:FindFirstChildOfClass("ProximityPrompt", true)
                            if prompt then firePrompt(prompt) end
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

-- Auto Collect & Feed Fruit
task.spawn(function()
    while task.wait(0.3) do
        if State.AutoFruit then
            pcall(function()
                local hrp = getHRP()
                if not hrp then return end
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if not State.AutoFruit then break end
                    local n = obj.Name:lower()
                    if (obj:IsA("Model") or obj:IsA("BasePart")) and (n:find("fruit") or n:find("apple") or n:find("banana") or n:find("berry") or n:find("melon") or n:find("mango")) then
                        local part = obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart")
                        if part and part.Parent and not part:IsDescendantOf(LocalPlayer.Character) then
                            if firetouchinterest then
                                firetouchinterest(hrp, part, 0)
                                firetouchinterest(hrp, part, 1)
                            end
                            local prompt = obj:FindFirstChildOfClass("ProximityPrompt", true)
                            if prompt then firePrompt(prompt) end
                        end
                    end
                end
                fireRemotes({ "feed", "fruit", "deliver", "egg" })
            end)
        end
    end
end)

-- Auto Hatch / Evolve Egg (Fixed: Remotes + Base Egg Prompts & ClickDetectors)
task.spawn(function()
    while task.wait(0.4) do
        if State.AutoHatch then
            pcall(function()
                fireRemotes({ "hatch", "evolve", "egg", "open", "grow", "claim" })
                local baseObj = findBaseObject()
                local searchRoot = baseObj or Workspace
                for _, obj in ipairs(searchRoot:GetDescendants()) do
                    if not State.AutoHatch then break end
                    if obj:IsA("ProximityPrompt") then
                        local pn = (obj.Name .. " " .. (obj.ActionText or "") .. " " .. (obj.ObjectText or "") .. " " .. (obj.Parent and obj.Parent.Name or "")):lower()
                        if pn:find("hatch") or pn:find("egg") or pn:find("evolve") or pn:find("open") or pn:find("feed") then
                            firePrompt(obj)
                        end
                    elseif obj:IsA("ClickDetector") and obj.Parent and obj.Parent.Name:lower():find("egg") then
                        if fireclickdetector then fireclickdetector(obj) end
                    end
                end
            end)
        end
    end
end)

-- Auto Train Strength
task.spawn(function()
    while task.wait(0.2) do
        if State.AutoTrain then
            pcall(function()
                fireRemotes({ "train", "strength", "swing", "weight", "barrel" })
                VirtualUser:Button1Down(Vector2.new(0, 0))
                task.wait(0.05)
                VirtualUser:Button1Up(Vector2.new(0, 0))
            end)
        end
    end
end)

-- Auto Upgrade (Upgrades stats, axe, rebirths, speed, capacity & base upgrade prompts)
task.spawn(function()
    while task.wait(0.8) do
        if State.AutoUpgrade then
            pcall(function()
                fireRemotes({ "upgrade", "rebirth", "level", "rank", "stat", "multiplier", "capacity", "backpack" })
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("ProximityPrompt") then
                        local pn = (obj.Name .. " " .. (obj.ActionText or "") .. " " .. (obj.Parent and obj.Parent.Name or "")):lower()
                        if pn:find("upgrade") or pn:find("rebirth") then
                            firePrompt(obj)
                        end
                    end
                end
            end)
        end
    end
end)

-- Auto Buy Best Axe
task.spawn(function()
    while task.wait(1.5) do
        if State.AutoBuyAxe then
            fireRemotes({ "buy", "axe", "hammer", "shop", "equip" })
        end
    end
end)

-- Increase Hammer / Axe Power (Boosts tool stats, fires power/strength remotes & multi-hits)
task.spawn(function()
    while task.wait(0.15) do
        if State.HammerPower then
            pcall(function()
                fireRemotes({ "power", "hammer", "strength", "damage", "multiplier", "boost" })
                local containers = { LocalPlayer.Character, LocalPlayer:FindFirstChild("Backpack") }
                for _, container in ipairs(containers) do
                    if container then
                        for _, tool in ipairs(container:GetChildren()) do
                            if tool:IsA("Tool") then
                                for _, attr in ipairs({ "Power", "Damage", "Strength", "Multiplier" }) do
                                    local cur = tool:GetAttribute(attr)
                                    if type(cur) == "number" and cur < 999999 then
                                        tool:SetAttribute(attr, cur * 10 + 1000)
                                    end
                                end
                                for _, attr in ipairs({ "Cooldown", "Delay", "SwingTime" }) do
                                    if tool:GetAttribute(attr) ~= nil then
                                        tool:SetAttribute(attr, 0)
                                    end
                                end
                                for _, val in ipairs(tool:GetDescendants()) do
                                    if val:IsA("NumberValue") or val:IsA("IntValue") then
                                        local vn = val.Name:lower()
                                        if vn:find("power") or vn:find("damage") or vn:find("strength") then
                                            if val.Value < 999999 then val.Value = val.Value * 10 + 1000 end
                                        elseif vn:find("cooldown") or vn:find("delay") then
                                            val.Value = 0
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end)
        end
    end
end)

-- Mutated Fruit ESP Loop
task.spawn(function()
    local mutations = { "shiny", "electric", "gold", "diamond", "rainbow", "divine", "giant", "volcanic", "wet", "mutated" }
    while task.wait(1.2) do
        if State.FruitESP then
            pcall(function()
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    local n = obj.Name:lower()
                    local isMutated = false
                    for _, m in ipairs(mutations) do
                        if n:find(m, 1, true) then isMutated = true break end
                    end
                    if isMutated and (obj:IsA("Model") or obj:IsA("BasePart")) and not obj:FindFirstChild("FruitESP_Tag") then
                        local hl = Instance.new("Highlight")
                        hl.Name = "FruitESP_Tag"
                        hl.FillColor = Color3.fromRGB(255, 215, 0)
                        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                        hl.FillTransparency = 0.4
                        hl.Parent = obj
                    end
                end
            end)
        end
    end
end)
