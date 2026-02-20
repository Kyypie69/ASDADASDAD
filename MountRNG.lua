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
    lootDelay = 0.1,
    lootRadius = 100, -- Increased for magnet effect
    magnetMode = false, -- New magnet mode
    autoCollectAll = false
}

-- Remote Events Cache for Mount RNG
local MountRemoteEvents = {
    RollMount = nil,
    HyperRoll = nil,
    RequestSkillUse = nil,
    RequestLootCollect = nil,
    MagnetCollect = nil, -- Possible magnet remote
    AutoCollect = nil    -- Alternative name
}

-- Performance Settings
_G.PerformanceSettings = {
    fpsCap = 120,
    pingStabilizer = false,
    antiLag = false,
    stableMemory = false
}

-- Connections Storage
local performanceConnections = {}
local rollConnections = {}
local hyperRollConnections = {}
local skillConnections = {}
local lootConnections = {}

-- Specific item names in the game
local LOOT_ITEM_NAMES = {
    "wood", "diamond", "iron", "legendary gambler potion", "stone", 
    "dragon bone", "green leaf", "dragon scale", "anime shard",
    "loot", "item", "drop", "collectible", "chest", "coin", "gem", "orb"
}

-- Get Nil Instances Function
function getNil(name, class)
    for _, v in next, getnilinstances() do
        if v.ClassName == class and v.Name == name then
            return v
        end
    end
end

-- Scan for Mount RNG Remote Events including Magnet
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
            
            -- Loot remotes
            if name == "requestlootcollect" or name == "lootcollect" then
                remotes.RequestLootCollect = obj
                print("Found Loot Remote: " .. obj:GetFullName() .. " (Type: " .. obj.ClassName .. ")")
            elseif name:find("loot") or name:find("collect") or name:find("pickup") or 
               name:find("grab") or name:find("claim") or name:find("getitem") then
                if not remotes.RequestLootCollect then
                    remotes.RequestLootCollect = obj
                    print("Found Loot Remote (fallback): " .. obj:GetFullName() .. " (Type: " .. obj.ClassName .. ")")
                end
            end
            
            -- Magnet/AutoCollect remotes
            if name:find("magnet") or name:find("autocollect") or name:find("autoloot") or
               name:find("collectall") or name:find("lootall") then
                remotes.MagnetCollect = obj
                print("Found Magnet Remote: " .. obj:GetFullName() .. " (Type: " .. obj.ClassName .. ")")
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
                print("Found Roll Remote: " .. obj:GetFullName())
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
                print("Found Hyper Roll Remote: " .. obj:GetFullName())
                return obj
            end
        end
    end
    
    local folders = {"Remotes", "Events", "MountRNG", "Mounts", "Shop", "Rolling"}
    for _, folderName in pairs(folders) do
        local folder = ReplicatedStorage:FindFirstChild(folderName)
        if folder then
            for _, obj in pairs(folder:GetDescendants()) do
                if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
                    local name = obj.Name:lower()
                    if name:find("hyper") or name:find("vip") or name:find("mega") or name:find("super") then
                        print("Found Hyper Roll Remote in " .. folderName .. ": " .. obj:GetFullName())
                        return obj
                    end
                end
            end
        end
    end
    
    return nil
end

function findLootRemote()
    local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
    if remotesFolder then
        local lootRemote = remotesFolder:FindFirstChild("RequestLootCollect") or
                          remotesFolder:FindFirstChild("LootCollect") or
                          remotesFolder:FindFirstChild("CollectLoot")
        if lootRemote then
            print("Found Loot Remote in Remotes folder: " .. lootRemote:GetFullName() .. " (Type: " .. lootRemote.ClassName .. ")")
            return lootRemote
        end
    end
    
    for _, obj in pairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local name = obj.Name:lower()
            if name == "requestlootcollect" then
                print("Found Loot Remote: " .. obj:GetFullName() .. " (Type: " .. obj.ClassName .. ")")
                return obj
            end
        end
    end
    
    for _, obj in pairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local name = obj.Name:lower()
            if name:find("loot") and (name:find("collect") or name:find("request")) then
                print("Found Loot Remote (fallback): " .. obj:GetFullName() .. " (Type: " .. obj.ClassName .. ")")
                return obj
            end
        end
    end
    
    return nil
end

-- Find Magnet Remote
function findMagnetRemote()
    for _, obj in pairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local name = obj.Name:lower()
            if name:find("magnet") or name:find("autocollect") or name:find("autoloot") then
                print("Found Magnet Remote: " .. obj:GetFullName() .. " (Type: " .. obj.ClassName .. ")")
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
    
    return false
end

-- Get ALL items in workspace (for magnet mode)
function getAllLootableItems()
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
            -- In magnet mode, collect everything within radius
            if _G.MountRNGSettings.magnetMode then
                local distance = (itemPosition - hrp.Position).Magnitude
                if distance <= _G.MountRNGSettings.lootRadius then
                    table.insert(items, obj)
                end
            elseif isLootItem(obj.Name) then
                local distance = (itemPosition - hrp.Position).Magnitude
                if distance <= _G.MountRNGSettings.lootRadius then
                    table.insert(items, obj)
                end
            end
        end
    end
    
    return items
end

-- Find ProximityPrompt or ClickDetector on item
function findInteractionPrompt(item)
    local prompt = item:FindFirstChildOfClass("ProximityPrompt")
    if prompt then return prompt, "ProximityPrompt" end
    
    local clickDetector = item:FindFirstChildOfClass("ClickDetector")
    if clickDetector then return clickDetector, "ClickDetector" end
    
    for _, child in pairs(item:GetDescendants()) do
        if child:IsA("ProximityPrompt") then
            return child, "ProximityPrompt"
        elseif child:IsA("ClickDetector") then
            return child, "ClickDetector"
        end
    end
    
    if item:IsA("Model") and item.PrimaryPart then
        prompt = item.PrimaryPart:FindFirstChildOfClass("ProximityPrompt")
        if prompt then return prompt, "ProximityPrompt" end
        
        clickDetector = item.PrimaryPart:FindFirstChildOfClass("ClickDetector")
        if clickDetector then return clickDetector, "ClickDetector" end
    end
    
    return nil, nil
end

-- MAGNET MODE: Collect all items at once
function magnetCollect()
    if not MountRemoteEvents.RequestLootCollect then
        MountRemoteEvents.RequestLootCollect = findLootRemote()
    end
    
    local items = getAllLootableItems()
    if #items == 0 then return end
    
    print("Magnet: Found " .. #items .. " items to collect")
    
    -- Try to use RequestLootCollect with all items
    if MountRemoteEvents.RequestLootCollect then
        local success, err = pcall(function()
            if MountRemoteEvents.RequestLootCollect:IsA("RemoteFunction") then
                -- Try collecting all items at once
                MountRemoteEvents.RequestLootCollect:InvokeServer(items)
            else
                -- Fire for each item rapidly (magnet effect)
                for _, item in pairs(items) do
                    MountRemoteEvents.RequestLootCollect:FireServer(item)
                    task.wait(0.01) -- Very fast
                end
            end
        end)
        
        if success then
            print("Magnet: Collected " .. #items .. " items via remote")
            return
        end
    end
    
    -- Fallback: Use proximity prompts rapidly
    for _, item in pairs(items) do
        local prompt, promptType = findInteractionPrompt(item)
        if prompt then
            if promptType == "ProximityPrompt" then
                fireproximityprompt(prompt)
            elseif promptType == "ClickDetector" then
                fireclickdetector(prompt)
            end
        end
        task.wait(0.01)
    end
end

-- Collect single item
function collectItem(item)
    local success, err = pcall(function()
        local prompt, promptType = findInteractionPrompt(item)
        if prompt then
            if promptType == "ProximityPrompt" then
                fireproximityprompt(prompt)
                return true
            elseif promptType == "ClickDetector" then
                fireclickdetector(prompt)
                return true
            end
        end
        
        if MountRemoteEvents.RequestLootCollect then
            if MountRemoteEvents.RequestLootCollect:IsA("RemoteFunction") then
                MountRemoteEvents.RequestLootCollect:InvokeServer(item)
            else
                MountRemoteEvents.RequestLootCollect:FireServer(item)
            end
            return true
        end
        
        return false
    end)
    
    return success
end

-- Auto Loot Function with Magnet Support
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
    
    MountRemoteEvents.MagnetCollect = findMagnetRemote()
    
    print("Starting Auto Loot...")
    print("Magnet Mode: " .. tostring(_G.MountRNGSettings.magnetMode))
    
    local lootThread = task.spawn(function()
        while _G.MountRNGSettings.autoLoot do
            local success, err = pcall(function()
                if _G.MountRNGSettings.magnetMode then
                    -- Magnet mode: Collect all items rapidly
                    magnetCollect()
                else
                    -- Normal mode: Collect one by one
                    local items = getAllLootableItems()
                    
                    for _, item in pairs(items) do
                        if not _G.MountRNGSettings.autoLoot then break end
                        
                        if _G.MountRNGSettings.selectedLootItem ~= "All" then
                            local itemName = item.Name:lower()
                            local selectedName = _G.MountRNGSettings.selectedLootItem:lower()
                            
                            local isMatch = false
                            for _, knownName in pairs(LOOT_ITEM_NAMES) do
                                if itemName:find(knownName) and selectedName:find(knownName) then
                                    isMatch = true
                                    break
                                end
                            end
                            
                            if not isMatch and not itemName:find(selectedName) then
                                continue
                            end
                        end
                        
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
        Title = "Auto Loot",
        Text = _G.MountRNGSettings.magnetMode and "MAGNET MODE ACTIVATED!" or "Auto loot started!",
        Duration = 2
    })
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
                                   combatFolder:FindFirstChild("UseSkill") or
                                   combatFolder:FindFirstChild("SkillRequest")
                if skillRemote then
                    skillRemote:FireServer(skillName)
                    MountRemoteEvents.RequestSkillUse = skillRemote
                end
            else
                for _, obj in pairs(ReplicatedStorage:GetDescendants()) do
                    if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
                        local name = obj.Name:lower()
                        if name:find("skill") and (name:find("use") or name:find("request")) then
                            obj:FireServer(skillName)
                            MountRemoteEvents.RequestSkillUse = obj
                            return
                        end
                    end
                end
            end
        end
    end)
    
    if not success then
        warn("UseSkill Error: " .. tostring(err))
    end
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
            local success, err = pcall(function()
                useSkill(_G.MountRNGSettings.selectedSkill)
            end)
            
            if not success then
                warn("Auto Use Skill Error: " .. tostring(err))
            end
            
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
            Text = "Roll remote not found! Click 'Scan Remotes'.",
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
    print("Auto Roll started")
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
            Text = "Hyper roll remote not found! Try scanning or check gamepass.",
            Duration = 3
        })
        _G.MountRNGSettings.hyperRoll = false
        return
    end
    
    MountRemoteEvents.HyperRoll = hyperRemote
    
    game:GetService("StarterGui"):SetCore("SendNotification",{
        Title = "Hyper Roll",
        Text = "Hyper roll started!",
        Duration = 2
    })
    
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
        print("Hyper Roll stopped")
    end)
    
    table.insert(hyperRollConnections, hyperThread)
end

function setFpsCap(cap)
    cap = tonumber(cap) or 120
    pcall(function()
        if setfpscap then
            setfpscap(cap)
        end
    end)
end

function cleanupMemory()
    pcall(function()
        for _, obj in pairs(workspace:GetDescendants()) do
            if obj:IsA("BasePart") and obj.Parent == nil then
                obj:Destroy()
            end
        end
        for i = 1, 3 do
            collectgarbage("collect")
            task.wait(0.1)
        end
    end)
end

function startPerformanceLoop()
    for _, conn in pairs(performanceConnections) do
        if conn then conn:Disconnect() end
    end
    performanceConnections = {}
    
    table.insert(performanceConnections, RunService.Heartbeat:Connect(function()
        local currentTime = tick()
        if _G.PerformanceSettings.stableMemory then
            if currentTime % 30 < 1 then
                cleanupMemory()
            end
        end
    end))
end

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
    Size = UDim2.fromOffset(480, 380),
    TabWidth = 130,
    Theme = "Veinyx",
    Acrylic = false,
})

local RollingTab    = Window:AddTab({ Title = "Rolling",       Icon = "box" })
local SkillsTab     = Window:AddTab({ Title = "Skills",        Icon = "sword" })
local MiscTab       = Window:AddTab({ Title = "Misc",          Icon = "menu" })
local PerfTab       = Window:AddTab({ Title = "Performance",   Icon = "settings" })

local rollSection = RollingTab:AddSection("Auto Rolling")

_G.MountRNGSettings.autoRoll = false
_G.MountRNGSettings.hyperRoll = false
_G.MountRNGSettings.rollDelay = 0.1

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

local RollDelaySlider = rollSection:AddSlider("RollDelaySlider", {
    Title = "Roll Delay",
    Description = "Delay between rolls (seconds)",
    Default = 0.1,
    Min = 0.05,
    Max = 1,
    Rounding = 1,
    Compact = false
})

RollDelaySlider:OnChanged(function(value)
    _G.MountRNGSettings.rollDelay = value
end)

RollDelaySlider:SetValue(0.1)

local skillsSection = SkillsTab:AddSection("Auto Skill Features")

_G.MountRNGSettings.autoUseSkill = false
_G.MountRNGSettings.selectedSkill = "Go Go Go"
_G.MountRNGSettings.skillDelay = 0.5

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
    Description = "Choose which skill to auto use",
    Values = {"Go Go Go", "No Brakes"},
    Default = "Go Go Go",
    Callback = function(value)
        _G.MountRNGSettings.selectedSkill = value
        print("Selected skill: " .. value)
    end
})

local SkillDelaySlider = skillsSection:AddSlider("SkillDelaySlider", {
    Title = "Skill Delay",
    Description = "Delay between skill uses (seconds)",
    Default = 0.5,
    Min = 0.1,
    Max = 3,
    Rounding = 2,
    Compact = false
})

SkillDelaySlider:OnChanged(function(value)
    _G.MountRNGSettings.skillDelay = value
    if _G.MountRNGSettings.autoUseSkill then
        startAutoUseSkill()
    end
end)

SkillDelaySlider:SetValue(0.5)

skillsSection:AddButton({
    Title = "Test Skill",
    Description = "Test skill usage once",
    Callback = function()
        useSkill(_G.MountRNGSettings.selectedSkill)
        game:GetService("StarterGui"):SetCore("SendNotification",{
            Title = "Skill Test",
            Text = "Used skill: " .. _G.MountRNGSettings.selectedSkill,
            Duration = 2
        })
    end
})

local miscSection = MiscTab:AddSection("🧲 MAGNET AUTO LOOT SYSTEM")

-- MAGNET MODE TOGGLE
miscSection:AddToggle("MagnetModeToggle", {
    Title = "🧲 MAGNET MODE",
    Description = "Auto-collect ALL items rapidly (like Magnet Gamepass)",
    Default = false,
    Callback = function(state)
        _G.MountRNGSettings.magnetMode = state
        if _G.MountRNGSettings.autoLoot then
            -- Restart auto loot to apply magnet mode
            startAutoLoot()
        end
        game:GetService("StarterGui"):SetCore("SendNotification",{
            Title = state and "MAGNET ON" or "MAGNET OFF",
            Text = state and "Rapid collection activated!" or "Normal mode restored",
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
    Description = "Collection radius in studs (default: 100)",
    Default = 100,
    Min = 50,
    Max = 500,
    Rounding = 0,
    Callback = function(value)
        _G.MountRNGSettings.lootRadius = value
    end
})

miscSection:AddSlider("LootDelaySlider", {
    Title = "Collection Speed",
    Description = "Delay between collections (lower = faster)",
    Default = 0.1,
    Min = 0.01,
    Max = 1,
    Rounding = 2,
    Callback = function(value)
        _G.MountRNGSettings.lootDelay = value
    end
})

miscSection:AddDropdown("LootItemSelector", {
    Title = "Item Filter",
    Description = "Select specific items (All = everything)",
    Values = {"All", "Wood", "Diamond", "Iron", "Legendary Gambler Potion", "Stone", "Dragon Bone", "Green Leaf", "Dragon Scale", "Anime Shard"},
    Default = "All",
    Callback = function(value)
        _G.MountRNGSettings.selectedLootItem = value
        print("Loot filter: " .. value)
    end
})

miscSection:AddButton({
    Title = "🔍 Find Magnet Remote",
    Description = "Search for magnet/autocollect remote",
    Callback = function()
        MountRemoteEvents.MagnetCollect = findMagnetRemote()
        if MountRemoteEvents.MagnetCollect then
            game:GetService("StarterGui"):SetCore("SendNotification",{
                Title = "Magnet Remote Found!",
                Text = MountRemoteEvents.MagnetCollect.Name,
                Duration = 2
            })
        else
            game:GetService("StarterGui"):SetCore("SendNotification",{
                Title = "No Magnet Remote",
                Text = "Using fallback method instead",
                Duration = 2
            })
        end
    end
})

miscSection:AddButton({
    Title = "🧲 Test Magnet",
    Description = "Collect all nearby items once",
    Callback = function()
        magnetCollect()
        game:GetService("StarterGui"):SetCore("SendNotification",{
            Title = "Magnet Test",
            Text = "Check console for results",
            Duration = 2
        })
    end
})

miscSection:AddButton({
    Title = "Scan All Remotes",
    Description = "Rescan for all remote events",
    Callback = function()
        MountRemoteEvents = scanMountRNGRemotes()
        game:GetService("StarterGui"):SetCore("SendNotification",{
            Title = "Scan Complete",
            Text = "Check console for found remotes",
            Duration = 2
        })
    end
})

local perfSection = PerfTab:AddSection("Performance Settings")

local FpsSlider = perfSection:AddSlider("FpsSlider", {
    Title = "FPS Cap",
    Description = "Limit FPS for performance",
    Default = 120,
    Min = 30,
    Max = 240,
    Rounding = 0,
    Callback = function(value)
        _G.PerformanceSettings.fpsCap = value
        setFpsCap(value)
    end
})

perfSection:AddToggle("PingStabilizerToggle", {
    Title = "Ping Stabilizer",
    Description = "Stabilize connection based on ping",
    Default = false,
    Callback = function(state)
        _G.PerformanceSettings.pingStabilizer = state
    end
})

perfSection:AddToggle("AntiLagToggle", {
    Title = "Anti Lag",
    Description = "Reduce visual effects",
    Default = false,
    Callback = function(state)
        _G.PerformanceSettings.antiLag = state
    end
})

perfSection:AddToggle("StableMemoryToggle", {
    Title = "Stable Memory",
    Description = "Auto cleanup memory",
    Default = false,
    Callback = function(state)
        _G.PerformanceSettings.stableMemory = state
    end
})

startPerformanceLoop()
setFpsCap(_G.PerformanceSettings.fpsCap)

print("=== MOUNT RNG HUB LOADED ===")
print("Magnet Gamepass simulation ready!")
print("Use '🧲 MAGNET MODE' for rapid auto-collection")
