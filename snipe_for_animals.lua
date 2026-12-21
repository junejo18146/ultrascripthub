-- Snipe For Animals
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
local UI_NAME = "SnipeForAnimals_UI"
pcall(function()
    local old = (gethui and gethui():FindFirstChild(UI_NAME)) or PlayerGui:FindFirstChild(UI_NAME) or game:GetService("CoreGui"):FindFirstChild(UI_NAME)
    if old then old:Destroy() end
end)

-- State Table
local State = {
    AutoSnipe = false,
    AutoTrainRange = false,
    AutoCollectCash = false,
    AutoBuyGun = false,
    AnimalESP = false,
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

-- Anti-Rubberband Smooth Sky-Glide Travel
local isMoving = false
local function setCharNoclip(state)
    local char = LocalPlayer.Character
    if not char then return end
    for _, p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") then
            p.CanCollide = not state
        end
    end
end

local function glideToPos(targetPos, speed)
    local hrp = getHRP()
    if not hrp then return end
    local lastTick = os.clock()
    while true do
        hrp = getHRP()
        if not hrp then break end
        local now = os.clock()
        local dt = math.min(now - lastTick, 0.05)
        lastTick = now

        local diff = targetPos - hrp.Position
        local dist = diff.Magnitude
        if dist <= 3.5 then
            hrp.CFrame = CFrame.new(targetPos)
            hrp.AssemblyLinearVelocity = Vector3.zero
            break
        end
        local step = math.min(dist, speed * dt)
        hrp.CFrame = CFrame.new(hrp.Position + diff.Unit * step)
        hrp.AssemblyLinearVelocity = Vector3.zero
        RunService.Heartbeat:Wait()
    end
end

local function tpTo(cf)
    local hrp = getHRP()
    local hum = getHumanoid()
    if not hrp or not cf or isMoving then return end
    isMoving = true
    pcall(function()
        local dest = cf.Position + Vector3.new(0, 3, 0)
        local dist = (hrp.Position - dest).Magnitude
        if hum then
            hum.Sit = false
            hum.PlatformStand = true
        end
        setCharNoclip(true)
        if dist > 45 then
            local safeY = math.max(hrp.Position.Y, dest.Y) + 25
            glideToPos(Vector3.new(hrp.Position.X, safeY, hrp.Position.Z), 120)
            glideToPos(Vector3.new(dest.X, safeY, dest.Z), 95)
        end
        glideToPos(dest, 110)
        hrp.AssemblyLinearVelocity = Vector3.zero
        task.wait(0.25)
    end)
    setCharNoclip(false)
    local hum2 = getHumanoid()
    if hum2 then hum2.PlatformStand = false end
    isMoving = false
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

local function firePrompt(prompt)
    if not prompt or not prompt:IsA("ProximityPrompt") then return end
    pcall(function()
        if fireproximityprompt then fireproximityprompt(prompt) end
        prompt:InputHoldBegin()
        task.wait(math.clamp(prompt.HoldDuration + 0.1, 0.15, 1.5))
        prompt:InputHoldEnd()
    end)
end

local function clickGuiButtons(keywords, allowHidden)
    if not firesignal then return end
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if not obj:IsDescendantOf(ScreenGui) and (obj:IsA("TextButton") or obj:IsA("ImageButton")) and (allowHidden or obj.Visible) then
            local childText = ""
            for _, c in ipairs(obj:GetChildren()) do
                if c:IsA("TextLabel") and c.Text then
                    childText = childText .. " " .. c.Text
                end
            end
            local combined = (obj.Name .. " " .. (obj:IsA("TextButton") and obj.Text or "") .. " " .. childText):lower()
            for _, kw in ipairs(keywords) do
                if combined:find(kw, 1, true) then
                    pcall(function() firesignal(obj.MouseButton1Click) end)
                    pcall(function() firesignal(obj.Activated) end)
                    break
                end
            end
        end
    end
end

-- Deep Base / Plot / Pen Finder
local function isOwnedByMe(obj)
    for _, attrName in ipairs({ "Owner", "OwnerId", "UserId", "Player", "PlayerId", "ClaimedBy", "AssignedPlayer" }) do
        local v = obj:GetAttribute(attrName)
        if v == LocalPlayer.Name or v == LocalPlayer.DisplayName or v == LocalPlayer.UserId or v == tostring(LocalPlayer.UserId) then
            return true
        end
    end
    for _, child in ipairs(obj:GetChildren()) do
        if child:IsA("ObjectValue") and child.Value == LocalPlayer then
            return true
        elseif (child:IsA("StringValue") or child:IsA("IntValue") or child:IsA("NumberValue")) then
            local cn = child.Name:lower()
            if cn:find("owner") or cn:find("player") or cn:find("user") or cn:find("claimed") then
                if child.Value == LocalPlayer.Name or child.Value == LocalPlayer.DisplayName or child.Value == LocalPlayer.UserId or child.Value == tostring(LocalPlayer.UserId) then
                    return true
                end
            end
        end
    end
    return false
end

local function findBaseObject()
    for _, attrName in ipairs({ "Plot", "Base", "Pen", "Tycoon" }) do
        local v = LocalPlayer:GetAttribute(attrName)
        if typeof(v) == "Instance" then return v end
    end
    for _, child in ipairs(LocalPlayer:GetChildren()) do
        if child:IsA("ObjectValue") and child.Value then
            local cn = child.Name:lower()
            if cn:find("plot") or cn:find("base") or cn:find("pen") then
                return child.Value
            end
        end
    end
    for _, folderName in ipairs({ "Plots", "Bases", "Pens", "Tycoons", "Slots" }) do
        local folder = Workspace:FindFirstChild(folderName)
        if folder then
            for _, plot in ipairs(folder:GetChildren()) do
                if isOwnedByMe(plot) then return plot end
                for _, desc in ipairs(plot:GetDescendants()) do
                    if isOwnedByMe(desc) then return plot end
                    if desc:IsA("TextLabel") and desc.Text then
                        local txt = desc.Text:lower()
                        if txt:find(LocalPlayer.Name:lower(), 1, true) or txt:find(LocalPlayer.DisplayName:lower(), 1, true) then
                            return plot
                        end
                    end
                end
            end
        end
    end
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if (obj:IsA("Model") or obj:IsA("Folder") or obj:IsA("BasePart")) and isOwnedByMe(obj) then
            return obj
        end
    end
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Text then
            local txt = obj.Text:lower()
            if txt:find(LocalPlayer.Name:lower(), 1, true) or txt:find(LocalPlayer.DisplayName:lower(), 1, true) then
                local model = obj:FindFirstAncestorOfClass("Model")
                if model and (not LocalPlayer.Character or not model:IsDescendantOf(LocalPlayer.Character)) then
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
        for _, partName in ipairs({ "FiringLine", "Line", "Spawn", "SpawnLocation", "Center", "Floor", "Base" }) do
            local p = baseObj:FindFirstChild(partName, true)
            if p and p:IsA("BasePart") then return p.CFrame end
        end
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

-- Animal Scanner (Excludes Own Base, Players, and Training Dummies)
local RARITY_SCORES = {
    secret = 1000, divine = 950, godly = 900, mythic = 800,
    rainbow = 700, gigantic = 680, legendary = 650, frost = 600,
    shiny = 550, epic = 500, diamond = 450, rare = 350, gold = 300,
}

local function getAnimalScore(obj)
    local textToScan = obj.Name:lower()
    for _, desc in ipairs(obj:GetDescendants()) do
        if desc:IsA("TextLabel") and desc.Text then
            textToScan = textToScan .. " " .. desc.Text:lower()
        end
    end
    for _, attr in ipairs({ "Rarity", "Tier", "Mutation", "Size" }) do
        local v = obj:GetAttribute(attr)
        if type(v) == "string" then
            textToScan = textToScan .. " " .. v:lower()
        end
    end
    local score = 0
    for kw, val in pairs(RARITY_SCORES) do
        if textToScan:find(kw, 1, true) then
            score = math.max(score, val)
        end
    end
    return score
end

local function findWildAnimals()
    local animals = {}
    local baseObj = findBaseObject()
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Humanoid") and obj.Health > 0 and obj.Parent and obj.Parent:IsA("Model") then
            local model = obj.Parent
            if not Players:GetPlayerFromCharacter(model) and (not baseObj or not model:IsDescendantOf(baseObj)) then
                local mn = model.Name:lower()
                if not mn:find("dummy") and not mn:find("target") and not mn:find("trainer") then
                    local part = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
                    if part and part.Position.Y > -50 then
                        table.insert(animals, { Model = model, Part = part, Score = getAnimalScore(model) })
                    end
                end
            end
        end
    end
    return animals
end

local function equipGun()
    local char = LocalPlayer.Character
    if not char then return nil end
    for _, t in ipairs(char:GetChildren()) do
        if t:IsA("Tool") then
            local n = t.Name:lower()
            if n:find("gun") or n:find("sniper") or n:find("rifle") or n:find("blaster") or t:FindFirstChild("Scope") then
                return t
            end
        end
    end
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") then
                local n = t.Name:lower()
                if n:find("gun") or n:find("sniper") or n:find("rifle") or n:find("blaster") or t:FindFirstChild("Scope") then
                    local hum = getHumanoid()
                    if hum then hum:EquipTool(t) end
                    return t
                end
            end
        end
        local first = bp:FindFirstChildOfClass("Tool")
        if first then
            local hum = getHumanoid()
            if hum then hum:EquipTool(first) end
            return first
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
TitleLabel.Text = "SNIPE FOR ANIMALS"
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
        task.spawn(function() pcall(callback) end)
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

-- ==================== BUILD CONTROLS (9 CORE FEATURES) ====================
-- 1. Teleport to Firing Line / Base
addActionButton("Teleport to Firing Line / Base", function()
    local cf = findBaseCFrame()
    if cf then tpTo(cf) end
end)

-- 2. Redeem All Codes
addActionButton("Redeem All Codes", function()
    local codes = { "KING", "NEWZONE", "R4NG3", "GOBLINS12" }
    local codeBox = nil
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if not obj:IsDescendantOf(ScreenGui) and obj:IsA("TextBox") then
            local combined = (obj.Name .. " " .. (obj.PlaceholderText or "")):lower()
            if combined:find("code") or combined:find("redeem") or combined:find("promo") then
                codeBox = obj
                break
            end
        end
    end
    for _, code in ipairs(codes) do
        fireRemotes({ "code", "redeem", "promo" }, code)
        if codeBox then
            pcall(function() codeBox.Text = code end)
            clickGuiButtons({ "redeem", "claim" }, true)
        end
        task.wait(0.15)
    end
end)

-- 3-6. Main Automation Toggles
addToggleRow("Auto Snipe Animals", false, function(v) State.AutoSnipe = v end)
addToggleRow("Auto Train Range (Dummies)", false, function(v) State.AutoTrainRange = v end)
addToggleRow("Auto Collect Cash & Equip Best", false, function(v) State.AutoCollectCash = v end)
addToggleRow("Auto Buy Best Gun / Upgrades", false, function(v) State.AutoBuyGun = v end)

-- 7. Rare Animal ESP (ONLY Rare+ Score >= 300)
addToggleRow("Rare Animal ESP", false, function(v)
    State.AnimalESP = v
    if not v then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj.Name == "AnimalESP_Tag" or obj.Name == "AnimalESP_Box" then obj:Destroy() end
        end
    end
end)

-- 8. Infinite Jump
addToggleRow("Infinite Jump", false, function(v) State.InfJump = v end)

-- 9. WalkSpeed Row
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

-- Auto Snipe Animals Loop
task.spawn(function()
    while task.wait(0.25) do
        if State.AutoSnipe then
            pcall(function()
                local hrp = getHRP()
                local cam = Workspace.CurrentCamera
                if not hrp or not cam then return end
                local gun = equipGun()
                local animals = findWildAnimals()
                table.sort(animals, function(a, b)
                    if a.Score ~= b.Score then return a.Score > b.Score end
                    return (a.Part.Position - hrp.Position).Magnitude < (b.Part.Position - hrp.Position).Magnitude
                end)
                if #animals > 0 then
                    local target = animals[1]
                    cam.CFrame = CFrame.new(cam.CFrame.Position, target.Part.Position)
                    if gun then gun:Activate() end
                    fireRemotes({ "shoot", "snipe", "fire", "hit", "catch", "animal" }, target.Model, target.Part.Position, target.Part)
                    VirtualUser:Button1Down(Vector2.new(0, 0))
                    task.wait(0.05)
                    VirtualUser:Button1Up(Vector2.new(0, 0))
                end
            end)
        end
    end
end)

-- Auto Train Range (Dummies)
task.spawn(function()
    while task.wait(0.25) do
        if State.AutoTrainRange then
            pcall(function()
                local hrp = getHRP()
                local baseObj = findBaseObject() or Workspace
                local dummyPart = nil
                for _, obj in ipairs(baseObj:GetDescendants()) do
                    local n = obj.Name:lower()
                    if n:find("dummy") or n:find("target") or n:find("trainer") then
                        if obj:IsA("BasePart") then
                            dummyPart = obj
                            break
                        elseif obj:IsA("Model") then
                            dummyPart = obj:FindFirstChildWhichIsA("BasePart")
                            if dummyPart then break end
                        end
                    end
                end
                if hrp and dummyPart and (hrp.Position - dummyPart.Position).Magnitude > 14 then
                    tpTo(dummyPart.CFrame)
                    task.wait(0.2)
                end
                for _, obj in ipairs(baseObj:GetDescendants()) do
                    if obj:IsA("ProximityPrompt") then
                        local pn = (obj.Name .. " " .. (obj.ActionText or "") .. " " .. (obj.Parent and obj.Parent.Name or "")):lower()
                        if pn:find("train") or pn:find("range") or pn:find("dummy") then
                            firePrompt(obj)
                        end
                    elseif obj:IsA("ClickDetector") and obj.Parent and obj.Parent.Name:lower():find("dummy") then
                        if fireclickdetector then pcall(fireclickdetector, obj) end
                    end
                end
                fireRemotes({ "train", "range", "dummy", "hit" })
                VirtualUser:Button1Down(Vector2.new(0, 0))
                task.wait(0.05)
                VirtualUser:Button1Up(Vector2.new(0, 0))
            end)
        end
    end
end)

-- Auto Collect Cash & Equip Best
task.spawn(function()
    while task.wait(0.8) do
        if State.AutoCollectCash then
            pcall(function()
                fireRemotes({ "collect", "cash", "claim", "money", "equip" })
                clickGuiButtons({ "equip best", "collect", "claim" }, true)
                local hrp = getHRP()
                local baseObj = findBaseObject() or Workspace
                if hrp then
                    for _, obj in ipairs(baseObj:GetDescendants()) do
                        if obj:IsA("ProximityPrompt") then
                            local pn = (obj.Name .. " " .. (obj.ActionText or "") .. " " .. (obj.Parent and obj.Parent.Name or "")):lower()
                            if pn:find("collect") or pn:find("cash") or pn:find("claim") then
                                firePrompt(obj)
                            end
                        elseif obj:IsA("BasePart") and firetouchinterest and obj:FindFirstChildOfClass("TouchTransmitter") then
                            local n = (obj.Name .. " " .. (obj.Parent and obj.Parent.Name or "")):lower()
                            if n:find("collect") or n:find("cash") or n:find("money") then
                                firetouchinterest(hrp, obj, 0)
                                firetouchinterest(hrp, obj, 1)
                            end
                        end
                    end
                end
            end)
        end
    end
end)

-- Auto Buy Best Gun / Upgrades
task.spawn(function()
    while task.wait(1.2) do
        if State.AutoBuyGun then
            pcall(function()
                fireRemotes({ "buy", "gun", "sniper", "rifle", "upgrade", "shop", "equip" })
                clickGuiButtons({ "buy", "upgrade", "equip" }, false)
            end)
        end
    end
end)

-- Rare Animal ESP Loop (BillboardGui + SelectionBox, ONLY Rare+ Score >= 300)
task.spawn(function()
    while task.wait(1.0) do
        if State.AnimalESP then
            pcall(function()
                local hrp = getHRP()
                for _, a in ipairs(findWildAnimals()) do
                    if a.Score >= 300 and a.Model and a.Model.Parent and a.Part and a.Part.Parent then
                        if not a.Part:FindFirstChild("AnimalESP_Tag") then
                            local bb = Instance.new("BillboardGui")
                            bb.Name = "AnimalESP_Tag"
                            bb.Adornee = a.Part
                            bb.Size = UDim2.new(0, 140, 0, 34)
                            bb.StudsOffset = Vector3.new(0, 4, 0)
                            bb.AlwaysOnTop = true
                            bb.Parent = a.Part

                            local lbl = Instance.new("TextLabel")
                            lbl.Name = "Info"
                            lbl.Size = UDim2.new(1, 0, 1, 0)
                            lbl.BackgroundColor3 = Color3.fromRGB(15, 15, 17)
                            lbl.BackgroundTransparency = 0.25
                            lbl.TextColor3 = Color3.fromRGB(255, 215, 0)
                            lbl.Font = Enum.Font.GothamBold
                            lbl.TextSize = 11
                            lbl.TextStrokeTransparency = 0
                            lbl.Text = "★ " .. a.Model.Name
                            lbl.Parent = bb

                            local c = Instance.new("UICorner")
                            c.CornerRadius = UDim.new(0, 6)
                            c.Parent = lbl

                            local sb = Instance.new("SelectionBox")
                            sb.Name = "AnimalESP_Box"
                            sb.Adornee = a.Model
                            sb.Color3 = Color3.fromRGB(255, 215, 0)
                            sb.LineThickness = 0.06
                            sb.Parent = a.Model
                        else
                            local lbl = a.Part.AnimalESP_Tag:FindFirstChild("Info")
                            if lbl and hrp then
                                local dist = math.floor((a.Part.Position - hrp.Position).Magnitude)
                                lbl.Text = "★ " .. a.Model.Name .. " [" .. dist .. "m]"
                            end
                        end
                    end
                end
            end)
        end
    end
end)
