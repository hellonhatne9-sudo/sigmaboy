-- Skider.Hub | Kobalt Full Build (Obsidian UI)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- // 1. ANTICHEAT & ANIMGUARD BYPASS (Kobalt)
local function InitBypass()
    local Controllers = ReplicatedStorage:WaitForChild("Client"):WaitForChild("Controllers")
    local ACModule = Controllers:FindFirstChild("AntiCheat")
    local AnimGuard = Controllers:FindFirstChild("AnimGuardController")

    for _, mod in pairs({ACModule, AnimGuard}) do
        if mod then
            local s, tbl = pcall(require, mod)
            if s and type(tbl) == "table" then
                for k, v in pairs(tbl) do
                    if type(v) == "function" then
                        hookfunction(v, newcclosure(function(...) return true end))
                    end
                end
            end
        end
    end

    for _, v in pairs(getgc(true)) do
        if type(v) == "function" and islclosure(v) and not isexecutorclosure(v) then
            local src = debug.info(v, "s") or ""
            if src:find("AntiCheat") or src:find("AnimGuardController") then
                hookfunction(v, newcclosure(function() return end))
            end
        end
    end
end
pcall(InitBypass)

-- // 2. CONFIG STATE
local Cfg = {
    Silent = {
        Enabled = false,
        Prediction = true,
        TargetPart = "Head",
        HitChance = 100,
        TeamCheck = true,
        DrawFov = false,
        FovRadius = 150,
        FovOrigin = "Center",
        FovColor = Color3.fromRGB(255, 255, 255),
        TargetLine = false,
        LineColor = Color3.fromRGB(255, 0, 50)
    },
    GunMod = {
        NoSpread = false,
        NoRecoil = false,
        NoBob = false,
        InstantHit = false
    },
    ESP = {
        BoxEnable = false,
        BoxType = "Corner",
        BoxColor = Color3.fromRGB(0, 255, 140),
        NameEnable = false,
        NameColor = Color3.fromRGB(255, 255, 255),
        DistEnable = false,
        DistColor = Color3.fromRGB(200, 200, 200),
        WeaponEnable = false,
        WeaponColor = Color3.fromRGB(255, 180, 0)
    }
}

-- // 3. WEAPON STATS CACHE & GUN MODS
local OriginalWeaponStats = {}
local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponConfigMod = Shared:WaitForChild("Config"):FindFirstChild("WeaponConfig")
local BallisticsMod = Shared:WaitForChild("Combat"):FindFirstChild("Ballistics")
local Controllers = ReplicatedStorage:WaitForChild("Client"):WaitForChild("Controllers")
local ViewmodelControllerMod = Controllers:FindFirstChild("ViewmodelController")
local CameraControllerMod = Controllers:FindFirstChild("CameraController")

local WeaponData = {}
pcall(function()
    if WeaponConfigMod then WeaponData = require(WeaponConfigMod) end
end)

local function ApplyGunMods()
    for wepName, stats in pairs(WeaponData) do
        if type(stats) == "table" then
            if not OriginalWeaponStats[wepName] then
                OriginalWeaponStats[wepName] = table.clone(stats)
            end
            local orig = OriginalWeaponStats[wepName]

            for _, k in pairs({"Spread", "HipSpread", "AimSpread", "MinSpread", "MaxSpread", "MoveSpread"}) do
                if stats[k] ~= nil then
                    stats[k] = Cfg.GunMod.NoSpread and 0 or orig[k]
                end
            end

            for _, k in pairs({"Recoil", "VerticalRecoil", "HorizontalRecoil", "CameraRecoil", "Kick", "RecoilUp", "RecoilSide"}) do
                if stats[k] ~= nil then
                    stats[k] = Cfg.GunMod.NoRecoil and (type(orig[k]) == "number" and 0 or Vector3.zero) or orig[k]
                end
            end

            for _, k in pairs({"MuzzleVelocity", "BulletSpeed", "Velocity", "Speed"}) do
                if stats[k] ~= nil then
                    stats[k] = Cfg.GunMod.InstantHit and 99999 or orig[k]
                end
            end
            if stats.Gravity ~= nil then
                stats.Gravity = Cfg.GunMod.InstantHit and 0 or orig.Gravity
            end
            if stats.Drop ~= nil then
                stats.Drop = Cfg.GunMod.InstantHit and 0 or orig.Drop
            end
        end
    end
end

pcall(function()
    if ViewmodelControllerMod then
        local vm = require(ViewmodelControllerMod)
        for k, fn in pairs(vm) do
            if type(fn) == "function" and (k:lower():find("bob") or k:lower():find("sway")) then
                local old; old = hookfunction(fn, newcclosure(function(...)
                    if Cfg.GunMod.NoBob then return CFrame.new() end
                    return old(...)
                end))
            end
        end
    end
    if CameraControllerMod then
        local cam = require(CameraControllerMod)
        for k, fn in pairs(cam) do
            if type(fn) == "function" and k:lower():find("recoil") then
                local old; old = hookfunction(fn, newcclosure(function(...)
                    if Cfg.GunMod.NoRecoil then return end
                    return old(...)
                end))
            end
        end
    end
end)

-- // 4. TARGETING & PREDICTION
local LiveFolder = Workspace:WaitForChild("Live")
local CurrentTarget = nil
local TargetPredictedPos = nil

local function GetEquippedWeaponSpeed()
    if Cfg.GunMod.InstantHit then return 99999, 0 end
    local myModel = LiveFolder:FindFirstChild(LocalPlayer.Name)
    local gear = myModel and myModel:FindFirstChild("CombatGear")
    if gear then
        for _, child in ipairs(gear:GetChildren()) do
            local data = OriginalWeaponStats[child.Name] or WeaponData[child.Name]
            if type(data) == "table" then
                local speed = data.MuzzleVelocity or data.BulletSpeed or data.Velocity or 1800
                local grav = data.Gravity or data.Drop or Workspace.Gravity
                return speed, grav
            end
        end
    end
    return 1800, Workspace.Gravity
end

local function IsTeammate(model)
    if not Cfg.Silent.TeamCheck then return false end
    local plr = Players:FindFirstChild(model.Name)
    if plr and LocalPlayer.Team and plr.Team == LocalPlayer.Team then
        return true
    end
    if model:GetAttribute("Team") and model:GetAttribute("Team") == LocalPlayer:GetAttribute("Team") then
        return true
    end
    return false
end

local function GetFovOrigin()
    if Cfg.Silent.FovOrigin == "Mouse" then
        return UserInputService:GetMouseLocation()
    end
    return Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
end

local function PredictPosition(part)
    local pos = part.Position
    if not Cfg.Silent.Prediction then return pos end
    local vel = part.AssemblyLinearVelocity or Vector3.zero
    local dist = (pos - Camera.CFrame.Position).Magnitude
    local speed, grav = GetEquippedWeaponSpeed()
    if speed <= 0 then speed = 1800 end
    local t = dist / speed
    local drop = 0.5 * (grav * 0.25) * (t * t)
    return pos + (vel * t) + Vector3.new(0, drop, 0)
end

local function GetClosestTarget()
    local bestTarget = nil
    local bestPos = nil
    local shortestDist = Cfg.Silent.FovRadius
    local origin = GetFovOrigin()

    for _, model in ipairs(LiveFolder:GetChildren()) do
        if model:IsA("Model") and model.Name ~= LocalPlayer.Name and not IsTeammate(model) then
            local hum = model:FindFirstChildOfClass("Humanoid")
            local part = model:FindFirstChild(Cfg.Silent.TargetPart) or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
            if part and (not hum or hum.Health > 0) then
                local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
                if onScreen then
                    local dist = (Vector2.new(screenPos.X, screenPos.Y) - origin).Magnitude
                    if dist <= shortestDist then
                        shortestDist = dist
                        bestTarget = part
                        bestPos = PredictPosition(part)
                    end
                end
            end
        end
    end
    return bestTarget, bestPos
end

-- // 5. NETWORK SPOOFING & BALLISTICS HOOK (SILENT AIM)
local function RollHitChance()
    return math.random(1, 100) <= Cfg.Silent.HitChance
end

pcall(function()
    if BallisticsMod then
        local bal = require(BallisticsMod)
        for k, fn in pairs(bal) do
            if type(fn) == "function" then
                local old; old = hookfunction(fn, newcclosure(function(...)
                    local args = {...}
                    if Cfg.Silent.Enabled and CurrentTarget and TargetPredictedPos and RollHitChance() then
                        for i, v in ipairs(args) do
                            if typeof(v) == "Vector3" and i > 1 then
                                local origin = typeof(args[i-1]) == "Vector3" and args[i-1] or Camera.CFrame.Position
                                if v.Magnitude <= 1.05 and v.Magnitude >= 0.95 then
                                    args[i] = (TargetPredictedPos - origin).Unit
                                else
                                    args[i] = (TargetPredictedPos - origin).Unit * v.Magnitude
                                end
                            elseif typeof(v) == "CFrame" then
                                args[i] = CFrame.lookAt(v.Position, TargetPredictedPos)
                            end
                        end
                    end
                    return old(unpack(args))
                end))
            end
        end
    end
end)

local oldNamecall; oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
    local method = getnamecallmethod()
    local args = {...}

    if not checkcaller() and Cfg.Silent.Enabled and CurrentTarget and TargetPredictedPos and RollHitChance() then
        if method == "FireServer" or method == "InvokeServer" then
            local name = self.Name:lower()
            if not name:find("anti") and not name:find("ban") and not name:find("ping") then
                for i, v in ipairs(args) do
                    if typeof(v) == "Vector3" then
                        if math.abs(v.Magnitude - 1) < 0.05 then
                            local origPos = (i > 1 and typeof(args[i-1]) == "Vector3") and args[i-1] or Camera.CFrame.Position
                            args[i] = (TargetPredictedPos - origPos).Unit
                        elseif (v - CurrentTarget.Position).Magnitude < 400 then
                            args[i] = TargetPredictedPos
                        end
                    elseif typeof(v) == "CFrame" then
                        args[i] = CFrame.lookAt(v.Position, TargetPredictedPos)
                    elseif type(v) == "table" then
                        for tk, tv in pairs(v) do
                            local kstr = tostring(tk):lower()
                            if kstr:find("hit") or kstr:find("pos") or kstr:find("end") then
                                if typeof(tv) == "Vector3" then v[tk] = TargetPredictedPos end
                            elseif kstr:find("dir") or kstr:find("look") or kstr:find("vel") then
                                if typeof(tv) == "Vector3" then
                                    local mag = tv.Magnitude
                                    v[tk] = (TargetPredictedPos - Camera.CFrame.Position).Unit * (mag > 1.1 and mag or 1)
                                end
                            elseif kstr:find("part") or kstr:find("instance") or kstr:find("target") then
                                if typeof(tv) == "Instance" then v[tk] = CurrentTarget end
                            end
                        end
                    end
                end
                return oldNamecall(self, unpack(args))
            end
        elseif method == "Raycast" and self == Workspace then
            local origin = args[1]
            local dir = args[2]
            if typeof(origin) == "Vector3" and typeof(dir) == "Vector3" then
                args[2] = (TargetPredictedPos - origin).Unit * dir.Magnitude
                return oldNamecall(self, unpack(args))
            end
        end
    end

    return oldNamecall(self, ...)
end))

-- // 6. DRAWING OVERLAYS (FOV, TARGET LINE, ESP)
local FovCircle = Drawing.new("Circle")
FovCircle.Thickness = 1.5
FovCircle.NumSides = 64
FovCircle.Filled = false
FovCircle.Visible = false

local TargetLine = Drawing.new("Line")
TargetLine.Thickness = 1.5
TargetLine.Visible = false

local ESPCache = {}

local function CreateESP(model)
    if ESPCache[model] then return end
    local obj = {
        Box = Drawing.new("Square"),
        Corners = {},
        Lines3D = {},
        Name = Drawing.new("Text"),
        Dist = Drawing.new("Text"),
        Weapon = Drawing.new("Text")
    }
    obj.Box.Thickness = 1.5
    obj.Box.Filled = false

    for i = 1, 8 do
        local line = Drawing.new("Line")
        line.Thickness = 1.5
        obj.Corners[i] = line
    end
    for i = 1, 12 do
        local line = Drawing.new("Line")
        line.Thickness = 1.5
        obj.Lines3D[i] = line
    end

    for _, txt in pairs({obj.Name, obj.Dist, obj.Weapon}) do
        txt.Size = 13
        txt.Center = true
        txt.Outline = true
    end

    ESPCache[model] = obj
end

local function RemoveESP(model)
    local obj = ESPCache[model]
    if not obj then return end
    obj.Box:Remove()
    obj.Name:Remove()
    obj.Dist:Remove()
    obj.Weapon:Remove()
    for _, l in ipairs(obj.Corners) do l:Remove() end
    for _, l in ipairs(obj.Lines3D) do l:Remove() end
    ESPCache[model] = nil
end

local function HideESP(obj)
    obj.Box.Visible = false
    obj.Name.Visible = false
    obj.Dist.Visible = false
    obj.Weapon.Visible = false
    for _, l in ipairs(obj.Corners) do l.Visible = false end
    for _, l in ipairs(obj.Lines3D) do l.Visible = false end
end

local function GetModelWeapon(model)
    local cg = model:FindFirstChild("CombatGear")
    if cg then
        local weps = {}
        for _, item in ipairs(cg:GetChildren()) do
            table.insert(weps, item.Name)
        end
        if #weps > 0 then
            return table.concat(weps, " | ")
        end
    end
    local tool = model:FindFirstChildOfClass("Tool")
    return tool and tool.Name or "Unarmed"
end

local CubeEdges = {
    {1,2}, {2,3}, {3,4}, {4,1},
    {5,6}, {6,7}, {7,8}, {8,5},
    {1,5}, {2,6}, {3,7}, {4,8}
}

RunService.RenderStepped:Connect(function()
    CurrentTarget, TargetPredictedPos = GetClosestTarget()
    local origin = GetFovOrigin()

    FovCircle.Visible = Cfg.Silent.Enabled and Cfg.Silent.DrawFov
    FovCircle.Position = origin
    FovCircle.Radius = Cfg.Silent.FovRadius
    FovCircle.Color = Cfg.Silent.FovColor

    if Cfg.Silent.Enabled and Cfg.Silent.TargetLine and CurrentTarget and TargetPredictedPos then
        local sp, onScreen = Camera:WorldToViewportPoint(TargetPredictedPos)
        if onScreen then
            TargetLine.Visible = true
            TargetLine.From = origin
            TargetLine.To = Vector2.new(sp.X, sp.Y)
            TargetLine.Color = Cfg.Silent.LineColor
        else
            TargetLine.Visible = false
        end
    else
        TargetLine.Visible = false
    end

    for model, _ in pairs(ESPCache) do
        if not model or not model.Parent then
            RemoveESP(model)
        end
    end

    for _, model in ipairs(LiveFolder:GetChildren()) do
        if model:IsA("Model") and model.Name ~= LocalPlayer.Name then
            CreateESP(model)
            local obj = ESPCache[model]
            local hrp = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
            local head = model:FindFirstChild("Head")
            local hum = model:FindFirstChildOfClass("Humanoid")

            if hrp and (not hum or hum.Health > 0) and not IsTeammate(model) then
                local pos, onScreen = Camera:WorldToViewportPoint(hrp.Position)
                if onScreen then
                    local topW = (head and head.Position or hrp.Position) + Vector3.new(0, 1.5, 0)
                    local botW = hrp.Position - Vector3.new(0, 3.0, 0)
                    local top2D = Camera:WorldToViewportPoint(topW)
                    local bot2D = Camera:WorldToViewportPoint(botW)

                    local h = math.abs(bot2D.Y - top2D.Y)
                    local w = h * 0.6
                    local x = pos.X - w / 2
                    local y = top2D.Y

                    obj.Box.Visible = false
                    for _, l in ipairs(obj.Corners) do l.Visible = false end
                    for _, l in ipairs(obj.Lines3D) do l.Visible = false end

                    if Cfg.ESP.BoxEnable then
                        local bCol = Cfg.ESP.BoxColor
                        if Cfg.ESP.BoxType == "Box" then
                            obj.Box.Visible = true
                            obj.Box.Size = Vector2.new(w, h)
                            obj.Box.Position = Vector2.new(x, y)
                            obj.Box.Color = bCol
                        elseif Cfg.ESP.BoxType == "Corner" then
                            local cw, ch = w * 0.25, h * 0.25
                            local pts = {
                                {Vector2.new(x, y), Vector2.new(x + cw, y)},
                                {Vector2.new(x, y), Vector2.new(x, y + ch)},
                                {Vector2.new(x + w, y), Vector2.new(x + w - cw, y)},
                                {Vector2.new(x + w, y), Vector2.new(x + w, y + ch)},
                                {Vector2.new(x, y + h), Vector2.new(x + cw, y + h)},
                                {Vector2.new(x, y + h), Vector2.new(x, y + h - ch)},
                                {Vector2.new(x + w, y + h), Vector2.new(x + w - cw, y + h)},
                                {Vector2.new(x + w, y + h), Vector2.new(x + w, y + h - ch)}
                            }
                            for i = 1, 8 do
                                local l = obj.Corners[i]
                                l.Visible = true
                                l.From = pts[i][1]
                                l.To = pts[i][2]
                                l.Color = bCol
                            end
                        elseif Cfg.ESP.BoxType == "3D" then
                            local cf = hrp.CFrame
                            local sx, sy, sz = 2, 2.8, 1.5
                            local v3d = {
                                cf * Vector3.new(-sx, sy, -sz),
                                cf * Vector3.new(sx, sy, -sz),
                                cf * Vector3.new(sx, sy, sz),
                                cf * Vector3.new(-sx, sy, sz),
                                cf * Vector3.new(-sx, -sy, -sz),
                                cf * Vector3.new(sx, -sy, -sz),
                                cf * Vector3.new(sx, -sy, sz),
                                cf * Vector3.new(-sx, -sy, sz)
                            }
                            local v2d = {}
                            local valid = true
                            for i = 1, 8 do
                                local p, vis = Camera:WorldToViewportPoint(v3d[i])
                                if not vis then valid = false break end
                                v2d[i] = Vector2.new(p.X, p.Y)
                            end
                            if valid then
                                for i, edge in ipairs(CubeEdges) do
                                    local l = obj.Lines3D[i]
                                    l.Visible = true
                                    l.From = v2d[edge[1]]
                                    l.To = v2d[edge[2]]
                                    l.Color = bCol
                                end
                            end
                        end
                    end

                    if Cfg.ESP.NameEnable then
                        obj.Name.Visible = true
                        obj.Name.Text = model.Name
                        obj.Name.Position = Vector2.new(pos.X, y - 16)
                        obj.Name.Color = Cfg.ESP.NameColor
                    else
                        obj.Name.Visible = false
                    end

                    local bottomOffset = y + h + 2
                    if Cfg.ESP.DistEnable then
                        local d = math.floor((hrp.Position - Camera.CFrame.Position).Magnitude)
                        obj.Dist.Visible = true
                        obj.Dist.Text = tostring(d) .. "m"
                        obj.Dist.Position = Vector2.new(pos.X, bottomOffset)
                        obj.Dist.Color = Cfg.ESP.DistColor
                        bottomOffset = bottomOffset + 14
                    else
                        obj.Dist.Visible = false
                    end

                    if Cfg.ESP.WeaponEnable then
                        obj.Weapon.Visible = true
                        obj.Weapon.Text = GetModelWeapon(model)
                        obj.Weapon.Position = Vector2.new(pos.X, bottomOffset)
                        obj.Weapon.Color = Cfg.ESP.WeaponColor
                    else
                        obj.Weapon.Visible = false
                    end
                else
                    HideESP(obj)
                end
            else
                HideESP(obj)
            end
        end
    end
end)

-- // 7. OBSIDIAN UI INITIALIZATION (deividcomsono/Obsidian)
local repo = "https://raw.githubusercontent.com/deividcomsono/Obsidian/main/"
local Library = loadstring(game:HttpGet(repo .. "Library.lua"))()
local ThemeManager = loadstring(game:HttpGet(repo .. "addons/ThemeManager.lua"))()
local SaveManager = loadstring(game:HttpGet(repo .. "addons/SaveManager.lua"))()

local Window = Library:CreateWindow({
    Title = "Skider.Hub",
    Footer = "Kobalt | v1.0",
    NotifySide = "Right",
    ShowCustomCursor = true,
})

local Tabs = {
    Combat = Window:AddTab("Combat", "crosshair"),
    Visual = Window:AddTab("Visual", "eye"),
    Settings = Window:AddTab("UI Settings", "settings"),
}

-- Combat Tab: Silent Aim & Gun Mod
local SilentBox = Tabs.Combat:AddLeftGroupbox("Silent Aim")
local GunModBox = Tabs.Combat:AddRightGroupbox("Gun Mod")

SilentBox:AddToggle("SilentAimEnable", {
    Text = "Silent Aim Enable",
    Default = false,
    Callback = function(v) Cfg.Silent.Enabled = v end
})

SilentBox:AddToggle("SilentPrediction", {
    Text = "Prediction (All Gun)",
    Default = true,
    Callback = function(v) Cfg.Silent.Prediction = v end
})

SilentBox:AddDropdown("SilentTargetPart", {
    Values = {"Head", "Torso", "HumanoidRootPart"},
    Default = 1,
    Multi = false,
    Text = "Target Part",
    Callback = function(v) Cfg.Silent.TargetPart = v end
})

SilentBox:AddSlider("SilentHitChance", {
    Text = "Hit Chance",
    Default = 100,
    Min = 1,
    Max = 100,
    Rounding = 0,
    Suffix = "%",
    Callback = function(v) Cfg.Silent.HitChance = v end
})

SilentBox:AddToggle("SilentTeamCheck", {
    Text = "Team Check",
    Default = true,
    Callback = function(v) Cfg.Silent.TeamCheck = v end
})

SilentBox:AddDivider()

SilentBox:AddToggle("DrawSilentFov", {
    Text = "Draw Silent FOV",
    Default = false,
    Callback = function(v) Cfg.Silent.DrawFov = v end
}):AddColorPicker("FovColorPicker", {
    Default = Color3.fromRGB(255, 255, 255),
    Title = "FOV Color",
    Callback = function(v) Cfg.Silent.FovColor = v end
})

SilentBox:AddSlider("SilentFovRadius", {
    Text = "FOV Radius",
    Default = 150,
    Min = 10,
    Max = 600,
    Rounding = 0,
    Suffix = "px",
    Callback = function(v) Cfg.Silent.FovRadius = v end
})

SilentBox:AddDropdown("SilentFovOrigin", {
    Values = {"Center", "Mouse"},
    Default = 1,
    Multi = false,
    Text = "FOV Origin",
    Callback = function(v) Cfg.Silent.FovOrigin = v end
})

SilentBox:AddToggle("SilentTargetLine", {
    Text = "Target Line",
    Default = false,
    Callback = function(v) Cfg.Silent.TargetLine = v end
}):AddColorPicker("LineColorPicker", {
    Default = Color3.fromRGB(255, 0, 50),
    Title = "Line Color",
    Callback = function(v) Cfg.Silent.LineColor = v end
})

GunModBox:AddToggle("GunNoSpread", {
    Text = "No Spread",
    Default = false,
    Callback = function(v) Cfg.GunMod.NoSpread = v ApplyGunMods() end
})

GunModBox:AddToggle("GunNoRecoil", {
    Text = "No Recoil",
    Default = false,
    Callback = function(v) Cfg.GunMod.NoRecoil = v ApplyGunMods() end
})

GunModBox:AddToggle("GunNoBob", {
    Text = "No Weapon Bob",
    Default = false,
    Callback = function(v) Cfg.GunMod.NoBob = v end
})

GunModBox:AddToggle("GunInstantHit", {
    Text = "Instant Hit",
    Default = false,
    Callback = function(v) Cfg.GunMod.InstantHit = v ApplyGunMods() end
})

-- Visual Tab: Boxes & Text ESP
local BoxGroup = Tabs.Visual:AddLeftGroupbox("Boxes")
local EspGroup = Tabs.Visual:AddRightGroupbox("Player Info ESP")

BoxGroup:AddToggle("BoxEnable", {
    Text = "Box Enable",
    Default = false,
    Callback = function(v) Cfg.ESP.BoxEnable = v end
}):AddColorPicker("BoxColorPicker", {
    Default = Color3.fromRGB(0, 255, 140),
    Title = "Box Color",
    Callback = function(v) Cfg.ESP.BoxColor = v end
})

BoxGroup:AddDropdown("BoxType", {
    Values = {"Corner", "Box", "3D"},
    Default = 1,
    Multi = false,
    Text = "Box Type",
    Callback = function(v) Cfg.ESP.BoxType = v end
})

EspGroup:AddToggle("NameEnable", {
    Text = "Name Enable",
    Default = false,
    Callback = function(v) Cfg.ESP.NameEnable = v end
}):AddColorPicker("NameColorPicker", {
    Default = Color3.fromRGB(255, 255, 255),
    Title = "Name Color",
    Callback = function(v) Cfg.ESP.NameColor = v end
})

EspGroup:AddToggle("DistEnable", {
    Text = "Distance Enable",
    Default = false,
    Callback = function(v) Cfg.ESP.DistEnable = v end
}):AddColorPicker("DistColorPicker", {
    Default = Color3.fromRGB(200, 200, 200),
    Title = "Distance Color",
    Callback = function(v) Cfg.ESP.DistColor = v end
})

EspGroup:AddToggle("WeaponEnable", {
    Text = "Weapon Enable",
    Default = false,
    Callback = function(v) Cfg.ESP.WeaponEnable = v end
}):AddColorPicker("WeaponColorPicker", {
    Default = Color3.fromRGB(255, 180, 0),
    Title = "Weapon Color",
    Callback = function(v) Cfg.ESP.WeaponColor = v end
})

-- UI Settings
local MenuGroup = Tabs.Settings:AddLeftGroupbox("Menu")
MenuGroup:AddButton("Unload", function() Library:Unload() end)
MenuGroup:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
Library.ToggleKeybind = Library.Options.MenuKeybind

ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({"MenuKeybind"})
ThemeManager:SetFolder("SkiderHub")
SaveManager:SetFolder("SkiderHub/Kobalt")
SaveManager:BuildConfigSection(Tabs.Settings)
ThemeManager:ApplyToTab(Tabs.Settings)
