-- Flow.cc | Project Delta (7336302630)
-- LinoriaLib 3-Column Edition

-- Cleanup previous instance if re-executed
if getgenv then
    if getgenv().FlowCC_Library then
        pcall(function() getgenv().FlowCC_Library:Unload() end)
        getgenv().FlowCC_Library = nil
    end
    if getgenv().FlowCC_Unload then
        pcall(getgenv().FlowCC_Unload)
    end
end

--// Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

--// Executor Capability Helpers
local _hookmetamethod = hookmetamethod
local _getnamecallmethod = getnamecallmethod
local _setnamecallmethod = setnamecallmethod
local _newcclosure = newcclosure or function(fn) return fn end
local _getgc = getgc
local _mousemoverel = mousemoverel
local _gethui = gethui
local _Drawing = Drawing
local DefaultDrawFont = (_Drawing and _Drawing.Fonts and (_Drawing.Fonts.Monospace or _Drawing.Fonts.Plex or _Drawing.Fonts.UI)) or 2

--// Resource Tracking & Cleanup State
local State = {
    Unloaded = false,
    Connections = {},
    Drawings = {},
    ScreenGuis = {},
    Highlights = {},
    Resolver = {},
    ActiveShots = {},
    InternalSending = false,
    SavedAmmo = {},
    SavedWeapons = {},
    SavedSettingsModules = {},
    SavedLighting = nil,
    LightingCaptured = false,
    SavedNoFog = {},
    SavedClouds = {},
    SavedLeaves = {},
    SavedScreenEffects = {},
    SavedHitboxes = {},
    SavedNecks = {},
    SavedNeckByModel = {},
    FreeCamMode = nil,
    SavedGunParts = {},
    SavedArmParts = {},
    SavedBodyParts = {},
    SavedVmShirts = {},
    FpsObject = nil,
    OriginalHook = nil,
    OriginalCreateBullet = nil,
    BulletModule = nil,
    LastSilentResult = nil,
    CachedSilentAim = nil,
    LastAimbotResult = nil,
    SavedFpsProps = {},
    SavedMovementMod = nil,
    SavedMovementModHrp = nil,
    HookedMoveModHrp = nil,
    InternalMoveModSetting = false,
    SavedFpsMoveMod = nil,
    SavedFpsMoveOwner = nil,
    HookedSprings = {},
    SavedFireModes = {},
    LastWeaponObj = nil,
    LastViewModelItem = nil,
    BaseWeaponOffset = nil,
    IntendedSprint = false,
    PendingNotifications = {},
    PendingSounds = {},
    HitLogEntries = {},
    SoundAssetFailed = {},
    ReportedErrors = {},
    CachedAIModels = {},
    AIScanned = false,
    CachedWorkspaceModels = {},
    WorkspaceScanned = false,
    PartCache = {},
    RSPlayerCache = {},
    RSUacCache = {},
    PlayerCharCache = {},
    BallisticsCache = nil,
    LastBallisticsTick = 0,
    CharParts = {},
    CharPartsOwner = nil,
    WeaponCache = {},
    LastFpsScanTick = 0,
    FpsScanRunning = false,
    LastUnbindTick = 0,
    LastScreenFxTick = 0,
    LastMuzzleTick = 0,
    LastLightingTick = 0,
    LastWalkTick = 0,
    LastInvTick = 0,
    LastInvPlr = nil,
    LastInvSize = nil,
    LastChamsTick = 0,
    LastChamWeapon = nil,
    HadBodyChams = false,
}

local function ReportErrorOnce(tag, err)
    local key = tostring(tag) .. ":" .. tostring(err)
    if not State.ReportedErrors[key] then
        State.ReportedErrors[key] = true
        warn("[Flow.cc] " .. key)
    end
end

local function TrackConnection(conn)
    if conn then
        table.insert(State.Connections, conn)
    end
    return conn
end

local function NewDrawing(kind, props)
    if not _Drawing then return nil end
    local ok, obj = pcall(_Drawing.new, kind)
    if not ok or not obj then return nil end
    if props then
        for k, v in pairs(props) do
            pcall(function() obj[k] = v end)
        end
    end
    State.Drawings[obj] = true
    return obj
end

--// Remotes & Game References
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FireProjectileRemote = Remotes:WaitForChild("FireProjectile")
local VisualProjectileRemote = Remotes:WaitForChild("VisualProjectile")
local ProjectileInflictRemote = Remotes:WaitForChild("ProjectileInflict")
local ErrorLogRemote1 = Remotes:FindFirstChild("ЕrrorLog")
local ErrorLogRemote2 = Remotes:FindFirstChild("ЕrrrorLog")
local UACRemote = Remotes:FindFirstChild("UAC")

local RSPlayers = ReplicatedStorage:WaitForChild("Players")
local AmmoTypesFolder = ReplicatedStorage:WaitForChild("AmmoTypes")
local RangedWeaponsFolder = ReplicatedStorage:WaitForChild("RangedWeapons")
local ItemsListFolder = ReplicatedStorage:WaitForChild("ItemsList")
local SkinsFolder = ReplicatedStorage:FindFirstChild("Skins")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local FunctionLibraryExtension
pcall(function()
    FunctionLibraryExtension = require(ModulesFolder:WaitForChild("FunctionLibraryExtension"))
end)

--// LinoriaLib Loader & 3-Column Extension
local LinoriaMirrors = {
    "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/",
    "https://raw.githubusercontent.com/mstudio45/LinoriaLib/main/",
    "https://cdn.jsdelivr.net/gh/violin-suzutsuki/LinoriaLib@main/",
    "https://cdn.jsdelivr.net/gh/mstudio45/LinoriaLib@main/",
}
local function FetchHttpText(url)
    local lastErr = nil
    local okGet, src = pcall(function() return game:HttpGet(url) end)
    if okGet and type(src) == "string" and #src > 32 then
        return src, nil
    end
    lastErr = okGet and ("HttpGet len=" .. tostring(type(src) == "string" and #src or type(src))) or tostring(src)

    local reqFn = request or http_request or (syn and syn.request) or (http and http.request)
    if type(reqFn) == "function" then
        local okReq, res = pcall(reqFn, { Url = url, Method = "GET" })
        if okReq and type(res) == "table" and type(res.Body) == "string" and #res.Body > 32 then
            return res.Body, nil
        end
        lastErr = okReq and ("request status=" .. tostring(type(res) == "table" and res.StatusCode or type(res))) or tostring(res)
    end
    return nil, lastErr
end

local function LoadLinoria(relPath)
    local errs = {}
    for _, base in ipairs(LinoriaMirrors) do
        local src, fetchErr = FetchHttpText(base .. relPath)
        if src then
            local fn, compileErr = loadstring(src)
            if type(fn) == "function" then
                local okRun, res = pcall(fn)
                if okRun and type(res) == "table" then
                    return res, nil
                end
                table.insert(errs, base .. " -> run: " .. tostring(okRun and type(res) or res))
            else
                table.insert(errs, base .. " -> compile: " .. tostring(compileErr))
            end
        else
            table.insert(errs, base .. " -> " .. tostring(fetchErr))
        end
    end
    return nil, table.concat(errs, " | ")
end

local Library, linoriaErr = LoadLinoria("Library.lua")
if not Library then
    Library = (getgenv and getgenv().Library) or _G.Library
end
assert(type(Library) == "table", "[Flow.cc] Failed to load LinoriaLib Library.lua: " .. tostring(linoriaErr))
local ThemeManager = LoadLinoria("addons/ThemeManager.lua")
local SaveManager = LoadLinoria("addons/SaveManager.lua")

local Toggles = Library.Toggles or (getgenv and getgenv().Toggles) or _G.Toggles or {}
local Options = Library.Options or (getgenv and getgenv().Options) or _G.Options or {}
if getgenv then
    getgenv().FlowCC_Library = Library
    getgenv().Library = Library
    getgenv().Toggles = Toggles
    getgenv().Options = Options
end
_G.Toggles = Toggles
_G.Options = Options

local Window = Library:CreateWindow({
    Title = "Flow.cc",
    Center = true,
    AutoShow = true,
    Size = UDim2.fromOffset(780, 600),
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

local function EnableThreeColumns(tab)
    if not tab then return tab end
    local ok = pcall(function()
        -- Create a temporary left groupbox to discover the exact Tab frame & ScrollingFrame columns
        local probeName = "__FlowProbe_" .. tostring(math.random(1000, 9999))
        local probeBox = tab:AddLeftGroupbox(probeName)
        -- Walk up to the direct child of the ScrollingFrame
        local leftColumn = nil
        local tabFrame = nil
        local cur = probeBox and probeBox.Container
        while cur and cur.Parent do
            if cur.Parent:IsA("ScrollingFrame") then
                leftColumn = cur.Parent
                tabFrame = leftColumn.Parent
                cur:Destroy()
                break
            end
            cur = cur.Parent
        end

        if not (leftColumn and tabFrame) then return end

        local rightColumn = nil
        for _, child in ipairs(tabFrame:GetChildren()) do
            if child:IsA("ScrollingFrame") and child ~= leftColumn then
                rightColumn = child
                break
            end
        end
        if not rightColumn then return end

        -- Resize Left and Right columns to 1/3 width
        leftColumn.Position = UDim2.new(0, 8, 0, 8)
        leftColumn.Size = UDim2.new(0.333, -10, 1, -16)

        rightColumn.Position = UDim2.new(0.666, 2, 0, 8)
        rightColumn.Size = UDim2.new(0.334, -10, 1, -16)

        -- Create Middle column matching Left column styling
        local middleColumn = leftColumn:Clone()
        middleColumn.Name = "MiddleSide"
        for _, child in ipairs(middleColumn:GetChildren()) do
            if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
                child:Destroy()
            end
        end
        middleColumn.Position = UDim2.new(0.333, 4, 0, 8)
        middleColumn.Size = UDim2.new(0.333, -10, 1, -16)
        middleColumn.Parent = tabFrame

        local midLayout = middleColumn:FindFirstChildOfClass("UIListLayout")
        if midLayout then
            local function syncCanvas()
                middleColumn.CanvasSize = UDim2.fromOffset(0, midLayout.AbsoluteContentSize.Y + 12)
            end
            syncCanvas()
            TrackConnection(midLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncCanvas))
        end

        -- Clean probe registry references if any
        if tab.Groupboxes then
            tab.Groupboxes[probeName] = nil
        end

        function tab:AddMiddleGroupbox(name)
            local before = {}
            for _, child in ipairs(leftColumn:GetChildren()) do
                before[child] = true
            end
            local gb = self:AddLeftGroupbox(name)
            for _, child in ipairs(leftColumn:GetChildren()) do
                if not before[child] and not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
                    child.Parent = middleColumn
                    break
                end
            end
            return gb
        end
    end)

    if not ok or not tab.AddMiddleGroupbox then
        function tab:AddMiddleGroupbox(name)
            return self:AddLeftGroupbox(name)
        end
    end
    return tab
end

--// Create Tabs (exact structure from promt.txt)
local Tabs = {
    Combat  = EnableThreeColumns(Window:AddTab("Combat")),
    ESP     = EnableThreeColumns(Window:AddTab("Esp")),
    World   = EnableThreeColumns(Window:AddTab("World")),
    Misc    = EnableThreeColumns(Window:AddTab("Misc")),
    Setting = Window:AddTab("Setting"),
}

--============================================================================--
-- UI CONSTRUCTION (Strictly matching promt.txt)
--============================================================================--

do
--// TAB: COMBAT
local G_SilentAim = Tabs.Combat:AddLeftGroupbox("Silent Aim")
G_SilentAim:AddToggle("SilentAimEnable", { Text = "Silent Aim Enable", Default = false })
G_SilentAim:AddToggle("SilentAimVisCheck", { Text = "Visible Check", Default = false })
G_SilentAim:AddToggle("SilentAimWallbang", { Text = "Wallbangs", Default = false })
G_SilentAim:AddDropdown("SilentAimTargetPart", {
    Values = { "Head", "Humanoid", "Random" },
    Default = 1,
    Multi = false,
    Text = "Target Part",
})
G_SilentAim:AddSlider("SilentAimHitChance", {
    Text = "Hit Chance",
    Default = 100,
    Min = 1,
    Max = 100,
    Rounding = 0,
    Suffix = "%",
})

local G_SilentFov = Tabs.Combat:AddLeftGroupbox("Silent Aim Fov&Target Line")
G_SilentFov:AddToggle("SilentFovEnable", { Text = "Fov Enable", Default = false })
    :AddColorPicker("SilentFovColor", { Default = Color3.fromRGB(255, 255, 255), Title = "Fov Color" })
G_SilentFov:AddSlider("SilentFovRadius", { Text = "Fov Size", Default = 150, Min = 20, Max = 600, Rounding = 0 })
G_SilentFov:AddDropdown("SilentFovType", { Values = { "Center", "Mouse" }, Default = 1, Multi = false, Text = "Fov Type" })
G_SilentFov:AddDropdown("SilentFovColorCustom", { Values = { "Solid", "Lgbt+", "Basic" }, Default = 1, Multi = false, Text = "Fov Color Custom" })
G_SilentFov:AddToggle("SilentTargetLineEnable", { Text = "Target Line", Default = false })
    :AddColorPicker("SilentTargetLineColor", { Default = Color3.fromRGB(255, 85, 85), Title = "Target Line Color" })
G_SilentFov:AddDropdown("SilentTargetLineType", { Values = { "Gun", "Screen" }, Default = 1, Multi = false, Text = "Target Line" })

local G_Aimbot = Tabs.Combat:AddMiddleGroupbox("Aimbot&Legit")
G_Aimbot:AddToggle("AimbotEnable", { Text = "Aimbot Enable", Default = false })
    :AddKeyPicker("AimbotKey", { Default = "MB2", Mode = "Hold", Text = "Aimbot Key", NoUI = false })
G_Aimbot:AddToggle("AimbotVisCheck", { Text = "Visible Check", Default = false })
G_Aimbot:AddDropdown("AimbotType", { Values = { "Mouse", "Camera" }, Default = 1, Multi = false, Text = "Aimbot Type" })
G_Aimbot:AddSlider("AimbotSmooth", { Text = "Smooth", Default = 25, Min = 1, Max = 100, Rounding = 0, Suffix = "%" })
G_Aimbot:AddDropdown("AimbotTargetPart", { Values = { "Head", "Humanoid" }, Default = 1, Multi = false, Text = "Target Part" })

local G_AimbotFov = Tabs.Combat:AddMiddleGroupbox("Aimbot Fov&Target Line")
G_AimbotFov:AddToggle("AimbotFovEnable", { Text = "Fov Enable", Default = false })
    :AddColorPicker("AimbotFovColor", { Default = Color3.fromRGB(130, 190, 255), Title = "Fov Color" })
G_AimbotFov:AddSlider("AimbotFovRadius", { Text = "Fov Size", Default = 120, Min = 20, Max = 600, Rounding = 0 })
G_AimbotFov:AddDropdown("AimbotFovType", { Values = { "Center", "Mouse" }, Default = 1, Multi = false, Text = "Fov Type" })
G_AimbotFov:AddDropdown("AimbotFovColorCustom", { Values = { "Solid", "Lgbt+", "Basic" }, Default = 1, Multi = false, Text = "Fov Color Custom" })
G_AimbotFov:AddToggle("AimbotTargetLineEnable", { Text = "Target Line", Default = false })
    :AddColorPicker("AimbotTargetLineColor", { Default = Color3.fromRGB(130, 190, 255), Title = "Target Line Color" })
G_AimbotFov:AddDropdown("AimbotTargetLineType", { Values = { "Gun", "Screen" }, Default = 1, Multi = false, Text = "Target Line" })

local G_GunMods = Tabs.Combat:AddRightGroupbox("Gun Mods")
G_GunMods:AddToggle("ModInstantHit", { Text = "Instant Hit", Default = false })
G_GunMods:AddToggle("ModInfiniteRange", { Text = "Shoot Range Long Infinite", Default = false })
G_GunMods:AddToggle("ModNoBulletDrop", { Text = "No Bullet Drop", Default = false })
G_GunMods:AddToggle("ModNoSpread", { Text = "No Spread", Default = false })
G_GunMods:AddToggle("ModNoRecoil", { Text = "No Recoil", Default = false })
G_GunMods:AddToggle("ModNoGunBob", { Text = "No Gun Bob", Default = false })
G_GunMods:AddToggle("ModInstantAim", { Text = "Instant Aim", Default = false })
G_GunMods:AddToggle("ModInstantEquip", { Text = "Instant Equip", Default = false })
G_GunMods:AddToggle("ModNoAimTilt", { Text = "No Aim Tilt", Default = false })
G_GunMods:AddToggle("ModForceAuto", { Text = "Force Auto", Default = false })
G_GunMods:AddToggle("ModShootRunning", { Text = "Shoot While Running", Default = false })
G_GunMods:AddToggle("ModReloadRunning", { Text = "Reload While Running", Default = false })
G_GunMods:AddToggle("ModNoScreenEffect", { Text = "No Screen Effect", Default = false })
G_GunMods:AddToggle("ModNoMuzzle", { Text = "No Muzzle", Default = false })

--// TAB: ESP
local G_EspBox = Tabs.ESP:AddLeftGroupbox("Box")
G_EspBox:AddToggle("EspBoxEnable", { Text = "Box Enable", Default = false })
    :AddColorPicker("EspBoxColor", { Default = Color3.fromRGB(255, 255, 255), Title = "Box Color" })
G_EspBox:AddDropdown("EspBoxType", { Values = { "Corner", "Box", "3D" }, Default = 1, Multi = false, Text = "Box Type" })
G_EspBox:AddToggle("EspAI", { Text = "AI", Default = false })
G_EspBox:AddToggle("EspHealthBar", { Text = "Health Bar", Default = false })
G_EspBox:AddToggle("EspBoxOutline", { Text = "Box Outline", Default = true })
G_EspBox:AddToggle("EspFillEnable", { Text = "Fill Enable", Default = false })
    :AddColorPicker("EspFillColor", { Default = Color3.fromRGB(220, 120, 160), Title = "Fill Color", Transparency = 0.45 })
G_EspBox:AddToggle("EspFillAnimated", { Text = "Fill Animated+Color", Default = false })
    :AddColorPicker("EspFillAnimatedColor", { Default = Color3.fromRGB(110, 125, 210), Title = "Fill Animated Color", Transparency = 0.45 })

local G_ViewModels = Tabs.ESP:AddLeftGroupbox("ViewModels")
G_ViewModels:AddSlider("ViewModelX", { Text = "Custom X offset", Default = 0, Min = -5, Max = 5, Rounding = 2 })
G_ViewModels:AddSlider("ViewModelY", { Text = "Custom Y offset", Default = 0, Min = -5, Max = 5, Rounding = 2 })
G_ViewModels:AddSlider("ViewModelZ", { Text = "Custom Z offset", Default = 0, Min = -5, Max = 5, Rounding = 2 })

local G_EspInfo = Tabs.ESP:AddMiddleGroupbox("Name&Distance&Weapon")
G_EspInfo:AddToggle("EspNameEnable", { Text = "Name Enable", Default = false })
    :AddColorPicker("EspNameColor", { Default = Color3.fromRGB(255, 255, 255), Title = "Name Color" })
G_EspInfo:AddToggle("EspNameOutline", { Text = "Name Outline", Default = true })
G_EspInfo:AddToggle("EspDistanceEnable", { Text = "Distance Enable", Default = false })
    :AddColorPicker("EspDistanceColor", { Default = Color3.fromRGB(170, 130, 255), Title = "Distance Color" })
G_EspInfo:AddToggle("EspDistanceOutline", { Text = "Distance Outline", Default = true })
G_EspInfo:AddToggle("EspWeaponEnable", { Text = "Weapon Enable", Default = false })
    :AddColorPicker("EspWeaponColor", { Default = Color3.fromRGB(255, 110, 110), Title = "Weapon Color" })

local G_InvViewer = Tabs.ESP:AddMiddleGroupbox("Inventory Viewer")
G_InvViewer:AddToggle("InvViewerEnable", { Text = "Inventory Viewer Enable", Default = false })
G_InvViewer:AddSlider("InvViewerSize", { Text = "Custom Size", Default = 14, Min = 10, Max = 24, Rounding = 0 })

local G_Skeleton = Tabs.ESP:AddRightGroupbox("Skeleton")
G_Skeleton:AddToggle("EspSkeletonEnable", { Text = "Skeleton Enable", Default = false })
    :AddColorPicker("EspSkeletonColor", { Default = Color3.fromRGB(255, 255, 255), Title = "Skeleton Color" })
G_Skeleton:AddToggle("EspSkeletonHeadCircle", { Text = "Skeleton", Default = true })

local G_BulletTracer = Tabs.ESP:AddRightGroupbox("Bullet Tracer")
G_BulletTracer:AddToggle("BulletTracerEnable", { Text = "Bullet Tracer Enable", Default = false })
    :AddColorPicker("BulletTracerColor", { Default = Color3.fromRGB(140, 210, 255), Title = "Bullet Tracer Color" })
G_BulletTracer:AddDropdown("BulletTracerType", { Values = { "Line", "Lightning" }, Default = 1, Multi = false, Text = "Bullet Type" })

local G_Chams = Tabs.ESP:AddRightGroupbox("GunChams&ArmChams&BodyChams")
local ChamMaterials = { "ForceField", "Neon", "Plastic", "Glass", "Highlight" }
G_Chams:AddToggle("GunChamsEnable", { Text = "Gun Chams Enable", Default = false })
    :AddColorPicker("GunChamsColor", { Default = Color3.fromRGB(150, 120, 255), Title = "Gun Chams Color" })
G_Chams:AddDropdown("GunChamsType", { Values = ChamMaterials, Default = 1, Multi = false, Text = "Gun Chams Type" })
G_Chams:AddToggle("ArmChamsEnable", { Text = "Arm Chams Enable", Default = false })
    :AddColorPicker("ArmChamsColor", { Default = Color3.fromRGB(110, 220, 255), Title = "Arm Chams Color" })
G_Chams:AddDropdown("ArmChamsType", { Values = ChamMaterials, Default = 1, Multi = false, Text = "Arm Chams Type" })
G_Chams:AddToggle("BodyChamsEnable", { Text = "Body Chams Enable", Default = false })
    :AddColorPicker("BodyChamsColor", { Default = Color3.fromRGB(255, 90, 130), Title = "Body Chams Color", Transparency = 0.4 })
G_Chams:AddDropdown("BodyChamsType", { Values = ChamMaterials, Default = 5, Multi = false, Text = "Body Chams Type" })

--// TAB: WORLD
local G_Lighting = Tabs.World:AddLeftGroupbox("Lighting")
G_Lighting:AddToggle("WorldFullbright", { Text = "Fullbright", Default = false })
G_Lighting:AddToggle("WorldNoFog", { Text = "No Fog", Default = false })
G_Lighting:AddToggle("WorldNoShadow", { Text = "No Shadow", Default = false })
G_Lighting:AddToggle("WorldNoClouds", { Text = "No Clouds", Default = false })
G_Lighting:AddToggle("WorldRemoveLeaves", { Text = "Remove Leaves", Default = false })
G_Lighting:AddToggle("WorldAmbientEnable", { Text = "Ambient", Default = false })
    :AddColorPicker("WorldAmbientColor", { Default = Color3.fromRGB(180, 190, 255), Title = "Ambient Color" })

local G_WorldEsp = Tabs.World:AddMiddleGroupbox("Esp")
G_WorldEsp:AddToggle("WorldExitsEnable", { Text = "Exits Enable", Default = false })
    :AddColorPicker("WorldExitsColor", { Default = Color3.fromRGB(90, 255, 160), Title = "Exits Color" })

--// TAB: MISC
local G_Movement = Tabs.Misc:AddLeftGroupbox("Movement&Exploit")
G_Movement:AddToggle("MiscSpeedEnable", { Text = "Speed Hack Enable", Default = false })
G_Movement:AddSlider("MiscSpeedValue", { Text = "Custom Speed", Default = 28, Min = 16, Max = 80, Rounding = 0 })
G_Movement:AddToggle("MiscFlyEnable", { Text = "Fly Hack", Default = false })
    :AddKeyPicker("MiscFlyKey", { Default = "None", Mode = "Toggle", Text = "Fly Key" })
G_Movement:AddSlider("MiscFlySpeed", { Text = "Custom Speed", Default = 45, Min = 10, Max = 140, Rounding = 0 })
G_Movement:AddToggle("MiscNoClip", { Text = "No Clip", Default = false })
G_Movement:AddToggle("MiscSilentWalk", { Text = "Silent Walk&Running", Default = false })
G_Movement:AddToggle("MiscNoSlow", { Text = "No Slow", Default = false })

local G_FreeCam = Tabs.Misc:AddMiddleGroupbox("FreeCamera")
G_FreeCam:AddToggle("MiscFreeCamEnable", { Text = "Free Cam Enable", Default = false })
    :AddKeyPicker("MiscFreeCamKey", { Default = "None", Mode = "Toggle", Text = "FreeCam Key" })
G_FreeCam:AddSlider("MiscFreeCamSpeed", { Text = "Speed Custom", Default = 45, Min = 5, Max = 200, Rounding = 0 })

local G_FreeCamExploit = Tabs.Misc:AddMiddleGroupbox("Free Cam Exploit")
G_FreeCamExploit:AddToggle("MiscFreeCamExploitEnable", { Text = "Free Cam Exploit", Default = false })
    :AddKeyPicker("MiscFreeCamExploitKey", { Default = "None", Mode = "Toggle", Text = "FreeCam Exploit Key" })
G_FreeCamExploit:AddSlider("MiscFreeCamExploitSpeed", { Text = "Speed Custom", Default = 45, Min = 5, Max = 200, Rounding = 0 })

local G_LockNeck = Tabs.Misc:AddMiddleGroupbox("Lock Neck")
G_LockNeck:AddToggle("ExploitLockNeckEnable", { Text = "Lock Neck Enable", Default = false })
    :AddKeyPicker("ExploitLockNeckKey", { Default = "None", Mode = "Toggle", Text = "Lock Neck Key" })
G_LockNeck:AddSlider("ExploitLockNeckHeight", { Text = "Neck Height Custom", Default = 8, Min = 1, Max = 30, Rounding = 1 })

local G_Hitbox = Tabs.Misc:AddRightGroupbox("Hitbox Explander")
G_Hitbox:AddToggle("HitboxEnable", { Text = "Hitbox Explander Enable", Default = false })
G_Hitbox:AddSlider("HitboxSize", { Text = "Hitbox Size Custom", Default = 6, Min = 1, Max = 20, Rounding = 1 })
G_Hitbox:AddToggle("HitboxShow", { Text = "Hitbox Show", Default = false })
    :AddColorPicker("HitboxColor", { Default = Color3.fromRGB(255, 80, 120), Title = "Hitbox Color" })

local G_Hitlogs = Tabs.Misc:AddRightGroupbox("Hitlogs&Sound")
local HitSoundChoices = { "Rust", "Uwu", "CS:GO", "Skeet", "Neverlose", "Bell", "Minecraft", "Delta Headshot", "Delta Bodyshot" }
G_Hitlogs:AddToggle("HitLogEnable", { Text = "Hit Log Enable", Default = false })
G_Hitlogs:AddToggle("HitHeadSoundEnable", { Text = "Hit Head Sound Enable", Default = false })
G_Hitlogs:AddDropdown("HitHeadSoundType", { Values = HitSoundChoices, Default = 1, Multi = false, Text = "Head Sound Type" })
G_Hitlogs:AddInput("HitHeadSoundCustom", { Default = "", Numeric = false, Finished = true, Text = "Sound Head Custom", Placeholder = "rbxassetid://..." })
G_Hitlogs:AddToggle("HitBodySoundEnable", { Text = "Hit Body Sound Enable", Default = false })
G_Hitlogs:AddDropdown("HitBodySoundType", { Values = HitSoundChoices, Default = 3, Multi = false, Text = "Body Sound Type" })
G_Hitlogs:AddInput("HitBodySoundCustom", { Default = "", Numeric = false, Finished = true, Text = "Sound Body Custom", Placeholder = "rbxassetid://..." })

--// TAB: SETTING (LinoriaLib GitHub ThemeManager & SaveManager)
local G_Menu = Tabs.Setting:AddLeftGroupbox("Menu")
G_Menu:AddToggle("MenuWatermark", { Text = "Watermark", Default = true })
G_Menu:AddLabel("Menu keybind"):AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
G_Menu:AddButton({ Text = "Unload", Func = function() Library:Unload() end })

Library.ToggleKeybind = Options.MenuKeybind
Library:SetWatermarkVisibility(true)
Library:SetWatermark("Flow.cc | Project Delta")

pcall(function()
    ThemeManager:SetLibrary(Library)
    SaveManager:SetLibrary(Library)
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({ "MenuKeybind" })
    ThemeManager:SetFolder("FlowCC")
    SaveManager:SetFolder("FlowCC/ProjectDelta")
    SaveManager:BuildConfigSection(Tabs.Setting)
    ThemeManager:ApplyToTab(Tabs.Setting)
    SaveManager:LoadAutoloadConfig()
end)
end

--============================================================================--
-- ANTI-CHEAT BYPASS & REMOTE SAFETY LAYER
--============================================================================--
-- Neutralizes Overwatch freeze & filters out CharacterController/Loader AC self-reports
-- without scanning or touching CharacterController/Loader script objects (avoids infinite hang).

local function IsAntiCheatReportPayload(args)
    local p1, p2, p3, _, p5 = args[1], args[2], args[3], args[4], args[5]
    if p1 == nil then return true end
    if typeof(p2) == "Vector3" then return true end
    if typeof(p3) == "number" and p3 == 12 then return true end
    if typeof(p3) == "number" and p3 >= 100 and p3 <= 200 and typeof(p2) == "CFrame" and p2 == CFrame.new(1, 1, 1) then
        return true
    end
    if typeof(p5) == "string" and #p5 > 0 then
        return true
    end
    return false
end

TrackConnection(RunService.Heartbeat:Connect(function()
    if State.Unloaded then return end
    local now = os.clock()
    if (now - State.LastUnbindTick) < 0.2 then return end
    State.LastUnbindTick = now
    -- Ensure Overwatch never locks player movement actions
    pcall(function()
        ContextActionService:UnbindAction("freezePlayer")
    end)
end))

--============================================================================--
-- TARGET & DESYNC RESOLVER UTILITIES
--============================================================================--

local BodyScanParts = {
    "HeadTopHitBox", "Head", "UpperTorso", "LowerTorso",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
}

local SkeletonLinks = {
    { "Head", "UpperTorso" },
    { "UpperTorso", "LowerTorso" },
    { "UpperTorso", "LeftUpperArm" },
    { "LeftUpperArm", "LeftLowerArm" },
    { "LeftLowerArm", "LeftHand" },
    { "UpperTorso", "RightUpperArm" },
    { "RightUpperArm", "RightLowerArm" },
    { "RightLowerArm", "RightHand" },
    { "LowerTorso", "LeftUpperLeg" },
    { "LeftUpperLeg", "LeftLowerLeg" },
    { "LeftLowerLeg", "LeftFoot" },
    { "LowerTorso", "RightUpperLeg" },
    { "RightUpperLeg", "RightLowerLeg" },
    { "RightLowerLeg", "RightFoot" },
}

local HeadPartPriority = { "HeadTopHitBox", "FaceHitBox", "Head" }
local BodyPartPriority = { "UpperTorso", "LowerTorso", "HumanoidRootPart" }
local RandomPartPool   = { "HeadTopHitBox", "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" }

local function GetTargetParts(model)
    local cached = State.PartCache[model]
    if cached and cached.HRP and cached.HRP.Parent == model and cached.Hum and cached.Hum.Parent == model then
        return cached
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    local hrp = model:FindFirstChild("HumanoidRootPart")
        or model:FindFirstChild("UpperTorso")
        or model:FindFirstChild("Head")
        or model.PrimaryPart
        or model:FindFirstChildWhichIsA("BasePart")
    if not (hum and hrp) then
        State.PartCache[model] = nil
        return nil
    end

    local hull = {}
    for _, name in ipairs({
        "Head", "UpperTorso", "LowerTorso",
        "LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm",
        "LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg",
    }) do
        local p = model:FindFirstChild(name)
        if p and p:IsA("BasePart") then
            table.insert(hull, p)
        end
    end

    local skel = {}
    for i, link in ipairs(SkeletonLinks) do
        local p0 = model:FindFirstChild(link[1])
        local p1 = model:FindFirstChild(link[2])
        skel[i] = {
            (p0 and p0:IsA("BasePart")) and p0 or nil,
            (p1 and p1:IsA("BasePart")) and p1 or nil,
        }
    end

    local info = {
        Hum = hum,
        HRP = hrp,
        Head = model:FindFirstChild("Head"),
        HeadTop = model:FindFirstChild("HeadTopHitBox"),
        Face = model:FindFirstChild("FaceHitBox"),
        UpperTorso = model:FindFirstChild("UpperTorso"),
        LowerTorso = model:FindFirstChild("LowerTorso"),
        Hull = hull,
        Skel = skel,
    }
    State.PartCache[model] = info
    return info
end

local function IsValidTargetModel(model, includeAI)
    if not model or not model:IsA("Model") or model == LocalPlayer.Character then
        return false, false
    end
    local parts = GetTargetParts(model)
    if not parts or parts.Hum.Health <= 0 then
        return false, false
    end
    local plr = Players:GetPlayerFromCharacter(model)
    if plr then
        if plr == LocalPlayer then return false, false end
        return true, false
    end
    if not includeAI then
        return false, false
    end
    -- Exclude static vendor/quest NPCs with Hint models or viewmodels
    if model.Name == "ViewModel" or model:FindFirstChild("Hint") then
        return false, false
    end
    return true, true
end

local CachedWsPlayers = nil
local function FindPlayerCharacterModel(plr)
    local char = plr.Character
    if char and char:IsA("Model") and char.Parent then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 then
            State.PlayerCharCache[plr] = char
            return char
        end
    end
    local cached = State.PlayerCharCache[plr]
    if cached and cached.Parent then
        local hum = cached:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 then
            return cached
        end
    end
    local wsDirect = Workspace:FindFirstChild(plr.Name)
    if wsDirect and wsDirect:IsA("Model") then
        local hum = wsDirect:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 then
            State.PlayerCharCache[plr] = wsDirect
            return wsDirect
        end
    end
    if not CachedWsPlayers or not CachedWsPlayers.Parent then
        CachedWsPlayers = Workspace:FindFirstChild("Players")
    end
    if CachedWsPlayers then
        local child = CachedWsPlayers:FindFirstChild(plr.Name)
        if child and child:IsA("Model") then
            local hum = child:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                State.PlayerCharCache[plr] = child
                return child
            end
        end
    end
    State.PlayerCharCache[plr] = nil
    return nil
end

local function EnsureAICache()
    if State.AIScanned then return end
    State.AIScanned = true
    local aiZones = Workspace:FindFirstChild("AiZones")
    if aiZones then
        for _, desc in ipairs(aiZones:GetDescendants()) do
            if desc:IsA("Model") and desc:FindFirstChildOfClass("Humanoid") then
                State.CachedAIModels[desc] = true
            end
        end
        TrackConnection(aiZones.DescendantAdded:Connect(function(desc)
            if desc:IsA("Model") then
                State.CachedAIModels[desc] = true
            elseif desc:IsA("Humanoid") and desc.Parent and desc.Parent:IsA("Model") then
                State.CachedAIModels[desc.Parent] = true
            end
        end))
        TrackConnection(aiZones.DescendantRemoving:Connect(function(desc)
            if State.CachedAIModels[desc] then
                State.CachedAIModels[desc] = nil
            end
        end))
    end

    if not State.WorkspaceScanned then
        State.WorkspaceScanned = true
        for _, child in ipairs(Workspace:GetChildren()) do
            if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
                State.CachedWorkspaceModels[child] = true
            end
        end
        TrackConnection(Workspace.ChildAdded:Connect(function(child)
            if child:IsA("Model") then
                State.CachedWorkspaceModels[child] = true
            end
        end))
        TrackConnection(Workspace.ChildRemoved:Connect(function(child)
            State.CachedWorkspaceModels[child] = nil
            State.PartCache[child] = nil
        end))
    end
end

local function CollectTargets(includeAI)
    local list = {}
    local seen = {}
    local localChar = LocalPlayer.Character
    local players = Players:GetPlayers()

    for _, plr in ipairs(players) do
        if plr ~= LocalPlayer then
            local char = FindPlayerCharacterModel(plr)
            if char and char ~= localChar and not seen[char] then
                local parts = GetTargetParts(char)
                if parts and parts.Hum.Health > 0 then
                    seen[char] = true
                    table.insert(list, {
                        Model = char,
                        Player = plr,
                        IsAI = false,
                        Name = plr.Name,
                        Parts = parts,
                    })
                end
            end
        end
    end

    if includeAI then
        EnsureAICache()
        for desc in pairs(State.CachedAIModels) do
            if not desc.Parent then
                State.CachedAIModels[desc] = nil
            elseif not seen[desc] then
                local ok, isAI = IsValidTargetModel(desc, true)
                if ok and isAI then
                    seen[desc] = true
                    table.insert(list, {
                        Model = desc,
                        Player = nil,
                        IsAI = true,
                        Name = desc.Name,
                        Parts = GetTargetParts(desc),
                    })
                end
            end
        end

        for child in pairs(State.CachedWorkspaceModels) do
            if not child.Parent then
                State.CachedWorkspaceModels[child] = nil
            elseif not seen[child] then
                local ok, isAI = IsValidTargetModel(child, true)
                if ok and isAI then
                    seen[child] = true
                    table.insert(list, {
                        Model = child,
                        Player = nil,
                        IsAI = true,
                        Name = child.Name,
                        Parts = GetTargetParts(child),
                    })
                end
            end
        end
    end

    return list
end

local function GetPingSeconds()
    local ok, pingMs = pcall(function()
        return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and typeof(pingMs) == "number" then
        return math.clamp(pingMs / 1000, 0, 0.45)
    end
    return 0.05
end

local function IsFiniteVec3(v)
    if typeof(v) ~= "Vector3" then return false end
    return v.X == v.X and v.Y == v.Y and v.Z == v.Z
        and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function GetPlayerVerifiedPos(plr)
    if not plr then return nil end
    local uac = State.RSUacCache[plr]
    if not uac or not uac.Parent then
        local rsPlr = State.RSPlayerCache[plr]
        if not rsPlr or not rsPlr.Parent then
            rsPlr = RSPlayers:FindFirstChild(plr.Name)
            State.RSPlayerCache[plr] = rsPlr
        end
        if rsPlr then
            local status = rsPlr:FindFirstChild("Status")
            uac = status and status:FindFirstChild("UAC") or nil
            State.RSUacCache[plr] = uac
        end
    end
    if uac then
        local v = uac:GetAttribute("LastVerifiedPos")
        if IsFiniteVec3(v) and v.Magnitude > 0.05 then
            return v
        end
    end
    return nil
end

-- Server Desync Resolver: correlates HRP live position against RS LastVerifiedPos & velocity history
local function UpdateResolverForTarget(entry)
    if not (entry and entry.Model and entry.Model.Parent) then return end
    local model = entry.Model
    local parts = entry.Parts or GetTargetParts(model)
    local hrp = (parts and parts.HRP and parts.HRP.Parent and parts.HRP)
        or model:FindFirstChild("HumanoidRootPart")
        or model.PrimaryPart
    if not (hrp and hrp.Parent) then return end

    local now = os.clock()
    local livePos = hrp.Position
    local liveVel = hrp.AssemblyLinearVelocity
    if not IsFiniteVec3(livePos) then return end
    if not IsFiniteVec3(liveVel) then liveVel = Vector3.zero end

    local verifiedPos = entry.Player and GetPlayerVerifiedPos(entry.Player) or nil

    local st = State.Resolver[model]
    if not st then
        st = {
            LastPos = livePos,
            LastTime = now,
            SmoothVel = (liveVel.Magnitude <= 85) and liveVel or Vector3.zero,
            LastVerifiedPos = verifiedPos,
            LastVerifiedTime = now,
            VerifiedVel = Vector3.zero,
            DesyncOffset = Vector3.zero,
            IsDesynced = false,
            ResolvedPos = livePos,
        }
        State.Resolver[model] = st
        return
    end

    local rawDt = now - st.LastTime
    if rawDt <= 1e-4 then return end
    local dt = math.clamp(rawDt, 1 / 240, 0.25)

    local derivedVel = (livePos - st.LastPos) / dt
    local teleportSpike = (not IsFiniteVec3(derivedVel)) or (derivedVel.Magnitude > 140)
    if teleportSpike then
        derivedVel = liveVel
    end

    if verifiedPos then
        if not st.LastVerifiedPos then
            st.LastVerifiedPos = verifiedPos
            st.LastVerifiedTime = now
            st.VerifiedVel = Vector3.zero
        elseif (verifiedPos - st.LastVerifiedPos).Magnitude > 0.05 then
            local vDt = math.clamp(now - st.LastVerifiedTime, 0.05, 2.0)
            local vVel = (verifiedPos - st.LastVerifiedPos) / vDt
            if IsFiniteVec3(vVel) then
                if vVel.Magnitude > 85 then
                    vVel = vVel.Unit * 85
                end
                st.VerifiedVel = st.VerifiedVel:Lerp(vVel, 0.5)
            end
            st.LastVerifiedPos = verifiedPos
            st.LastVerifiedTime = now
        elseif (now - st.LastVerifiedTime) > 0.75 then
            st.VerifiedVel = st.VerifiedVel:Lerp(Vector3.zero, math.clamp(dt * 8, 0, 1))
        end
    else
        st.LastVerifiedPos = nil
        st.VerifiedVel = Vector3.zero
    end

    local blendedVel = (liveVel.Magnitude > 0.5) and liveVel:Lerp(derivedVel, 0.25) or derivedVel
    if not IsFiniteVec3(blendedVel) then
        blendedVel = Vector3.zero
    elseif blendedVel.Magnitude > 85 then
        blendedVel = blendedVel.Unit * 85
    end
    st.SmoothVel = st.SmoothVel:Lerp(blendedVel, math.clamp(dt * 12, 0.15, 1))
    if not IsFiniteVec3(st.SmoothVel) then
        st.SmoothVel = Vector3.zero
    end

    local targetOffset = Vector3.zero
    local desynced = teleportSpike

    if verifiedPos then
        local delta = verifiedPos - livePos
        local deltaMag = delta.Magnitude
        local clientFrozen = liveVel.Magnitude < 1.5 and derivedVel.Magnitude < 2.0
        local verifiedFresh = (now - st.LastVerifiedTime) < 1.5

        if deltaMag > 4.0 and deltaMag < 48 and clientFrozen and (verifiedFresh or deltaMag > 6.5) then
            local extrapolated = verifiedPos + st.VerifiedVel * math.clamp(now - st.LastVerifiedTime, 0, 0.2)
            targetOffset = extrapolated - livePos
            if targetOffset.Magnitude > 48 then
                targetOffset = delta
            end
            desynced = true
        elseif deltaMag > 20 and deltaMag < 55 and teleportSpike then
            targetOffset = delta
            desynced = true
        end
    end

    st.IsDesynced = desynced
    if targetOffset.Magnitude > 0.05 then
        st.DesyncOffset = st.DesyncOffset:Lerp(targetOffset, math.clamp(dt * 16, 0.25, 1))
    else
        st.DesyncOffset = st.DesyncOffset:Lerp(Vector3.zero, math.clamp(dt * 14, 0, 1))
        if st.DesyncOffset.Magnitude < 0.02 then
            st.DesyncOffset = Vector3.zero
        end
    end
    if not IsFiniteVec3(st.DesyncOffset) then
        st.DesyncOffset = Vector3.zero
    end

    st.ResolvedPos = livePos + st.DesyncOffset
    st.LastPos = livePos
    st.LastTime = now
end

local function IsHeadClusterPart(model, part, head)
    if not part then return false end
    local n = part.Name
    if n == "Head" or n == "HeadTopHitBox" or n == "FaceHitBox" then
        return true
    end
    if head and head.Parent and (part.Position - head.Position).Magnitude < 2.2 then
        return true
    end
    return false
end

local function GetUnstretchedPartPosition(model, part)
    if not part then return nil end
    local neckInfo = model and State.SavedNeckByModel[model]
    if neckInfo and neckInfo.Neck and neckInfo.Neck.Parent and neckInfo.Head and neckInfo.Head.Parent then
        local neck = neckInfo.Neck
        local part0 = neck.Part0
        if part0 and part0.Parent and IsHeadClusterPart(model, part, neckInfo.Head) then
            local origHeadCF = part0.CFrame * neckInfo.OrigC0 * neck.C1:Inverse()
            local stretchDelta = neckInfo.Head.Position - origHeadCF.Position
            if IsFiniteVec3(stretchDelta) then
                return part.Position - stretchDelta
            end
        end
    end
    return part.Position
end

local function GetResolvedPartPosition(model, part)
    if not part then return nil end
    local st = model and State.Resolver[model]
    if not st then return part.Position end
    return part.Position + st.DesyncOffset
end

local function GetResolvedServerPartPosition(model, part)
    if not part then return nil end
    local basePos = GetUnstretchedPartPosition(model, part)
    local st = model and State.Resolver[model]
    if not st then return basePos end
    return basePos + st.DesyncOffset
end

local function GetTargetVelocity(model)
    local st = model and State.Resolver[model]
    if st then
        if st.IsDesynced and st.VerifiedVel and st.VerifiedVel.Magnitude > 1 and st.SmoothVel.Magnitude < 1 then
            return st.VerifiedVel
        end
        return st.SmoothVel
    end
    local hrp = model and model:FindFirstChild("HumanoidRootPart")
    return hrp and hrp.AssemblyLinearVelocity or Vector3.zero
end

--============================================================================--
-- WEAPON / AMMO / BARREL / RAYCAST HELPERS
--============================================================================--

local function GetCameraOrigin()
    if FunctionLibraryExtension and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
        local ok, pos = pcall(function()
            return FunctionLibraryExtension:GetEstimatedCameraPosition(LocalPlayer)
        end)
        if ok and IsFiniteVec3(pos) then
            return pos
        end
    end
    return Camera.CFrame.Position
end

local function GetServerCameraOrigin()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if FunctionLibraryExtension and hrp then
        local verifiedPos = GetPlayerVerifiedPos(LocalPlayer)
        if verifiedPos and (verifiedPos - hrp.Position).Magnitude < 45 then
            local ok, pos = pcall(function()
                return FunctionLibraryExtension:GetEstimatedCameraPosition(LocalPlayer, verifiedPos)
            end)
            if ok and IsFiniteVec3(pos) then
                return pos
            end
        end
    end
    return GetCameraOrigin()
end

local function GetBarrelPart()
    local vm = Camera:FindFirstChild("ViewModel")
    if vm and vm:FindFirstChild("Item") then
        local item = vm.Item
        local attach = item:FindFirstChild("Attachments")
        if attach then
            local front = attach:FindFirstChild("Front")
            if front and front:FindFirstChild("Barrel") then
                return front.Barrel
            end
            local muzzle = attach:FindFirstChild("Muzzle")
            if muzzle and muzzle:FindFirstChild("BarrelExtension") then
                return muzzle.BarrelExtension
            end
        end
        if item:FindFirstChild("Barrel") then
            return item.Barrel
        end
        if item.PrimaryPart then
            return item.PrimaryPart
        end
    end
    return nil
end

local function GetBarrelWorldPosition()
    local b = GetBarrelPart()
    if b and b:IsA("BasePart") then
        return b.Position
    end
    return Camera.CFrame.Position + Camera.CFrame.LookVector * 1.5
end

local SharedVisParams = RaycastParams.new()
SharedVisParams.FilterType = Enum.RaycastFilterType.Exclude
SharedVisParams.IgnoreWater = true
SharedVisParams.CollisionGroup = "WeaponRay"

local CachedVisChar, CachedVisCam, CachedVisNoCol, CachedVisDropped
local BaseVisIgnore = {}
local function EnsureBaseVisFilter()
    local char = LocalPlayer.Character
    local cam = Camera
    if not CachedVisNoCol or not CachedVisNoCol.Parent then
        CachedVisNoCol = Workspace:FindFirstChild("NoCollision")
    end
    if not CachedVisDropped or not CachedVisDropped.Parent then
        CachedVisDropped = Workspace:FindFirstChild("DroppedItems")
    end
    if char ~= CachedVisChar or cam ~= CachedVisCam or BaseVisIgnore[3] ~= CachedVisNoCol or BaseVisIgnore[4] ~= CachedVisDropped then
        CachedVisChar = char
        CachedVisCam = cam
        table.clear(BaseVisIgnore)
        if char then table.insert(BaseVisIgnore, char) end
        if cam then table.insert(BaseVisIgnore, cam) end
        if CachedVisNoCol then table.insert(BaseVisIgnore, CachedVisNoCol) end
        if CachedVisDropped then table.insert(BaseVisIgnore, CachedVisDropped) end
        SharedVisParams.FilterDescendantsInstances = BaseVisIgnore
    end
end

local function IsPositionVisible(origin, targetPos, targetModel)
    EnsureBaseVisFilter()

    local currentOrigin = origin
    local remainingDir = targetPos - currentOrigin
    if remainingDir.Magnitude < 0.05 then return true end

    local extraIgnore = nil
    for _ = 1, 8 do
        local result = Workspace:Raycast(currentOrigin, remainingDir, SharedVisParams)
        if not result then
            if extraIgnore then SharedVisParams.FilterDescendantsInstances = BaseVisIgnore end
            return true
        end
        local hitInst = result.Instance
        if hitInst:IsDescendantOf(targetModel) then
            if extraIgnore then SharedVisParams.FilterDescendantsInstances = BaseVisIgnore end
            return true
        end
        local pt = hitInst:GetAttribute("PassThrough")
        if (pt ~= nil and pt ~= false and pt ~= 0) or hitInst:GetAttribute("Glass") or hitInst.Transparency >= 0.95 then
            if not extraIgnore then
                extraIgnore = table.clone(BaseVisIgnore)
            end
            table.insert(extraIgnore, hitInst)
            SharedVisParams.FilterDescendantsInstances = extraIgnore
            currentOrigin = result.Position + remainingDir.Unit * 0.05
            remainingDir = targetPos - currentOrigin
            if remainingDir.Magnitude < 0.05 then
                SharedVisParams.FilterDescendantsInstances = BaseVisIgnore
                return true
            end
        else
            if extraIgnore then SharedVisParams.FilterDescendantsInstances = BaseVisIgnore end
            return false
        end
    end
    if extraIgnore then SharedVisParams.FilterDescendantsInstances = BaseVisIgnore end
    return false
end

local function PickPartFromMode(model, mode)
    if mode == "Head" then
        for _, name in ipairs(HeadPartPriority) do
            local p = model:FindFirstChild(name)
            if p and p:IsA("BasePart") then return p end
        end
    elseif mode == "Humanoid" then
        for _, name in ipairs(BodyPartPriority) do
            local p = model:FindFirstChild(name)
            if p and p:IsA("BasePart") then return p end
        end
    elseif mode == "Random" then
        local valid = {}
        for _, name in ipairs(RandomPartPool) do
            local p = model:FindFirstChild(name)
            if p and p:IsA("BasePart") then table.insert(valid, p) end
        end
        if #valid > 0 then
            return valid[math.random(1, #valid)]
        end
    end
    return model:FindFirstChild("Head") or model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
end

local function IsAnyBodyPartVisible(origin, model)
    for _, name in ipairs({ "HeadTopHitBox", "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" }) do
        local p = model:FindFirstChild(name)
        if p and p:IsA("BasePart") and IsPositionVisible(origin, GetResolvedPartPosition(model, p), model) then
            return true, p
        end
    end
    return false, nil
end

local function GetEquippedToolInfo(player)
    if not player then return nil, nil end
    local ok, name, icon = pcall(function()
        local rsPlr = RSPlayers:FindFirstChild(player.Name)
        if not rsPlr then return nil, nil end
        local status = rsPlr:FindFirstChild("Status")
        local gv = status and status:FindFirstChild("GameplayVariables")
        local eq = gv and gv:FindFirstChild("EquippedTool")
        local objVal = eq and eq:IsA("ObjectValue") and eq.Value
        if objVal and objVal.Parent then
            local itemTemplate = (objVal:IsA("ObjectValue") and objVal.Value) or ItemsListFolder:FindFirstChild(objVal.Name)
            local displayName = objVal.Name
            local img = ""
            local props = itemTemplate and itemTemplate:FindFirstChild("ItemProperties")
            if props then
                displayName = props:GetAttribute("CallSign") or objVal.Name
                local itemIcon = props:FindFirstChild("ItemIcon")
                if itemIcon then
                    if itemIcon:IsA("ImageLabel") or itemIcon:IsA("ImageButton") then
                        img = itemIcon.Image
                    elseif itemIcon:IsA("Decal") or itemIcon:IsA("Texture") then
                        img = itemIcon.Texture
                    elseif itemIcon:IsA("StringValue") then
                        img = itemIcon.Value
                    end
                elseif props:GetAttribute("ItemIcon") then
                    img = props:GetAttribute("ItemIcon")
                end
            end
            local skinName = objVal:GetAttribute("Skin")
            if skinName and skinName ~= "" and SkinsFolder and itemTemplate and props then
                local skinRootName = props:GetAttribute("SpecialSkinItem") or itemTemplate.Name
                local skinCat = SkinsFolder:FindFirstChild(skinRootName)
                local skinObj = skinCat and skinCat:FindFirstChild(skinName)
                if skinObj and skinObj:GetAttribute("ItemIcon") then
                    img = skinObj:GetAttribute("ItemIcon")
                end
            end
            return displayName, img
        end
        return nil, nil
    end)
    if ok then return name, icon end
    return nil, nil
end

local function GetEquippedWeaponForModel(entry)
    local name, icon = GetEquippedToolInfo(entry.Player)
    if name then return name, icon end

    -- Fallback: inspect character children matching RangedWeapons / ItemsList
    for _, child in ipairs(entry.Model:GetChildren()) do
        if child:IsA("Model") and (RangedWeaponsFolder:FindFirstChild(child.Name) or child:FindFirstChild("ItemRoot")) then
            local tmpl = ItemsListFolder:FindFirstChild(child.Name)
            local displayName = child.Name
            local img = ""
            if tmpl and tmpl:FindFirstChild("ItemProperties") then
                displayName = tmpl.ItemProperties:GetAttribute("CallSign") or child.Name
                local itemIcon = tmpl.ItemProperties:FindFirstChild("ItemIcon")
                if itemIcon then
                    if itemIcon:IsA("ImageLabel") or itemIcon:IsA("ImageButton") then
                        img = itemIcon.Image
                    elseif itemIcon:IsA("Decal") or itemIcon:IsA("Texture") then
                        img = itemIcon.Texture
                    elseif itemIcon:IsA("StringValue") then
                        img = itemIcon.Value
                    end
                elseif tmpl.ItemProperties:GetAttribute("ItemIcon") then
                    img = tmpl.ItemProperties:GetAttribute("ItemIcon")
                end
            end
            return displayName, img
        end
    end
    return nil, nil
end

local function GetEquippedAmmoObject()
    local rsPlr = RSPlayers:FindFirstChild(LocalPlayer.Name)
    local gv = rsPlr and rsPlr:FindFirstChild("Status") and rsPlr.Status:FindFirstChild("GameplayVariables")
    local eq = gv and gv:FindFirstChild("EquippedTool") and gv.EquippedTool.Value
    if not eq then return nil end

    local ammoName = nil
    local attach = eq:FindFirstChild("Attachments")
    if attach then
        for _, ch in ipairs(attach:GetChildren()) do
            if ch:GetAttribute("Slot") == "Magazine" and ch:FindFirstChild("LoadedAmmo") then
                local children = ch.LoadedAmmo:GetChildren()
                local last = ch.LoadedAmmo:FindFirstChild(tostring(#children)) or children[#children]
                if last then
                    ammoName = last:GetAttribute("AmmoType")
                    break
                end
            end
        end
    end
    if not ammoName and eq:FindFirstChild("LoadedAmmo") then
        local children = eq.LoadedAmmo:GetChildren()
        local last = eq.LoadedAmmo:FindFirstChild(tostring(#children)) or children[#children]
        if last then ammoName = last:GetAttribute("AmmoType") end
    end
    if not ammoName and RangedWeaponsFolder:FindFirstChild(eq.Name) then
        ammoName = RangedWeaponsFolder[eq.Name]:GetAttribute("DefaultAmmo")
    end
    return ammoName and AmmoTypesFolder:FindFirstChild(ammoName) or nil
end

local function GetLocalWeaponBallistics()
    local now = os.clock()
    if State.BallisticsCache and (now - State.LastBallisticsTick) < 0.15 then
        local b = State.BallisticsCache
        return b[1], b[2], b[3]
    end
    local speed = 2200
    local realSpeed = 2200
    local drop = 70
    local ammoObj = GetEquippedAmmoObject()
    if ammoObj then
        speed = ammoObj:GetAttribute("MuzzleVelocity") or speed
        local saved = State.SavedAmmo[ammoObj]
        realSpeed = (saved and saved.MuzzleVelocity) or speed
    end
    State.BallisticsCache = { speed, drop, realSpeed }
    State.LastBallisticsTick = now
    return speed, drop, realSpeed
end

local function GetCurrentWeaponPellets()
    local ammoObj = GetEquippedAmmoObject()
    local p = ammoObj and ammoObj:GetAttribute("Pellets")
    return (typeof(p) == "number" and p > 1) and p or 1
end

local function ComputeAimPoint(originPos, targetModel, targetPart, useInstant, _useNoDrop, forceServerBallistics, useServerUnstretched)
    local basePos = useServerUnstretched
        and GetResolvedServerPartPosition(targetModel, targetPart)
        or GetResolvedPartPosition(targetModel, targetPart)
    if not basePos then return nil end
    if useInstant and not forceServerBallistics then
        return basePos
    end
    local vel = GetTargetVelocity(targetModel)
    local muzzleVel, dropGravity, realVel = GetLocalWeaponBallistics()
    local projSpeed = math.max(forceServerBallistics and realVel or muzzleVel, 400)
    local pingHalf = GetPingSeconds() * 0.5

    local predicted = basePos
    for _ = 1, 2 do
        local dist = (predicted - originPos).Magnitude
        local flightTime = dist / projSpeed
        predicted = basePos + vel * (flightTime + pingHalf)
        if dropGravity > 0 then
            predicted = predicted + Vector3.new(0, 0.5 * dropGravity * flightTime * flightTime, 0)
        end
    end
    return predicted
end

--============================================================================--
-- TARGET SELECTION (SILENT AIM & AIMBOT)
--============================================================================--

local function GetFovCenter(mode)
    if mode == "Mouse" then
        return UserInputService:GetMouseLocation()
    end
    return Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
end

local function SelectBestTarget(fovCenter, fovRadius, partMode, visCheck, requireAnyBodyVis, includeAI, cachedTargets, needStatusVis, allowWallbang)
    local origin = GetCameraOrigin()
    local maxRange = Toggles.ModInfiniteRange.Value and 15000 or 4000
    local best = nil
    local bestFovDist = fovRadius
    local targetsList = cachedTargets or CollectTargets(includeAI)

    for _, entry in ipairs(targetsList) do
        local part = nil
        if allowWallbang and partMode == "Humanoid" then
            local _, visPart = IsAnyBodyPartVisible(origin, entry.Model)
            part = visPart or PickPartFromMode(entry.Model, "Humanoid")
        elseif allowWallbang and partMode == "Head" then
            for _, name in ipairs(HeadPartPriority) do
                local hp = entry.Model:FindFirstChild(name)
                if hp and hp:IsA("BasePart") and IsPositionVisible(origin, GetResolvedPartPosition(entry.Model, hp), entry.Model) then
                    part = hp
                    break
                end
            end
            part = part or PickPartFromMode(entry.Model, "Head")
        else
            part = PickPartFromMode(entry.Model, partMode)
        end

        if part then
            local worldPos = GetResolvedPartPosition(entry.Model, part)
            local dist3D = (worldPos - origin).Magnitude
            if dist3D <= maxRange then
                local sp, onScreen = Camera:WorldToViewportPoint(worldPos)
                if onScreen and sp.Z > 0 then
                    local screenPos = Vector2.new(sp.X, sp.Y)
                    local fovDist = (screenPos - fovCenter).Magnitude
                    if fovDist <= bestFovDist then
                        local isDirectlyVisible = true
                        if visCheck or allowWallbang or needStatusVis then
                            if requireAnyBodyVis then
                                isDirectlyVisible = IsAnyBodyPartVisible(origin, entry.Model)
                            else
                                isDirectlyVisible = IsPositionVisible(origin, worldPos, entry.Model)
                            end
                        end
                        local passesVisGate = (not visCheck) or allowWallbang or isDirectlyVisible
                        if passesVisGate then
                            bestFovDist = fovDist
                            best = {
                                Entry = entry,
                                Model = entry.Model,
                                Player = entry.Player,
                                Part = part,
                                WorldPos = worldPos,
                                ScreenPos = screenPos,
                                Distance3D = dist3D,
                                Visible = isDirectlyVisible,
                            }
                        end
                    end
                end
            end
        end
    end

    -- Track nearest in FOV only when needed for indicator or silent target line
    local statusTarget = best
    if not statusTarget and needStatusVis then
        local nearestDist = fovRadius
        for _, entry in ipairs(targetsList) do
            local part = PickPartFromMode(entry.Model, partMode)
            if part then
                local worldPos = GetResolvedPartPosition(entry.Model, part)
                local sp, onScreen = Camera:WorldToViewportPoint(worldPos)
                if onScreen and sp.Z > 0 then
                    local screenPos = Vector2.new(sp.X, sp.Y)
                    local fovDist = (screenPos - fovCenter).Magnitude
                    if fovDist <= nearestDist then
                        nearestDist = fovDist
                        statusTarget = {
                            Entry = entry,
                            Model = entry.Model,
                            Player = entry.Player,
                            Part = part,
                            WorldPos = worldPos,
                            ScreenPos = screenPos,
                            Distance3D = (worldPos - origin).Magnitude,
                            Visible = false,
                        }
                    end
                end
            end
        end
        if statusTarget then
            statusTarget.Visible = IsPositionVisible(origin, statusTarget.WorldPos, statusTarget.Model)
        end
    end

    return best, statusTarget
end

--============================================================================--
-- HITLOGS, HITSOUNDS & BULLET TRACER RENDERER
--============================================================================--

local PresetSoundIds = {
    ["Rust"]           = "rbxassetid://4764109000",
    ["Uwu"]            = "rbxassetid://8679659744",
    ["CS:GO"]          = "rbxassetid://6607204501",
    ["Skeet"]          = "rbxassetid://5447626464",
    ["Neverlose"]      = "rbxassetid://8726881116",
    ["Bell"]           = "rbxassetid://6534947240",
    ["Minecraft"]      = "rbxassetid://4018616850",
    ["Delta Headshot"] = "DELTA_HEAD",
    ["Delta Bodyshot"] = "DELTA_BODY",
}

local function FindHitMarkerTemplate(markers, isHead)
    if not markers then return nil end
    local exact = markers:FindFirstChild(isHead and "Headshot" or "Bodyshot")
    if exact and exact:IsA("Sound") then return exact end
    local kw = isHead and "head" or "body"
    local anySound = nil
    for _, desc in ipairs(markers:GetDescendants()) do
        if desc:IsA("Sound") then
            anySound = anySound or desc
            if string.find(string.lower(desc.Name), kw, 1, true) then
                return desc
            end
        end
    end
    return anySound
end

local function PlayGameHitMarkerFallback(isHead)
    local sfx = ReplicatedStorage:FindFirstChild("SFX")
    local hits = sfx and sfx:FindFirstChild("Hits")
    local template = FindHitMarkerTemplate(hits and hits:FindFirstChild("HitMarkers"), isHead)
    if not template and hits then
        local projHits = hits:FindFirstChild("ProjectileHits")
        template = FindHitMarkerTemplate(projHits and projHits:FindFirstChild("Blood"), isHead)
            or FindHitMarkerTemplate(hits, isHead)
    end
    if template and template:IsA("Sound") then
        local s = template:Clone()
        s.SoundGroup = nil
        s.Volume = 2
        s.Parent = SoundService
        local played = pcall(function()
            SoundService:PlayLocalSound(s)
        end)
        if not played or not s.IsPlaying then
            pcall(function() s:Play() end)
        end
        Debris:AddItem(s, 3)
    end
end

local function NormalizeAssetId(raw)
    if not raw or raw == "" then return nil end
    if string.find(raw, "rbxassetid://") then return raw end
    local digits = string.match(raw, "%d+")
    if digits then return "rbxassetid://" .. digits end
    return nil
end

local function PlayConfiguredHitSound(isHead)
    local enabled = isHead and Toggles.HitHeadSoundEnable.Value or Toggles.HitBodySoundEnable.Value
    if not enabled then return end

    local customRaw = isHead and Options.HitHeadSoundCustom.Value or Options.HitBodySoundCustom.Value
    local presetName = isHead and Options.HitHeadSoundType.Value or Options.HitBodySoundType.Value
    local customId = NormalizeAssetId(customRaw)
    local assetId = customId or PresetSoundIds[presetName]

    if not assetId or assetId == "DELTA_HEAD" or assetId == "DELTA_BODY" or (not customId and State.SoundAssetFailed[assetId]) then
        PlayGameHitMarkerFallback(isHead)
        return
    end

    local snd = Instance.new("Sound")
    snd.SoundGroup = nil
    snd.SoundId = assetId
    snd.Volume = 2
    snd.Parent = SoundService

    local played = pcall(function()
        SoundService:PlayLocalSound(snd)
    end)
    if not played or not snd.IsPlaying then
        pcall(function() snd:Play() end)
    end

    task.spawn(function()
        local deadline = os.clock() + 0.55
        while snd.Parent and (not snd.IsLoaded or snd.TimeLength <= 0) and os.clock() < deadline do
            task.wait(0.05)
        end
        if snd.Parent and snd.IsLoaded and snd.TimeLength > 0 then
            if not snd.IsPlaying then
                local p2 = pcall(function() SoundService:PlayLocalSound(snd) end)
                if not p2 or not snd.IsPlaying then
                    pcall(function() snd:Play() end)
                end
            end
            Debris:AddItem(snd, math.clamp(snd.TimeLength + 0.5, 1, 5))
        else
            if snd.Parent then snd:Destroy() end
            if not customId then
                State.SoundAssetFailed[assetId] = true
            end
            PlayGameHitMarkerFallback(isHead)
        end
    end)
end

local function IsHeadHitPart(part)
    if not part then return false end
    local n = string.lower(part.Name)
    return n == "head" or n == "headtophitbox" or n == "facehitbox"
end

local function ResolveHitTargetName(part)
    local cur = part.Parent
    local fallbackModel = nil
    while cur and cur ~= Workspace do
        if cur:IsA("Model") then
            fallbackModel = fallbackModel or cur
            if cur:FindFirstChildOfClass("Humanoid") then
                return cur.Name
            end
        end
        cur = cur.Parent
    end
    return fallbackModel and fallbackModel.Name or part.Name
end

local function TriggerHitFeedback(part, worldPos)
    if not part then return end
    local targetName = ResolveHitTargetName(part)
    local isHead = IsHeadHitPart(part)

    table.insert(State.PendingSounds, isHead)

    if Toggles.HitLogEnable.Value then
        local camPos = Camera and Camera.CFrame.Position or part.Position
        local distM = math.floor((camPos - (worldPos or part.Position)).Magnitude / 3.5)
        local zone = isHead and "Head" or part.Name
        local text = string.format("Hit %s [%s] (%dm)", targetName, zone, distM)
        local now = os.clock()
        table.insert(State.HitLogEntries, 1, {
            Text = text,
            Color = isHead and Color3.fromRGB(255, 215, 90) or Color3.fromRGB(230, 242, 255),
            Expire = now + 3.5,
        })
        while #State.HitLogEntries > 6 do
            table.remove(State.HitLogEntries)
        end
        table.insert(State.PendingNotifications, {
            Text = text,
            Duration = 2.5,
        })
    end
end

local function SpawnBulletTracer(startPos, endPos)
    if not Toggles.BulletTracerEnable.Value then return end
    local color = Options.BulletTracerColor.Value
    local mode = Options.BulletTracerType.Value
    local effectsFolder = Workspace:FindFirstChild("NoCollision") and Workspace.NoCollision:FindFirstChild("Effects") or Workspace

    local function CreateSegmentPart(p0, p1, thickness)
        local dist = (p1 - p0).Magnitude
        if dist < 0.05 then return end
        local part = Instance.new("Part")
        part.Name = "FlowTracer"
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CastShadow = false
        part.Material = Enum.Material.Neon
        part.Color = color
        part.Transparency = 0.05
        part.Size = Vector3.new(thickness, thickness, dist)
        part.CFrame = CFrame.lookAt(p0, p1) * CFrame.new(0, 0, -dist * 0.5)
        part.Parent = effectsFolder

        local tween = TweenService:Create(part, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Transparency = 1,
            Size = Vector3.new(0.01, 0.01, dist),
        })
        tween:Play()
        Debris:AddItem(part, 0.8)
    end

    if mode == "Line" then
        CreateSegmentPart(startPos, endPos, 0.06)
    else
        -- Lightning jagged arc
        local totalDist = (endPos - startPos).Magnitude
        local segments = math.clamp(math.floor(totalDist / 12), 4, 18)
        local prev = startPos
        for i = 1, segments do
            local alpha = i / segments
            local pt = startPos:Lerp(endPos, alpha)
            if i < segments then
                local jitter = math.clamp(totalDist * 0.025, 0.25, 2.0)
                pt = pt + Vector3.new(
                    (math.random() - 0.5) * jitter,
                    (math.random() - 0.5) * jitter,
                    (math.random() - 0.5) * jitter
                )
            end
            CreateSegmentPart(prev, pt, 0.075)
            prev = pt
        end
    end
end

--============================================================================--
-- SILENT AIM HOOKS (Bullet.CreateBullet + __namecall Network Spoofing)
--============================================================================--

local function RaycastWeaponRay(originPos, dir, maxDist)
    if typeof(originPos) ~= "Vector3" or typeof(dir) ~= "Vector3" or dir.Magnitude < 1e-4 then
        return nil
    end
    local unitDir = dir.Unit
    local ignoreList = { LocalPlayer.Character, Camera }
    local noCol = Workspace:FindFirstChild("NoCollision")
    local dropped = Workspace:FindFirstChild("DroppedItems")
    if noCol then table.insert(ignoreList, noCol) end
    if dropped then table.insert(ignoreList, dropped) end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.IgnoreWater = false
    params.CollisionGroup = "WeaponRay"
    params.FilterDescendantsInstances = ignoreList

    local curOrigin = originPos
    local remaining = maxDist
    for _ = 1, 8 do
        if remaining < 0.05 then break end
        local res = Workspace:Raycast(curOrigin, unitDir * remaining, params)
        if not res then return nil end
        local hitInst = res.Instance
        local pt = hitInst:GetAttribute("PassThrough")
        if (pt ~= nil and pt ~= false and pt ~= 0) or hitInst:GetAttribute("Glass") or hitInst.Transparency >= 0.95 then
            -- Skip transparent/passthrough geometry except expanded hitboxes (which may have Transparency = 1)
            if not State.SavedHitboxes[hitInst] then
                table.insert(ignoreList, hitInst)
                params.FilterDescendantsInstances = ignoreList
                local stepDist = (res.Position - curOrigin).Magnitude + 0.05
                remaining = remaining - stepDist
                curOrigin = res.Position + unitDir * 0.05
            else
                return res
            end
        else
            return res
        end
    end
    return nil
end

local function GetCrosshairAimPoint(originPos, maxDist)
    local camCF = Camera and Camera.CFrame
    if not camCF then
        return originPos + Vector3.new(0, 0, -maxDist)
    end
    local res = RaycastWeaponRay(camCF.Position, camCF.LookVector, maxDist)
    local targetPt = res and res.Position or (camCF.Position + camCF.LookVector * maxDist)
    if (targetPt - originPos).Magnitude < 0.25 then
        targetPt = originPos + camCF.LookVector * maxDist
    end
    return targetPt
end

local function GetRealPartSize(part)
    local saved = State.SavedHitboxes[part]
    return (saved and saved.Size) or part.Size
end

local function IsLocalPosInsideRealPart(part, localPos)
    local half = GetRealPartSize(part) * 0.49
    return math.abs(localPos.X) <= half.X
        and math.abs(localPos.Y) <= half.Y
        and math.abs(localPos.Z) <= half.Z
end

local function BuildValidLocalCFrame(part, worldHitPos, originPos, serverPartPos)
    local realSize = GetRealPartSize(part)
    local half = realSize * 0.42
    local rel = Vector3.zero

    if typeof(worldHitPos) == "Vector3" and (worldHitPos - part.Position).Magnitude <= realSize.Magnitude * 0.52 then
        rel = part.CFrame:PointToObjectSpace(worldHitPos)
    elseif typeof(originPos) == "Vector3" then
        local refPos = serverPartPos or part.Position
        local toOrigin = originPos - refPos
        if toOrigin.Magnitude > 1e-4 then
            local localDir = part.CFrame:VectorToObjectSpace(toOrigin.Unit)
            rel = Vector3.new(localDir.X * half.X, localDir.Y * half.Y, localDir.Z * half.Z)
        end
    end

    rel = Vector3.new(
        math.clamp(rel.X, -half.X, half.X),
        math.clamp(rel.Y, -half.Y, half.Y),
        math.clamp(rel.Z, -half.Z, half.Z)
    )
    local clampedWorld = part.CFrame:PointToWorldSpace(rel)
    return part.CFrame:ToObjectSpace(CFrame.new(clampedWorld))
end

local function FireInflictSafe(part, localCF, shotId)
    State.InternalSending = true
    local ok = pcall(function()
        ProjectileInflictRemote:FireServer(part, localCF, shotId, tick())
    end)
    State.InternalSending = false
    return ok
end

local function ResolveHitTargetFromPart(hitInst)
    if not hitInst then return nil, nil end
    local cur = hitInst
    local rp = hitInst:FindFirstChild("RealParent")
    if rp and rp.Value then
        cur = rp.Value
    end
    local ancestor = cur
    local topModel = nil
    while ancestor and ancestor ~= Workspace do
        if ancestor:IsA("Model") then
            topModel = ancestor
            local hum = ancestor:FindFirstChildOfClass("Humanoid")
            if hum then
                return ancestor, hum
            end
        end
        ancestor = ancestor.Parent
    end
    if topModel and topModel.PrimaryPart and topModel.PrimaryPart:GetAttribute("Health") then
        return topModel, nil
    end
    return nil, nil
end

local function FindArcHitOnStretchedNeck(originPos, shotDir, maxDist)
    if typeof(originPos) ~= "Vector3" or typeof(shotDir) ~= "Vector3" or shotDir.Magnitude < 1e-4 then
        return nil, nil
    end
    if next(State.SavedNeckByModel) == nil then
        return nil, nil
    end
    local unitDir = shotDir.Unit
    local _, dropG, realV = GetLocalWeaponBallistics()
    local projVel = math.max(realV, 400)
    local bestModel, bestPart, bestDistAlong = nil, nil, math.huge

    for model, neckInfo in pairs(State.SavedNeckByModel) do
        local head = neckInfo and neckInfo.Head
        if model and model.Parent and head and head.Parent then
            local hum = model:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                local headPos = head.Position
                local toHead = headPos - originPos
                local along = toHead:Dot(unitDir)
                if along > 0 and along <= maxDist then
                    local t = along / projVel
                    local rayPtAtAlong = originPos + unitDir * along - Vector3.new(0, 0.5 * dropG * t * t, 0)
                    local perpDist = (headPos - rayPtAtAlong).Magnitude
                    if perpDist <= 3.0 and along < bestDistAlong then
                        bestDistAlong = along
                        bestModel = model
                        bestPart = model:FindFirstChild("HeadTopHitBox") or head
                    end
                end
            end
        end
    end
    return bestModel, bestPart
end

local function DispatchInstantInflict(part, targetModel, originPos, shotId, fireStart, maxHits, hitPoint, serverPartPos)
    local rtt = os.clock() - fireStart
    local _, _, realVel = GetLocalWeaponBallistics()
    local dist = ((serverPartPos or part.Position) - originPos).Magnitude
    local minFlight = (dist / math.max(realVel, 400)) * 1.02 + 0.002
    local waitDelay = math.max(0, minFlight - rtt)

    local function sendInflict()
        local ok, err = pcall(function()
            if not (part and part.Parent) then return end
            local hum = targetModel and targetModel:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health <= 0 then return end
            local livePos = (typeof(hitPoint) == "Vector3" and (hitPoint - part.Position).Magnitude <= GetRealPartSize(part).Magnitude * 0.52)
                and hitPoint
                or part.Position
            local localCF = BuildValidLocalCFrame(part, livePos, originPos, serverPartPos)
            for _ = 1, (maxHits or 1) do
                FireInflictSafe(part, localCF, shotId)
            end
            TriggerHitFeedback(part, serverPartPos or livePos)
        end)
        if not ok then
            ReportErrorOnce("InstantHit", err)
        end
    end

    if waitDelay <= 0.004 then
        task.defer(sendInflict)
    else
        task.delay(waitDelay, sendInflict)
    end
end

local function MakeAimProxy(aimPart, originPos, targetPos)
    if not (aimPart and typeof(aimPart.CFrame) == "CFrame" and typeof(targetPos) == "Vector3") then
        return aimPart
    end
    if (targetPos - originPos).Magnitude < 1e-4 then
        return aimPart
    end
    local spoofCF = CFrame.lookAt(originPos, targetPos)
    return setmetatable({
        CFrame = spoofCF,
        Position = originPos,
    }, {
        __index = function(_, k)
            local val = aimPart[k]
            if typeof(val) == "function" then
                return function(_, ...)
                    return val(aimPart, ...)
                end
            end
            return val
        end,
    })
end

local function HookBulletModule(BulletMod)
    if not (BulletMod and typeof(BulletMod) == "table" and typeof(rawget(BulletMod, "CreateBullet")) == "function") then
        return false
    end
    if State.OriginalCreateBullet then
        return true
    end
    State.BulletModule = BulletMod
    local trueOrig = (getgenv and getgenv().FlowCC_OrigCreateBullet) or BulletMod.CreateBullet
    if getgenv and not getgenv().FlowCC_OrigCreateBullet then
        getgenv().FlowCC_OrigCreateBullet = trueOrig
    end
    State.OriginalCreateBullet = trueOrig
    BulletMod.CreateBullet = function(self, weapon, worldModel, viewModel, aimPart, toolStance, ammoType, lastUseTime, recoilPos, ...)
        if State.Unloaded or not (Toggles and Toggles.ModInfiniteRange) then
            return State.OriginalCreateBullet(self, weapon, worldModel, viewModel, aimPart, toolStance, ammoType, lastUseTime, recoilPos, ...)
        end

        local aimProxy = aimPart
        local silentLocked = State.LastSilentResult
        local barrelPos = GetBarrelWorldPosition()
        local originPos = GetCameraOrigin()
        local srvOrigin = GetServerCameraOrigin()
        local maxD = Toggles.ModInfiniteRange.Value and 15000 or 4000
        local silentUsed = false

        if Toggles.SilentAimEnable.Value and silentLocked and silentLocked.Model and silentLocked.Part then
            local hitChance = Options.SilentAimHitChance.Value
            if math.random(1, 100) <= hitChance then
                local targetPos = ComputeAimPoint(
                    originPos,
                    silentLocked.Model,
                    silentLocked.Part,
                    Toggles.ModInstantHit.Value,
                    Toggles.ModNoBulletDrop.Value,
                    false,
                    false
                )
                if targetPos and (targetPos - originPos).Magnitude > 1e-4 then
                    silentUsed = true
                    aimProxy = MakeAimProxy(aimPart, originPos, targetPos)
                    local srvPartPos = GetResolvedServerPartPosition(silentLocked.Model, silentLocked.Part)
                    local srvPos = ComputeAimPoint(srvOrigin, silentLocked.Model, silentLocked.Part, false, false, true, true)
                    local srvDir = (srvPos and (srvPos - srvOrigin).Magnitude > 1e-4) and (srvPos - srvOrigin).Unit or (targetPos - originPos).Unit
                    local isOccluded = (not IsPositionVisible(originPos, targetPos, silentLocked.Model))
                        or (srvPartPos ~= nil and not IsPositionVisible(srvOrigin, srvPartPos, silentLocked.Model))
                    local useWallbang = Toggles.SilentAimWallbang.Value and isOccluded
                    State.ActiveShots.__latest = {
                        TargetModel = silentLocked.Model,
                        Part = silentLocked.Part,
                        WorldPos = targetPos,
                        OriginPos = originPos,
                        ServerOriginPos = srvOrigin,
                        ServerPartPos = srvPartPos,
                        UnitDir = (targetPos - originPos).Unit,
                        ServerUnitDir = srvDir,
                        BarrelPos = barrelPos,
                        Instant = Toggles.ModInstantHit.Value,
                        Wallbang = useWallbang,
                        MaxHits = GetCurrentWeaponPellets(),
                        HitCount = 0,
                        Time = os.clock(),
                    }
                end
            else
                State.ActiveShots.__latest = {
                    SkipSilent = true,
                    Time = os.clock(),
                }
            end
        end

        if not silentUsed then
            local freeCamExploitOn = (State.FreeCamMode == "Exploit")
            if Toggles.ModNoSpread.Value or freeCamExploitOn then
                local crosshairPos = GetCrosshairAimPoint(originPos, maxD)
                aimProxy = MakeAimProxy(aimPart, originPos, crosshairPos)
                local noSpreadDir = (crosshairPos - originPos).Unit
                if State.ActiveShots.__latest and State.ActiveShots.__latest.SkipSilent then
                    State.ActiveShots.__latest.NoSpreadDir = noSpreadDir
                    State.ActiveShots.__latest.OriginPos = originPos
                    State.ActiveShots.__latest.ServerOriginPos = srvOrigin
                    State.ActiveShots.__latest.BarrelPos = barrelPos
                    State.ActiveShots.__latest.MaxHits = GetCurrentWeaponPellets()
                else
                    State.ActiveShots.__latest = {
                        NoSpreadDir = noSpreadDir,
                        OriginPos = originPos,
                        ServerOriginPos = srvOrigin,
                        BarrelPos = barrelPos,
                        MaxHits = GetCurrentWeaponPellets(),
                        HitCount = 0,
                        Time = os.clock(),
                    }
                end
                if Toggles.BulletTracerEnable.Value then
                    SpawnBulletTracer(barrelPos, crosshairPos)
                end
            elseif Toggles.BulletTracerEnable.Value and aimPart then
                local dir = aimPart.CFrame.LookVector
                local res = RaycastWeaponRay(originPos, dir, maxD)
                SpawnBulletTracer(barrelPos, res and res.Position or (originPos + dir * 600))
            end
        end

        local r1, r2, r3, r4 = State.OriginalCreateBullet(self, weapon, worldModel, viewModel, aimProxy, toolStance, ammoType, lastUseTime, recoilPos, ...)
        if Toggles.ModNoRecoil.Value then
            return 0, 0, r3, { x = { Value = 0 }, y = { Value = 0 } }
        end
        if typeof(r1) == "number" and r1 < 0 then r1 = 0 end
        if typeof(r2) == "number" and r2 < 0 then r2 = 0 end
        return r1, r2, r3, r4
    end
    return true
end

local function InstallHooks()
    -- 1. Hook Bullet.CreateBullet (require with _getgc fallback)
    local okBullet, errBullet = pcall(function()
        local fpsFolder = ModulesFolder:FindFirstChild("FPS")
        local bulletScript = (fpsFolder and fpsFolder:FindFirstChild("Bullet")) or ModulesFolder:FindFirstChild("Bullet")
        if bulletScript then
            HookBulletModule(require(bulletScript))
        end
    end)
    if not State.OriginalCreateBullet and _getgc then
        pcall(function()
            for _, obj in ipairs(_getgc(true)) do
                if typeof(obj) == "table" and typeof(rawget(obj, "CreateBullet")) == "function" then
                    if HookBulletModule(obj) then
                        break
                    end
                end
            end
        end)
    end
    if not State.OriginalCreateBullet and not okBullet and errBullet then
        ReportErrorOnce("BulletHook", errBullet)
    end

    -- 2. Hook __namecall for FireProjectile, VisualProjectile, ProjectileInflict & AC bypass
    if _hookmetamethod and _getnamecallmethod and not State.OriginalHook then
        local function HandleNamecall(oldNamecall, self, ...)
            if State.Unloaded or State.InternalSending then
                return oldNamecall(self, ...)
            end

            -- Fast-path: return immediately for all unrelated instances before calling getnamecallmethod or packing {...}
            if self ~= FireProjectileRemote
                and self ~= ProjectileInflictRemote
                and self ~= VisualProjectileRemote
                and self ~= ErrorLogRemote1
                and self ~= ErrorLogRemote2
                and self ~= UACRemote
            then
                return oldNamecall(self, ...)
            end

            local method = _getnamecallmethod()

            -- Anti-cheat telemetry blocker (no args table allocation needed)
            if (self == ErrorLogRemote1 or self == ErrorLogRemote2 or self == UACRemote) and (method == "FireServer" or method == "InvokeServer") then
                return nil
            end

            if self == ProjectileInflictRemote and method == "FireServer" then
                local args = { ... }
                if IsAntiCheatReportPayload(args) then
                    return nil
                end

                local shotId = args[3]
                local shotInfo = (shotId and State.ActiveShots[shotId]) or nil
                if shotInfo and shotInfo.HandledByInstant then
                    return nil
                end

                if shotInfo and shotInfo.Part and shotInfo.Part.Parent then
                    local maxHits = shotInfo.MaxHits or 1
                    local count = shotInfo.HitCount or 0
                    if count >= maxHits then
                        return nil
                    end
                    shotInfo.HitCount = count + 1

                    local hitPart = shotInfo.Part
                    local origPart = args[1]
                    local origCF = args[2]
                    local useOrigCF = false

                    if origPart == hitPart and not State.SavedHitboxes[hitPart] and typeof(origCF) == "CFrame" then
                        if IsLocalPosInsideRealPart(hitPart, origCF.Position) then
                            useOrigCF = true
                        end
                    end

                    args[1] = hitPart
                    if not useOrigCF then
                        local worldGuess = nil
                        if typeof(origPart) == "Instance" and origPart:IsA("BasePart") and typeof(origCF) == "CFrame" then
                            worldGuess = origPart.CFrame:PointToWorldSpace(origCF.Position)
                        end
                        args[2] = BuildValidLocalCFrame(hitPart, worldGuess, shotInfo.ServerOriginPos or shotInfo.OriginPos, shotInfo.ServerPartPos)
                    end

                    task.defer(TriggerHitFeedback, hitPart, shotInfo.ServerPartPos or hitPart.Position)
                    if _setnamecallmethod then _setnamecallmethod(method) end
                    return oldNamecall(self, unpack(args, 1, math.max(#args, 4)))
                else
                    local hitArg = args[1]
                    if typeof(hitArg) == "Instance" and hitArg:IsA("BasePart") and State.SavedHitboxes[hitArg] then
                        local origCF = args[2]
                        local worldHit = (typeof(origCF) == "CFrame") and hitArg.CFrame:PointToWorldSpace(origCF.Position) or hitArg.Position
                        args[2] = BuildValidLocalCFrame(hitArg, worldHit, GetServerCameraOrigin())
                    end
                    task.defer(function()
                        local hitPos = (typeof(hitArg) == "Instance" and hitArg:IsA("BasePart")) and hitArg.Position or nil
                        TriggerHitFeedback(hitArg, hitPos)
                    end)
                    if _setnamecallmethod then _setnamecallmethod(method) end
                    return oldNamecall(self, unpack(args, 1, math.max(#args, 4)))
                end
            end

            if self == FireProjectileRemote and method == "InvokeServer" then
                local args = { ... }
                    local shotId = args[2]
                    local pending = State.ActiveShots.__latest
                    local chosen = nil
                    local skipSilent = false
                    local noSpreadDir = nil

                    if pending and (os.clock() - pending.Time) < 0.25 then
                        State.ActiveShots.__latest = nil
                        skipSilent = pending.SkipSilent == true
                        noSpreadDir = pending.NoSpreadDir
                        if pending.Part then
                            chosen = pending
                        end
                    elseif not skipSilent and Toggles.SilentAimEnable.Value and State.CachedSilentAim and (os.clock() - State.CachedSilentAim.Time) < 0.25 then
                        if math.random(1, 100) <= Options.SilentAimHitChance.Value then
                            local ca = State.CachedSilentAim
                            chosen = {
                                TargetModel = ca.TargetModel,
                                Part = ca.Part,
                                WorldPos = ca.WorldPos,
                                OriginPos = ca.OriginPos,
                                ServerOriginPos = ca.ServerOriginPos,
                                ServerPartPos = ca.ServerPartPos,
                                BarrelPos = ca.BarrelPos,
                                UnitDir = ca.UnitDir,
                                ServerUnitDir = ca.ServerUnitDir,
                                Instant = Toggles.ModInstantHit.Value,
                                Wallbang = ca.Wallbang,
                                MaxHits = GetCurrentWeaponPellets(),
                                HitCount = 0,
                                Time = os.clock(),
                            }
                        end
                    end

                    if chosen and chosen.Part and chosen.Part.Parent and chosen.UnitDir then
                        args[1] = chosen.ServerUnitDir or chosen.UnitDir
                        local useDirectInflict = (chosen.Instant or chosen.Wallbang) and shotId ~= nil
                        if useDirectInflict then
                            chosen.HandledByInstant = true
                        end
                        if shotId then
                            State.ActiveShots[shotId] = chosen
                        end
                        if Toggles.BulletTracerEnable.Value then
                            task.defer(SpawnBulletTracer, chosen.BarrelPos, chosen.WorldPos)
                        end

                        local fireStart = os.clock()
                        if _setnamecallmethod then _setnamecallmethod(method) end
                        local okServer = oldNamecall(self, unpack(args, 1, math.max(#args, 3)))
                        if okServer and useDirectInflict then
                            DispatchInstantInflict(chosen.Part, chosen.TargetModel, chosen.ServerOriginPos or chosen.OriginPos, shotId, fireStart, chosen.MaxHits, nil, chosen.ServerPartPos)
                        elseif not okServer and shotId then
                            State.ActiveShots[shotId] = nil
                        end
                        return okServer
                    else
                        local originPos = GetCameraOrigin()
                        local srvOrigin = GetServerCameraOrigin()
                        local freeCamExploitOn = (State.FreeCamMode == "Exploit")
                        if noSpreadDir and (Toggles.ModNoSpread.Value or freeCamExploitOn) then
                            args[1] = noSpreadDir
                        elseif (Toggles.ModNoSpread.Value or freeCamExploitOn) and typeof(args[1]) == "Vector3" then
                            local maxD = Toggles.ModInfiniteRange.Value and 15000 or 4000
                            args[1] = (GetCrosshairAimPoint(originPos, maxD) - originPos).Unit
                        end

                        local shotDir = args[1]
                        local maxDist = Toggles.ModInfiniteRange.Value and 15000 or 4000
                        local rayRes = (typeof(shotDir) == "Vector3") and RaycastWeaponRay(originPos, shotDir, maxDist) or nil
                        local hitInst = rayRes and rayRes.Instance or nil
                        local hitModel, hitHum = ResolveHitTargetFromPart(hitInst)

                        -- If aiming manually from FreeCam Exploit over cover, resolve target along Camera ray too
                        local freeCamPeekHit = false
                        if (not hitModel) and freeCamExploitOn and Camera then
                            local camRes = RaycastWeaponRay(Camera.CFrame.Position, Camera.CFrame.LookVector, maxDist)
                            if camRes and camRes.Instance then
                                local cm, ch = ResolveHitTargetFromPart(camRes.Instance)
                                if cm then
                                    rayRes = camRes
                                    hitInst = camRes.Instance
                                    hitModel, hitHum = cm, ch
                                    freeCamPeekHit = true
                                end
                            end
                        end

                        -- If aiming manually near a Lock-Neck stretched head with bullet drop arc, resolve it
                        local arcLockNeckHit = false
                        if (not hitModel) and typeof(shotDir) == "Vector3" then
                            local neckM, neckP = FindArcHitOnStretchedNeck(originPos, shotDir, maxDist)
                            if neckM and neckP then
                                hitModel = neckM
                                hitInst = neckP
                                hitHum = neckM:FindFirstChildOfClass("Humanoid")
                                arcLockNeckHit = true
                            end
                        end

                        local neckModified = hitModel and State.SavedNeckByModel[hitModel] ~= nil
                        local srvPartPos = (hitModel and hitInst) and GetResolvedServerPartPosition(hitModel, hitInst) or nil
                        local srvShift = (hitInst and srvPartPos) and (srvPartPos - hitInst.Position) or Vector3.zero
                        local needServerRedirect = hitInst and (
                            State.SavedHitboxes[hitInst]
                            or (neckModified and srvShift.Magnitude > 0.05)
                            or freeCamPeekHit
                            or (hitModel and State.Resolver[hitModel] and State.Resolver[hitModel].IsDesynced)
                            or (srvOrigin - originPos).Magnitude > 0.25
                        )

                        local serverAimWorld = nil
                        if needServerRedirect and srvPartPos then
                            if State.SavedHitboxes[hitInst] or arcLockNeckHit or freeCamPeekHit then
                                serverAimWorld = srvPartPos
                            elseif rayRes then
                                serverAimWorld = rayRes.Position + srvShift
                            else
                                serverAimWorld = srvPartPos
                            end
                            if arcLockNeckHit and not Toggles.ModInstantHit.Value then
                                local _, dropG, realV = GetLocalWeaponBallistics()
                                local ft = (serverAimWorld - srvOrigin).Magnitude / math.max(realV, 400)
                                serverAimWorld = serverAimWorld + Vector3.new(0, 0.5 * dropG * ft * ft, 0)
                            end
                            if (serverAimWorld - srvOrigin).Magnitude > 1e-4 then
                                local realDir = (serverAimWorld - srvOrigin).Unit
                                args[1] = realDir
                                shotDir = realDir
                            end
                        end

                        local preShot = nil
                        local validTarget = (hitHum and hitHum.Health > 0) or ((not hitHum) and hitModel ~= nil)
                        local useManualInstant = Toggles.ModInstantHit.Value or freeCamPeekHit
                        if shotId and hitInst and validTarget and useManualInstant then
                            local _, dropG, realV = GetLocalWeaponBallistics()
                            local aimTarget = serverAimWorld or (rayRes and rayRes.Position) or srvPartPos or hitInst.Position
                            local d = (aimTarget - srvOrigin).Magnitude
                            local ft = d / math.max(realV, 400)
                            local arcTarget = (dropG > 0) and (aimTarget + Vector3.new(0, 0.5 * dropG * ft * ft, 0)) or aimTarget
                            local srvDir = ((arcTarget - srvOrigin).Magnitude > 1e-4) and (arcTarget - srvOrigin).Unit or shotDir
                            args[1] = srvDir
                            preShot = {
                                TargetModel = hitModel,
                                Part = hitInst,
                                WorldPos = aimTarget,
                                OriginPos = originPos,
                                ServerOriginPos = srvOrigin,
                                ServerPartPos = srvPartPos,
                                UnitDir = (typeof(shotDir) == "Vector3") and shotDir.Unit or nil,
                                ServerUnitDir = srvDir,
                                HandledByInstant = true,
                                MaxHits = GetCurrentWeaponPellets(),
                                HitCount = 0,
                                Time = os.clock(),
                            }
                            State.ActiveShots[shotId] = preShot
                        elseif shotId and (noSpreadDir or needServerRedirect) then
                            State.ActiveShots[shotId] = {
                                UnitDir = noSpreadDir or shotDir,
                                ServerUnitDir = (needServerRedirect and typeof(args[1]) == "Vector3") and args[1] or nil,
                                OriginPos = originPos,
                                ServerOriginPos = srvOrigin,
                                ServerPartPos = srvPartPos,
                                MaxHits = GetCurrentWeaponPellets(),
                                HitCount = 0,
                                Time = os.clock(),
                            }
                        end

                        local fireStart = os.clock()
                        if _setnamecallmethod then _setnamecallmethod(method) end
                        local okServer = oldNamecall(self, unpack(args, 1, math.max(#args, 3)))
                        if okServer and preShot and shotId then
                            DispatchInstantInflict(hitInst, hitModel, srvOrigin, shotId, fireStart, preShot.MaxHits, rayRes and rayRes.Position or nil, srvPartPos)
                        elseif not okServer and shotId then
                            State.ActiveShots[shotId] = nil
                        end
                        return okServer
                    end
                end

            if self == VisualProjectileRemote and method == "FireServer" then
                local args = { ... }
                local shotId = args[2]
                local shotInfo = shotId and State.ActiveShots[shotId]
                if shotInfo and (shotInfo.ServerUnitDir or shotInfo.UnitDir) then
                    args[1] = shotInfo.ServerUnitDir or shotInfo.UnitDir
                    if _setnamecallmethod then _setnamecallmethod(method) end
                    return oldNamecall(self, unpack(args, 1, math.max(#args, 2)))
                elseif Toggles.ModNoSpread.Value then
                    local originPos = GetCameraOrigin()
                    local maxD = Toggles.ModInfiniteRange.Value and 15000 or 4000
                    args[1] = (GetCrosshairAimPoint(originPos, maxD) - originPos).Unit
                    if _setnamecallmethod then _setnamecallmethod(method) end
                    return oldNamecall(self, unpack(args, 1, math.max(#args, 2)))
                end
            end

            return oldNamecall(self, ...)
        end

        if getgenv and getgenv().FlowCC_OrigNamecall then
            getgenv().FlowCC_NamecallHandler = HandleNamecall
            State.OriginalHook = getgenv().FlowCC_OrigNamecall
        else
            local oldNamecall
            if getgenv then
                getgenv().FlowCC_NamecallHandler = HandleNamecall
                oldNamecall = _hookmetamethod(game, "__namecall", _newcclosure(function(self, ...)
                    local handler = getgenv().FlowCC_NamecallHandler
                    if handler then
                        return handler(oldNamecall, self, ...)
                    end
                    return oldNamecall(self, ...)
                end))
                getgenv().FlowCC_OrigNamecall = oldNamecall
            else
                oldNamecall = _hookmetamethod(game, "__namecall", _newcclosure(function(self, ...)
                    return HandleNamecall(oldNamecall, self, ...)
                end))
            end
            State.OriginalHook = oldNamecall
        end
    end
end

InstallHooks()

--============================================================================--
-- FPS CONTROLLER DISCOVERY & GUN MODS
--============================================================================--

local function RefreshFpsObject()
    local char = LocalPlayer.Character
    if State.FpsObject and typeof(State.FpsObject) == "table" and rawget(State.FpsObject, "character") == char then
        return State.FpsObject
    end
    State.FpsObject = nil
    if not _getgc or State.FpsScanRunning then return nil end
    if not (char and char.Parent) then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not (hum and hum.Health > 0) then return nil end
    if not (Camera and Camera:FindFirstChild("ViewModel")) then return nil end

    local now = os.clock()
    if (now - State.LastFpsScanTick) < 3.0 then
        return nil
    end
    State.LastFpsScanTick = now
    State.FpsScanRunning = true

    task.spawn(function()
        local ok, gc = pcall(_getgc, true)
        if ok and type(gc) == "table" and not State.Unloaded then
            local curChar = LocalPlayer.Character
            for _, v in ipairs(gc) do
                if type(v) == "table" and rawget(v, "character") == curChar and rawget(v, "springs") and rawget(v, "rs_Player") then
                    State.FpsObject = v
                    break
                end
            end
        end
        State.FpsScanRunning = false
    end)
    return nil
end

local function ApplyAmmoAndWeaponAttributes()
    local noSpread = Toggles.ModNoSpread.Value
    local noDrop = Toggles.ModNoBulletDrop.Value
    local noRecoil = Toggles.ModNoRecoil.Value
    local instantHit = Toggles.ModInstantHit.Value
    local noMuzzle = Toggles.ModNoMuzzle.Value

    for _, ammo in ipairs(AmmoTypesFolder:GetChildren()) do
        if not State.SavedAmmo[ammo] then
            State.SavedAmmo[ammo] = {
                AccuracyDeviation = ammo:GetAttribute("AccuracyDeviation"),
                ProjectileDrop = ammo:GetAttribute("ProjectileDrop"),
                RecoilStrength = ammo:GetAttribute("RecoilStrength"),
                MuzzleVelocity = ammo:GetAttribute("MuzzleVelocity"),
            }
        end
        local orig = State.SavedAmmo[ammo]
        local pellets = ammo:GetAttribute("Pellets")
        if noSpread then
            -- Bullet.ModuleScript falls back to 50 spread when Pellets > 1 and AccuracyDeviation <= 0 or nil
            ammo:SetAttribute("AccuracyDeviation", (typeof(pellets) == "number" and pellets > 1) and 0.001 or 0)
        else
            ammo:SetAttribute("AccuracyDeviation", orig.AccuracyDeviation)
        end
        if orig.ProjectileDrop ~= nil then
            ammo:SetAttribute("ProjectileDrop", noDrop and 0 or orig.ProjectileDrop)
        end
        if orig.RecoilStrength ~= nil then
            ammo:SetAttribute("RecoilStrength", noRecoil and 0 or orig.RecoilStrength)
        end
        if orig.MuzzleVelocity ~= nil then
            -- Bullet.ModuleScript skips ProjectileInflict if MuzzleVelocity >= 3300
            ammo:SetAttribute("MuzzleVelocity", instantHit and 3299 or orig.MuzzleVelocity)
        end
    end

    for _, weap in ipairs(RangedWeaponsFolder:GetChildren()) do
        if not State.SavedWeapons[weap] then
            local patternSaved = {}
            local rp = weap:FindFirstChild("RecoilPattern")
            if rp then
                for _, step in ipairs(rp:GetChildren()) do
                    local x = step:FindFirstChild("x")
                    local y = step:FindFirstChild("y")
                    patternSaved[step] = {
                        x = x and x.Value or nil,
                        y = y and y.Value or nil,
                    }
                end
            end
            State.SavedWeapons[weap] = {
                MuzzleEffect = weap:GetAttribute("MuzzleEffect"),
                Pattern = patternSaved,
            }
        end
        local orig = State.SavedWeapons[weap]
        if orig.MuzzleEffect ~= nil then
            weap:SetAttribute("MuzzleEffect", (not noMuzzle) and orig.MuzzleEffect or false)
        end
        for step, vals in pairs(orig.Pattern) do
            if step.Parent then
                if step:FindFirstChild("x") and vals.x then
                    step.x.Value = noRecoil and 0 or vals.x
                end
                if step:FindFirstChild("y") and vals.y then
                    step.y.Value = noRecoil and 0 or vals.y
                end
            end
        end
    end
end

for _, id in ipairs({ "ModNoSpread", "ModNoBulletDrop", "ModNoRecoil", "ModInstantHit", "ModNoMuzzle" }) do
    Toggles[id]:OnChanged(ApplyAmmoAndWeaponAttributes)
end
ApplyAmmoAndWeaponAttributes()

local function ApplyScreenEffectsSuppression()
    local suppress = Toggles.ModNoScreenEffect.Value
    local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
    if playerGui then
        local noInset = playerGui:FindFirstChild("NoInsetGui")
        local mainFrame = noInset and noInset:FindFirstChild("MainFrame")
        local screenFx = mainFrame and mainFrame:FindFirstChild("ScreenEffects")
        if screenFx then
            for _, name in ipairs({ "Flashbang", "Visor", "HelmetMask", "Mask", "Parallax", "Radiation" }) do
                local frame = screenFx:FindFirstChild(name)
                if frame and frame:IsA("GuiObject") then
                    if suppress then
                        if State.SavedScreenEffects[frame] == nil then
                            State.SavedScreenEffects[frame] = frame.Visible
                        end
                        frame.Visible = false
                    elseif State.SavedScreenEffects[frame] ~= nil then
                        frame.Visible = State.SavedScreenEffects[frame]
                        State.SavedScreenEffects[frame] = nil
                    end
                end
            end
            for _, name in ipairs({ "NightVisionTube", "SnowBall" }) do
                local img = screenFx:FindFirstChild(name)
                if img and img:IsA("ImageLabel") and suppress then
                    img.ImageTransparency = 1
                end
            end
        end

        local dmgMod = playerGui:FindFirstChild("DamageModule")
        if dmgMod and suppress then
            for _, name in ipairs({ "DamageScreen", "HealScreen", "SuppressionScreen" }) do
                local img = dmgMod:FindFirstChild(name)
                if img and img:IsA("ImageLabel") then
                    img.ImageTransparency = 1
                end
            end
        end
    end

    if suppress then
        for _, fxName in ipairs({ "ADS_DOF", "DDOF", "WaterBlur" }) do
            local fx = Lighting:FindFirstChild(fxName)
            if fx and fx:IsA("PostEffect") then
                fx.Enabled = false
            end
        end
        local hurt = Lighting:FindFirstChild("HurtEffect")
        if hurt and hurt:IsA("ColorCorrectionEffect") then hurt.Contrast = 0 end
        local lowHp = Lighting:FindFirstChild("LowHealthEffect")
        if lowHp and lowHp:IsA("ColorCorrectionEffect") then lowHp.Saturation = 0 end
    end
end

local function HookSpringMod(sp, isActiveFn)
    if not sp or type(sp) ~= "table" or State.HookedSprings[sp] then return end
    if type(sp.shove) ~= "function" or type(sp.update) ~= "function" then return end
    local origShove = sp.shove
    local origUpdate = sp.update
    State.HookedSprings[sp] = {
        Shove = origShove,
        Update = origUpdate,
        ActiveFn = isActiveFn,
    }
    sp.shove = function(self, ...)
        if not State.Unloaded and isActiveFn() then
            return
        end
        return origShove(self, ...)
    end
    sp.update = function(self, dt, ...)
        if not State.Unloaded and isActiveFn() then
            local z = Vector3.zero
            self.Position = z
            self.Velocity = z
            self.Target = z
            return z
        end
        return origUpdate(self, dt, ...)
    end
end

local NoRecoilActiveFn = function() return Toggles.ModNoRecoil.Value end
local NoBobActiveFn = function() return Toggles.ModNoGunBob.Value end
local NoTiltActiveFn = function() return Toggles.ModNoAimTilt.Value end

local function UpdateRuntimeGunModsAndViewModel()
    local fps = RefreshFpsObject()
    local now = os.clock()

    if Toggles.ModNoScreenEffect.Value and (now - State.LastScreenFxTick) >= 0.25 then
        State.LastScreenFxTick = now
        ApplyScreenEffectsSuppression()
    end

    if Toggles.ModNoMuzzle.Value and (now - State.LastMuzzleTick) >= 0.15 then
        State.LastMuzzleTick = now
        local barrel = GetBarrelPart()
        if barrel then
            for _, ch in ipairs(barrel:GetChildren()) do
                if ch:IsA("ParticleEmitter") or ch:IsA("PointLight") then
                    if ch.Enabled then ch.Enabled = false end
                end
            end
        end
    end

    if not fps then return end

    if fps.weapon ~= State.LastWeaponObj then
        State.LastWeaponObj = fps.weapon
        State.BaseWeaponOffset = fps.weaponOffSet
        State.SavedFpsProps = {
            AimInSpeed = fps.AimInSpeed,
            AimOutSpeed = fps.AimOutSpeed,
            AimReadyTime = fps.AimReadyTime,
            zoomSpeed = fps.zoomSpeed,
            EquipTValue = fps.EquipTValue,
            sprintIdleOffset = fps.sprintIdleOffset,
        }
    end

    -- Force Auto
    if fps.weapon then
        if Toggles.ModForceAuto.Value then
            if not State.SavedFireModes[fps.weapon] then
                State.SavedFireModes[fps.weapon] = {
                    FireModes = fps.FireModes,
                    FireModeIndex = fps.FireModeIndex,
                    FireModeAttr = fps.weapon:GetAttribute("FireMode"),
                    FireModeIndexAttr = fps.weapon:GetAttribute("FireModeIndex"),
                }
            end
            if not fps.FireModes or fps.FireModes[fps.FireModeIndex] ~= "Auto" then
                fps.FireModes = { "Auto" }
                fps.FireModeIndex = 1
                pcall(function()
                    fps.weapon:SetAttribute("FireMode", "Auto")
                    fps.weapon:SetAttribute("FireModeIndex", 1)
                end)
            end
            if fps.weapon:GetAttribute("NeedsCycle") then
                pcall(function() fps.weapon:SetAttribute("NeedsCycle", false) end)
                fps.useDebounce = false
            end
        elseif State.SavedFireModes[fps.weapon] then
            local orig = State.SavedFireModes[fps.weapon]
            if orig.FireModes then fps.FireModes = orig.FireModes end
            if orig.FireModeIndex then fps.FireModeIndex = orig.FireModeIndex end
            pcall(function()
                if orig.FireModeAttr ~= nil then fps.weapon:SetAttribute("FireMode", orig.FireModeAttr) end
                if orig.FireModeIndexAttr ~= nil then fps.weapon:SetAttribute("FireModeIndex", orig.FireModeIndexAttr) end
            end)
            State.SavedFireModes[fps.weapon] = nil
        end
    end

    -- Hook springs directly so FPS RenderStepped cannot shove/update tilt, recoil, or bob before us
    if fps.springs then
        for _, sName in ipairs({ "recoilPos", "recoilRot", "cameraRecoil" }) do
            HookSpringMod(fps.springs[sName], NoRecoilActiveFn)
        end
        for _, sName in ipairs({ "walkCycle", "gunSway", "sprintCycle" }) do
            HookSpringMod(fps.springs[sName], NoBobActiveFn)
        end
        for _, sName in ipairs({ "strafeTilt", "wallTouchTilt", "sway", "jumpTilt", "jumpCameraTilt", "leanAlpha" }) do
            HookSpringMod(fps.springs[sName], NoTiltActiveFn)
        end
    end

    local zeroVec = Vector3.zero
    if Toggles.ModNoRecoil.Value and fps.springs then
        for _, sName in ipairs({ "recoilPos", "recoilRot", "cameraRecoil" }) do
            local sp = fps.springs[sName]
            if sp then
                sp.Position = zeroVec
                sp.Velocity = zeroVec
                sp.Target = zeroVec
            end
        end
        fps.RecoilPatternPos = 0
    end

    if Toggles.ModNoGunBob.Value and fps.springs then
        for _, sName in ipairs({ "walkCycle", "gunSway", "sprintCycle" }) do
            local sp = fps.springs[sName]
            if sp then
                sp.Position = zeroVec
                sp.Velocity = zeroVec
                sp.Target = zeroVec
            end
        end
    end

    if Toggles.ModNoAimTilt.Value and fps.springs then
        for _, sName in ipairs({ "strafeTilt", "wallTouchTilt", "sway", "jumpTilt", "jumpCameraTilt", "leanAlpha" }) do
            local sp = fps.springs[sName]
            if sp then
                sp.Position = zeroVec
                sp.Velocity = zeroVec
                sp.Target = zeroVec
            end
        end
        local prevLeanRot = fps.aimingLeanRotation or 0
        fps.aimingLeanRotation = 0
        if (fps.isAiming or fps.ToolStance == "Aim" or fps.ToolStance == "Ready") then
            if math.abs(prevLeanRot) > 0.01 and typeof(fps.targetPoseOffsetCFrame) == "CFrame" then
                fps.targetPoseOffsetCFrame = CFrame.fromEulerAnglesXYZ(0, 0, math.rad(prevLeanRot)) * fps.targetPoseOffsetCFrame
                if typeof(fps.poseOffsetCFrame) == "CFrame" then
                    fps.poseOffsetCFrame = fps.targetPoseOffsetCFrame
                end
            end
            if Camera then
                local rx, ry, rz = Camera.CFrame:ToOrientation()
                if math.abs(rz) > 1e-4 then
                    Camera.CFrame = CFrame.new(Camera.CFrame.Position) * CFrame.fromOrientation(rx, ry, 0)
                end
            end
        end
    end

    if Toggles.ModInstantAim.Value then
        fps.AimInSpeed = 0
        fps.AimOutSpeed = 0
        fps.AimReadyTime = 0
        fps.zoomSpeed = 0
        if fps.ToolStance == "Aim" or fps.ToolStance == "Ready" then
            fps.poseOffsetCFrame = fps.targetPoseOffsetCFrame
        end
    elseif State.SavedFpsProps.AimInSpeed ~= nil then
        fps.AimInSpeed = State.SavedFpsProps.AimInSpeed
        fps.AimOutSpeed = State.SavedFpsProps.AimOutSpeed
        fps.AimReadyTime = State.SavedFpsProps.AimReadyTime
        fps.zoomSpeed = State.SavedFpsProps.zoomSpeed
    end

    if Toggles.ModInstantEquip.Value then
        fps.EquipTValue = 0
        if fps.leftHandGrip_ik then
            fps.leftHandGrip_ik.Weight = 1
        end
        if fps.clientAnimationTracks and fps.clientAnimationTracks.Equip then
            local tr = fps.clientAnimationTracks.Equip
            if tr.IsPlaying then
                if tr.Length > 0 then
                    tr.TimePosition = tr.Length * 0.96
                end
                tr:AdjustSpeed(100)
                if fps.isEquipped and not fps.equipping then
                    tr:Stop(0)
                end
            end
        end
        if fps.serverAnimationTracks and fps.serverAnimationTracks.Equip then
            local tr = fps.serverAnimationTracks.Equip
            if tr.IsPlaying then
                if tr.Length > 0 then
                    tr.TimePosition = tr.Length * 0.96
                end
                tr:AdjustSpeed(100)
                if fps.isEquipped and not fps.equipping then
                    tr:Stop(0)
                end
            end
        end
    elseif State.SavedFpsProps.EquipTValue ~= nil then
        fps.EquipTValue = State.SavedFpsProps.EquipTValue
    end

    if fps.SprintButtonHeld then
        State.IntendedSprint = true
    elseif not fps.sprinting and not fps.reloading and not fps.MouseHeld then
        State.IntendedSprint = false
    end
    local wantsSprint = fps.SprintButtonHeld or fps.sprinting or State.IntendedSprint

    if Toggles.ModShootRunning.Value then
        if fps.weaponOffSet then
            fps.sprintIdleOffset = fps.weaponOffSet
        end
        if fps.lerpValues and fps.lerpValues.sprint then
            fps.lerpValues.sprint.Value = 0
        end
        if wantsSprint and not fps.isAiming then
            fps.sprinting = true
            if fps.rs_Player and fps.rs_Player:FindFirstChild("Status") then
                fps.rs_Player.Status.GameplayVariables.Sprinting:SetAttribute("Value", true)
            end
        end
    elseif State.SavedFpsProps.sprintIdleOffset then
        fps.sprintIdleOffset = State.SavedFpsProps.sprintIdleOffset
    end

    if Toggles.ModReloadRunning.Value and fps.reloading and wantsSprint and not fps.isAiming then
        fps.sprinting = true
        if fps.rs_Player and fps.rs_Player:FindFirstChild("Status") then
            fps.rs_Player.Status.GameplayVariables.Sprinting:SetAttribute("Value", true)
        end
    end

    -- ViewModel X / Y / Z Offsets
    local ox, oy, oz = Options.ViewModelX.Value, Options.ViewModelY.Value, Options.ViewModelZ.Value
    if State.BaseWeaponOffset then
        fps.weaponOffSet = State.BaseWeaponOffset * CFrame.new(ox, oy, oz)
    end
end

Toggles.ModNoScreenEffect:OnChanged(ApplyScreenEffectsSuppression)

--============================================================================--
-- FOV CIRCLES, TARGET LINES, VISIBLE INDICATOR, EXIT ESP, INVENTORY VIEWER & ESP
--============================================================================--

-- ScreenGui host for animated gradient box fills, weapon icons, and Inventory Viewer
local OverlayGui = Instance.new("ScreenGui")
OverlayGui.Name = "FlowCC_Overlay"
OverlayGui.IgnoreGuiInset = true
OverlayGui.ResetOnSpawn = false
OverlayGui.DisplayOrder = 10
OverlayGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
OverlayGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
table.insert(State.ScreenGuis, OverlayGui)

-- Silent Aim Visible / Invisible Indicator (centered, slightly below crosshair)
local VisText = NewDrawing("Text", {
    Visible = false,
    Center = true,
    Outline = true,
    Size = 15,
    Font = DefaultDrawFont,
    Text = "visible",
    Color = Color3.fromRGB(0, 255, 100),
})

-- On-screen Drawing HitLog pool (top-left, independent of CoreGui notifications)
local HitLogDrawings = {}
for i = 1, 6 do
    HitLogDrawings[i] = NewDrawing("Text", {
        Visible = false,
        Center = false,
        Outline = true,
        Size = 14,
        Font = DefaultDrawFont,
        Position = Vector2.new(18, 46 + (i - 1) * 16),
    })
end

local function RenderHitLogHud()
    local count = #State.HitLogEntries
    if count == 0 or not Toggles.HitLogEnable.Value then
        for i = 1, #HitLogDrawings do
            if HitLogDrawings[i].Visible then
                HitLogDrawings[i].Visible = false
            end
        end
        return
    end
    local now = os.clock()
    for i = count, 1, -1 do
        if now >= State.HitLogEntries[i].Expire then
            table.remove(State.HitLogEntries, i)
        end
    end
    local active = #State.HitLogEntries
    for i = 1, #HitLogDrawings do
        local d = HitLogDrawings[i]
        if i <= active then
            local item = State.HitLogEntries[i]
            local rem = item.Expire - now
            d.Text = item.Text
            d.Color = item.Color
            d.Transparency = math.clamp(rem / 0.6, 0, 1)
            d.Visible = true
        elseif d.Visible then
            d.Visible = false
        end
    end
end

-- Multi-segment Rainbow FOV Ring helper (supports Solid, LGBT+, Basic)
local function CreateFovRenderer(segments)
    local lines = {}
    for i = 1, segments do
        table.insert(lines, NewDrawing("Line", {
            Visible = false,
            Thickness = 1.5,
            Transparency = 1,
        }))
    end
    return lines
end

local SilentFovSegments = CreateFovRenderer(48)
local AimbotFovSegments = CreateFovRenderer(48)

local SilentTargetLine = NewDrawing("Line", { Visible = false, Thickness = 1.5, Transparency = 1 })
local AimbotTargetLine = NewDrawing("Line", { Visible = false, Thickness = 1.5, Transparency = 1 })

local function UpdateFovRing(segments, enabled, center, radius, baseColor, styleMode)
    local count = #segments
    if not enabled then
        if not segments._Active then return end
        segments._Active = false
        segments._LastKey = nil
        for i = 1, count do
            if segments[i] then segments[i].Visible = false end
        end
        return
    end
    if styleMode == "Solid" and segments._Active
        and segments._LastX == center.X and segments._LastY == center.Y
        and segments._LastR == radius and segments._LastC == baseColor
        and segments._LastS == styleMode then
        return
    end
    segments._Active = true
    segments._LastX = center.X
    segments._LastY = center.Y
    segments._LastR = radius
    segments._LastC = baseColor
    segments._LastS = styleMode

    local t = os.clock()
    local step = (math.pi * 2) / count
    for i = 1, count do
        local line = segments[i]
        if line then
            local a1 = (i - 1) * step
            local a2 = i * step
            line.From = Vector2.new(center.X + math.cos(a1) * radius, center.Y + math.sin(a1) * radius)
            line.To   = Vector2.new(center.X + math.cos(a2) * radius, center.Y + math.sin(a2) * radius)
            if styleMode == "Lgbt+" then
                line.Color = Color3.fromHSV(((i / count) + t * 0.35) % 1, 0.9, 1)
            elseif styleMode == "Basic" then
                local pulse = 0.65 + 0.35 * math.sin(t * 2.5)
                line.Color = Color3.new(baseColor.R * pulse, baseColor.G * pulse, baseColor.B * pulse)
            else
                line.Color = baseColor
            end
            line.Visible = true
        end
    end
end

-- Inventory Viewer (pure Drawing API — zero CoreGui/Instance access in RenderStepped)
local InvBg = NewDrawing("Square", {
    Visible = false,
    Filled = true,
    Thickness = 0,
    Color = Color3.fromRGB(10, 10, 12),
    Transparency = 0.55,
    ZIndex = 10,
})
local InvBorder = NewDrawing("Square", {
    Visible = false,
    Filled = false,
    Thickness = 1,
    Color = Color3.fromRGB(55, 55, 70),
    Transparency = 0.85,
    ZIndex = 11,
})
local InvDrawPool = {}
for i = 1, 16 do
    InvDrawPool[i] = NewDrawing("Text", {
        Visible = false,
        Center = false,
        Outline = true,
        Font = DefaultDrawFont,
        Size = 14,
        Color = Color3.fromRGB(235, 235, 240),
        ZIndex = 12,
    })
end

local function SetInvViewerVisible(vis)
    if InvBg then InvBg.Visible = vis end
    if InvBorder then InvBorder.Visible = vis end
    if not vis then
        for i = 1, #InvDrawPool do
            if InvDrawPool[i] then InvDrawPool[i].Visible = false end
        end
    end
end

local function CountReserveAmmo(rsPlr, ammoType)
    if not (rsPlr and ammoType) then return 0 end
    local inv = rsPlr:FindFirstChild("Inventory")
    if not inv then return 0 end
    local total = 0
    for _, container in ipairs(inv:GetChildren()) do
        local subInv = container:FindFirstChild("Inventory")
        if subInv then
            for _, item in ipairs(subInv:GetChildren()) do
                local tmpl = (item:IsA("ObjectValue") and item.Value) or nil
                local itemName = (tmpl and tmpl.Name) or item.Name
                if itemName == ammoType or item.Name == ammoType then
                    total = total + (item:GetAttribute("Amount") or 1)
                elseif item:FindFirstChild("LoadedAmmo") or item:GetAttribute("LoadedAmmo") ~= nil then
                    total = total + (item:GetAttribute("LoadedAmmo") or 0)
                end
            end
        end
    end
    return total
end

local function ReadWeaponAmmoLine(rsPlr, itemObj)
    local attach = itemObj:FindFirstChild("Attachments")
    if attach then
        for _, slotChild in ipairs(attach:GetChildren()) do
            local slotTmpl = (slotChild:IsA("ObjectValue") and slotChild.Value) or nil
            local slotProps = slotTmpl and slotTmpl:FindFirstChild("ItemProperties")
            local slotType = slotChild:GetAttribute("Slot") or (slotProps and slotProps:GetAttribute("SlotType"))
            if slotType == "Magazine" or slotChild:FindFirstChild("LoadedAmmo") or slotChild:GetAttribute("LoadedAmmo") ~= nil then
                local loaded = slotChild:GetAttribute("LoadedAmmo")
                local loadedFolder = slotChild:FindFirstChild("LoadedAmmo")
                local ammoName = "????"
                if loadedFolder then
                    local children = loadedFolder:GetChildren()
                    if #children > 0 then
                        local topRound = loadedFolder:FindFirstChild(tostring(#children)) or children[#children]
                        ammoName = topRound:GetAttribute("AmmoType") or topRound.Name or "????"
                    end
                end
                local reserve = CountReserveAmmo(rsPlr, ammoName ~= "????" and ammoName or nil)
                return tostring(ammoName), tostring(loaded or 0) .. " / " .. tostring(reserve)
            end
        end
    end

    local loadedFolder = itemObj:FindFirstChild("LoadedAmmo")
    local loadedAttr = itemObj:GetAttribute("LoadedAmmo")
    if loadedFolder or loadedAttr ~= nil then
        local ammoName = "????"
        if loadedFolder then
            local children = loadedFolder:GetChildren()
            if #children > 0 then
                local topRound = loadedFolder:FindFirstChild(tostring(#children)) or children[#children]
                ammoName = topRound:GetAttribute("AmmoType") or topRound.Name or "????"
            end
        end
        local reserve = CountReserveAmmo(rsPlr, ammoName ~= "????" and ammoName or nil)
        return tostring(ammoName), tostring(loadedAttr or 0) .. " / " .. tostring(reserve)
    end

    local amt = itemObj:GetAttribute("Amount")
    if amt ~= nil then
        return "Stack", tostring(amt) .. " / 0"
    end
    return "????", "1 / 0"
end

local function ResolveInventoryItemMeta(item)
    if not item then return nil, "" end
    local tmpl = (item:IsA("ObjectValue") and item.Value) or ItemsListFolder:FindFirstChild(item.Name)
    local props = tmpl and tmpl:FindFirstChild("ItemProperties")
    local baseName = (tmpl and tmpl.Name) or item.Name
    local displayName = (props and props:GetAttribute("CallSign")) or baseName
    local slotType = item:GetAttribute("Slot") or (props and props:GetAttribute("SlotType")) or ""
    return {
        Obj = item,
        BaseName = baseName,
        DisplayName = tostring(displayName),
        Slot = tostring(slotType),
        IsWeapon = (RangedWeaponsFolder:FindFirstChild(baseName) ~= nil)
            or (RangedWeaponsFolder:FindFirstChild(item.Name) ~= nil)
            or string.find(tostring(slotType), "Item") ~= nil
            or string.find(tostring(slotType), "Primary") ~= nil
            or string.find(tostring(slotType), "Secondary") ~= nil
            or string.find(tostring(slotType), "Weapon") ~= nil
            or slotType == "Melee"
            or (item:FindFirstChild("LoadedAmmo") ~= nil)
            or (item:FindFirstChild("Attachments") ~= nil),
    }
end

local function UpdateInventoryViewer()
    if not Toggles.InvViewerEnable.Value then
        SetInvViewerVisible(false)
        State.LastInvPlr = nil
        return
    end

    local now = os.clock()
    local textSize = Options.InvViewerSize.Value
    if InvBg and InvBg.Visible and State.LastInvPlr and State.LastInvSize == textSize and (now - State.LastInvTick) < 0.15 then
        return
    end

    -- Find nearest player to screen center (fallback to closest in front of camera)
    local center = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
    local nearestOnScr, distOnScr = nil, math.huge
    local nearestFront, distFront = nil, math.huge

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = FindPlayerCharacterModel(plr)
            local part = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Head") or char.PrimaryPart or char:FindFirstChildWhichIsA("BasePart"))
            if part then
                local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
                if sp.Z > 0 then
                    local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                    if onScreen and d < distOnScr then
                        distOnScr = d
                        nearestOnScr = plr
                    elseif d < distFront then
                        distFront = d
                        nearestFront = plr
                    end
                end
            end
        end
    end

    local aimTargetPlr = nil
    if Toggles.SilentAimEnable.Value and State.LastSilentResult and State.LastSilentResult.Player then
        aimTargetPlr = State.LastSilentResult.Player
    elseif Toggles.AimbotEnable.Value and (Options.AimbotKey:GetState() or Options.AimbotKey.Mode == "Always") and State.LastAimbotResult and State.LastAimbotResult.Player then
        aimTargetPlr = State.LastAimbotResult.Player
    end

    local nearestPlr = aimTargetPlr or nearestOnScr or nearestFront
    if not nearestPlr then
        SetInvViewerVisible(false)
        State.LastInvPlr = nil
        return
    end

    if InvBg and InvBg.Visible and State.LastInvPlr == nearestPlr and State.LastInvSize == textSize and (now - State.LastInvTick) < 0.15 then
        return
    end
    State.LastInvTick = now
    State.LastInvPlr = nearestPlr
    State.LastInvSize = textSize

    local rsPlr = RSPlayers:FindFirstChild(nearestPlr.Name)
    local eqName = GetEquippedToolInfo(nearestPlr)

    local lines = {}
    table.insert(lines, {
        text = nearestPlr.Name .. " " .. (eqName and ("[" .. tostring(eqName) .. "]") or "?"),
        color = Color3.fromRGB(255, 255, 255),
    })

    if rsPlr then
        local collected = {}
        local fallbackGear = {}
        local seenObjs = {}

        local status = rsPlr:FindFirstChild("Status")
        local gv = status and status:FindFirstChild("GameplayVariables")
        local hotbar = gv and gv:FindFirstChild("Hotbar")
        if hotbar then
            for _, hbSlot in ipairs(hotbar:GetChildren()) do
                local itemObj = hbSlot:IsA("ObjectValue") and hbSlot.Value
                if itemObj and itemObj.Parent and not seenObjs[itemObj] then
                    seenObjs[itemObj] = true
                    local meta = ResolveInventoryItemMeta(itemObj)
                    if meta then
                        table.insert(collected, meta)
                    end
                end
            end
        end

        local inv = rsPlr:FindFirstChild("Inventory")
        if inv then
            for _, item in ipairs(inv:GetChildren()) do
                if not seenObjs[item] then
                    seenObjs[item] = true
                    local meta = ResolveInventoryItemMeta(item)
                    if meta then
                        if meta.IsWeapon then
                            table.insert(collected, meta)
                        else
                            table.insert(fallbackGear, meta)
                        end
                    end
                end
            end
        end

        local sourceList = (#collected > 0) and collected or fallbackGear
        for _, meta in ipairs(sourceList) do
            local ammoType, ammoCount = ReadWeaponAmmoLine(rsPlr, meta.Obj)
            table.insert(lines, {
                text = meta.DisplayName .. " - " .. ammoType,
                color = Color3.fromRGB(220, 225, 235),
            })
            table.insert(lines, {
                text = ammoCount,
                color = Color3.fromRGB(165, 175, 195),
            })
            if #lines >= #InvDrawPool - 1 then break end
        end
    end

    local posX, posY = 18, 52
    local lineStep = textSize + 4
    local maxWidth = 175
    for idx, entry in ipairs(lines) do
        local d = InvDrawPool[idx]
        if d then
            d.Text = entry.text
            d.Color = entry.color
            d.Size = textSize
            d.Position = Vector2.new(posX + 8, posY + 6 + ((idx - 1) * lineStep))
            d.Visible = true
            local tb = d.TextBounds
            local estW = (tb and tb.X > 0) and (tb.X + 18) or ((#entry.text * textSize * 0.56) + 20)
            maxWidth = math.max(maxWidth, estW)
        end
    end
    for i = #lines + 1, #InvDrawPool do
        if InvDrawPool[i] then InvDrawPool[i].Visible = false end
    end

    local totalH = (#lines * lineStep) + 12
    if InvBg then
        InvBg.Position = Vector2.new(posX, posY)
        InvBg.Size = Vector2.new(maxWidth, totalH)
        InvBg.Visible = true
    end
    if InvBorder then
        InvBorder.Position = Vector2.new(posX, posY)
        InvBorder.Size = Vector2.new(maxWidth, totalH)
        InvBorder.Visible = true
    end
end

--============================================================================--
-- ESP OBJECT POOL (Box / Corner / 3D, Animated Fill, Health, Name, Dist, Weapon, Skeleton)
--============================================================================--

local EspPool = {}

local function CreateEspEntry(key)
    local e = {}
    -- Animated Gradient Box Fill (Drawing Squares behind Box/Corners/Skeleton)
    e.FillStrips = {}
    for i = 1, 10 do
        e.FillStrips[i] = NewDrawing("Square", { Visible = false, Filled = true, Thickness = 0, ZIndex = 1 })
    end

    -- Box (Square) + Outline
    e.BoxOutline = NewDrawing("Square", { Visible = false, Filled = false, Thickness = 3, Color = Color3.new(0, 0, 0), ZIndex = 2 })
    e.Box = NewDrawing("Square", { Visible = false, Filled = false, Thickness = 1, ZIndex = 3 })

    -- Corner Lines (8 segments + 8 outlines)
    e.CornersOutline = {}
    e.Corners = {}
    for i = 1, 8 do
        e.CornersOutline[i] = NewDrawing("Line", { Visible = false, Thickness = 3, Color = Color3.new(0, 0, 0), ZIndex = 2 })
        e.Corners[i] = NewDrawing("Line", { Visible = false, Thickness = 1, ZIndex = 3 })
    end

    -- 3D Box Lines (12 edges)
    e.Box3D = {}
    for i = 1, 12 do
        e.Box3D[i] = NewDrawing("Line", { Visible = false, Thickness = 1.2, ZIndex = 3 })
    end

    -- Health Bar
    e.HealthBg = NewDrawing("Line", { Visible = false, Thickness = 4, Color = Color3.new(0, 0, 0), ZIndex = 2 })
    e.HealthFill = NewDrawing("Line", { Visible = false, Thickness = 2, ZIndex = 3 })

    -- Skeleton + Head Circle
    e.SkeletonLines = {}
    for i = 1, #SkeletonLinks do
        e.SkeletonLines[i] = NewDrawing("Line", { Visible = false, Thickness = 1.3, ZIndex = 3 })
    end
    e.HeadCircle = NewDrawing("Circle", { Visible = false, Filled = false, Thickness = 1.3, NumSides = 24, ZIndex = 3 })

    -- Texts
    e.NameText = NewDrawing("Text", { Visible = false, Center = true, Size = 13, Font = DefaultDrawFont, ZIndex = 4 })
    e.WeaponText = NewDrawing("Text", { Visible = false, Center = true, Size = 13, Font = DefaultDrawFont, Outline = true, ZIndex = 4 })
    e.DistanceText = NewDrawing("Text", { Visible = false, Center = true, Size = 12, Font = DefaultDrawFont, ZIndex = 4 })

    -- Weapon Icon ImageLabel
    e._LastIconVis = false
    e._LastIconImg = ""
    pcall(function()
        e.WeaponIcon = Instance.new("ImageLabel")
        e.WeaponIcon.BackgroundTransparency = 1
        e.WeaponIcon.ScaleType = Enum.ScaleType.Fit
        e.WeaponIcon.Visible = false
        e.WeaponIcon.ZIndex = 2
        e.WeaponIcon.Parent = OverlayGui
    end)

    EspPool[key] = e
    return e
end

local function HideWeaponIcon(e)
    if e.WeaponIcon and e._LastIconVis ~= false then
        e._LastIconVis = false
        pcall(function()
            e.WeaponIcon.Visible = false
        end)
    end
end

local function HideEspEntry(e)
    if e._Hidden then return end
    e._Hidden = true
    e._FillActive = false
    e._HadCorners = false
    e._Had3D = false
    e._HadSkel = false
    for i = 1, #e.FillStrips do
        e.FillStrips[i].Visible = false
    end
    e.Box.Visible = false
    e.BoxOutline.Visible = false
    for i = 1, 8 do
        e.Corners[i].Visible = false
        e.CornersOutline[i].Visible = false
    end
    for i = 1, 12 do
        e.Box3D[i].Visible = false
    end
    e.HealthBg.Visible = false
    e.HealthFill.Visible = false
    e.NameText.Visible = false
    e.WeaponText.Visible = false
    e.DistanceText.Visible = false
    for i = 1, #e.SkeletonLines do
        e.SkeletonLines[i].Visible = false
    end
    e.HeadCircle.Visible = false
    HideWeaponIcon(e)
end

local function DestroyEspEntry(key)
    local e = EspPool[key]
    if not e then return end
    HideEspEntry(e)
    for _, d in ipairs({ e.Box, e.BoxOutline, e.HealthBg, e.HealthFill, e.NameText, e.WeaponText, e.DistanceText, e.HeadCircle }) do
        if d then
            State.Drawings[d] = nil
            pcall(function() d:Remove() end)
        end
    end
    for _, list in ipairs({ e.FillStrips, e.Corners, e.CornersOutline, e.Box3D, e.SkeletonLines }) do
        for _, d in ipairs(list) do
            if d then
                State.Drawings[d] = nil
                pcall(function() d:Remove() end)
            end
        end
    end
    if e.WeaponIcon then
        pcall(function() e.WeaponIcon:Destroy() end)
    end
    EspPool[key] = nil
    State.WeaponCache[key] = nil
end

-- Scans highest point (head), lowest point (feet), and maximum span of both arms with frustum pre-cull
local function ComputeCharacterScreenBounds(model, parts, useTightBox, is3DBox)
    local pCache = parts or GetTargetParts(model)
    local hrp = pCache and pCache.HRP
    if not hrp then return nil end

    local hrpPos = hrp.Position
    local spCenter, onCenter = Camera:WorldToViewportPoint(hrpPos)
    local vp = Camera.ViewportSize
    local pad = (spCenter.Z > 320) and 220 or 420
    if spCenter.Z <= -6 or spCenter.X < -pad or spCenter.X > vp.X + pad or spCenter.Y < -pad or spCenter.Y > vp.Y + pad then
        return nil
    end

    -- Fast 2-point bounds when Box is off or target is far away (> 320 studs)
    if (not useTightBox and not is3DBox) or spCenter.Z > 320 then
        local head = pCache.Head
        local topPos = (head and head:IsA("BasePart"))
            and (head.Position + head.CFrame.UpVector * (head.Size.Y * 0.5))
            or (hrpPos + Vector3.new(0, 2.7, 0))
        local botPos = hrpPos - Vector3.new(0, 2.9, 0)
        local sTop, onT = Camera:WorldToViewportPoint(topPos)
        local sBot, onB = Camera:WorldToViewportPoint(botPos)
        if sTop.Z <= 0 or sBot.Z <= 0 then
            return nil
        end
        if not (onT or onB or onCenter) then
            if math.max(sTop.X, sBot.X) < 0 or math.min(sTop.X, sBot.X) > vp.X or sBot.Y < 0 or sTop.Y > vp.Y then
                return nil
            end
        end
        local minY = math.min(sTop.Y, sBot.Y)
        local maxY = math.max(sTop.Y, sBot.Y)
        local h = math.max(maxY - minY, 4)
        local halfW = math.max(h * 0.28, 2)
        local cx = (sTop.X + sBot.X) * 0.5
        return {
            MinX = cx - halfW,
            MinY = minY,
            MaxX = cx + halfW,
            MaxY = maxY,
            Width = halfW * 2,
            Height = h,
            WorldMin = is3DBox and (hrpPos - Vector3.new(1.5, 2.8, 1.2)) or nil,
            WorldMax = is3DBox and (hrpPos + Vector3.new(1.5, 2.8, 1.2)) or nil,
        }
    end

    local minX, minY = math.huge, math.huge
    local maxX, maxY = -math.huge, -math.huge
    local anyVisible = false

    local wMinX, wMinY, wMinZ = math.huge, math.huge, math.huge
    local wMaxX, wMaxY, wMaxZ = -math.huge, -math.huge, -math.huge

    local hull = pCache.Hull
    for i = 1, #hull do
        local p = hull[i]
        if p.Parent then
            local cf = p.CFrame
            local sz = p.Size
            local pos = cf.Position
            local rx = cf.RightVector * (sz.X * 0.5)
            local uy = cf.UpVector * (sz.Y * 0.5)

            for k = 1, 4 do
                local wp
                if k == 1 then wp = pos + uy
                elseif k == 2 then wp = pos - uy
                elseif k == 3 then wp = pos + rx
                else wp = pos - rx
                end

                if is3DBox then
                    if wp.X < wMinX then wMinX = wp.X end
                    if wp.Y < wMinY then wMinY = wp.Y end
                    if wp.Z < wMinZ then wMinZ = wp.Z end
                    if wp.X > wMaxX then wMaxX = wp.X end
                    if wp.Y > wMaxY then wMaxY = wp.Y end
                    if wp.Z > wMaxZ then wMaxZ = wp.Z end
                end

                local sp, onScr = Camera:WorldToViewportPoint(wp)
                if sp.Z > 0 then
                    anyVisible = anyVisible or onScr
                    if sp.X < minX then minX = sp.X end
                    if sp.Y < minY then minY = sp.Y end
                    if sp.X > maxX then maxX = sp.X end
                    if sp.Y > maxY then maxY = sp.Y end
                end
            end
        end
    end

    local overlapsViewport = minX ~= math.huge and maxX > minX and maxY > minY
        and maxX >= 0 and minX <= vp.X and maxY >= 0 and minY <= vp.Y
    if (not anyVisible and not overlapsViewport) or minX == math.huge or maxX <= minX or maxY <= minY then
        return nil
    end

    return {
        MinX = minX,
        MinY = minY,
        MaxX = maxX,
        MaxY = maxY,
        Width = maxX - minX,
        Height = maxY - minY,
        WorldMin = is3DBox and Vector3.new(wMinX, wMinY, wMinZ) or nil,
        WorldMax = is3DBox and Vector3.new(wMaxX, wMaxY, wMaxZ) or nil,
    }
end

local function SetCornerLine(line, outlineLine, x1, y1, x2, y2, color, useOutline)
    line.From = Vector2.new(x1, y1)
    line.To = Vector2.new(x2, y2)
    line.Color = color
    line.Visible = true
    if useOutline then
        outlineLine.From = Vector2.new(x1, y1)
        outlineLine.To = Vector2.new(x2, y2)
        outlineLine.Visible = true
    else
        outlineLine.Visible = false
    end
end

local CubeEdges = {
    {1,2}, {2,4}, {4,3}, {3,1},
    {5,6}, {6,8}, {8,7}, {7,5},
    {1,5}, {2,6}, {3,7}, {4,8},
}

local function RenderAllESP(targets)
    local boxEnabled = Toggles.EspBoxEnable.Value
    local boxType = Options.EspBoxType.Value
    local boxColor = Options.EspBoxColor.Value
    local boxOutline = Toggles.EspBoxOutline.Value
    local healthEnabled = Toggles.EspHealthBar.Value
    local fillEnabled = Toggles.EspFillEnable.Value
    local fillColor = Options.EspFillColor.Value
    local fillTrans = Options.EspFillColor.Transparency or 0.45
    local fillAnim = Toggles.EspFillAnimated.Value
    local fillAnimColor = Options.EspFillAnimatedColor.Value
    local fillAnimTrans = Options.EspFillAnimatedColor.Transparency or 0.45

    local nameEnabled = Toggles.EspNameEnable.Value
    local nameColor = Options.EspNameColor.Value
    local nameOutline = Toggles.EspNameOutline.Value
    local distEnabled = Toggles.EspDistanceEnable.Value
    local distColor = Options.EspDistanceColor.Value
    local distOutline = Toggles.EspDistanceOutline.Value
    local weaponEnabled = Toggles.EspWeaponEnable.Value
    local weaponColor = Options.EspWeaponColor.Value

    local skelEnabled = Toggles.EspSkeletonEnable.Value
    local skelColor = Options.EspSkeletonColor.Value
    local skelHead = Toggles.EspSkeletonHeadCircle.Value

    local anyEspActive = boxEnabled or healthEnabled or fillEnabled or fillAnim or nameEnabled or distEnabled or weaponEnabled or skelEnabled

    local activeModels = {}
    if anyEspActive then
        local t = os.clock()
        local is3DBox = boxEnabled and (boxType == "3D")
        local useTightBox = boxEnabled or fillEnabled or fillAnim
        local camPos = Camera.CFrame.Position

        for _, entry in ipairs(targets) do
            local model = entry.Model
            local parts = entry.Parts or GetTargetParts(model)
            local e = EspPool[model] or CreateEspEntry(model)
            local bounds = ComputeCharacterScreenBounds(model, parts, useTightBox, is3DBox)

            if bounds then
                activeModels[model] = true
                e._Hidden = false
                local x = math.floor(bounds.MinX + 0.5)
                local y = math.floor(bounds.MinY + 0.5)
                local mx = math.floor(bounds.MaxX + 0.5)
                local my = math.floor(bounds.MaxY + 0.5)
                local w = math.max(mx - x, 2)
                local h = math.max(my - y, 2)
                mx = x + w
                my = y + h

                -- Fill (Solid or Seamless Pixel-Snapped Animated Gradient behind outline/box)
                if (fillEnabled or fillAnim) and not is3DBox then
                    local stripCount = #e.FillStrips
                    local fillAlpha = math.clamp(1 - fillTrans, 0, 1)
                    local animAlpha = math.clamp(1 - fillAnimTrans, 0, 1)
                    if not fillAnim then
                        local st = e.FillStrips[1]
                        st.Position = Vector2.new(x, y)
                        st.Size = Vector2.new(w, h)
                        st.Color = fillColor
                        st.Transparency = fillAlpha
                        st.Visible = true
                        for i = 2, stripCount do
                            e.FillStrips[i].Visible = false
                        end
                    else
                        local phase = 0.5 + 0.5 * math.sin(t * 2.2)
                        for i = 1, stripCount do
                            local st = e.FillStrips[i]
                            local sy0 = math.floor(y + ((i - 1) / stripCount) * h)
                            local sy1 = math.floor(y + (i / stripCount) * h)
                            local sh = sy1 - sy0
                            if sh > 0 then
                                local frac = (i - 0.5) / stripCount
                                local gradAlpha = math.clamp(frac + (phase - 0.5) * 0.45, 0, 1)
                                st.Position = Vector2.new(x, sy0)
                                st.Size = Vector2.new(w, sh)
                                st.Color = fillColor:Lerp(fillAnimColor, gradAlpha)
                                st.Transparency = fillAlpha + (animAlpha - fillAlpha) * gradAlpha
                                st.Visible = true
                            else
                                st.Visible = false
                            end
                        end
                    end
                elseif e._FillActive then
                    for i = 1, #e.FillStrips do
                        e.FillStrips[i].Visible = false
                    end
                end
                e._FillActive = (fillEnabled or fillAnim) and not is3DBox

                -- Box Types
                e.Box.Visible = false
                e.BoxOutline.Visible = false
                if e._HadCorners then
                    for i = 1, 8 do
                        e.Corners[i].Visible = false
                        e.CornersOutline[i].Visible = false
                    end
                    e._HadCorners = false
                end
                if e._Had3D then
                    for i = 1, 12 do
                        e.Box3D[i].Visible = false
                    end
                    e._Had3D = false
                end

                if boxEnabled then
                    if boxType == "Box" then
                        e.Box.Position = Vector2.new(x, y)
                        e.Box.Size = Vector2.new(w, h)
                        e.Box.Color = boxColor
                        e.Box.Visible = true
                        if boxOutline then
                            e.BoxOutline.Position = e.Box.Position
                            e.BoxOutline.Size = e.Box.Size
                            e.BoxOutline.Visible = true
                        end
                    elseif boxType == "Corner" then
                        e._HadCorners = true
                        local cw = math.max(w * 0.25, 4)
                        local ch = math.max(h * 0.22, 4)
                        SetCornerLine(e.Corners[1], e.CornersOutline[1], x, y, x + cw, y, boxColor, boxOutline)
                        SetCornerLine(e.Corners[2], e.CornersOutline[2], x, y, x, y + ch, boxColor, boxOutline)
                        SetCornerLine(e.Corners[3], e.CornersOutline[3], mx, y, mx - cw, y, boxColor, boxOutline)
                        SetCornerLine(e.Corners[4], e.CornersOutline[4], mx, y, mx, y + ch, boxColor, boxOutline)
                        SetCornerLine(e.Corners[5], e.CornersOutline[5], x, my, x + cw, my, boxColor, boxOutline)
                        SetCornerLine(e.Corners[6], e.CornersOutline[6], x, my, x, my - ch, boxColor, boxOutline)
                        SetCornerLine(e.Corners[7], e.CornersOutline[7], mx, my, mx - cw, my, boxColor, boxOutline)
                        SetCornerLine(e.Corners[8], e.CornersOutline[8], mx, my, mx, my - ch, boxColor, boxOutline)
                    elseif boxType == "3D" and bounds.WorldMin and bounds.WorldMax then
                        local mn, mx3 = bounds.WorldMin, bounds.WorldMax
                        local pts = {
                            Vector3.new(mn.X, mn.Y, mn.Z), Vector3.new(mx3.X, mn.Y, mn.Z),
                            Vector3.new(mn.X, mx3.Y, mn.Z), Vector3.new(mx3.X, mx3.Y, mn.Z),
                            Vector3.new(mn.X, mn.Y, mx3.Z), Vector3.new(mx3.X, mn.Y, mx3.Z),
                            Vector3.new(mn.X, mx3.Y, mx3.Z), Vector3.new(mx3.X, mx3.Y, mx3.Z),
                        }
                        local proj = {}
                        local ok3D = true
                        for i = 1, 8 do
                            local sp = Camera:WorldToViewportPoint(pts[i])
                            if sp.Z <= 0 then
                                ok3D = false
                                break
                            end
                            proj[i] = Vector2.new(sp.X, sp.Y)
                        end
                        if ok3D then
                            e._Had3D = true
                            for i, edge in ipairs(CubeEdges) do
                                local line = e.Box3D[i]
                                line.From = proj[edge[1]]
                                line.To = proj[edge[2]]
                                line.Color = boxColor
                                line.Visible = true
                            end
                        end
                    end
                end

                -- Health Bar
                if healthEnabled then
                    local hum = parts and parts.Hum
                    local hp = hum and hum.Health or 0
                    local maxHp = hum and hum.MaxHealth or 100
                    local frac = math.clamp(hp / math.max(maxHp, 1), 0, 1)
                    local barX = x - 5
                    e.HealthBg.From = Vector2.new(barX, y - 1)
                    e.HealthBg.To = Vector2.new(barX, my + 1)
                    e.HealthBg.Visible = boxOutline
                    e.HealthFill.From = Vector2.new(barX, my)
                    e.HealthFill.To = Vector2.new(barX, my - h * frac)
                    e.HealthFill.Color = Color3.fromRGB(255 * (1 - frac), 255 * frac, 40)
                    e.HealthFill.Visible = true
                else
                    e.HealthBg.Visible = false
                    e.HealthFill.Visible = false
                end

                local cx = x + w * 0.5
                -- Name
                if nameEnabled then
                    e.NameText.Text = entry.Name
                    e.NameText.Position = Vector2.new(cx, y - 16)
                    e.NameText.Color = nameColor
                    e.NameText.Outline = nameOutline
                    e.NameText.Visible = true
                else
                    e.NameText.Visible = false
                end

                local bottomOffset = 2
                -- Weapon Name + Icon (cached per model for 0.15s to avoid per-frame folder scans)
                if weaponEnabled then
                    local wc = State.WeaponCache[model]
                    if not wc or (t - wc.Time) >= 0.15 then
                        local wName, wIcon = GetEquippedWeaponForModel(entry)
                        wc = { Name = wName, Icon = wIcon, Time = t }
                        State.WeaponCache[model] = wc
                    end
                    local weapName, weapIcon = wc.Name, wc.Icon
                    if weapName then
                        e.WeaponText.Text = weapName
                        e.WeaponText.Position = Vector2.new(cx, my + bottomOffset)
                        e.WeaponText.Color = weaponColor
                        e.WeaponText.Visible = true
                        bottomOffset = bottomOffset + 14

                        if typeof(weapIcon) == "number" then
                            weapIcon = "rbxassetid://" .. tostring(weapIcon)
                        end
                        if typeof(weapIcon) == "string" and weapIcon ~= "" and e.WeaponIcon then
                            local iconX = math.floor(cx - 18)
                            local iconY = math.floor(my + bottomOffset)
                            if e._LastIconImg ~= weapIcon or e._LastIconX ~= iconX or e._LastIconY ~= iconY or not e._LastIconSizeSet or not e._LastIconVis then
                                pcall(function()
                                    if e._LastIconImg ~= weapIcon then
                                        e._LastIconImg = weapIcon
                                        e.WeaponIcon.Image = weapIcon
                                    end
                                    if e._LastIconX ~= iconX or e._LastIconY ~= iconY then
                                        e._LastIconX = iconX
                                        e._LastIconY = iconY
                                        e.WeaponIcon.Position = UDim2.fromOffset(iconX, iconY)
                                    end
                                    if not e._LastIconSizeSet then
                                        e._LastIconSizeSet = true
                                        e.WeaponIcon.Size = UDim2.fromOffset(36, 18)
                                    end
                                    if not e._LastIconVis then
                                        e._LastIconVis = true
                                        e.WeaponIcon.Visible = true
                                    end
                                end)
                            end
                            bottomOffset = bottomOffset + 19
                        else
                            HideWeaponIcon(e)
                        end
                    else
                        e.WeaponText.Visible = false
                        HideWeaponIcon(e)
                    end
                else
                    e.WeaponText.Visible = false
                    HideWeaponIcon(e)
                end

                -- Distance
                if distEnabled then
                    local hrp = parts and parts.HRP
                    local distStuds = hrp and (camPos - hrp.Position).Magnitude or 0
                    local distMeters = math.floor(distStuds / 3.5)
                    e.DistanceText.Text = tostring(distMeters) .. "m"
                    e.DistanceText.Position = Vector2.new(cx, my + bottomOffset)
                    e.DistanceText.Color = distColor
                    e.DistanceText.Outline = distOutline
                    e.DistanceText.Visible = true
                else
                    e.DistanceText.Visible = false
                end

                -- Skeleton + Head Circle
                if skelEnabled and parts then
                    e._HadSkel = true
                    local head = parts.Head
                    local upperTorso = parts.UpperTorso
                    local origHeadSize = (head and State.SavedHitboxes[head] and State.SavedHitboxes[head].Size) or (head and head.Size)
                    local headHalfY = origHeadSize and (origHeadSize.Y * 0.38) or 0.5

                    local neckWorld = (head and head.Parent)
                        and (head.Position - head.CFrame.UpVector * headHalfY)
                        or nil
                    local shoulderCenterWorld = (upperTorso and upperTorso.Parent)
                        and (upperTorso.Position + upperTorso.CFrame.UpVector * (upperTorso.Size.Y * 0.34))
                        or nil

                    local skelPairs = parts.Skel
                    for i, link in ipairs(SkeletonLinks) do
                        local pair = skelPairs[i]
                        local p0 = pair and pair[1]
                        local p1 = pair and pair[2]
                        local line = e.SkeletonLines[i]
                        if p0 and p1 and p0.Parent and p1.Parent then
                            local pos0 = p0.Position
                            local pos1 = p1.Position
                            if link[1] == "Head" and link[2] == "UpperTorso" and neckWorld and shoulderCenterWorld then
                                pos0 = neckWorld
                                pos1 = shoulderCenterWorld
                            elseif link[1] == "UpperTorso" and (link[2] == "LeftUpperArm" or link[2] == "RightUpperArm" or link[2] == "LowerTorso") and shoulderCenterWorld then
                                pos0 = shoulderCenterWorld
                            end
                            local s0, on0 = Camera:WorldToViewportPoint(pos0)
                            local s1, on1 = Camera:WorldToViewportPoint(pos1)
                            if (on0 or on1) and s0.Z > 0 and s1.Z > 0 then
                                line.From = Vector2.new(s0.X, s0.Y)
                                line.To = Vector2.new(s1.X, s1.Y)
                                line.Color = skelColor
                                line.Visible = true
                            else
                                line.Visible = false
                            end
                        else
                            line.Visible = false
                        end
                    end

                    if skelHead and head and head.Parent then
                        local topWorld = head.Position + head.CFrame.UpVector * headHalfY
                        local botWorld = head.Position - head.CFrame.UpVector * headHalfY
                        local sTop, onT = Camera:WorldToViewportPoint(topWorld)
                        local sBot, onB = Camera:WorldToViewportPoint(botWorld)
                        if (onT or onB) and sTop.Z > 0 and sBot.Z > 0 then
                            local pT = Vector2.new(sTop.X, sTop.Y)
                            local pB = Vector2.new(sBot.X, sBot.Y)
                            e.HeadCircle.Position = (pT + pB) * 0.5
                            e.HeadCircle.Radius = math.max((pT - pB).Magnitude * 0.5, 2)
                            e.HeadCircle.Color = skelColor
                            e.HeadCircle.Visible = true
                        else
                            e.HeadCircle.Visible = false
                        end
                    else
                        e.HeadCircle.Visible = false
                    end
                elseif e._HadSkel then
                    e._HadSkel = false
                    for i = 1, #e.SkeletonLines do
                        e.SkeletonLines[i].Visible = false
                    end
                    e.HeadCircle.Visible = false
                end
            else
                HideEspEntry(e)
            end
        end
    end

    for model, e in pairs(EspPool) do
        if not activeModels[model] then
            if not model.Parent then
                DestroyEspEntry(model)
            else
                HideEspEntry(e)
            end
        end
    end
end

--============================================================================--
-- CHAMS (GUN / ARM / BODY)
--============================================================================--

local ArmPartNames = {
    LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
    RightUpperArm = true, RightLowerArm = true, RightHand = true,
}

local ChamMaterialMap = {
    ForceField = Enum.Material.ForceField,
    Neon = Enum.Material.Neon,
    Plastic = Enum.Material.SmoothPlastic,
    Glass = Enum.Material.Glass,
}

local function ApplyPartCham(part, enabled, color, matName, backupMap)
    if enabled and matName ~= "Highlight" then
        if not backupMap[part] then
            backupMap[part] = {
                Color = part.Color,
                Material = part.Material,
                Transparency = part.Transparency,
            }
            local sa = part:FindFirstChildOfClass("SurfaceAppearance")
            if sa then
                backupMap[part].SurfaceAppearance = sa
                sa.Parent = nil
            end
        end
        if part.Color ~= color then
            part.Color = color
        end
        local matEnum = ChamMaterialMap[matName] or Enum.Material.ForceField
        if part.Material ~= matEnum then
            part.Material = matEnum
        end
        local targetTrans = backupMap[part].Transparency
        if matName == "ForceField" then
            targetTrans = math.max(targetTrans, 0.25)
        elseif matName == "Glass" then
            targetTrans = math.max(targetTrans, 0.2)
        end
        if math.abs(part.Transparency - targetTrans) > 0.001 then
            part.Transparency = targetTrans
        end
    elseif backupMap[part] then
        local orig = backupMap[part]
        part.Color = orig.Color
        part.Material = orig.Material
        part.Transparency = orig.Transparency
        if orig.SurfaceAppearance then
            orig.SurfaceAppearance.Parent = part
        end
        backupMap[part] = nil
    end
end

local function EnsureModelHighlight(model, key, enabled, color, trans)
    local hl = State.Highlights[key]
    if enabled then
        if not hl or hl.Parent ~= model then
            if hl then hl:Destroy() end
            hl = Instance.new("Highlight")
            hl.Name = "FlowCham"
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = model
            hl.Parent = model
            State.Highlights[key] = hl
        end
        local fillT = trans or 0.45
        if hl.FillColor ~= color then hl.FillColor = color end
        if hl.OutlineColor ~= color then hl.OutlineColor = color end
        if hl.FillTransparency ~= fillT then hl.FillTransparency = fillT end
        if hl.OutlineTransparency ~= 0.1 then hl.OutlineTransparency = 0.1 end
        if not hl.Enabled then hl.Enabled = true end
    elseif hl then
        hl:Destroy()
        State.Highlights[key] = nil
    end
end

local function UpdateChams(targets)
    local gunOn = Toggles.GunChamsEnable.Value
    local armOn = Toggles.ArmChamsEnable.Value
    local bodyOn = Toggles.BodyChamsEnable.Value

    if not gunOn and not armOn and not bodyOn
        and next(State.SavedGunParts) == nil
        and next(State.SavedArmParts) == nil
        and next(State.SavedVmShirts) == nil
        and not State.HadBodyChams
        and not State.Highlights["VM_Gun"]
        and not State.Highlights["VM_Arm"]
    then
        return
    end

    local vm = Camera:FindFirstChild("ViewModel")
    local gunColor = Options.GunChamsColor.Value
    local gunType = Options.GunChamsType.Value
    local armColor = Options.ArmChamsColor.Value
    local armType = Options.ArmChamsType.Value
    local now = os.clock()
    local curItem = vm and vm:FindFirstChild("Item") or nil
    local runScan = (curItem ~= State.LastChamWeapon) or (now - State.LastChamsTick) >= 0.35
    if runScan then
        State.LastChamsTick = now
        State.LastChamWeapon = curItem
    end

    if vm then
        if curItem and (gunOn or State.Highlights["VM_Gun"]) then
            EnsureModelHighlight(curItem, "VM_Gun", gunOn and gunType == "Highlight", gunColor, 0.35)
        end
        if curItem and runScan and (gunOn or next(State.SavedGunParts) ~= nil) then
            for _, desc in ipairs(curItem:GetDescendants()) do
                if desc:IsA("BasePart") and desc.Transparency < 0.99 then
                    ApplyPartCham(desc, gunOn, gunColor, gunType, State.SavedGunParts)
                end
            end
        end

        if armOn or State.Highlights["VM_Arm"] then
            EnsureModelHighlight(vm, "VM_Arm", armOn and armType == "Highlight", armColor, 0.35)
        end
        if runScan and (armOn or next(State.SavedArmParts) ~= nil or next(State.SavedVmShirts) ~= nil) then
            if armOn and armType ~= "Highlight" then
                for _, child in ipairs(vm:GetChildren()) do
                    if child:IsA("Clothing") then
                        State.SavedVmShirts[child] = vm
                        child.Parent = nil
                    end
                end
            else
                for shirt, origVm in pairs(State.SavedVmShirts) do
                    if origVm and origVm.Parent then
                        shirt.Parent = origVm
                    end
                    State.SavedVmShirts[shirt] = nil
                end
            end
            for _, desc in ipairs(vm:GetDescendants()) do
                if desc:IsA("BasePart") and (not curItem or not desc:IsDescendantOf(curItem)) and (ArmPartNames[desc.Name] or desc.Parent and desc.Parent:IsA("Model")) then
                    if desc.Transparency < 0.99 then
                        ApplyPartCham(desc, armOn, armColor, armType, State.SavedArmParts)
                    end
                end
            end
        end
    end

    if runScan then
        for part in pairs(State.SavedGunParts) do
            if not part.Parent then State.SavedGunParts[part] = nil end
        end
        for part in pairs(State.SavedArmParts) do
            if not part.Parent then State.SavedArmParts[part] = nil end
        end
        for shirt, origVm in pairs(State.SavedVmShirts) do
            if not origVm or not origVm.Parent then
                State.SavedVmShirts[shirt] = nil
            end
        end
    end

    -- Body Chams (skipped completely when off and already cleaned up)
    local bodyColor = Options.BodyChamsColor.Value
    local bodyTrans = Options.BodyChamsColor.Transparency or 0.4
    local bodyType = Options.BodyChamsType.Value

    if bodyOn then
        State.HadBodyChams = true
        local activeKeys = {}
        local isHL = (bodyType == "Highlight")
        for _, entry in ipairs(targets) do
            local model = entry.Model
            local k = "Body_" .. tostring(model)
            activeKeys[k] = true
            EnsureModelHighlight(model, k, isHL, bodyColor, bodyTrans)
            if runScan and not isHL then
                for _, pName in ipairs(BodyScanParts) do
                    local p = model:FindFirstChild(pName)
                    if p and p:IsA("BasePart") then
                        ApplyPartCham(p, true, bodyColor, bodyType, State.SavedBodyParts)
                    end
                end
            end
        end
        for k, hl in pairs(State.Highlights) do
            if string.sub(k, 1, 5) == "Body_" and not activeKeys[k] then
                if hl then hl:Destroy() end
                State.Highlights[k] = nil
            end
        end
        if isHL and next(State.SavedBodyParts) ~= nil then
            for part in pairs(State.SavedBodyParts) do
                if part.Parent then
                    ApplyPartCham(part, false, bodyColor, bodyType, State.SavedBodyParts)
                else
                    State.SavedBodyParts[part] = nil
                end
            end
        end
    elseif State.HadBodyChams then
        State.HadBodyChams = false
        for part in pairs(State.SavedBodyParts) do
            if part.Parent then
                ApplyPartCham(part, false, bodyColor, bodyType, State.SavedBodyParts)
            else
                State.SavedBodyParts[part] = nil
            end
        end
        for k, hl in pairs(State.Highlights) do
            if string.sub(k, 1, 5) == "Body_" then
                if hl then hl:Destroy() end
                State.Highlights[k] = nil
            end
        end
    end
end

--============================================================================--
-- WORLD: LIGHTING & EXIT ESP
--============================================================================--

local function CaptureLightingDefaults()
    if State.LightingCaptured then return end
    State.LightingCaptured = true
    State.SavedLighting = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness,
        ClockTime = Lighting.ClockTime,
        GlobalShadows = Lighting.GlobalShadows,
        FogEnd = Lighting.FogEnd,
        FogStart = Lighting.FogStart,
        ColorShift_Top = Lighting.ColorShift_Top,
        ColorShift_Bottom = Lighting.ColorShift_Bottom,
        ExposureCompensation = Lighting.ExposureCompensation,
        EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
        EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
    }
end

local function ApplyWorldLighting()
    CaptureLightingDefaults()

    local fullbright = Toggles.WorldFullbright.Value
    local ambientOn = Toggles.WorldAmbientEnable.Value

    if fullbright then
        Lighting.Brightness = 2.8
        Lighting.ClockTime = 14
        Lighting.ExposureCompensation = 0.35
        Lighting.EnvironmentDiffuseScale = 1
        Lighting.EnvironmentSpecularScale = 0.5
        Lighting.ColorShift_Bottom = Color3.fromRGB(160, 160, 160)
        if not ambientOn then
            Lighting.Ambient = Color3.fromRGB(205, 205, 205)
            Lighting.OutdoorAmbient = Color3.fromRGB(205, 205, 205)
        end
    else
        Lighting.Brightness = State.SavedLighting.Brightness
        Lighting.ClockTime = State.SavedLighting.ClockTime
        Lighting.ExposureCompensation = State.SavedLighting.ExposureCompensation
        Lighting.ColorShift_Bottom = State.SavedLighting.ColorShift_Bottom
        Lighting.EnvironmentDiffuseScale = State.SavedLighting.EnvironmentDiffuseScale
        Lighting.EnvironmentSpecularScale = State.SavedLighting.EnvironmentSpecularScale
        if not ambientOn then
            Lighting.Ambient = State.SavedLighting.Ambient
            Lighting.OutdoorAmbient = State.SavedLighting.OutdoorAmbient
        end
    end

    if ambientOn then
        local c = Options.WorldAmbientColor.Value
        Lighting.Ambient = c
        Lighting.OutdoorAmbient = c
        Lighting.ColorShift_Top = c
    else
        Lighting.ColorShift_Top = State.SavedLighting.ColorShift_Top
    end

    Lighting.GlobalShadows = (not fullbright and not Toggles.WorldNoShadow.Value) and State.SavedLighting.GlobalShadows or false

    if Toggles.WorldNoFog.Value then
        Lighting.FogStart = 100000
        Lighting.FogEnd = 100000
        local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
        if atmo then
            if not State.SavedNoFog[atmo] then
                State.SavedNoFog[atmo] = { Density = atmo.Density, Glare = atmo.Glare, Haze = atmo.Haze }
            end
            atmo.Density = 0
            atmo.Glare = 0
            atmo.Haze = 0
        end
    else
        Lighting.FogStart = State.SavedLighting.FogStart
        Lighting.FogEnd = State.SavedLighting.FogEnd
        for atmo, orig in pairs(State.SavedNoFog) do
            if atmo.Parent then
                atmo.Density = orig.Density
                atmo.Glare = orig.Glare
                atmo.Haze = orig.Haze
            end
        end
    end

    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    local cloudParents = terrain and { terrain, Lighting } or { Lighting }
    for _, inst in ipairs(cloudParents) do
        for _, child in ipairs(inst:GetChildren()) do
            if child:IsA("Clouds") then
                if not State.SavedClouds[child] then
                    State.SavedClouds[child] = { Enabled = child.Enabled, Cover = child.Cover }
                end
                if Toggles.WorldNoClouds.Value then
                    child.Enabled = false
                    child.Cover = 0
                else
                    child.Enabled = State.SavedClouds[child].Enabled
                    child.Cover = State.SavedClouds[child].Cover
                end
            end
        end
    end
end

local function SafeApplyWorldLighting()
    pcall(ApplyWorldLighting)
end

for _, id in ipairs({ "WorldFullbright", "WorldNoFog", "WorldNoShadow", "WorldNoClouds", "WorldAmbientEnable" }) do
    Toggles[id]:OnChanged(SafeApplyWorldLighting)
end
Options.WorldAmbientColor:OnChanged(SafeApplyWorldLighting)
SafeApplyWorldLighting()

local function IsLeafPart(inst)
    if not inst or not inst:IsA("BasePart") then return false end
    if Camera and inst:IsDescendantOf(Camera) then return false end
    local ancModel = inst:FindFirstAncestorOfClass("Model")
    if ancModel and ancModel:FindFirstChildOfClass("Humanoid") then return false end

    if inst:GetAttribute("Leaf") ~= nil then
        return true
    end

    local n = string.lower(inst.Name)
    if string.find(n, "trunk") or string.find(n, "bark") or string.find(n, "stump") or n == "wood" then
        return false
    end
    if string.find(n, "leaf") or string.find(n, "leaves") or string.find(n, "foliage") or string.find(n, "bush") or string.find(n, "fern") or string.find(n, "reed") or string.find(n, "branch") then
        return true
    end
    if ancModel then
        local mn = string.lower(ancModel.Name)
        if string.find(mn, "bush") or string.find(mn, "fern") or string.find(mn, "reed") or string.find(mn, "foliage") then
            return inst.Material ~= Enum.Material.Wood and inst.Material ~= Enum.Material.WoodPlanks
        end
        if string.find(mn, "tree") then
            return inst.Material == Enum.Material.Grass or inst.Material == Enum.Material.LeafyGrass or string.find(n, "canopy")
        end
    end
    return false
end

local function HideLeafPart(inst)
    if not IsLeafPart(inst) then return end
    if not State.SavedLeaves[inst] then
        State.SavedLeaves[inst] = {
            Transparency = inst.Transparency,
            CanCollide = inst.CanCollide,
            CanQuery = inst.CanQuery,
        }
    end
    inst.Transparency = 1
    inst.CanCollide = false
    inst.CanQuery = false
end

local LeafScanGen = 0
local function ApplyRemoveLeaves()
    LeafScanGen = LeafScanGen + 1
    local myGen = LeafScanGen
    if Toggles.WorldRemoveLeaves.Value then
        task.spawn(function()
            local descendants = Workspace:GetDescendants()
            for i, inst in ipairs(descendants) do
                if State.Unloaded or myGen ~= LeafScanGen or not Toggles.WorldRemoveLeaves.Value then
                    return
                end
                pcall(HideLeafPart, inst)
                if i % 400 == 0 then
                    task.wait()
                end
            end
        end)
    else
        for part, orig in pairs(State.SavedLeaves) do
            pcall(function()
                if part and part.Parent then
                    part.Transparency = orig.Transparency
                    part.CanCollide = orig.CanCollide
                    part.CanQuery = orig.CanQuery
                end
            end)
        end
        table.clear(State.SavedLeaves)
    end
end

Toggles.WorldRemoveLeaves:OnChanged(ApplyRemoveLeaves)
TrackConnection(Workspace.DescendantAdded:Connect(function(inst)
    if not State.Unloaded and Toggles.WorldRemoveLeaves.Value then
        pcall(HideLeafPart, inst)
    end
end))

local ExitPool = {}
local ExitItems = {}
local LastExitScanTick = 0
local function UpdateExitsESP()
    if not Toggles.WorldExitsEnable.Value then
        if next(ExitPool) ~= nil then
            for _, txt in pairs(ExitPool) do
                if txt.Visible then txt.Visible = false end
            end
        end
        return
    end

    local now = os.clock()
    if (now - LastExitScanTick) >= 1.5 or #ExitItems == 0 then
        LastExitScanTick = now
        table.clear(ExitItems)
        local noCol = Workspace:FindFirstChild("NoCollision")
        local exitsFolder = noCol and noCol:FindFirstChild("ExitLocations")
        if exitsFolder then
            for _, exitInst in ipairs(exitsFolder:GetChildren()) do
                local pos = nil
                if exitInst:IsA("BasePart") then
                    pos = exitInst.Position
                elseif exitInst:IsA("Model") then
                    pos = exitInst:GetPivot().Position
                end
                if pos then
                    local desc = exitInst:GetAttribute("TeleportDescription") or exitInst.Name
                    table.insert(ExitItems, {
                        Inst = exitInst,
                        Pos = pos,
                        Desc = tostring(desc),
                    })
                end
            end
        end
    end

    local active = {}
    local color = Options.WorldExitsColor.Value
    local camPos = Camera.CFrame.Position

    for _, item in ipairs(ExitItems) do
        local exitInst = item.Inst
        if exitInst.Parent then
            active[exitInst] = true
            local lbl = ExitPool[exitInst]
            if not lbl then
                lbl = NewDrawing("Text", {
                    Visible = false,
                    Center = true,
                    Outline = true,
                    Size = 13,
                    Font = DefaultDrawFont,
                })
                ExitPool[exitInst] = lbl
            end
            local sp, onScreen = Camera:WorldToViewportPoint(item.Pos)
            if onScreen and sp.Z > 0 then
                local distM = math.floor((camPos - item.Pos).Magnitude / 3.5)
                if lbl._LastDist ~= distM then
                    lbl._LastDist = distM
                    lbl.Text = string.format("%s [%dm]", item.Desc, distM)
                end
                lbl.Position = Vector2.new(sp.X, sp.Y)
                if lbl._LastColor ~= color then
                    lbl._LastColor = color
                    lbl.Color = color
                end
                lbl.Visible = true
            else
                lbl.Visible = false
            end
        end
    end

    for inst, lbl in pairs(ExitPool) do
        if not active[inst] then
            if not inst.Parent then
                pcall(function() lbl:Remove() end)
                ExitPool[inst] = nil
            else
                lbl.Visible = false
            end
        end
    end
end

--============================================================================--
-- MISC: SAFE MOVEMENT, FREECAM & HITBOX EXPANDER
--============================================================================--

-- Speed & Fly use CFrame / AssemblyLinearVelocity without setting WalkSpeed > 22, JumpHeight > 5,
-- StrafingNoPhysics, or adding BodyMovers (stays outside CharacterController AC listeners).
local FreeCamPos = nil
local FreeCamAngles = Vector2.new(0, 0)
local FreeCamActiveMode = nil -- "Normal" | "Exploit" | nil
local FreeCamWasEnabled = false

local FlyActive = false
local FlyPos = nil
local FlyDesiredVel = Vector3.zero
local FlyParams = RaycastParams.new()
FlyParams.FilterType = Enum.RaycastFilterType.Exclude
FlyParams.IgnoreWater = true

local NoClipPos = nil
local SpeedWasMoving = false

local function SweepFlyMove(char, fromPos, delta)
    if delta.Magnitude < 1e-4 then return fromPos end
    if Toggles.MiscNoClip.Value then
        return fromPos + delta
    end
    local ignore = { char }
    if Camera then table.insert(ignore, Camera) end
    local noCol = Workspace:FindFirstChild("NoCollision")
    if noCol then table.insert(ignore, noCol) end
    FlyParams.FilterDescendantsInstances = ignore

    local pos = fromPos
    local rem = delta
    for _ = 1, 2 do
        if rem.Magnitude < 1e-4 then break end
        local okCast, hit = pcall(function()
            return Workspace:Spherecast(pos, 1.35, rem, FlyParams)
        end)
        if not okCast then
            hit = Workspace:Raycast(pos, rem, FlyParams)
        end
        if not hit then
            pos = pos + rem
            break
        end
        local safeDist = math.max(hit.Distance - 0.05, 0)
        pos = pos + rem.Unit * safeDist
        local leftover = rem - rem.Unit * safeDist
        local n = hit.Normal
        rem = leftover - n * leftover:Dot(n)
    end
    return pos
end

TrackConnection(UserInputService.InputChanged:Connect(function(input)
    if State.Unloaded then return end
    if FreeCamActiveMode == "Normal" and input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Delta
        if delta.Magnitude < 0.001 then
            delta = UserInputService:GetMouseDelta()
        end
        if delta.Magnitude > 0 and (UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter or not UserInputService.MouseIconEnabled or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)) then
            FreeCamAngles = Vector2.new(
                math.clamp(FreeCamAngles.X - delta.Y * 0.0035, -1.52, 1.52),
                FreeCamAngles.Y - delta.X * 0.0035
            )
        end
    end
end))

local function UpdatePreCamMovement(dt)
    if State.Unloaded or not Camera then return end
    local stepDt = math.min(dt, 0.05)
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    local normalActive = Toggles.MiscFreeCamEnable.Value or (Options.MiscFreeCamKey and Options.MiscFreeCamKey:GetState())
    local exploitActive = Toggles.MiscFreeCamExploitEnable.Value or (Options.MiscFreeCamExploitKey and Options.MiscFreeCamExploitKey:GetState())
    local desiredMode = exploitActive and "Exploit" or (normalActive and "Normal" or nil)

    if desiredMode or not (char and hrp and hum and hum.Health > 0) then
        if FlyActive then
            FlyActive = false
            FlyPos = nil
            FlyDesiredVel = Vector3.zero
            if hum and hum.Parent then hum.PlatformStand = false end
            if hrp and hrp.Parent then
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
            end
        end
        NoClipPos = nil
        return
    end

    -- Fly Hack: pre-camera smooth step + PlatformStand + wall slide (unanchored for clean server sync)
    local flyActive = Toggles.MiscFlyEnable.Value or (Options.MiscFlyKey and Options.MiscFlyKey:GetState())
    if flyActive then
        NoClipPos = nil
        SpeedWasMoving = false
        if not FlyActive then
            FlyActive = true
            FlyPos = hrp.Position
            FlyDesiredVel = Vector3.zero
        end
        if hrp.Anchored then hrp.Anchored = false end
        if not hum.PlatformStand then hum.PlatformStand = true end
        local airSpd = hrp:FindFirstChild("AirSpeed")
        if airSpd then airSpd:Destroy() end

        local camCF = Camera.CFrame
        local move = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + camCF.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move - camCF.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + camCF.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move - camCF.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.yAxis end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then move = move - Vector3.yAxis end

        local flySpd = Options.MiscFlySpeed.Value
        FlyDesiredVel = (move.Magnitude > 0.01) and (move.Unit * flySpd) or Vector3.zero
        if not FlyPos then FlyPos = hrp.Position end
        if FlyDesiredVel.Magnitude > 0 then
            FlyPos = SweepFlyMove(char, FlyPos, FlyDesiredVel * stepDt)
        end

        hrp.CFrame = CFrame.new(FlyPos) * hrp.CFrame.Rotation
        hrp.AssemblyLinearVelocity = FlyDesiredVel
        hrp.AssemblyAngularVelocity = Vector3.zero
    else
        if FlyActive then
            FlyActive = false
            FlyPos = nil
            FlyDesiredVel = Vector3.zero
            hum.PlatformStand = false
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
        end

        if Toggles.MiscNoClip.Value then
            local moveDir = hum.MoveDirection
            local horiz = Vector3.new(moveDir.X, 0, moveDir.Z)
            local walkSpd = Toggles.MiscSpeedEnable.Value and Options.MiscSpeedValue.Value or math.min(hum.WalkSpeed, 18)
            local curPos = NoClipPos or hrp.Position
            local nextPos = curPos + (horiz.Magnitude > 0.05 and (horiz.Unit * walkSpd * stepDt) or Vector3.zero)

            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = { char, Camera }
            local floorRay = Workspace:Raycast(nextPos + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), params)
            if floorRay then
                local targetY = floorRay.Position.Y + (hum.HipHeight > 0 and hum.HipHeight or 2) + (hrp.Size.Y * 0.5)
                nextPos = Vector3.new(nextPos.X, math.max(nextPos.Y, targetY), nextPos.Z)
            end

            NoClipPos = nextPos
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(nextPos) * hrp.CFrame.Rotation
        else
            NoClipPos = nil
        end
    end
end

local function UpdatePostCamFreeCam(dt)
    if State.Unloaded or not Camera then return end
    local stepDt = math.min(dt, 0.05)
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    local normalActive = Toggles.MiscFreeCamEnable.Value or (Options.MiscFreeCamKey and Options.MiscFreeCamKey:GetState())
    local exploitActive = Toggles.MiscFreeCamExploitEnable.Value or (Options.MiscFreeCamExploitKey and Options.MiscFreeCamExploitKey:GetState())
    local desiredMode = exploitActive and "Exploit" or (normalActive and "Normal" or nil)

    if desiredMode == "Normal" then
        if FreeCamActiveMode ~= "Normal" then
            FreeCamActiveMode = "Normal"
            State.FreeCamMode = "Normal"
            FreeCamWasEnabled = true
            FreeCamPos = FreeCamPos or Camera.CFrame.Position
            local rx, ry = Camera.CFrame:ToOrientation()
            FreeCamAngles = Vector2.new(rx, ry)
            Camera.CameraType = Enum.CameraType.Scriptable
            local headPart = char and char:FindFirstChild("Head")
            if headPart then
                Camera.CameraSubject = headPart
            elseif hum then
                Camera.CameraSubject = hum
            end
            if hrp then hrp.Anchored = true end
        end

        for _, child in ipairs(Camera:GetChildren()) do
            if child:IsA("Model") and (child:GetAttribute("Temp") ~= nil or child.Name == "ViewModel") then
                pcall(function()
                    child:PivotTo(CFrame.new(0, -500, 0))
                end)
            end
        end

        if not UserInputService.MouseIconEnabled and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
            UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
        elseif UserInputService.MouseIconEnabled and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
            local md = UserInputService:GetMouseDelta()
            if md.Magnitude > 0 then
                FreeCamAngles = Vector2.new(
                    math.clamp(FreeCamAngles.X - md.Y * 0.0035, -1.52, 1.52),
                    FreeCamAngles.Y - md.X * 0.0035
                )
            end
        end

        local rot = CFrame.fromOrientation(FreeCamAngles.X, FreeCamAngles.Y, 0)
        local move = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + rot.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move - rot.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + rot.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move - rot.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.E) or UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            move = move + Vector3.yAxis
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.Q) or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
            move = move - Vector3.yAxis
        end
        local spd = Options.MiscFreeCamSpeed.Value
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then spd = spd * 2 end
        if move.Magnitude > 0 then
            FreeCamPos = (FreeCamPos or Camera.CFrame.Position) + (move.Unit * spd * stepDt)
        end
        if FreeCamPos then
            Camera.CFrame = CFrame.new(FreeCamPos) * rot
            Camera.Focus = CFrame.new(FreeCamPos)
        end
    elseif desiredMode == "Exploit" then
        if FreeCamActiveMode ~= "Exploit" then
            FreeCamActiveMode = "Exploit"
            State.FreeCamMode = "Exploit"
            FreeCamWasEnabled = true
            FreeCamPos = FreeCamPos or Camera.CFrame.Position
            Camera.CameraType = Enum.CameraType.Custom
            if hum then Camera.CameraSubject = hum end
            if hrp then hrp.Anchored = true end
        end

        for _, child in ipairs(Camera:GetChildren()) do
            if child:IsA("Model") and child:GetAttribute("Temp") ~= nil then
                pcall(function()
                    child:PivotTo(CFrame.new(0, -500, 0))
                end)
            end
        end

        local camCF = Camera.CFrame
        local camRot = camCF.Rotation
        local move = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + camRot.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move - camRot.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + camRot.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move - camRot.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.E) or UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            move = move + Vector3.yAxis
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.Q) or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
            move = move - Vector3.yAxis
        end
        local spd = Options.MiscFreeCamExploitSpeed.Value
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then spd = spd * 2 end
        if move.Magnitude > 0 then
            FreeCamPos = (FreeCamPos or camCF.Position) + (move.Unit * spd * stepDt)
        end
        if FreeCamPos then
            Camera.CFrame = CFrame.new(FreeCamPos) * camRot
            Camera.Focus = CFrame.new(FreeCamPos)
        end
    elseif FreeCamWasEnabled then
        FreeCamWasEnabled = false
        FreeCamActiveMode = nil
        State.FreeCamMode = nil
        FreeCamPos = nil
        Camera.CameraType = Enum.CameraType.Custom
        if hum then Camera.CameraSubject = hum end
        if hrp then hrp.Anchored = false end
    end
end

pcall(function() RunService:UnbindFromRenderStep("FlowCC_PreCamMove") end)
pcall(function() RunService:UnbindFromRenderStep("FlowCC_PostCamFreeCam") end)

RunService:BindToRenderStep("FlowCC_PreCamMove", Enum.RenderPriority.Camera.Value - 1, function(dt)
    pcall(UpdatePreCamMovement, dt)
end)

RunService:BindToRenderStep("FlowCC_PostCamFreeCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
    pcall(UpdatePostCamFreeCam, dt)
end)

TrackConnection(RunService.Heartbeat:Connect(function()
    if State.Unloaded or FreeCamActiveMode then return end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (char and hrp and hum and hum.Health > 0) then return end

    if FlyActive and FlyPos then
        hrp.CFrame = CFrame.new(FlyPos) * hrp.CFrame.Rotation
        hrp.AssemblyLinearVelocity = FlyDesiredVel
        hrp.AssemblyAngularVelocity = Vector3.zero
    elseif Toggles.MiscNoClip.Value and NoClipPos then
        hrp.CFrame = CFrame.new(NoClipPos) * hrp.CFrame.Rotation
        hrp.AssemblyLinearVelocity = Vector3.zero
    elseif Toggles.MiscSpeedEnable.Value and not Toggles.MiscNoClip.Value then
        local moveDir = hum.MoveDirection
        local horiz = Vector3.new(moveDir.X, 0, moveDir.Z)
        if horiz.Magnitude > 0.05 and hum:GetState() ~= Enum.HumanoidStateType.Climbing and not hum.SeatPart then
            SpeedWasMoving = true
            local targetSpd = Options.MiscSpeedValue.Value
            local u = horiz.Unit
            local curVel = hrp.AssemblyLinearVelocity
            hrp.AssemblyLinearVelocity = Vector3.new(u.X * targetSpd, curVel.Y, u.Z * targetSpd)
        elseif SpeedWasMoving then
            SpeedWasMoving = false
            local curVel = hrp.AssemblyLinearVelocity
            hrp.AssemblyLinearVelocity = Vector3.new(curVel.X * 0.2, curVel.Y, curVel.Z * 0.2)
        end
    else
        SpeedWasMoving = false
    end
end))

local function UpdateNoSlowAndSilentWalk()
    if FreeCamActiveMode then return end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (char and hrp and hum and hum.Health > 0) then return end

    -- No Slow (neutralizes backpack/gear & weapon weight MovementModifier while active; restores saved weight when off)
    if State.HookedMoveModHrp ~= hrp then
        State.HookedMoveModHrp = hrp
        TrackConnection(hrp:GetAttributeChangedSignal("MovementModifier"):Connect(function()
            if State.Unloaded or State.InternalMoveModSetting then return end
            local newVal = hrp:GetAttribute("MovementModifier")
            if typeof(newVal) == "number" then
                if newVal < 0 then
                    State.SavedMovementMod = newVal
                    State.SavedMovementModHrp = hrp
                    if Toggles.MiscNoSlow and Toggles.MiscNoSlow.Value then
                        State.InternalMoveModSetting = true
                        hrp:SetAttribute("MovementModifier", 0)
                        State.InternalMoveModSetting = false
                    end
                elseif newVal >= 0 then
                    State.SavedMovementMod = nil
                    State.SavedMovementModHrp = nil
                end
            end
        end))
    end

    if Toggles.MiscNoSlow.Value then
        local curMoveMod = hrp:GetAttribute("MovementModifier")
        if typeof(curMoveMod) == "number" and curMoveMod < 0 then
            State.SavedMovementMod = curMoveMod
            State.SavedMovementModHrp = hrp
            State.InternalMoveModSetting = true
            hrp:SetAttribute("MovementModifier", 0)
            State.InternalMoveModSetting = false
        end
        if State.FpsObject then
            if typeof(State.FpsObject.movementModifier) == "number" and State.FpsObject.movementModifier < 0 then
                State.SavedFpsMoveMod = State.FpsObject.movementModifier
                State.SavedFpsMoveOwner = State.FpsObject.weapon
                State.FpsObject.movementModifier = 0
            end
            if typeof(State.FpsObject.lastStumbleTime) == "number" and State.FpsObject.lastStumbleTime > 0 then
                State.FpsObject.lastStumbleTime = 0
            end
        end
    else
        if State.SavedMovementMod ~= nil and State.SavedMovementModHrp == hrp then
            if hrp:GetAttribute("MovementModifier") == 0 then
                State.InternalMoveModSetting = true
                hrp:SetAttribute("MovementModifier", State.SavedMovementMod)
                State.InternalMoveModSetting = false
            end
            State.SavedMovementMod = nil
            State.SavedMovementModHrp = nil
        end
        if State.SavedFpsMoveMod ~= nil and State.FpsObject then
            if State.FpsObject.weapon == State.SavedFpsMoveOwner and State.FpsObject.movementModifier == 0 then
                State.FpsObject.movementModifier = State.SavedFpsMoveMod
            end
            State.SavedFpsMoveMod = nil
            State.SavedFpsMoveOwner = nil
        end
    end

    -- Silent Walk & Running (throttled to ~8Hz instead of scanning PlayerScripts every frame)
    if Toggles.MiscSilentWalk.Value then
        local now = os.clock()
        if (now - State.LastWalkTick) >= 0.12 then
            State.LastWalkTick = now
            for _, desc in ipairs(char:GetDescendants()) do
                if desc:IsA("Sound") and desc.IsPlaying then
                    local n = string.lower(desc.Name)
                    if string.find(n, "step") or string.find(n, "walk") or string.find(n, "run") or string.find(n, "rustle") or string.find(n, "foliage") then
                        desc.Volume = 0
                    end
                end
            end
            local ps = LocalPlayer:FindFirstChild("PlayerScripts")
            if ps then
                for _, snd in ipairs(ps:GetDescendants()) do
                    if snd:IsA("Sound") and snd.IsPlaying then
                        snd.Volume = 0
                    end
                end
            end
        end
    end
end

-- NoClip on Stepped (cached character BaseParts to avoid per-step GetDescendants)
local NoClipWasEnabled = false
local function RefreshCharPartsCache(char)
    table.clear(State.CharParts)
    State.CharPartsOwner = char
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            table.insert(State.CharParts, part)
        end
    end
    TrackConnection(char.DescendantAdded:Connect(function(desc)
        if State.CharPartsOwner == char and desc:IsA("BasePart") then
            table.insert(State.CharParts, desc)
        end
    end))
end

TrackConnection(RunService.Stepped:Connect(function(_, stepDt)
    if State.Unloaded then return end
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")

    if hrp and hum and hum.Health > 0 and not FreeCamActiveMode then
        if FlyActive and FlyPos then
            hrp.CFrame = CFrame.new(FlyPos) * hrp.CFrame.Rotation
            hrp.AssemblyLinearVelocity = Vector3.new(
                0,
                Workspace.Gravity * math.min(stepDt, 0.05) * 0.5,
                0
            )
            hrp.AssemblyAngularVelocity = Vector3.zero
        elseif Toggles.MiscSpeedEnable.Value and not Toggles.MiscNoClip.Value then
            local moveDir = hum.MoveDirection
            local horiz = Vector3.new(moveDir.X, 0, moveDir.Z)
            if horiz.Magnitude > 0.05 and hum:GetState() ~= Enum.HumanoidStateType.Climbing and not hum.SeatPart then
                local targetSpd = Options.MiscSpeedValue.Value
                local u = horiz.Unit
                local curVel = hrp.AssemblyLinearVelocity
                hrp.AssemblyLinearVelocity = Vector3.new(u.X * targetSpd, curVel.Y, u.Z * targetSpd)
            end
        end
    end

    if Toggles.MiscNoClip.Value then
        NoClipWasEnabled = true
        if State.CharPartsOwner ~= char then
            RefreshCharPartsCache(char)
        end
        for _, part in ipairs(State.CharParts) do
            if part.Parent and part.CanCollide then
                part.CanCollide = false
            end
        end
    elseif NoClipWasEnabled then
        NoClipWasEnabled = false
        for _, name in ipairs({ "HumanoidRootPart", "UpperTorso", "LowerTorso", "Head" }) do
            local p = char:FindFirstChild(name)
            if p and p:IsA("BasePart") then
                p.CanCollide = true
            end
        end
    end
end))

-- Hitbox Expander
local function UpdateHitboxes(targets)
    local enabled = Toggles.HitboxEnable.Value
    if not enabled then
        if next(State.SavedHitboxes) == nil then return end
        for part, orig in pairs(State.SavedHitboxes) do
            if part.Parent then
                part.Size = orig.Size
                part.Transparency = orig.Transparency
                part.Color = orig.Color
                part.Material = orig.Material
                part.CanCollide = orig.CanCollide
            end
            State.SavedHitboxes[part] = nil
        end
        return
    end

    local sizeVal = Options.HitboxSize.Value
    local showBox = Toggles.HitboxShow.Value
    local color = Options.HitboxColor.Value
    local activeParts = {}
    for _, entry in ipairs(targets) do
        local parts = entry.Parts or GetTargetParts(entry.Model)
        local headPart = (parts and (parts.HeadTop or parts.Head)) or entry.Model:FindFirstChild("HeadTopHitBox") or entry.Model:FindFirstChild("Head")
        if headPart and headPart:IsA("BasePart") then
            activeParts[headPart] = true
            if not State.SavedHitboxes[headPart] then
                State.SavedHitboxes[headPart] = {
                    Size = headPart.Size,
                    Transparency = headPart.Transparency,
                    Color = headPart.Color,
                    Material = headPart.Material,
                    CanCollide = headPart.CanCollide,
                }
            end
            local targetSz = Vector3.new(sizeVal, sizeVal, sizeVal)
            if headPart.Size ~= targetSz then headPart.Size = targetSz end
            if headPart.CanCollide then headPart.CanCollide = false end
            if not headPart.Massless then headPart.Massless = true end
            if showBox then
                if headPart.Transparency ~= 0.65 then headPart.Transparency = 0.65 end
                if headPart.Color ~= color then headPart.Color = color end
                if headPart.Material ~= Enum.Material.ForceField then headPart.Material = Enum.Material.ForceField end
            else
                if headPart.Transparency ~= 1 then headPart.Transparency = 1 end
            end
        end
    end

    for part, orig in pairs(State.SavedHitboxes) do
        if not activeParts[part] then
            if part.Parent then
                part.Size = orig.Size
                part.Transparency = orig.Transparency
                part.Color = orig.Color
                part.Material = orig.Material
                part.CanCollide = orig.CanCollide
            end
            State.SavedHitboxes[part] = nil
        end
    end
end

-- Remote Rig Neck Offset (Lock Neck)
local function UpdateLockNeck(targets)
    local enabled = Toggles.ExploitLockNeckEnable.Value or (Options.ExploitLockNeckKey and Options.ExploitLockNeckKey:GetState())
    if not enabled then
        table.clear(State.SavedNeckByModel)
        if next(State.SavedNecks) == nil then return end
        for neck, orig in pairs(State.SavedNecks) do
            if neck.Parent then
                neck.C0 = orig.C0
            end
            State.SavedNecks[neck] = nil
        end
        return
    end

    local height = Options.ExploitLockNeckHeight.Value
    local activeNecks = {}
    table.clear(State.SavedNeckByModel)
    for _, entry in ipairs(targets) do
        local parts = entry.Parts or GetTargetParts(entry.Model)
        local head = (parts and parts.Head) or entry.Model:FindFirstChild("Head")
        local neck = head and head:FindFirstChild("Neck")
        if not neck then
            local ut = entry.Model:FindFirstChild("UpperTorso")
            neck = ut and ut:FindFirstChild("Neck")
        end
        if neck and neck:IsA("Motor6D") and head then
            activeNecks[neck] = true
            local orig = State.SavedNecks[neck]
            if not orig then
                local c0 = neck.C0
                local pos = c0.Position
                if pos.Y > 1.8 then
                    pos = Vector3.new(0, 0.8, 0)
                    c0 = CFrame.new(pos) * (c0 - c0.Position)
                end
                orig = {
                    C0 = c0,
                    Pos = pos,
                }
                State.SavedNecks[neck] = orig
            end
            State.SavedNeckByModel[entry.Model] = {
                Neck = neck,
                Head = head,
                OrigC0 = orig.C0,
            }
            local rot = neck.C0 - neck.C0.Position
            neck.C0 = CFrame.new(orig.Pos.X, orig.Pos.Y + height, orig.Pos.Z) * rot
        end
    end

    for neck, orig in pairs(State.SavedNecks) do
        if not activeNecks[neck] then
            if neck.Parent then
                neck.C0 = orig.C0
            end
            State.SavedNecks[neck] = nil
        end
    end
end

--============================================================================--
-- AIMBOT EXECUTION (Mouse / Camera)
--============================================================================--

local function RunAimbot(dt)
    local active = Toggles.AimbotEnable.Value and (Options.AimbotKey:GetState() or Options.AimbotKey.Mode == "Always")
    if not active then return end

    local res = State.LastAimbotResult
    if not (res and res.Model and res.Part and res.Part.Parent) then return end

    local origin = GetCameraOrigin()
    local targetPos = ComputeAimPoint(
        origin,
        res.Model,
        res.Part,
        Toggles.ModInstantHit.Value,
        Toggles.ModNoBulletDrop.Value
    )
    if not targetPos then return end

    -- Smooth 1% (fast) -> 100% (slowest)
    local smoothPct = Options.AimbotSmooth.Value
    local alpha = math.clamp((101 - smoothPct) / 100, 0.02, 1)

    if Options.AimbotType.Value == "Camera" then
        local desiredCF = CFrame.lookAt(Camera.CFrame.Position, targetPos)
        Camera.CFrame = Camera.CFrame:Lerp(desiredCF, alpha)
    else
        local sp, onScreen = Camera:WorldToViewportPoint(targetPos)
        if onScreen and sp.Z > 0 and _mousemoverel then
            local mousePos = UserInputService:GetMouseLocation()
            local dx = (sp.X - mousePos.X) * alpha
            local dy = (sp.Y - mousePos.Y) * alpha
            _mousemoverel(dx, dy)
        end
    end
end

--============================================================================--
-- MAIN RENDER LOOP
--============================================================================--

-- Drain queued hit sounds & notifications on top-level elevated executor task (avoids RenderStepped CoreGui/Sound capability restrictions)
task.spawn(function()
    while not State.Unloaded do
        if #State.PendingSounds > 0 then
            local sounds = State.PendingSounds
            State.PendingSounds = {}
            for _, isHead in ipairs(sounds) do
                local okSnd, errSnd = pcall(PlayConfiguredHitSound, isHead)
                if not okSnd then
                    ReportErrorOnce("HitSound", errSnd)
                end
            end
        end
        if #State.PendingNotifications > 0 then
            local notes = State.PendingNotifications
            State.PendingNotifications = {}
            for _, note in ipairs(notes) do
                local okNotif, errNotif = pcall(function()
                    Library:Notify(note.Text, note.Duration or 2.5)
                end)
                if not okNotif then
                    ReportErrorOnce("HitLog", errNotif)
                end
            end
        end
        task.wait(0.03)
    end
end)

TrackConnection(RunService.RenderStepped:Connect(function(dt)
    if State.Unloaded then return end

    Camera = Workspace.CurrentCamera
    if not Camera then return end

    -- 0. Update Drawing HitLog HUD
    pcall(RenderHitLogHud)

    -- 1. Gun Mods & ViewModel offsets
    pcall(UpdateRuntimeGunModsAndViewModel)

    -- 2. NoSlow & SilentWalk (Movement/Fly/FreeCam run on camera-synced RenderStep + Stepped/Heartbeat)
    pcall(UpdateNoSlowAndSilentWalk)

    -- 3. Lighting live refresh (immediate on drift, throttled otherwise)
    if Toggles.WorldFullbright.Value or Toggles.WorldAmbientEnable.Value or Toggles.WorldNoFog.Value or Toggles.WorldNoShadow.Value then
        local nowL = os.clock()
        local drifted = Toggles.WorldFullbright.Value and (Lighting.ClockTime ~= 14 or Lighting.Brightness < 2 or Lighting.GlobalShadows)
        if drifted or (nowL - State.LastLightingTick) >= 0.25 then
            State.LastLightingTick = nowL
            SafeApplyWorldLighting()
        end
    end

    -- 4. Target Collection & Resolver (skip when no target-dependent features are active)
    local includeAI = Toggles.EspAI.Value
    local needTargets = Toggles.SilentAimEnable.Value
        or Toggles.SilentTargetLineEnable.Value
        or Toggles.SilentAimVisCheck.Value
        or Toggles.AimbotEnable.Value
        or Toggles.AimbotTargetLineEnable.Value
        or Toggles.EspBoxEnable.Value
        or Toggles.EspHealthBar.Value
        or Toggles.EspFillEnable.Value
        or Toggles.EspFillAnimated.Value
        or Toggles.EspNameEnable.Value
        or Toggles.EspDistanceEnable.Value
        or Toggles.EspWeaponEnable.Value
        or Toggles.EspSkeletonEnable.Value
        or Toggles.BodyChamsEnable.Value
        or Toggles.HitboxEnable.Value
        or Toggles.ExploitLockNeckEnable.Value
        or (Options.ExploitLockNeckKey and Options.ExploitLockNeckKey:GetState())
        or next(State.SavedHitboxes) ~= nil
        or next(State.SavedNecks) ~= nil
    local targets = {}
    if needTargets then
        local okCollect, errCollect = pcall(function()
            targets = CollectTargets(includeAI)
            for _, entry in ipairs(targets) do
                UpdateResolverForTarget(entry)
            end
        end)
        if not okCollect then
            ReportErrorOnce("CollectStep", errCollect)
        end
    end
    pcall(UpdateLockNeck, targets)

    -- 5. Silent Aim Target + FOV + Target Line + Visible Indicator
    local okSilent, errSilent = pcall(function()
    local silentFovCenter = GetFovCenter(Options.SilentFovType.Value)
    local silentRadius = Options.SilentFovRadius.Value
    UpdateFovRing(
        SilentFovSegments,
        Toggles.SilentFovEnable.Value,
        silentFovCenter,
        silentRadius,
        Options.SilentFovColor.Value,
        Options.SilentFovColorCustom.Value
    )

    local silentBest, silentStatus = nil, nil
    if Toggles.SilentAimEnable.Value or Toggles.SilentTargetLineEnable.Value or Toggles.SilentAimVisCheck.Value then
        silentBest, silentStatus = SelectBestTarget(
            silentFovCenter,
            silentRadius,
            Options.SilentAimTargetPart.Value,
            Toggles.SilentAimVisCheck.Value,
            false,
            includeAI,
            targets,
            Toggles.SilentAimVisCheck.Value or Toggles.SilentTargetLineEnable.Value,
            Toggles.SilentAimWallbang.Value
        )
    end
    State.LastSilentResult = silentBest
    if Toggles.SilentAimEnable.Value and silentBest and silentBest.Model and silentBest.Part then
        local originPos = GetCameraOrigin()
        local srvOrigin = GetServerCameraOrigin()
        local predPos = ComputeAimPoint(
            originPos,
            silentBest.Model,
            silentBest.Part,
            Toggles.ModInstantHit.Value,
            Toggles.ModNoBulletDrop.Value,
            false,
            false
        )
        if predPos and (predPos - originPos).Magnitude > 1e-4 then
            local srvPartPos = GetResolvedServerPartPosition(silentBest.Model, silentBest.Part)
            local srvPos = ComputeAimPoint(srvOrigin, silentBest.Model, silentBest.Part, false, false, true, true)
            local srvDir = (srvPos and (srvPos - srvOrigin).Magnitude > 1e-4) and (srvPos - srvOrigin).Unit or (predPos - originPos).Unit
            local isOccluded = false
            if Toggles.SilentAimWallbang.Value then
                isOccluded = (not IsPositionVisible(originPos, predPos, silentBest.Model))
                    or (srvPartPos ~= nil and not IsPositionVisible(srvOrigin, srvPartPos, silentBest.Model))
            end
            State.CachedSilentAim = {
                TargetModel = silentBest.Model,
                Part = silentBest.Part,
                WorldPos = predPos,
                OriginPos = originPos,
                ServerOriginPos = srvOrigin,
                ServerPartPos = srvPartPos,
                BarrelPos = GetBarrelWorldPosition(),
                UnitDir = (predPos - originPos).Unit,
                ServerUnitDir = srvDir,
                Instant = Toggles.ModInstantHit.Value,
                Wallbang = Toggles.SilentAimWallbang.Value and isOccluded,
                Time = os.clock(),
            }
        else
            State.CachedSilentAim = nil
        end
    else
        State.CachedSilentAim = nil
    end

    if Toggles.SilentAimEnable.Value and Toggles.SilentAimVisCheck.Value and silentStatus then
        VisText.Position = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5 + 26)
        if silentStatus.Visible then
            VisText.Text = "visible"
            VisText.Color = Color3.fromRGB(0, 255, 100)
        else
            VisText.Text = "invisible"
            VisText.Color = Color3.fromRGB(255, 65, 65)
        end
        VisText.Visible = true
    else
        VisText.Visible = false
    end

    local activeSilentLineTarget = silentBest or silentStatus
    if Toggles.SilentTargetLineEnable.Value and activeSilentLineTarget then
        local from2D = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
        if Options.SilentTargetLineType.Value == "Gun" then
            local bsp, onB = Camera:WorldToViewportPoint(GetBarrelWorldPosition())
            if onB and bsp.Z > 0 then
                from2D = Vector2.new(bsp.X, bsp.Y)
            end
        end
        SilentTargetLine.From = from2D
        SilentTargetLine.To = activeSilentLineTarget.ScreenPos
        SilentTargetLine.Color = Options.SilentTargetLineColor.Value
        SilentTargetLine.Visible = true
    else
        SilentTargetLine.Visible = false
    end
    end)
    if not okSilent then
        ReportErrorOnce("SilentStep", errSilent)
    end

    -- 6. Aimbot Target + FOV + Target Line
    pcall(function()
    local aimFovCenter = GetFovCenter(Options.AimbotFovType.Value)
    local aimRadius = Options.AimbotFovRadius.Value
    UpdateFovRing(
        AimbotFovSegments,
        Toggles.AimbotFovEnable.Value,
        aimFovCenter,
        aimRadius,
        Options.AimbotFovColor.Value,
        Options.AimbotFovColorCustom.Value
    )

    local aimBest = nil
    if Toggles.AimbotEnable.Value or Toggles.AimbotTargetLineEnable.Value then
        aimBest = SelectBestTarget(
            aimFovCenter,
            aimRadius,
            Options.AimbotTargetPart.Value,
            Toggles.AimbotVisCheck.Value,
            true, -- When enemy shows head or body, start target
            includeAI,
            targets
        )
    end
    State.LastAimbotResult = aimBest

    if Toggles.AimbotTargetLineEnable.Value and aimBest then
        local from2D = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
        if Options.AimbotTargetLineType.Value == "Gun" then
            local bsp, onB = Camera:WorldToViewportPoint(GetBarrelWorldPosition())
            if onB and bsp.Z > 0 then
                from2D = Vector2.new(bsp.X, bsp.Y)
            end
        end
        AimbotTargetLine.From = from2D
        AimbotTargetLine.To = aimBest.ScreenPos
        AimbotTargetLine.Color = Options.AimbotTargetLineColor.Value
        AimbotTargetLine.Visible = true
    else
        AimbotTargetLine.Visible = false
    end
    end)

    pcall(RunAimbot, dt)

    -- 7. ESP, Inventory Viewer, Exits, Chams, Hitbox Expander
    local okEsp, errEsp = pcall(RenderAllESP, targets)
    if not okEsp then
        ReportErrorOnce("RenderAllESP", errEsp)
    end
    local okInv, errInv = pcall(UpdateInventoryViewer)
    if not okInv then
        ReportErrorOnce("InvViewer", errInv)
    end
    pcall(UpdateExitsESP)
    pcall(UpdateChams, targets)
    pcall(UpdateHitboxes, targets)

    -- 8. Prune old active shot cache & dead model entries
    local now = os.clock()
    for k, v in pairs(State.ActiveShots) do
        if type(v) == "table" and v.Time and (now - v.Time) > 15 then
            State.ActiveShots[k] = nil
        end
    end
    for model in pairs(State.Resolver) do
        if not model or not model.Parent then
            State.Resolver[model] = nil
            State.WeaponCache[model] = nil
            State.PartCache[model] = nil
        end
    end
end))

do
local function ClearPlayerEsp(plrName)
    for model, _ in pairs(EspPool) do
        if not model or not model.Parent or model.Name == plrName then
            DestroyEspEntry(model)
            if model then
                State.Resolver[model] = nil
                State.PartCache[model] = nil
            end
        end
    end
end

local function HookPlayerLifecycle(plr)
    if plr == LocalPlayer then return end
    TrackConnection(plr.CharacterAdded:Connect(function()
        ClearPlayerEsp(plr.Name)
    end))
end

for _, plr in ipairs(Players:GetPlayers()) do
    HookPlayerLifecycle(plr)
end

TrackConnection(Players.PlayerAdded:Connect(function(plr)
    ClearPlayerEsp(plr.Name)
    HookPlayerLifecycle(plr)
end))

TrackConnection(Players.PlayerRemoving:Connect(function(plr)
    ClearPlayerEsp(plr.Name)
    State.RSPlayerCache[plr] = nil
end))
end

TrackConnection(LocalPlayer.CharacterAdded:Connect(function()
    State.FpsObject = nil
    State.LastWeaponObj = nil
    State.LastViewModelItem = nil
    State.BaseWeaponOffset = nil
    State.SavedFpsProps = {}
    State.SavedMovementMod = nil
    State.SavedMovementModHrp = nil
    State.HookedMoveModHrp = nil
    State.SavedFpsMoveMod = nil
    State.SavedFpsMoveOwner = nil
    State.HookedSprings = {}
    State.SavedFireModes = {}
    State.IntendedSprint = false
    FlyActive = false
    FlyPos = nil
    FlyDesiredVel = Vector3.zero
    NoClipPos = nil
    SpeedWasMoving = false
    State.FreeCamMode = nil
    if FreeCamWasEnabled then
        FreeCamWasEnabled = false
        FreeCamActiveMode = nil
        FreeCamPos = nil
        Camera.CameraType = Enum.CameraType.Custom
    end
end))

Toggles.MenuWatermark:OnChanged(function()
    Library:SetWatermarkVisibility(Toggles.MenuWatermark.Value)
end)

--============================================================================--
-- UNLOAD HANDLER
--============================================================================--

local function CleanupAll()
    if State.Unloaded then return end
    State.Unloaded = true
    if getgenv then
        getgenv().FlowCC_NamecallHandler = nil
    end

    pcall(function() RunService:UnbindFromRenderStep("FlowCC_PreCamMove") end)
    pcall(function() RunService:UnbindFromRenderStep("FlowCC_PostCamFreeCam") end)
    if FlyActive then
        FlyActive = false
        FlyPos = nil
        pcall(function()
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.PlatformStand = false end
        end)
    end
    State.FreeCamMode = nil
    table.clear(State.SavedNeckByModel)

    for _, conn in ipairs(State.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(State.Connections)

    -- Restore Bullet.CreateBullet
    if State.BulletModule and State.OriginalCreateBullet then
        pcall(function()
            State.BulletModule.CreateBullet = State.OriginalCreateBullet
        end)
    end

    -- Restore FPS weapon offset, hooked springs, fire modes & saved properties
    for sp, orig in pairs(State.HookedSprings) do
        pcall(function()
            sp.shove = orig.Shove
            sp.update = orig.Update
        end)
    end
    for weap, orig in pairs(State.SavedFireModes) do
        pcall(function()
            if weap and weap.Parent then
                if orig.FireModeAttr ~= nil then weap:SetAttribute("FireMode", orig.FireModeAttr) end
                if orig.FireModeIndexAttr ~= nil then weap:SetAttribute("FireModeIndex", orig.FireModeIndexAttr) end
            end
        end)
    end
    if State.FpsObject then
        pcall(function()
            if State.BaseWeaponOffset then
                State.FpsObject.weaponOffSet = State.BaseWeaponOffset
            end
            for prop, val in pairs(State.SavedFpsProps) do
                State.FpsObject[prop] = val
            end
            local w = State.FpsObject.weapon
            if w and State.SavedFireModes[w] then
                local fmOrig = State.SavedFireModes[w]
                if fmOrig.FireModes then State.FpsObject.FireModes = fmOrig.FireModes end
                if fmOrig.FireModeIndex then State.FpsObject.FireModeIndex = fmOrig.FireModeIndex end
            end
            if State.SavedFpsMoveMod ~= nil and w == State.SavedFpsMoveOwner and State.FpsObject.movementModifier == 0 then
                State.FpsObject.movementModifier = State.SavedFpsMoveMod
            end
        end)
    end
    if State.SavedMovementMod ~= nil and State.SavedMovementModHrp and State.SavedMovementModHrp.Parent then
        pcall(function()
            if State.SavedMovementModHrp:GetAttribute("MovementModifier") == 0 then
                State.InternalMoveModSetting = true
                State.SavedMovementModHrp:SetAttribute("MovementModifier", State.SavedMovementMod)
                State.InternalMoveModSetting = false
            end
        end)
    end
    for frame, wasVis in pairs(State.SavedScreenEffects) do
        pcall(function()
            if frame.Parent then frame.Visible = wasVis end
        end)
    end

    -- Restore AmmoTypes & RangedWeapons
    for ammo, orig in pairs(State.SavedAmmo) do
        pcall(function()
            if ammo.Parent then
                ammo:SetAttribute("AccuracyDeviation", orig.AccuracyDeviation)
                if orig.ProjectileDrop ~= nil then ammo:SetAttribute("ProjectileDrop", orig.ProjectileDrop) end
                if orig.RecoilStrength ~= nil then ammo:SetAttribute("RecoilStrength", orig.RecoilStrength) end
                if orig.MuzzleVelocity ~= nil then ammo:SetAttribute("MuzzleVelocity", orig.MuzzleVelocity) end
            end
        end)
    end
    for weap, orig in pairs(State.SavedWeapons) do
        pcall(function()
            if weap.Parent then
                if orig.MuzzleEffect ~= nil then weap:SetAttribute("MuzzleEffect", orig.MuzzleEffect) end
                for step, vals in pairs(orig.Pattern) do
                    if step.Parent then
                        if step:FindFirstChild("x") and vals.x then step.x.Value = vals.x end
                        if step:FindFirstChild("y") and vals.y then step.y.Value = vals.y end
                    end
                end
            end
        end)
    end

    -- Restore Lighting & Clouds
    if State.LightingCaptured and State.SavedLighting then
        pcall(function()
            Lighting.Ambient = State.SavedLighting.Ambient
            Lighting.OutdoorAmbient = State.SavedLighting.OutdoorAmbient
            Lighting.Brightness = State.SavedLighting.Brightness
            Lighting.ClockTime = State.SavedLighting.ClockTime
            Lighting.GlobalShadows = State.SavedLighting.GlobalShadows
            Lighting.FogEnd = State.SavedLighting.FogEnd
            Lighting.FogStart = State.SavedLighting.FogStart
            Lighting.ColorShift_Top = State.SavedLighting.ColorShift_Top
            Lighting.ColorShift_Bottom = State.SavedLighting.ColorShift_Bottom
            Lighting.ExposureCompensation = State.SavedLighting.ExposureCompensation
            Lighting.EnvironmentDiffuseScale = State.SavedLighting.EnvironmentDiffuseScale
            Lighting.EnvironmentSpecularScale = State.SavedLighting.EnvironmentSpecularScale
        end)
    end
    for atmo, orig in pairs(State.SavedNoFog) do
        pcall(function()
            if atmo.Parent then
                atmo.Density = orig.Density
                atmo.Glare = orig.Glare
                atmo.Haze = orig.Haze
            end
        end)
    end
    for cld, orig in pairs(State.SavedClouds) do
        pcall(function()
            if cld.Parent then
                cld.Enabled = orig.Enabled
                cld.Cover = orig.Cover
            end
        end)
    end
    for leaf, orig in pairs(State.SavedLeaves) do
        pcall(function()
            if leaf and leaf.Parent then
                leaf.Transparency = orig.Transparency
                leaf.CanCollide = orig.CanCollide
                leaf.CanQuery = orig.CanQuery
            end
        end)
    end

    -- Restore Hitboxes & Chams
    for part, orig in pairs(State.SavedHitboxes) do
        pcall(function()
            if part.Parent then
                part.Size = orig.Size
                part.Transparency = orig.Transparency
                part.Color = orig.Color
                part.Material = orig.Material
                part.CanCollide = orig.CanCollide
            end
        end)
    end
    for neck, orig in pairs(State.SavedNecks) do
        pcall(function()
            if neck.Parent then
                neck.C0 = orig.C0
            end
        end)
    end
    for _, map in ipairs({ State.SavedGunParts, State.SavedArmParts, State.SavedBodyParts }) do
        for part, orig in pairs(map) do
            pcall(function()
                if part.Parent then
                    part.Color = orig.Color
                    part.Material = orig.Material
                    part.Transparency = orig.Transparency
                    if orig.SurfaceAppearance then orig.SurfaceAppearance.Parent = part end
                end
            end)
        end
    end
    for shirt, origVm in pairs(State.SavedVmShirts) do
        pcall(function()
            if origVm and origVm.Parent then
                shirt.Parent = origVm
            end
        end)
    end
    for _, hl in pairs(State.Highlights) do
        pcall(function() hl:Destroy() end)
    end

    -- Restore FreeCam
    if FreeCamWasEnabled then
        FreeCamWasEnabled = false
        FreeCamActiveMode = nil
        FreeCamPos = nil
        pcall(function()
            Camera.CameraType = Enum.CameraType.Custom
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then Camera.CameraSubject = hum end
            local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if hrp then hrp.Anchored = false end
        end)
    end

    -- Destroy Drawings & GUIs
    for d in pairs(State.Drawings) do
        pcall(function() d:Remove() end)
    end
    table.clear(State.Drawings)
    for _, g in ipairs(State.ScreenGuis) do
        pcall(function() g:Destroy() end)
    end
    pcall(function()
        if Library and Library.ScreenGui then
            Library.ScreenGui:Destroy()
        end
    end)
end

Library:OnUnload(CleanupAll)
if getgenv then
    getgenv().FlowCC_Unload = CleanupAll
    getgenv().FlowCC_Library = Library
end
