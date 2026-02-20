local LIB_URL = "https://raw.githubusercontent.com/Kyypie69/Library.UI/refs/heads/main/KyypieUI.lua"
local ok, Library = pcall(function()
    local source = game:HttpGet(LIB_URL)
    if not source or source == "" then
        error("Empty response from server")
    end
    return loadstring(source)()
end)

if not ok then
    warn("Failed to load UI library: " .. tostring(Library))
    local success, result = pcall(function()
        local httpService = game:GetService("HttpService")
        local response = httpService:GetAsync(LIB_URL)
        return loadstring(response)()
    end)
    if success then
        Library = result
        ok = true
    else
        error("Failed to load UI library with fallback: " .. tostring(result))
    end
end

if not ok or not Library then
    error("Critical: Could not load UI library. Please check your internet connection.")
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")
local player = Players.LocalPlayer
local userId = player.UserId
local thumbType = Enum.ThumbnailType.HeadShot
local thumbSize = Enum.ThumbnailSize.Size420x420
local content, isReady = Players:GetUserThumbnailAsync(userId, thumbType, thumbSize)

-- Mount RNG Specific Variables
_G.MountRNGSettings = {
    autoRoll = false,
    hyperRoll = false,
    rollDelay = 0.1,
    autoUseSkill = false,
    selectedSkill = "Go Go Go",
    skillDelay = 0.5,
    autoLoot = false,
    lootDelay = 0.05, -- Faster for magnet
    lootRadius = 100,
    magnetMode = false
}

-- Remote Events Cache for Mount RNG
local MountRemoteEvents = {
    RollMount = nil,
    HyperRoll = nil,
    RequestSkillUse = nil,
    RequestLootCollect = nil
}

-- Performance Settings
_G.PerformanceSettings = {
    fpsCap = 60,
    pingStabilizer = false,
    antiLag = false,
    stableMemory = false,
    originalSettings = {}
}

-- Connections Storage
local performanceConnections = {}
local rollConnections = {}
local hyperRollConnections = {}
local skillConnections = {}
local lootConnections = {}
local performanceLoops = {}

-- Specific item names in the game
local LOOT_ITEM_NAMES = {
    "wood", "diamond", "iron", "legendary gambler potion", "stone", 
    "dragon bone", "green leaf", "dragon scale", "anime shard"
}

-- Get Nil Instances Function
function getNil(name, class)
    for _, v in next, getnilinstances() do
        if v.ClassName == class and v.Name == name then
            return v
        end
    end
end

-- Scan for Mount RNG Remote Events
function scanMountRNGRemotes()
    local remotes = {}
    
    for _, obj in pairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local name = obj.Name:lower()
            
            if name == "roll" or name == "rollmount" or name == "requestroll" or name == "rollfunction" then
                remotes.RollMount = obj
                print("Found Roll Remote: " .. obj:GetFullName())
            end
            
            if name == "hyperroll" or name == "hyper" or 
               name == "viproll" or name == "vip" or 
               name == "megaroll" or name == "mega" or 
               name == "superroll" or name == "premiumroll" or
               name == "fastroll" or name == "quickroll" then
                remotes.HyperRoll = obj
                print("Found Hyper Roll Remote: " .. obj:GetFullName())
            end
            
            if name:find("skill") or name:find("useskill") or name:find("requestskill") then
                remotes.RequestSkillUse = obj
                print("Found Skill Remote: " .. obj:GetFullName())
            end
            
            if name == "requestlootcollect" or name == "lootcollect" then
                remotes.RequestLootCollect = obj
                print("Found Loot Remote: " .. obj:GetFullName() .. " (Type: " .. obj.ClassName .. ")")
            end
        end
    end
    
    return remotes
end

MountRemoteEvents = scanMountRNGRemotes()

function findRollRemote()
    for _, obj in pairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local name = obj.Name:lower()
            if (name == "roll" or name == "rollmount" or name == "requestroll" or name == "rollfunction") and not name:find("hyper") then
                return obj
            end
        end
    end
    return nil
end

function findHyperRollRemote()
    for _, obj in pairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local name = obj.Name:lower()
            if name == "hyperroll" or name == "hyper" or 
               name == "viproll" or name == "vip" or 
               name == "megaroll" or name == "mega" or 
               name == "superroll" or name == "premiumroll" or
               name == "fastroll" or name == "quickroll" then
                return obj
            end
        end
    end
    return nil
end

function findLootRemote()
    local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
    if remotesFolder then
        local lootRemote = remotesFolder:FindFirstChild("RequestLootCollect")
        if lootRemote then
            return lootRemote
        end
    end
    
    for _, obj in pairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local name = obj.Name:lower()
            if name == "requestlootcollect" then
                return obj
            end
        end
    end
    return nil
end

-- Check if item name matches known loot items
function isLootItem(name)
    local lowerName = name:lower()
    for _, itemName in pairs(LOOT_ITEM_NAMES) do
        if lowerName:find(itemName) then
            return true
        end
    end
    return lowerName:find("loot") or lowerName:find("item") or lowerName:find("drop")
end

-- Get items in workspace
function getLootableItems()
    local items = {}
    local character = player.Character
    if not character or not character:FindFirstChild("HumanoidRootPart") then return items end
    
    local hrp = character.HumanoidRootPart
    
    for _, obj in pairs(Workspace:GetDescendants()) do
        if obj:IsDescendantOf(character) then continue end
        
        local isValidPart = false
        local itemPosition = nil
        
        if obj:IsA("BasePart") or obj:IsA("MeshPart") or obj:IsA("UnionOperation") then
            isValidPart = true
            itemPosition = obj.Position
        elseif obj:IsA("Model") and obj.PrimaryPart then
            isValidPart = true
            itemPosition = obj.PrimaryPart.Position
        end
        
        if isValidPart and itemPosition then
            local distance = (itemPosition - hrp.Position).Magnitude
            if distance <= _G.MountRNGSettings.lootRadius then
                if _G.MountRNGSettings.magnetMode or isLootItem(obj.Name) then
                    table.insert(items, obj)
                end
            end
        end
    end
    
    return items
end

-- FIXED: Properly collect item using RequestLootCollect RemoteFunction
function collectItem(item)
    if not MountRemoteEvents.RequestLootCollect then
        return false
    end
    
    local success, result = pcall(function()
        -- RequestLootCollect is a RemoteFunction - use InvokeServer
        if MountRemoteEvents.RequestLootCollect:IsA("RemoteFunction") then
            -- Try different argument patterns
            local args = {
                {item}, -- Just the item
                {item, player}, -- Item + player
                {item.Name}, -- Item name
                {item.Position}, -- Position
                {item, item.Position}, -- Item + position
                {player.UserId, item}, -- UserId + item
            }
            
            for i, argSet in ipairs(args) do
                local ok, res = pcall(function()
                    return MountRemoteEvents.RequestLootCollect:InvokeServer(unpack(argSet))
                end)
                
                if ok then
                    print("✓ Collected with args " .. i .. ": " .. item.Name)
                    return true
                end
            end
            
            return false
        else
            -- It's a RemoteEvent - use FireServer
            MountRemoteEvents.RequestLootCollect:FireServer(item)
            return true
        end
    end)
    
    return success and result
end

-- MAGNET: Collect all items rapidly
function magnetCollectAll()
    if not MountRemoteEvents.RequestLootCollect then
        MountRemoteEvents.RequestLootCollect = findLootRemote()
    end
    
    local items = getLootableItems()
    if #items == 0 then return 0 end
    
    print("🧲 Magnet: Collecting " .. #items .. " items...")
    local collected = 0
    
    for _, item in pairs(items) do
        if collectItem(item) then
            collected = collected + 1
        end
        task.wait(0.01) -- Very fast
    end
    
    print("🧲 Magnet: Collected " .. collected .. "/" .. #items .. " items")
    return collected
end

-- Auto Loot Function
function startAutoLoot()
    for _, conn in pairs(lootConnections) do
        if conn then 
            pcall(function() 
                if typeof(conn) == "thread" then
                    coroutine.close(conn)
                end
            end)
        end
    end
    lootConnections = {}
    
    if not _G.MountRNGSettings.autoLoot then return end
    
    if not MountRemoteEvents.RequestLootCollect then
        MountRemoteEvents.RequestLootCollect = findLootRemote()
    end
    
    print("Starting Auto Loot... Magnet: " .. tostring(_G.MountRNGSettings.magnetMode))
    
    local lootThread = task.spawn(function()
        while _G.MountRNGSettings.autoLoot do
            local success, err = pcall(function()
                if _G.MountRNGSettings.magnetMode then
                    -- Magnet mode: Collect all at once rapidly
                    magnetCollectAll()
                    task.wait(0.5) -- Wait between magnet pulses
                else
                    -- Normal mode: Collect one by one
                    local items = getLootableItems()
                    for _, item in pairs(items) do
                        if not _G.MountRNGSettings.autoLoot then break end
                        collectItem(item)
                        task.wait(_G.MountRNGSettings.lootDelay)
                    end
                end
            end)
            
            if not success then
                warn("Auto Loot Error: " .. tostring(err))
            end
            
            task.wait(_G.MountRNGSettings.magnetMode and 0.5 or _G.MountRNGSettings.lootDelay)
        end
        print("Auto Loot stopped")
    end)
    
    table.insert(lootConnections, lootThread)
    
    game:GetService("StarterGui"):SetCore("SendNotification",{
        Title = _G.MountRNGSettings.magnetMode and "🧲 MAGNET ACTIVE" or "Auto Loot Started",
        Text = _G.MountRNGSettings.magnetMode and "Rapid collection enabled!" or "Collecting items...",
        Duration = 2
    })
end

-- FIXED: FPS Cap with proper implementation
function setFpsCap(cap)
    cap = tonumber(cap) or 60
    _G.PerformanceSettings.fpsCap = cap
    
    pcall(function()
        if setfpscap then
            setfpscap(cap)
            print("FPS Cap set to: " .. cap)
        else
            -- Alternative: Use RunService for frame limiting
            if performanceLoops.fpsCap then
                performanceLoops.fpsCap:Disconnect()
            end
            
            local lastFrame = tick()
            performanceLoops.fpsCap = RunService.RenderStepped:Connect(function()
                local current = tick()
                local delta = current - lastFrame
                local targetDelta = 1 / cap
                
                if delta < targetDelta then
                    task.wait(targetDelta - delta)
                end
                lastFrame = tick()
            end)
        end
    end)
end

-- FIXED: Anti Lag - Actually reduces graphics settings
function setAntiLag(enabled)
    _G.PerformanceSettings.antiLag = enabled
    
    pcall(function()
        if enabled then
            -- Save original settings
            _G.PerformanceSettings.originalSettings.qualityLevel = settings().Rendering.QualityLevel
            _G.PerformanceSettings.originalSettings.shadows = Lighting.GlobalShadows
            _G.PerformanceSettings.originalSettings.terrainDetail = workspace.Terrain.Decoration
            _G.PerformanceSettings.originalSettings.particles = true
            
            -- Reduce quality
            settings().Rendering.QualityLevel = 1
            Lighting.GlobalShadows = false
            Lighting.ShadowSoftness = 0
            workspace.Terrain.Decoration = false
            
            -- Disable particles
            for _, obj in pairs(Workspace:GetDescendants()) do
                if obj:IsA("ParticleEmitter") or obj:IsA("Trail") then
                    obj.Enabled = false
                end
            end
            
            -- Disable expensive effects
            for _, effect in pairs(Lighting:GetChildren()) do
                if effect:IsA("PostEffect") then
                    effect.Enabled = false
                end
            end
            
            print("Anti Lag: Enabled - Graphics reduced")
        else
            -- Restore original settings
            if _G.PerformanceSettings.originalSettings.qualityLevel then
                settings().Rendering.QualityLevel = _G.PerformanceSettings.originalSettings.qualityLevel
            end
            Lighting.GlobalShadows = _G.PerformanceSettings.originalSettings.shadows ~= false
            workspace.Terrain.Decoration = _G.PerformanceSettings.originalSettings.terrainDetail ~= false
            
            print("Anti Lag: Disabled - Graphics restored")
        end
    end)
end

-- FIXED: Ping Stabilizer - Adjusts based on ping
function setPingStabilizer(enabled)
    _G.PerformanceSettings.pingStabilizer = enabled
    
    if enabled then
        if performanceLoops.ping then
            performanceLoops.ping:Disconnect()
        end
        
        performanceLoops.ping = task.spawn(function()
            while _G.PerformanceSettings.pingStabilizer do
                local ping = Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
                
                if ping > 200 then
                    -- High ping - reduce activity
                    _G.MountRNGSettings.lootDelay = math.max(0.2, _G.MountRNGSettings.lootDelay)
                    _G.MountRNGSettings.rollDelay = math.max(0.5, _G.MountRNGSettings.rollDelay)
                    print("Ping Stabilizer: High ping (" .. math.floor(ping) .. "ms) - Reduced activity")
                elseif ping > 100 then
                    -- Medium ping
                    _G.MountRNGSettings.lootDelay = math.max(0.1, _G.MountRNGSettings.lootDelay)
                    _G.MountRNGSettings.rollDelay = math.max(0.2, _G.MountRNGSettings.rollDelay)
                end
                
                task.wait(5) -- Check every 5 seconds
            end
        end)
        
        print("Ping Stabilizer: Enabled")
    else
        if performanceLoops.ping then
            performanceLoops.ping = nil
        end
        print("Ping Stabilizer: Disabled")
    end
end

-- FIXED: Stable Memory - Actually cleans up memory
function setStableMemory(enabled)
    _G.PerformanceSettings.stableMemory = enabled
    
    if enabled then
        if performanceLoops.memory then
            performanceLoops.memory:Disconnect()
        end
        
        performanceLoops.memory = task.spawn(function()
            while _G.PerformanceSettings.stableMemory do
                -- Clean up nil instances
                for _, obj in pairs(workspace:GetDescendants()) do
                    if obj:IsA("BasePart") and obj.Parent == nil then
                        obj:Destroy()
                    end
                end
                
                -- Clean up unused textures/decals
                for _, obj in pairs(workspace:GetDescendants()) do
                    if (obj:IsA("Texture") or obj:IsA("Decal")) and obj.Transparency == 1 then
                        obj:Destroy()
                    end
                end
                
                -- Force garbage collection
                for i = 1, 3 do
                    collectgarbage("collect")
                    task.wait(0.1)
                end
                
                local memory = collectgarbage("count") / 1024
                print("Memory cleaned: " .. string.format("%.2f", memory) .. " MB")
                
                task.wait(30) -- Clean every 30 seconds
            end
        end)
        
        print("Stable Memory: Enabled - Cleaning every 30s")
    else
        if performanceLoops.memory then
            performanceLoops.memory = nil
        end
        print("Stable Memory: Disabled")
    end
end

function useSkill(skillName)
    skillName = skillName or _G.MountRNGSettings.selectedSkill or "Go Go Go"
    
    local success, err = pcall(function()
        if MountRemoteEvents.RequestSkillUse then
            MountRemoteEvents.RequestSkillUse:FireServer(skillName)
        else
            local combatFolder = ReplicatedStorage:FindFirstChild("Combat") or
                                ReplicatedStorage:FindFirstChild("CombatFolder") or
                                ReplicatedStorage:FindFirstChild("Skills")
            
            if combatFolder then
                local skillRemote = combatFolder:FindFirstChild("RequestSkillUse") or
                                   combatFolder:FindFirstChild("UseSkill")
                if skillRemote then
                    skillRemote:FireServer(skillName)
                    MountRemoteEvents.RequestSkillUse = skillRemote
                end
            end
        end
    end)
end

function startAutoUseSkill()
    for _, conn in pairs(skillConnections) do
        if conn then 
            pcall(function() 
                if typeof(conn) == "thread" then
                    coroutine.close(conn)
                end
            end)
        end
    end
    skillConnections = {}
    
    if not _G.MountRNGSettings.autoUseSkill then return end
    
    local skillThread = task.spawn(function()
        while _G.MountRNGSettings.autoUseSkill do
            pcall(function()
                useSkill(_G.MountRNGSettings.selectedSkill)
            end)
            task.wait(_G.MountRNGSettings.skillDelay)
        end
    end)
    
    table.insert(skillConnections, skillThread)
end

function startAutoRoll()
    for _, conn in pairs(rollConnections) do
        if conn then 
            pcall(function() 
                if typeof(conn) == "thread" then
                    coroutine.close(conn)
                end
            end)
        end
    end
    rollConnections = {}
    
    if not _G.MountRNGSettings.autoRoll then return end
    
    local rollRemote = findRollRemote()
    if not rollRemote then
        game:GetService("StarterGui"):SetCore("SendNotification",{
            Title = "Auto Roll Error",
            Text = "Roll remote not found!",
            Duration = 3
        })
        _G.MountRNGSettings.autoRoll = false
        return
    end
    
    MountRemoteEvents.RollMount = rollRemote
    
    local rollThread = task.spawn(function()
        while _G.MountRNGSettings.autoRoll do
            pcall(function()
                if MountRemoteEvents.RollMount then
                    if MountRemoteEvents.RollMount:IsA("RemoteFunction") then
                        MountRemoteEvents.RollMount:InvokeServer()
                    else
                        MountRemoteEvents.RollMount:FireServer()
                    end
                end
            end)
            task.wait(_G.MountRNGSettings.rollDelay)
        end
    end)
    
    table.insert(rollConnections, rollThread)
end

function startHyperRoll()
    for _, conn in pairs(hyperRollConnections) do
        if conn then 
            pcall(function() 
                if typeof(conn) == "thread" then
                    coroutine.close(conn)
                end
            end)
        end
    end
    hyperRollConnections = {}
    
    if not _G.MountRNGSettings.hyperRoll then return end
    
    local hyperRemote = findHyperRollRemote()
    if not hyperRemote then
        game:GetService("StarterGui"):SetCore("SendNotification",{
            Title = "Hyper Roll Error",
            Text = "Hyper roll remote not found!",
            Duration = 3
        })
        _G.MountRNGSettings.hyperRoll = false
        return
    end
    
    MountRemoteEvents.HyperRoll = hyperRemote
    
    local hyperThread = task.spawn(function()
        while _G.MountRNGSettings.hyperRoll do
            pcall(function()
                if MountRemoteEvents.HyperRoll then
                    if MountRemoteEvents.HyperRoll:IsA("RemoteFunction") then
                        MountRemoteEvents.HyperRoll:InvokeServer()
                    else
                        MountRemoteEvents.HyperRoll:FireServer()
                    end
                end
            end)
            task.wait(_G.MountRNGSettings.rollDelay * 0.5)
        end
    end)
    
    table.insert(hyperRollConnections, hyperThread)
end

-- Initialize
game:GetService("StarterGui"):SetCore("SendNotification",{  
    Title = "MOUNT RNG HUB",     
    Text = "Welcome to Mount RNG!",
    Duration = 3,
})

task.wait(3)

game:GetService("StarterGui"):SetCore("SendNotification",{  
    Title = "Hello ✨",     
    Text = player.Name,
    Icon = content,
    Duration = 2,
})

local Window = Library:CreateWindow({
    Title = "MOUNT RNG | KYYY HUB",
    SubTitle = "Made | by Markyy",
    Size = UDim2.fromOffset(480, 420),
    TabWidth = 130,
    Theme = "Veinyx",
    Acrylic = false,
})

local RollingTab    = Window:AddTab({ Title = "Rolling",       Icon = "box" })
local SkillsTab     = Window:AddTab({ Title = "Skills",        Icon = "sword" })
local MiscTab       = Window:AddTab({ Title = "Misc",          Icon = "menu" })
local PerfTab       = Window:AddTab({ Title = "Performance",   Icon = "settings" })

-- ROLLING TAB
local rollSection = RollingTab:AddSection("Auto Rolling")

rollSection:AddToggle("AutoRollToggle", {
    Title = "Auto Roll",
    Description = "Automatically roll for mounts",
    Default = false,
    Callback = function(state)
        _G.MountRNGSettings.autoRoll = state
        if state then
            startAutoRoll()
        else
            for _, conn in pairs(rollConnections) do
                if conn then 
                    pcall(function() 
                        if typeof(conn) == "thread" then
                            coroutine.close(conn)
                        end
                    end)
                end
            end
            rollConnections = {}
        end
    end
})

rollSection:AddToggle("HyperRollToggle", {
    Title = "Hyper Roll",
    Description = "Auto hyper/vip roll (requires gamepass)",
    Default = false,
    Callback = function(state)
        _G.MountRNGSettings.hyperRoll = state
        if state then
            startHyperRoll()
        else
            for _, conn in pairs(hyperRollConnections) do
                if conn then 
                    pcall(function() 
                        if typeof(conn) == "thread" then
                            coroutine.close(conn)
                        end
                    end)
                end
            end
            hyperRollConnections = {}
        end
    end
})

rollSection:AddSlider("RollDelaySlider", {
    Title = "Roll Delay",
    Description = "Delay between rolls",
    Default = 0.1,
    Min = 0.05,
    Max = 1,
    Rounding = 2
}):OnChanged(function(value)
    _G.MountRNGSettings.rollDelay = value
end)

-- SKILLS TAB
local skillsSection = SkillsTab:AddSection("Auto Skill Features")

skillsSection:AddToggle("AutoUseSkillToggle", {
    Title = "Auto Use Skill",
    Description = "Automatically use selected skill",
    Default = false,
    Callback = function(state)
        _G.MountRNGSettings.autoUseSkill = state
        if state then
            startAutoUseSkill()
        else
            for _, conn in pairs(skillConnections) do
                if conn then 
                    pcall(function() 
                        if typeof(conn) == "thread" then
                            coroutine.close(conn)
                        end
                    end)
                end
            end
            skillConnections = {}
        end
    end
})

skillsSection:AddDropdown("SkillSelector", {
    Title = "Select Skill",
    Values = {"Go Go Go", "No Brakes"},
    Default = "Go Go Go",
    Callback = function(value)
        _G.MountRNGSettings.selectedSkill = value
    end
})

skillsSection:AddSlider("SkillDelaySlider", {
    Title = "Skill Delay",
    Default = 0.5,
    Min = 0.1,
    Max = 3,
    Rounding = 2
}):OnChanged(function(value)
    _G.MountRNGSettings.skillDelay = value
end)

-- MISC TAB - MAGNET SYSTEM
local miscSection = MiscTab:AddSection("🧲 MAGNET AUTO LOOT")

miscSection:AddToggle("MagnetModeToggle", {
    Title = "🧲 MAGNET MODE",
    Description = "Rapid auto-collect all items (like Magnet Gamepass)",
    Default = false,
    Callback = function(state)
        _G.MountRNGSettings.magnetMode = state
        if _G.MountRNGSettings.autoLoot then
            startAutoLoot()
        end
        game:GetService("StarterGui"):SetCore("SendNotification",{
            Title = state and "🧲 MAGNET ON" or "MAGNET OFF",
            Text = state and "Rapid collection active!" or "Normal mode",
            Duration = 2
        })
    end
})

miscSection:AddToggle("AutoLootToggle", {
    Title = "Auto Loot Items",
    Description = "Automatically collect nearby items",
    Default = false,
    Callback = function(state)
        _G.MountRNGSettings.autoLoot = state
        if state then
            startAutoLoot()
        else
            for _, conn in pairs(lootConnections) do
                if conn then 
                    pcall(function() 
                        if typeof(conn) == "thread" then
                            coroutine.close(conn)
                        end
                    end)
                end
            end
            lootConnections = {}
        end
    end
})

miscSection:AddSlider("LootRadiusSlider", {
    Title = "Magnet Radius",
    Description = "Collection radius in studs",
    Default = 100,
    Min = 50,
    Max = 500,
    Rounding = 0
}):OnChanged(function(value)
    _G.MountRNGSettings.lootRadius = value
end)

miscSection:AddSlider("LootDelaySlider", {
    Title = "Collection Speed",
    Description = "Lower = faster (Magnet mode ignores this)",
    Default = 0.05,
    Min = 0.01,
    Max = 1,
    Rounding = 2
}):OnChanged(function(value)
    _G.MountRNGSettings.lootDelay = value
end)

miscSection:AddDropdown("LootItemSelector", {
    Title = "Item Filter",
    Description = "Select specific items (ignored in Magnet mode)",
    Values = {"All", "Wood", "Diamond", "Iron", "Legendary Gambler Potion", "Stone", "Dragon Bone", "Green Leaf", "Dragon Scale", "Anime Shard"},
    Default = "All",
    Callback = function(value)
        _G.MountRNGSettings.selectedLootItem = value
    end
})

miscSection:AddButton({
    Title = "🧲 Test Magnet Now",
    Description = "Collect all nearby items once",
    Callback = function()
        local count = magnetCollectAll()
        game:GetService("StarterGui"):SetCore("SendNotification",{
            Title = "Magnet Test",
            Text = "Collected " .. count .. " items!",
            Duration = 2
        })
    end
})

miscSection:AddButton({
    Title = "Scan Remotes",
    Description = "Rescan for remote events",
    Callback = function()
        MountRemoteEvents = scanMountRNGRemotes()
        game:GetService("StarterGui"):SetCore("SendNotification",{
            Title = "Scan Complete",
            Text = "Check console for results",
            Duration = 2
        })
    end
})

-- PERFORMANCE TAB - FIXED
local perfSection = PerfTab:AddSection("⚡ Performance Settings")

perfSection:AddSlider("FpsSlider", {
    Title = "FPS Cap",
    Description = "Limit FPS (requires setfpscap)",
    Default = 60,
    Min = 30,
    Max = 240,
    Rounding = 0,
    Callback = function(value)
        setFpsCap(value)
    end
})

perfSection:AddToggle("PingStabilizerToggle", {
    Title = "Ping Stabilizer",
    Description = "Auto-adjust based on ping",
    Default = false,
    Callback = function(state)
        setPingStabilizer(state)
    end
})

perfSection:AddToggle("AntiLagToggle", {
    Title = "Anti Lag",
    Description = "Reduce graphics quality",
    Default = false,
    Callback = function(state)
        setAntiLag(state)
    end
})

perfSection:AddToggle("StableMemoryToggle", {
    Title = "Stable Memory",
    Description = "Auto cleanup every 30s",
    Default = false,
    Callback = function(state)
        setStableMemory(state)
    end
})

-- Apply initial FPS cap
setFpsCap(60)

print("=== MOUNT RNG HUB LOADED ===")
print("✓ Magnet system ready")
print("✓ Performance features active")
