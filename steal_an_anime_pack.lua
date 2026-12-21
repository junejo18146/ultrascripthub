-- Steal an Anime Pack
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
local UI_NAME = "StealAnAnimePack_UI"
pcall(function()
    local old = (gethui and gethui():FindFirstChild(UI_NAME)) or PlayerGui:FindFirstChild(UI_NAME) or game:GetService("CoreGui"):FindFirstChild(UI_NAME)
    if old then old:Destroy() end
end)

-- State Table
local State = {
    AutoStealOpen = false,
    AutoTrainSpeed = false,
    AutoRebirth = false,
    AutoCollectCash = false,
    PackESP = false,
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

local isTweening = false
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
    if not hrp or not cf or isTweening then return end
    isTweening = true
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
    isTweening = false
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
        prompt.HoldDuration = 0
        if fireproximityprompt then
            fireproximityprompt(prompt)
        else
            prompt:InputHoldBegin()
            task.wait(0.05)
            prompt:InputHoldEnd()
        end
    end)
end

local function clickGuiButtons(keywords)
    if not firesignal then return end
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if not obj:IsDescendantOf(ScreenGui) and (obj:IsA("TextButton") or obj:IsA("ImageButton")) and obj.Visible then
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

-- Deep Base / Plot Finder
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
    for _, attrName in ipairs({ "Plot", "Base", "Tycoon", "Island" }) do
        local v = LocalPlayer:GetAttribute(attrName)
        if typeof(v) == "Instance" then return v end
    end
    for _, child in ipairs(LocalPlayer:GetChildren()) do
        if child:IsA("ObjectValue") and child.Value then
            local cn = child.Name:lower()
            if cn:find("plot") or cn:find("base") or cn:find("tycoon") then
                return child.Value
            end
        end
    end
    for _, folderName in ipairs({ "Plots", "Bases", "Tycoons", "Slots", "Islands" }) do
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
        for _, partName in ipairs({ "Spawn", "SpawnLocation", "Return", "Center", "Floor", "Base" }) do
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

-- Helper: Pack Scanner (excludes own base)
local RARITY_SCORES = {
    divinity = 1000, divine = 950, celestial = 900, secret = 850,
    mythic = 800, legendary = 650, epic = 500, rare = 350,
    gold = 300, diamond = 450, rainbow = 600, anime = 200, pack = 100,
}

local function getPackScore(obj)
    local textToScan = obj.Name:lower()
    for _, desc in ipairs(obj:GetDescendants()) do
        if desc:IsA("TextLabel") and desc.Text then
            textToScan = textToScan .. " " .. desc.Text:lower()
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

local function findPacks()
    local packs = {}
    local baseObj = findBaseObject()
    local hrp = getHRP()
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if (obj:IsA("Model") or obj:IsA("BasePart")) and (not baseObj or not obj:IsDescendantOf(baseObj)) then
            local n = obj.Name:lower()
            if n:find("pack") or n:find("card") then
                local hasInteract = obj:FindFirstChildOfClass("ProximityPrompt", true)
                    or obj:FindFirstChildOfClass("ClickDetector", true)
                    or obj:FindFirstChildOfClass("TouchTransmitter", true)
                if hasInteract and (not LocalPlayer.Character or not obj:IsDescendantOf(LocalPlayer.Character)) then
                    local part = obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart")
                    if part and part.Position.Y > -50 and (not hrp or (part.Position - hrp.Position).Magnitude < 2500) then
                        table.insert(packs, { Obj = obj, Part = part, Score = getPackScore(obj) })
                    end
                end
            end
        end
    end
    return packs
end

local function isCarryingPack()
    local char = LocalPlayer.Character
    if not char then return false end
    for _, obj in ipairs(char:GetChildren()) do
        local n = obj.Name:lower()
        if (obj:IsA("Tool") or obj:IsA("Model")) and (n:find("pack") or n:find("card") or n:find("carry")) then
            return true
        end
    end
    for _, attrName in ipairs({ "Carrying", "CarriedPack", "HasPack", "Pack" }) do
        if char:GetAttribute(attrName) or LocalPlayer:GetAttribute(attrName) then
            return true
        end
    end
    return false
end

local function stealPackObj(packData)
    local hrp = getHRP()
    if not hrp or not packData or not packData.Part or not packData.Part.Parent then return false end
    local origParent = packData.Obj.Parent
    tpTo(packData.Part.CFrame)
    task.wait(0.3)

    local pickedUp = false
    for attempt = 1, 3 do
        if not packData.Obj or not packData.Obj.Parent or packData.Obj.Parent ~= origParent or isCarryingPack() then
            pickedUp = true
            break
        end
        hrp = getHRP()
        if hrp and packData.Part and packData.Part.Parent then
            hrp.CFrame = packData.Part.CFrame + Vector3.new(0, 2, 0)
            hrp.AssemblyLinearVelocity = Vector3.zero
        end
        for _, desc in ipairs(packData.Obj:GetDescendants()) do
            if desc:IsA("ProximityPrompt") then
                pcall(function()
                    local hold = desc.HoldDuration
                    if fireproximityprompt then fireproximityprompt(desc) end
                    desc:InputHoldBegin()
                    task.wait(math.clamp(hold + 0.1, 0.2, 2.0))
                    desc:InputHoldEnd()
                end)
            elseif desc:IsA("ClickDetector") and fireclickdetector then
                pcall(fireclickdetector, desc)
            end
        end
        if firetouchinterest and hrp and packData.Part then
            pcall(function()
                firetouchinterest(hrp, packData.Part, 0)
                task.wait(0.05)
                firetouchinterest(hrp, packData.Part, 1)
            end)
        end
        fireRemotes({ "steal", "grab", "pick", "pack", "collect" }, packData.Obj)
        task.wait(0.25)
    end

    if pickedUp or isCarryingPack() or not packData.Obj.Parent or packData.Obj.Parent ~= origParent then
        local baseCF = findBaseCFrame()
        if baseCF then
            tpTo(baseCF)
            task.wait(0.25)
        end
        fireRemotes({ "deliver", "drop", "deposit", "open", "unbox", "pack" })
        return true
    end
    return false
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
TitleLabel.Text = "STEAL AN ANIME PACK"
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
-- 1. Action Buttons
addActionButton("Teleport to Base", function()
    local cf = findBaseCFrame()
    if cf then tpTo(cf) end
end)

addActionButton("Teleport to Best Pack", function()
    local packs = findPacks()
    local best, bestScore = nil, -1
    local baseCF = findBaseCFrame()
    local origin = baseCF and baseCF.Position or Vector3.zero
    for _, p in ipairs(packs) do
        local dist = (p.Part.Position - origin).Magnitude
        local total = p.Score + math.min(dist * 0.05, 300)
        if total > bestScore then
            bestScore = total
            best = p
        end
    end
    if best then tpTo(best.Part.CFrame) end
end)

addActionButton("Instant Steal Nearest Pack", function()
    local hrp = getHRP()
    if not hrp then return end
    local packs = findPacks()
    local nearest, minD = nil, math.huge
    for _, p in ipairs(packs) do
        local d = (p.Part.Position - hrp.Position).Magnitude
        if d < minD then
            minD = d
            nearest = p
        end
    end
    if nearest then stealPackObj(nearest) end
end)

-- 2. Main Automation Toggles
addToggleRow("Auto Steal & Open Packs", false, function(v) State.AutoStealOpen = v end)
addToggleRow("Auto Train Speed", false, function(v) State.AutoTrainSpeed = v end)
addToggleRow("Auto Rebirth", false, function(v) State.AutoRebirth = v end)
addToggleRow("Auto Collect Base Cash", false, function(v) State.AutoCollectCash = v end)

-- 3. Visuals & Movement
addToggleRow("Rare Pack ESP", false, function(v)
    State.PackESP = v
    if not v then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj.Name == "AnimePack_ESP" then obj:Destroy() end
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

-- Auto Steal & Open Packs Loop
task.spawn(function()
    while task.wait(0.4) do
        if State.AutoStealOpen then
            pcall(function()
                local packs = findPacks()
                table.sort(packs, function(a, b) return a.Score > b.Score end)
                if #packs > 0 then
                    stealPackObj(packs[1])
                end
                fireRemotes({ "open", "unbox", "equip", "pack" })
                clickGuiButtons({ "open", "equip best", "unbox" })
            end)
        end
    end
end)

-- Auto Train Speed (Moves onto Treadmill + Sits/Walks + Remotes + Prompts + Clicks)
task.spawn(function()
    while task.wait(0.25) do
        if State.AutoTrainSpeed then
            pcall(function()
                local hrp = getHRP()
                local hum = getHumanoid()
                local baseObj = findBaseObject() or Workspace
                local treadmillPart = nil
                local treadmillSeat = nil

                for _, obj in ipairs(baseObj:GetDescendants()) do
                    local n = obj.Name:lower()
                    if n:find("treadmill") or n:find("trainer") or n:find("speedpad") then
                        if obj:IsA("Seat") or obj:IsA("VehicleSeat") then
                            treadmillSeat = obj
                            treadmillPart = obj
                            break
                        elseif obj:IsA("BasePart") and not treadmillPart then
                            treadmillPart = obj
                        elseif obj:IsA("Model") and not treadmillPart then
                            treadmillPart = obj:FindFirstChildWhichIsA("BasePart")
                        end
                    end
                end

                if hrp and treadmillPart and (hrp.Position - treadmillPart.Position).Magnitude > 10 then
                    tpTo(treadmillPart.CFrame)
                    task.wait(0.2)
                end

                if treadmillSeat and hum and not hum.Sit then
                    pcall(function() treadmillSeat:Sit(hum) end)
                elseif hum then
                    hum:Move(Vector3.new(0, 0, -1), true)
                end

                for _, obj in ipairs(baseObj:GetDescendants()) do
                    if obj:IsA("ProximityPrompt") then
                        local pn = (obj.Name .. " " .. (obj.ActionText or "") .. " " .. (obj.Parent and obj.Parent.Name or "")):lower()
                        if pn:find("train") or pn:find("treadmill") or pn:find("speed") or pn:find("run") then
                            firePrompt(obj)
                        end
                    elseif obj:IsA("ClickDetector") then
                        local pn = (obj.Parent and obj.Parent.Name or ""):lower()
                        if pn:find("train") or pn:find("treadmill") or pn:find("speed") then
                            if fireclickdetector then pcall(fireclickdetector, obj) end
                        end
                    elseif obj:IsA("BasePart") and firetouchinterest and obj:FindFirstChildOfClass("TouchTransmitter") and hrp then
                        local n = (obj.Name .. " " .. (obj.Parent and obj.Parent.Name or "")):lower()
                        if n:find("treadmill") or n:find("train") or n:find("speed") then
                            firetouchinterest(hrp, obj, 0)
                            firetouchinterest(hrp, obj, 1)
                        end
                    end
                end

                fireRemotes({ "train", "speed", "treadmill", "run", "click" })
                VirtualUser:Button1Down(Vector2.new(0, 0))
                task.wait(0.05)
                VirtualUser:Button1Up(Vector2.new(0, 0))
            end)
        end
    end
end)

-- Auto Rebirth Loop
task.spawn(function()
    while task.wait(1) do
        if State.AutoRebirth then
            pcall(function()
                fireRemotes({ "rebirth" })
                fireRemotes({ "rebirth" }, true)
                fireRemotes({ "rebirth" }, 1)
                clickGuiButtons({ "rebirth" })
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("ProximityPrompt") and obj.Parent and obj.Parent.Name:lower():find("rebirth") then
                        firePrompt(obj)
                    end
                end
            end)
        end
    end
end)

-- Auto Collect Base Cash Loop
task.spawn(function()
    while task.wait(0.6) do
        if State.AutoCollectCash then
            pcall(function()
                fireRemotes({ "collect", "cash", "claim", "money" })
                clickGuiButtons({ "collect", "claim" })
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

-- Rare Pack ESP Loop (ONLY Rare+ Packs: Score >= 350)
task.spawn(function()
    while task.wait(1.2) do
        if State.PackESP then
            pcall(function()
                for _, p in ipairs(findPacks()) do
                    if p.Score >= 350 and p.Obj and p.Obj.Parent and not p.Obj:FindFirstChild("AnimePack_ESP") then
                        local hl = Instance.new("Highlight")
                        hl.Name = "AnimePack_ESP"
                        hl.FillColor = Color3.fromRGB(255, 215, 0)
                        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                        hl.FillTransparency = 0.35
                        hl.Parent = p.Obj
                    end
                end
            end)
        end
    end
end)
