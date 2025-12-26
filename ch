-- Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
local targetPlayer = LocalPlayer -- 現在のターゲットプレイヤー

-- ===== Orion UI Library =====
local OrionLib = loadstring(game:HttpGet('https://raw.githubusercontent.com/jadpy/suki/refs/heads/main/orion'))()

local Window = OrionLib:MakeWindow({
    Name = "Wing Controller",
    HidePremium = false,
    SaveConfig = true,
    ConfigFolder = "WingController"
})

-- ===== Tabs =====
local MainTab = Window:MakeTab({
    Name = "🪽 Wing Settings",
    Icon = "rbxassetid://4483345998",
    PremiumOnly = false
})

local ObjectTab = Window:MakeTab({
    Name = "📦 Objects",
    Icon = "rbxassetid://4483345998",
    PremiumOnly = false
})

local PositionTab = Window:MakeTab({
    Name = "📍 Position",
    Icon = "rbxassetid://4483345998",
    PremiumOnly = false
})

local RotationTab = Window:MakeTab({
    Name = "🔄 Rotation",
    Icon = "rbxassetid://4483345998",
    PremiumOnly = false
})

local PlayerTab = Window:MakeTab({
    Name = "👤 Player",
    Icon = "rbxassetid://4483345998",
    PremiumOnly = false
})

local ThemeTab = Window:MakeTab({
    Name = "🎨 Theme",
    Icon = "rbxassetid://4483345998",
    PremiumOnly = false
})

-- ===== 対応オブジェクト設定 =====
local objectList = {
    "FireworkSparkler",
    "GlassBoxGray",
    "SpookyCandle5",
    "PalletLightBrown",
    "TetracubeI",
    "MusicKeyboard",
    "LadderLightBrown",
    "Campfire",
    "Boombox",
    "ToiletWhite",
    "TractorGreen",
    "DiceBig",
    "ChildrensTableBench"
}

local supportedObjects = {}
local activeObjects = {}

for _, objName in ipairs(objectList) do
    supportedObjects[objName] = true
    activeObjects[objName] = false
end

-- ===== 設定 =====
local baseOffsetX = 4.125
local compactOffsetX = 0.15
local offsetX = 0
local offsetY = 0
local offsetZ = 1

local offsets = {
    [1] = CFrame.new(-baseOffsetX + offsetX, offsetY, offsetZ),
    [2] = CFrame.new(baseOffsetX + offsetX, offsetY, offsetZ)
}

local speed = 2
local angle = 30
local wingL = 5
local maxSparklers = 10
local wingSpacing = 1.0
local wingsEnabled = true
local frozenPositions = {}
local velocityEnabled = true
local velocityMultiplier = 1.0
local compact = false

-- ===== カラー設定 =====
local sliderColor = Color3.fromRGB(255, 255, 255)

-- ===== 回転設定 =====
local rotationX = 90
local rotationY = 0
local rotationZ = 90

-- ===== Character Proxy =====
local Char = {}
setmetatable(Char, {
    __index = function(_, k)
        local char = targetPlayer.Character
        return char and char[k]
    end,
    __newindex = function(_, k, v)
        local char = targetPlayer.Character
        if char then
            char[k] = v
        end
    end
})

-- ===== Utility =====
local function CP()
    local p = Instance.new("Part")
    p.Size = Vector3.new(4,1,4)
    p.Anchored = true
    p.CanCollide = false
    p.Transparency = 1
    p.Parent = workspace
    return p
end

local function CBM(part)
    local BP = part:FindFirstChildOfClass("BodyPosition")
    local BG = part:FindFirstChildOfClass("BodyGyro")

    if not BP then
        BP = Instance.new("BodyPosition")
        BP.P = 15000
        BP.D = 200
        BP.MaxForce = Vector3.new(1,1,1) * 1e10
        BP.Position = part.Position
        BP.Parent = part
    end

    if not BG then
        BG = Instance.new("BodyGyro")
        BG.P = 15000
        BG.D = 200
        BG.MaxTorque = Vector3.new(1,1,1) * 1e10
        BG.CFrame = part.CFrame
        BG.Parent = part
    end

    return BG, BP
end

-- ===== Update Offsets =====
local function updateOffsets(isCompact)
    local baseOffset = isCompact and compactOffsetX or baseOffsetX
    offsets = {
        [1] = CFrame.new(-baseOffset * wingSpacing + offsetX, offsetY, offsetZ),
        [2] = CFrame.new(baseOffset * wingSpacing + offsetX, offsetY, offsetZ)
    }
end

-- ===== Wings =====
local Wings = {}

local function createWings()
    Wings = {}
    for i = 1, 2 do
        local segs = {}
        for _ = 1, wingL do
            table.insert(segs, {Part = CP()})
        end

        Wings[i] = {
            Handle = CP(),
            Segments = segs,
            Sync = {},
            Reserved = nil
        }
    end
end

createWings()

-- ===== Object 検索 =====
local Toys = {}

local function scanAllObjects()
    Toys = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") and supportedObjects[d.Name] and activeObjects[d.Name] then
            table.insert(Toys, d)
        end
    end
end

scanAllObjects()

workspace.DescendantAdded:Connect(function(d)
    if d:IsA("Model") and supportedObjects[d.Name] and activeObjects[d.Name] then
        table.insert(Toys, d)
    end
end)

-- ===== Bind Objects =====
local function rebindObjects()
    for _, wing in ipairs(Wings) do
        if wing.Reserved then
            if wing.Reserved.BP then wing.Reserved.BP:Destroy() end
            if wing.Reserved.BG then wing.Reserved.BG:Destroy() end
            wing.Reserved = nil
        end
        
        for _, sync in ipairs(wing.Sync) do
            if sync.BP then sync.BP:Destroy() end
            if sync.BG then sync.BG:Destroy() end
        end
        wing.Sync = {}
    end
    
    scanAllObjects()
    
    local boundCount = 0
    
    for i, v in ipairs(Toys) do
        if boundCount >= maxSparklers * 2 then break end
        
        local side = (i <= math.ceil(#Toys / 2)) and 1 or 2
        local part = v:FindFirstChildWhichIsA("BasePart")

        if part then
            for _, c in ipairs(v:GetChildren()) do
                if c:IsA("BasePart") then
                    c.CanCollide = false
                end
            end

            local BG, BP = CBM(part)
            BP.Position = part.Position
            BG.CFrame = part.CFrame
            
            local data = {BG = BG, BP = BP, Part = part}

            if not Wings[side].Reserved then
                Wings[side].Reserved = data
            else
                table.insert(Wings[side].Sync, data)
            end
            
            boundCount += 1
        end
    end
    
    return boundCount
end

-- ===== Freeze/Unfreeze Wings =====
local function freezeWings()
    frozenPositions = {}
    
    for i, wing in ipairs(Wings) do
        if wing.Reserved and wing.Reserved.Part then
            frozenPositions[wing.Reserved.Part] = {
                Position = wing.Reserved.Part.Position,
                CFrame = wing.Reserved.Part.CFrame
            }
        end
        
        for idx, sync in ipairs(wing.Sync) do
            if sync.Part then
                frozenPositions[sync.Part] = {
                    Position = sync.Part.Position,
                    CFrame = sync.Part.CFrame
                }
            end
        end
    end
end

-- ===== Theme Tab =====
local ThemeSection = ThemeTab:AddSection({Name = "UI Color Customization"})

ThemeTab:AddParagraph("Slider Color", "Customize the color of all sliders")

ThemeTab:AddColorpicker({
    Name = "Slider Color",
    Default = Color3.fromRGB(255, 255, 255),
    Callback = function(value)
        sliderColor = value
        OrionLib:MakeNotification({
            Name = "Color Changed",
            Content = "Slider color updated! (Affects new sliders)",
            Time = 3
        })
    end
})

local PresetSection = ThemeTab:AddSection({Name = "Color Presets"})

ThemeTab:AddButton({
    Name = "🔴 Red Theme",
    Callback = function()
        sliderColor = Color3.fromRGB(255, 85, 85)
        OrionLib:MakeNotification({
            Name = "Red Theme",
            Content = "Applied red color theme",
            Time = 2
        })
    end
})

ThemeTab:AddButton({
    Name = "🔵 Blue Theme",
    Callback = function()
        sliderColor = Color3.fromRGB(85, 170, 255)
        OrionLib:MakeNotification({
            Name = "Blue Theme",
            Content = "Applied blue color theme",
            Time = 2
        })
    end
})

ThemeTab:AddButton({
    Name = "🟢 Green Theme",
    Callback = function()
        sliderColor = Color3.fromRGB(85, 255, 127)
        OrionLib:MakeNotification({
            Name = "Green Theme",
            Content = "Applied green color theme",
            Time = 2
        })
    end
})

ThemeTab:AddButton({
    Name = "🟣 Purple Theme",
    Callback = function()
        sliderColor = Color3.fromRGB(170, 85, 255)
        OrionLib:MakeNotification({
            Name = "Purple Theme",
            Content = "Applied purple color theme",
            Time = 2
        })
    end
})

ThemeTab:AddButton({
    Name = "🟡 Yellow Theme",
    Callback = function()
        sliderColor = Color3.fromRGB(255, 255, 85)
        OrionLib:MakeNotification({
            Name = "Yellow Theme",
            Content = "Applied yellow color theme",
            Time = 2
        })
    end
})

ThemeTab:AddButton({
    Name = "🟠 Orange Theme",
    Callback = function()
        sliderColor = Color3.fromRGB(255, 170, 85)
        OrionLib:MakeNotification({
            Name = "Orange Theme",
            Content = "Applied orange color theme",
            Time = 2
        })
    end
})

ThemeTab:AddButton({
    Name = "🩷 Pink Theme",
    Callback = function()
        sliderColor = Color3.fromRGB(255, 127, 212)
        OrionLib:MakeNotification({
            Name = "Pink Theme",
            Content = "Applied pink color theme",
            Time = 2
        })
    end
})

ThemeTab:AddButton({
    Name = "⚫ Dark Theme",
    Callback = function()
        sliderColor = Color3.fromRGB(100, 100, 100)
        OrionLib:MakeNotification({
            Name = "Dark Theme",
            Content = "Applied dark color theme",
            Time = 2
        })
    end
})

ThemeTab:AddButton({
    Name = "⚪ White Theme (Default)",
    Callback = function()
        sliderColor = Color3.fromRGB(255, 255, 255)
        OrionLib:MakeNotification({
            Name = "White Theme",
            Content = "Applied default white theme",
            Time = 2
        })
    end
})

-- ===== Player Tab =====
local PlayerSection = PlayerTab:AddSection({Name = "Target Player"})

local function updatePlayerDropdown()
    local players = {}
    for _, player in ipairs(Players:GetPlayers()) do
        table.insert(players, player.Name)
    end
    return players
end

PlayerTab:AddDropdown({
    Name = "Select Player",
    Default = LocalPlayer.Name,
    Options = updatePlayerDropdown(),
    Callback = function(value)
        local selectedPlayer = Players:FindFirstChild(value)
        if selectedPlayer and selectedPlayer.Character then
            targetPlayer = selectedPlayer
            OrionLib:MakeNotification({
                Name = "Target Changed",
                Content = "Now targeting: " .. value,
                Time = 3
            })
        end
    end
})

PlayerTab:AddButton({
    Name = "Refresh Player List",
    Callback = function()
        OrionLib:MakeNotification({
            Name = "Player List Refreshed",
            Content = #Players:GetPlayers() .. " players found",
            Time = 2
        })
    end
})

-- ===== Object Tab =====
local ObjectSection = ObjectTab:AddSection({Name = "Object Selection"})

ObjectTab:AddParagraph("Available Objects", "Select which objects to use for wings")

for _, objName in ipairs(objectList) do
    ObjectTab:AddToggle({
        Name = objName,
        Default = false,
        Callback = function(value)
            activeObjects[objName] = value
            local count = rebindObjects()
        end
    })
end

local QuickSection = ObjectTab:AddSection({Name = "Quick Actions"})

ObjectTab:AddButton({
    Name = "✓ Select All Objects",
    Callback = function()
        for objName, _ in pairs(activeObjects) do
            activeObjects[objName] = true
        end
        local count = rebindObjects()
        OrionLib:MakeNotification({
            Name = "All Objects Selected",
            Content = count .. " objects bound",
            Time = 2
        })
    end
})

ObjectTab:AddButton({
    Name = "✗ Deselect All Objects",
    Callback = function()
        for objName, _ in pairs(activeObjects) do
            activeObjects[objName] = false
        end
        rebindObjects()
        OrionLib:MakeNotification({
            Name = "All Objects Deselected",
            Content = "No objects bound",
            Time = 2
        })
    end
})

ObjectTab:AddButton({
    Name = "🔄 Refresh Objects",
    Callback = function()
        local count = rebindObjects()
        OrionLib:MakeNotification({
            Name = "Refreshed",
            Content = count .. " objects bound to wings",
            Time = 3
        })
    end
})

-- ===== Main Tab =====
local ControlSection = MainTab:AddSection({Name = "Wing Controls"})

MainTab:AddToggle({
    Name = "Enable Wings",
    Default = true,
    Callback = function(value)
        wingsEnabled = value
        if not wingsEnabled then
            freezeWings()
        end
    end
})

MainTab:AddToggle({
    Name = "Velocity Effect",
    Default = true,
    Callback = function(value)
        velocityEnabled = value
    end
})

local SpeedSection = MainTab:AddSection({Name = "Speed Settings"})

MainTab:AddSlider({
    Name = "Wing Speed",
    Min = 0.5,
    Max = 10,
    Default = 2,
    Color = sliderColor,
    Increment = 0.5,
    ValueName = "x",
    Callback = function(value)
        speed = value
    end
})

MainTab:AddSlider({
    Name = "Velocity Effect Strength",
    Min = 0,
    Max = 5,
    Default = 1,
    Color = sliderColor,
    Increment = 0.1,
    ValueName = "x",
    Callback = function(value)
        velocityMultiplier = value
    end
})

local SizeSection = MainTab:AddSection({Name = "Wing Size"})

MainTab:AddSlider({
    Name = "Flap Angle",
    Min = 10,
    Max = 90,
    Default = 30,
    Color = sliderColor,
    Increment = 5,
    ValueName = "°",
    Callback = function(value)
        angle = value
    end
})

MainTab:AddSlider({
    Name = "Wing Spacing",
    Min = 0.1,
    Max = 5,
    Default = 1,
    Color = sliderColor,
    Increment = 0.1,
    ValueName = "x",
    Callback = function(value)
        wingSpacing = value
        updateOffsets(compact)
    end
})

MainTab:AddSlider({
    Name = "Wing Length",
    Min = 1,
    Max = 50,
    Default = 5,
    Color = sliderColor,
    Increment = 1,
    ValueName = " segments",
    Callback = function(value)
        wingL = value
        createWings()
        local count = rebindObjects()
        OrionLib:MakeNotification({
            Name = "Wings Rebuilt",
            Content = count .. " objects bound",
            Time = 3
        })
    end
})

MainTab:AddSlider({
    Name = "Max Objects per Wing",
    Min = 1,
    Max = 1000,
    Default = 10,
    Color = sliderColor,
    Increment = 10,
    ValueName = " objects",
    Callback = function(value)
        maxSparklers = value
        local count = rebindObjects()
    end
})

local ModeSection = MainTab:AddSection({Name = "Mode"})

MainTab:AddToggle({
    Name = "Compact Mode (X)",
    Default = false,
    Callback = function(value)
        compact = value
        updateOffsets(compact)
    end
})

-- ===== Position Tab =====
local PositionSection = PositionTab:AddSection({Name = "Wing Position Adjustment"})

PositionTab:AddSlider({
    Name = "Left-Right Offset",
    Min = -10,
    Max = 10,
    Default = 0,
    Color = sliderColor,
    Increment = 0.1,
    ValueName = "",
    Callback = function(value)
        offsetX = value
        updateOffsets(compact)
    end
})

PositionTab:AddSlider({
    Name = "Up-Down Offset",
    Min = -10,
    Max = 10,
    Default = 0,
    Color = sliderColor,
    Increment = 0.1,
    ValueName = "",
    Callback = function(value)
        offsetY = value
        updateOffsets(compact)
    end
})

PositionTab:AddSlider({
    Name = "Front-Back Offset",
    Min = -10,
    Max = 10,
    Default = 1,
    Color = sliderColor,
    Increment = 0.1,
    ValueName = "",
    Callback = function(value)
        offsetZ = value
        updateOffsets(compact)
    end
})

PositionTab:AddButton({
    Name = "Reset Position to Default",
    Callback = function()
        offsetX = 0
        offsetY = 0
        offsetZ = 1
        updateOffsets(compact)
        OrionLib:MakeNotification({
            Name = "Position Reset",
            Content = "Reset to default position",
            Time = 2
        })
    end
})

-- ===== Rotation Tab =====
local RotationSection = RotationTab:AddSection({Name = "Object Rotation"})

RotationTab:AddSlider({
    Name = "X-Axis Rotation",
    Min = 0,
    Max = 360,
    Default = 90,
    Color = sliderColor,
    Increment = 5,
    ValueName = "°",
    Callback = function(value)
        rotationX = value
    end
})

RotationTab:AddSlider({
    Name = "Y-Axis Rotation",
    Min = 0,
    Max = 360,
    Default = 0,
    Color = sliderColor,
    Increment = 5,
    ValueName = "°",
    Callback = function(value)
        rotationY = value
    end
})

RotationTab:AddSlider({
    Name = "Z-Axis Rotation",
    Min = 0,
    Max = 360,
    Default = 90,
    Color = sliderColor,
    Increment = 5,
    ValueName = "°",
    Callback = function(value)
        rotationZ = value
    end
})

RotationTab:AddButton({
    Name = "Reset to Default (90, 0, 90)",
    Callback = function()
        rotationX = 90
        rotationY = 0
        rotationZ = 90
        OrionLib:MakeNotification({
            Name = "Rotation Reset",
            Content = "Reset to default rotation",
            Time = 2
        })
    end
})

-- ===== Initialize =====
OrionLib:Init()

task.wait(1)
local initialCount = rebindObjects()
OrionLib:MakeNotification({
    Name = "Wing System Ready",
    Content = initialCount .. " objects detected",
    Time = 5
})

-- ===== Keyboard Input =====
UserInputService.InputBegan:Connect(function(i, g)
    if g then return end
    if i.KeyCode == Enum.KeyCode.X then
        compact = not compact
        updateOffsets(compact)
    end
end)

-- ===== Animate =====
local t = 0
RunService.RenderStepped:Connect(function(dt)
    if not targetPlayer.Character then return end
    local torso = targetPlayer.Character:FindFirstChild("Torso")
    local hrp = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not torso or not hrp then return end
    
    if not wingsEnabled then
        for i, wing in ipairs(Wings) do
            if wing.Reserved and wing.Reserved.Part then
                local frozen = frozenPositions[wing.Reserved.Part]
                if frozen then
                    wing.Reserved.BP.Position = frozen.Position
                    wing.Reserved.BG.CFrame = frozen.CFrame
                end
            end
            
            for idx, sync in ipairs(wing.Sync) do
                if sync.Part then
                    local frozen = frozenPositions[sync.Part]
                    if frozen then
                        sync.BP.Position = frozen.Position
                        sync.BG.CFrame = frozen.CFrame
                    end
                end
            end
        end
        return
    end
    
    local velocityEffect = 0
    if velocityEnabled then
        velocityEffect = (hrp.Velocity.Magnitude / 40) * velocityMultiplier
    end
    
    t += dt * (speed + velocityEffect)

    for i, wing in ipairs(Wings) do
        if not wing.Reserved or not wing.Reserved.Part then continue end

        local dir = (i == 1) and 1 or -1
        local flap = math.sin(t) * math.rad(angle) * dir
        local rot = CFrame.Angles(0, 0, flap)

        wing.Handle.CFrame = torso.CFrame * offsets[i] * rot
        wing.Reserved.BP.Position = wing.Handle.Position
        
        wing.Reserved.BG.CFrame = wing.Handle.CFrame * CFrame.Angles(
            math.rad(rotationX), 
            math.rad(rotationY), 
            math.rad(rotationZ)
        )

        for idx, seg in ipairs(wing.Segments) do
            local follow = (idx == 1) and wing.Handle.CFrame or wing.Segments[idx-1].Part.CFrame
            seg.Part.CFrame = seg.Part.CFrame:Lerp(follow * offsets[i], 0.5)

            local sync = wing.Sync[idx]
            if sync and sync.Part then
                sync.BP.Position = seg.Part.Position
                
                sync.BG.CFrame = seg.Part.CFrame * CFrame.Angles(
                    math.rad(rotationX), 
                    math.rad(rotationY), 
                    math.rad(rotationZ)
                )
            end
        end
    end
end)
