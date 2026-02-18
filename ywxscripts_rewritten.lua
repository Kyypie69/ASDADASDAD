-- Survive Zombie Arena Script - WORKING VERSION
-- Kill Aura [Tool] - Auto shoot when gun equipped
-- Safe AFK Tweening - Fly around map loop

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
   Name = "ywxscripts rewritten",
   Icon = 0,
   LoadingTitle = "ywxscripts",
   LoadingSubtitle = "rewritten",
   Theme = "Default",
   DisableRayfieldPrompts = false,
   DisableBuildWarnings = false,
   ConfigurationSaving = {
      Enabled = true,
      FolderName = "ywxscripts",
      FileName = "config"
   },
   Discord = {
      Enabled = true,
      Invite = "KvyRj49XGs",
      RememberJoins = true
   },
   KeySystem = false
})

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- Settings
local Settings = {
    KillAura = false,
    KillAuraRange = 100,
    TargetAmount = 10,
    SafeAFK = false,
    SkipVote = false,
    InfiniteJump = false,
    Noclip = false,
    WalkSpeedEnabled = false,
    WalkSpeed = 16,
    TeleportWalk = false,
    Fly = false,
    FlySpeed = 100,
    AimPart = "Head",
    AutoAim = false,
    ExecutionMultiplier = 1,
    AFKLoopSpeed = 2,
    CurrentTarget = nil,
    FlyConnection = nil,
    NoclipConnection = nil,
    SafeSpots = {}
}

-- Remotes
local Remotes = {}

-- Utility Functions
local function GetChar()
    return LocalPlayer.Character
end

local function GetHumanoid()
    local char = GetChar()
    return char and char:FindFirstChildOfClass("Humanoid")
end

local function GetRoot()
    local c = GetChar()
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function GetTool()
    local c = GetChar()
    if not c then return nil end
    return c:FindFirstChildOfClass("Tool")
end

local function IsGun(tool)
    if not tool then return false end
    if tool:FindFirstChild("GunConfig") or tool:FindFirstChild("Ammo") or tool:FindFirstChild("Fire") then
        return true
    end

    local name = tool.Name:lower()
    return name:find("gun") or name:find("pistol") or name:find("rifle") or name:find("shotgun") or name:find("smg") or name:find("sniper")
end

-- Zombie Detection
local function GetZombies()
    local list = {}
    local playerChars = {}

    for _, p in pairs(Players:GetPlayers()) do
        if p.Character then
            playerChars[p.Character] = true
        end
    end

    local folders = {"ZombieModels", "Zombies", "Enemies", "Mobs", "NPCs", "Zombies_Local", "SpawnedZombies"}

    for _, folderName in ipairs(folders) do
        local folder = Workspace:FindFirstChild(folderName)
        if folder then
            for _, obj in pairs(folder:GetChildren()) do
                if obj:IsA("Model") and not playerChars[obj] then
                    local hrp = obj:FindFirstChild("HumanoidRootPart")
                    local hum = obj:FindFirstChildOfClass("Humanoid")
                    if hrp and hum and hum.Health > 0 then
                        table.insert(list, obj)
                    end
                end
            end
        end
    end

    for _, obj in pairs(Workspace:GetChildren()) do
        if obj:IsA("Model") and not playerChars[obj] and obj ~= LocalPlayer.Character then
            local name = obj.Name:lower()
            if name:find("zombie") or name:find("enemy") or name:find("mob") then
                local hrp = obj:FindFirstChild("HumanoidRootPart")
                local hum = obj:FindFirstChildOfClass("Humanoid")
                if hrp and hum and hum.Health > 0 then
                    local found = false
                    for _, z in ipairs(list) do
                        if z == obj then
                            found = true
                            break
                        end
                    end
                    if not found then
                        table.insert(list, obj)
                    end
                end
            end
        end
    end

    return list
end

local function GetClosestZombie()
    local closest, minDist = nil, math.huge
    local root = GetRoot()
    if not root then return nil end

    for _, z in ipairs(GetZombies()) do
        local hrp = z:FindFirstChild("HumanoidRootPart")
        if hrp then
            local dist = (hrp.Position - root.Position).Magnitude
            if dist < minDist then
                minDist = dist
                closest = z
            end
        end
    end
    return closest, minDist
end

local function GetZombiesInRange(range)
    local list = {}
    local root = GetRoot()
    if not root then return list end

    for _, z in ipairs(GetZombies()) do
        local hrp = z:FindFirstChild("HumanoidRootPart")
        if hrp then
            local dist = (hrp.Position - root.Position).Magnitude
            if dist <= (range or Settings.KillAuraRange) then
                table.insert(list, z)
            end
        end
    end
    return list
end

local function GetAimPos(zombie)
    if not zombie then return nil end
    local part = zombie:FindFirstChild(Settings.AimPart) or zombie:FindFirstChild("Head") or zombie:FindFirstChild("HumanoidRootPart")
    return part and part.Position
end

-- Find Remotes
local function FindRemotes()
    for _, v in pairs(ReplicatedStorage:GetDescendants()) do
        if v:IsA("RemoteEvent") then
            local name = v.Name
            if name == "GunFire" then
                Remotes.GunFire = v
            elseif name == "BulletBroadcast" then
                Remotes.BulletBroadcast = v
            elseif name == "GunHit" then
                Remotes.GunHit = v
            elseif name == "ZombieDamage" then
                Remotes.ZombieDamage = v
            elseif name == "ZombieHit" then
                Remotes.ZombieHit = v
            elseif name == "SkipVote" then
                Remotes.SkipVote = v
            end
        end
    end
end

-- KILL AURA [TOOL] - Auto shoot when gun equipped and zombies in range
local function AutoShoot()
    if not Settings.KillAura then return end

    local tool = GetTool()
    if not tool or not IsGun(tool) then return end

    local zombies = GetZombiesInRange(Settings.KillAuraRange)
    if #zombies == 0 then return end

    local count = 0
    for _, z in ipairs(zombies) do
        if count >= Settings.TargetAmount then break end

        local pos = GetAimPos(z)
        if not pos then continue end

        local hrp = z:FindFirstChild("HumanoidRootPart")
        if not hrp then continue end

        local originalCF = Camera.CFrame
        Camera.CFrame = CFrame.new(Camera.CFrame.Position, pos)

        for _ = 1, Settings.ExecutionMultiplier do
            pcall(function()
                tool:Activate()
                if tool:FindFirstChild("Fire") then
                    tool.Fire:FireServer(pos)
                end
            end)
        end

        pcall(function() if Remotes.GunFire then Remotes.GunFire:FireServer(pos) end end)
        pcall(function() if Remotes.BulletBroadcast then Remotes.BulletBroadcast:FireServer(pos) end end)
        pcall(function() if Remotes.GunHit then Remotes.GunHit:FireServer(z, hrp, pos) end end)
        pcall(function() if Remotes.ZombieDamage then Remotes.ZombieDamage:FireServer(z, pos, 999999) end end)
        pcall(function() if Remotes.ZombieHit then Remotes.ZombieHit:FireServer(z) end end)

        if not Settings.AutoAim then
            Camera.CFrame = originalCF
        end

        count = count + 1
        task.wait(0.05)
    end
end

-- SAFE AFK TWEENING - Fly around map in loop
local function GenerateSafeSpots()
    local spots = {}
    local root = GetRoot()
    if not root then return spots end

    local basePos = root.Position

    for i = 1, 8 do
        local angle = (i / 8) * math.pi * 2
        local radius = 100
        local x = basePos.X + math.cos(angle) * radius
        local z = basePos.Z + math.sin(angle) * radius
        local y = basePos.Y + 50

        table.insert(spots, Vector3.new(x, y, z))
    end

    for _ = 1, 4 do
        table.insert(spots, basePos + Vector3.new(
            math.random(-100, 100),
            50 + math.random(0, 30),
            math.random(-100, 100)
        ))
    end

    return spots
end

local currentSpotIndex = 1

local function DoAFKLoop()
    if not Settings.SafeAFK then return end

    local root = GetRoot()
    if not root then return end

    if #Settings.SafeSpots == 0 then
        Settings.SafeSpots = GenerateSafeSpots()
    end

    local spot = Settings.SafeSpots[currentSpotIndex]
    if not spot then
        currentSpotIndex = 1
        spot = Settings.SafeSpots[1]
    end

    local isSafe = true
    for _, z in ipairs(GetZombies()) do
        local zhrp = z:FindFirstChild("HumanoidRootPart")
        if zhrp then
            local dist = (zhrp.Position - spot).Magnitude
            if dist < 30 then
                isSafe = false
                break
            end
        end
    end

    if not isSafe then
        spot = spot + Vector3.new(0, 20, 0)
    end

    local tween = TweenService:Create(
        root,
        TweenInfo.new(Settings.AFKLoopSpeed, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
        { CFrame = CFrame.new(spot) }
    )
    tween:Play()

    currentSpotIndex = currentSpotIndex + 1
    if currentSpotIndex > #Settings.SafeSpots then
        currentSpotIndex = 1
    end
end

-- Fly System
local function ToggleFly(enabled)
    if enabled then
        local root = GetRoot()
        local hum = GetHumanoid()
        if not root or not hum then return end

        hum.PlatformStand = true

        local bodyGyro = Instance.new("BodyGyro")
        bodyGyro.P = 9e4
        bodyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
        bodyGyro.CFrame = root.CFrame
        bodyGyro.Parent = root

        local bodyVel = Instance.new("BodyVelocity")
        bodyVel.Velocity = Vector3.new(0, 0, 0)
        bodyVel.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        bodyVel.Parent = root

        Settings.FlyConnection = RunService.RenderStepped:Connect(function()
            if not Settings.Fly then
                if bodyGyro then bodyGyro:Destroy() end
                if bodyVel then bodyVel:Destroy() end
                if hum then hum.PlatformStand = false end
                return
            end

            local camCF = Camera.CFrame
            local moveDir = Vector3.new(0, 0, 0)

            if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + camCF.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - camCF.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - camCF.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + camCF.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir = moveDir + Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then moveDir = moveDir - Vector3.new(0, 1, 0) end

            if moveDir.Magnitude > 0 then
                moveDir = moveDir.Unit * Settings.FlySpeed
            end

            if bodyVel then bodyVel.Velocity = moveDir end
            if bodyGyro then bodyGyro.CFrame = camCF end
        end)
    else
        if Settings.FlyConnection then
            Settings.FlyConnection:Disconnect()
            Settings.FlyConnection = nil
        end

        local root = GetRoot()
        local hum = GetHumanoid()
        if root then
            for _, child in pairs(root:GetChildren()) do
                if child:IsA("BodyGyro") or child:IsA("BodyVelocity") then
                    child:Destroy()
                end
            end
        end
        if hum then hum.PlatformStand = false end
    end
end

-- Noclip
local function ToggleNoclip(enabled)
    if enabled then
        Settings.NoclipConnection = RunService.Stepped:Connect(function()
            if not Settings.Noclip then return end
            local char = GetChar()
            if char then
                for _, part in pairs(char:GetDescendants()) do
                    if part:IsA("BasePart") then
                        part.CanCollide = false
                    end
                end
            end
        end)
    else
        if Settings.NoclipConnection then
            Settings.NoclipConnection:Disconnect()
            Settings.NoclipConnection = nil
        end

        local char = GetChar()
        if char then
            for _, part in pairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = true
                end
            end
        end
    end
end

-- Infinite Jump
UserInputService.JumpRequest:Connect(function()
    if Settings.InfiniteJump then
        local hum = GetHumanoid()
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end)

-- WalkSpeed
local function UpdateWalkSpeed()
    local hum = GetHumanoid()
    if hum then
        if Settings.WalkSpeedEnabled then
            hum.WalkSpeed = Settings.WalkSpeed
        else
            hum.WalkSpeed = 16
        end
    end
end

-- Initialize
task.spawn(function()
    repeat
        FindRemotes()
        task.wait(1)
    until Remotes.GunFire or Remotes.ZombieDamage
    print("Survive Zombie Arena remotes loaded")
end)

-- Main Loops
RunService.RenderStepped:Connect(function()
    if Settings.AutoAim then
        local target = GetClosestZombie()
        if target then
            Settings.CurrentTarget = target
            local pos = GetAimPos(target)
            if pos then
                Camera.CFrame = CFrame.new(Camera.CFrame.Position, pos)
            end
        end
    end

    if Settings.WalkSpeedEnabled then
        UpdateWalkSpeed()
    end

    if Settings.SkipVote and Remotes.SkipVote then
        pcall(function() Remotes.SkipVote:FireServer() end)
    end
end)

-- Kill Aura Loop
task.spawn(function()
    while true do
        if Settings.KillAura then
            AutoShoot()
        end
        task.wait(0.1)
    end
end)

-- Safe AFK Loop
task.spawn(function()
    while true do
        if Settings.SafeAFK then
            DoAFKLoop()
            task.wait(Settings.AFKLoopSpeed + 0.5)
        else
            task.wait(1)
        end
    end
end)

-- UI TABS
local MainTab = Window:CreateTab("Main", "crosshair")
local PlayerTab = Window:CreateTab("Player", "user")
local MiscTab = Window:CreateTab("Misc", "settings")

MainTab:CreateSection("Combat")

MainTab:CreateToggle({
    Name = "Kill Aura [Tool]",
    CurrentValue = false,
    Flag = "KillAuraToggle",
    Callback = function(v)
        Settings.KillAura = v
        Rayfield:Notify({ Title = "Kill Aura", Content = v and "ON - Equip gun to auto shoot" or "OFF", Duration = 2 })
    end
})

MainTab:CreateSlider({
    Name = "Target Amount",
    Range = {1, 50},
    Increment = 1,
    Suffix = "",
    CurrentValue = 10,
    Flag = "TargetAmountSlider",
    Callback = function(v) Settings.TargetAmount = v end
})

MainTab:CreateSlider({
    Name = "Kill Aura Range",
    Range = {10, 500},
    Increment = 10,
    Suffix = "studs",
    CurrentValue = 100,
    Flag = "KillAuraRangeSlider",
    Callback = function(v) Settings.KillAuraRange = v end
})

MainTab:CreateSlider({
    Name = "Execution Multiplier",
    Range = {1, 10},
    Increment = 1,
    Suffix = "x",
    CurrentValue = 1,
    Flag = "ExecutionMultSlider",
    Callback = function(v) Settings.ExecutionMultiplier = v end
})

MainTab:CreateToggle({
    Name = "Safe AFK-Tweening",
    CurrentValue = false,
    Flag = "SafeAFKToggle",
    Callback = function(v)
        Settings.SafeAFK = v
        if v then
            Settings.SafeSpots = GenerateSafeSpots()
        end
        Rayfield:Notify({ Title = "Safe AFK", Content = v and "ON - Flying around map" or "OFF", Duration = 2 })
    end
})

MainTab:CreateSlider({
    Name = "AFK Loop Speed",
    Range = {1, 5},
    Increment = 0.5,
    Suffix = "s",
    CurrentValue = 2,
    Flag = "AFKSpeedSlider",
    Callback = function(v) Settings.AFKLoopSpeed = v end
})

MainTab:CreateToggle({
    Name = "Skip Vote",
    CurrentValue = false,
    Flag = "SkipVoteToggle",
    Callback = function(v) Settings.SkipVote = v end
})

PlayerTab:CreateSection("Movement")

PlayerTab:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfJumpToggle",
    Callback = function(v) Settings.InfiniteJump = v end
})

PlayerTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "NoclipToggle",
    Callback = function(v)
        Settings.Noclip = v
        ToggleNoclip(v)
        Rayfield:Notify({ Title = "Noclip", Content = v and "ON" or "OFF", Duration = 2 })
    end
})

PlayerTab:CreateToggle({
    Name = "Use WalkSpeed",
    CurrentValue = false,
    Flag = "WalkSpeedToggle",
    Callback = function(v)
        Settings.WalkSpeedEnabled = v
        UpdateWalkSpeed()
    end
})

PlayerTab:CreateSlider({
    Name = "WalkSpeed",
    Range = {16, 100},
    Increment = 1,
    Suffix = "",
    CurrentValue = 16,
    Flag = "WalkSpeedSlider",
    Callback = function(v)
        Settings.WalkSpeed = v
        UpdateWalkSpeed()
    end
})

PlayerTab:CreateToggle({
    Name = "Use Teleport Walk",
    CurrentValue = false,
    Flag = "TeleportWalkToggle",
    Callback = function(v) Settings.TeleportWalk = v end
})

PlayerTab:CreateToggle({
    Name = "Fly",
    CurrentValue = false,
    Flag = "FlyToggle",
    Callback = function(v)
        Settings.Fly = v
        ToggleFly(v)
        Rayfield:Notify({ Title = "Fly", Content = v and "ON" or "OFF", Duration = 2 })
    end
})

PlayerTab:CreateSlider({
    Name = "Fly Speed",
    Range = {10, 500},
    Increment = 10,
    Suffix = "",
    CurrentValue = 100,
    Flag = "FlySpeedSlider",
    Callback = function(v) Settings.FlySpeed = v end
})

MiscTab:CreateButton({
    Name = "Count Zombies",
    Callback = function()
        local z = GetZombies()
        Rayfield:Notify({ Title = "Zombies", Content = "Found: " .. #z .. " zombies", Duration = 3 })
    end
})

MiscTab:CreateButton({
    Name = "Regenerate Safe Spots",
    Callback = function()
        Settings.SafeSpots = GenerateSafeSpots()
        Rayfield:Notify({ Title = "Safe AFK", Content = "Generated " .. #Settings.SafeSpots .. " safe spots", Duration = 2 })
    end
})

-- Anti-AFK
LocalPlayer.Idled:Connect(function()
    VirtualUser:Button2Down(Vector2.new(0, 0), Camera.CFrame)
    task.wait(1)
    VirtualUser:Button2Up(Vector2.new(0, 0), Camera.CFrame)
end)

Rayfield:Notify({ Title = "ywxscripts rewritten", Content = "v0.0.3 | Kill Aura + Safe AFK loaded!", Duration = 5 })
