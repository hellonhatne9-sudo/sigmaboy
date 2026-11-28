--[[
    Universal Game & Explorer Folder Saver
    Hoạt động trên mọi game Roblox (Hỗ trợ mọi Executor có File System API)
    Tự động tạo folder theo tên Game trong thư mục workspace của Executor
]]

local MarketplaceService = game:GetService("MarketplaceService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

-- ==========================================
-- CẤU HÌNH (CONFIG)
-- ==========================================
local Config = {
    SaveRBXL = true,              -- Lưu file .rbxl mở bằng Roblox Studio (qua saveinstance)
    DumpExplorerTree = true,      -- Tạo cây thư mục Explorer thật và trích xuất toàn bộ Script (.lua)
    DecompileScripts = true,      -- Dùng decompile() nếu Executor hỗ trợ, nếu không sẽ lấy bytecode/source
    SaveProperties = true,        -- Xuất file _Hierarchy.json lưu cấu trúc thuộc tính của từng Folder
    TargetServices = {            -- Các mục trong Explorer cần trích xuất
        "Workspace",
        "ReplicatedStorage",
        "ReplicatedFirst",
        "StarterGui",
        "StarterPack",
        "StarterPlayer",
        "Lighting"
    },
    SaveOptions = {
        mode = "optimized",       -- "full", "optimized", "scripts"
        noscripts = false,
        isolatestarerplayer = true,
        timeout = 15
    }
}

-- ==========================================
-- 1. KIỂM TRA API CỦA EXECUTOR
-- ==========================================
local makefolder = makefolder or make_folder
local isfolder = isfolder or is_folder
local writefile = writefile or write_file
local isfile = isfile or is_file
local decompile = decompile or decompile_script
local getscriptbytecode = getscriptbytecode or dumpstring

if not (makefolder and isfolder and writefile) then
    warn("[Dumper] Executor của bạn không hỗ trợ File System API (makefolder/writefile)!")
    return
end

-- ==========================================
-- 2. LẤY TÊN GAME & LÀM SẠCH TÊN FOLDER
-- ==========================================
local function sanitizeFileName(name)
    -- Loại bỏ các ký tự cấm khi đặt tên folder trên Windows/macOS/Android
    local clean = tostring(name):gsub('[\\/:*?"<>|%c]', "_")
    clean = clean:gsub("%s+", " "):gsub("^%s*(.-)%s*$", "%1")
    clean = clean:gsub("%.+$", "") -- Xóa dấu chấm ở cuối tránh lỗi Windows
    if clean == "" then
        clean = "UnknownGame"
    end
    return clean:sub(1, 50) -- Giới hạn độ dài tránh lỗi MAX_PATH
end

local function getGameFolderName()
    local success, info = pcall(function()
        return MarketplaceService:GetProductInfo(game.PlaceId)
    end)
    
    local rawName = (success and info and info.Name) or game.Name or "Place"
    local cleanName = sanitizeFileName(rawName)
    return string.format("%s_%d", cleanName, game.PlaceId)
end

local function ensureFolder(path)
    if not isfolder(path) then
        pcall(makefolder, path)
    end
end

-- Tạo thư mục gốc của Game trong workspace của Executor
local RootFolderName = getGameFolderName()
ensureFolder(RootFolderName)
print("[Dumper] Đã khởi tạo thư mục lưu trữ: workspace/" .. RootFolderName)

-- ==========================================
-- 3. CHẾ ĐỘ 1: LƯU FILE MAP (.RBXL) VÀO FOLDER GAME
-- ==========================================
local function runSaveInstance()
    local rbxlFilePath = RootFolderName .. "/" .. RootFolderName .. ".rbxl"
    
    -- Nếu Executor chưa có sẵn saveinstance, tự động nạp UniversalSynSaveInstance (USSI)
    local syssave = saveinstance or save_instance
    if not syssave then
        print("[Dumper] Executor không có sẵn saveinstance, đang tải UniversalSynSaveInstance...")
        local ok, ussi = pcall(function()
            local Params = {
                RepoURL = "https://raw.githubusercontent.com/luau/SynSaveInstance/main/",
                SSI = "saveinstance",
            }
            local synsaveinstance = loadstring(game:HttpGet(Params.RepoURL .. Params.SSI .. ".luau", true), Params.SSI)()
            return synsaveinstance
        end)
        if ok and type(ussi) == "function" then
            syssave = ussi
        end
    end

    if syssave then
        print("[Dumper] Đang tiến hành lưu file .rbxl vào: " .. rbxlFilePath)
        local options = {
            FilePath = rbxlFilePath,
            filePath = rbxlFilePath,
             Decompile = not Config.SaveOptions.noscripts,
            noscripts = Config.SaveOptions.noscripts,
            mode = Config.SaveOptions.mode,
            timeout = Config.SaveOptions.timeout
        }
        
        task.spawn(function()
            -- Hỗ trợ cả chuẩn truyền tham số của Synapse/Wave và chuẩn UniversalSynSaveInstance
            local success, err = pcall(function()
                syssave(game, rbxlFilePath, options)
            end)
            if not success then
                pcall(function()
                    syssave(options)
                end)
            end
            print("[Dumper] Hoàn tất lệnh saveinstance tại: workspace/" .. rbxlFilePath)
        end)
    else
        warn("[Dumper] Không thể khởi chạy saveinstance, chuyển sang trích xuất trực tiếp Explorer.")
    end
end

-- ==========================================
-- 4. CHẾ ĐỘ 2: BUNG CÂY THƯ MỤC EXPLORER & SCRIPT
-- ==========================================
local function extractScriptContent(scriptInstance)
    -- Thử đọc trực tiếp thuộc tính Source (nếu có quyền)
    local okSource, src = pcall(function()
        return scriptInstance.Source
    end)
    if okSource and type(src) == "string" and #src > 0 then
        return src
    end

    -- Thử dùng hàm decompile() của Executor
    if Config.DecompileScripts and decompile then
        local okDec, dec = pcall(decompile, scriptInstance)
        if okDec and type(dec) == "string" and #dec > 0 then
            return "-- Decompiled by Executor\n-- Path: " .. scriptInstance:GetFullName() .. "\n\n" .. dec
        end
    end

    -- Fallback: Lưu thông tin Bytecode hoặc đường dẫn nếu là Server Script hoặc không có Decompiler
    if getscriptbytecode then
        local okByte, bytecode = pcall(getscriptbytecode, scriptInstance)
        if okByte and type(bytecode) == "string" and #bytecode > 0 then
            return string.format(
                "-- [[ Không có trình Decompile hoặc bị mã hóa, đã trích xuất thông tin Bytecode (%d bytes) ]]\n-- Path: %s\n-- ClassName: %s\n",
                #bytecode,
                scriptInstance:GetFullName(),
                scriptInstance.ClassName
            )
        end
    end

    return string.format(
        "-- [[ Script không thể Decompile trên Client (ví dụ: Server Script) ]]\n-- Path: %s\n-- ClassName: %s\n",
        scriptInstance:GetFullName(),
        scriptInstance.ClassName
    )
end

local function dumpInstanceRecursive(inst, currentDirPath, hierarchyList, depth)
    if depth > 12 then return end -- Ngăn chặn đệ quy quá sâu gây tràn đường dẫn OS

    local children = {}
    pcall(function()
        children = inst:GetChildren()
    end)

    local nameCounts = {}

    for _, child in ipairs(children) do
        local rawChildName = sanitizeFileName(child.Name)
        nameCounts[rawChildName] = (nameCounts[rawChildName] or 0) + 1
        local uniqueName = nameCounts[rawChildName] > 1 
            and (rawChildName .. "_" .. tostring(nameCounts[rawChildName])) 
            or rawChildName

        -- Lưu thông tin vào bảng Hierarchy
        if Config.SaveProperties then
            table.insert(hierarchyList, {
                Name = child.Name,
                ClassName = child.ClassName,
                FullPath = child:GetFullName()
            })
        end

        -- Nếu là Script (LocalScript, ModuleScript, Script) -> Xuất ra file .lua
        if child:IsA("LuaSourceContainer") then
            ensureFolder(currentDirPath)
            local ext = "." .. child.ClassName .. ".lua"
            local filePath = currentDirPath .. "/" .. uniqueName .. ext
            local content = extractScriptContent(child)
            pcall(writefile, filePath, content)
        end

        -- Nếu là Folder, Model, hoặc có chứa các đối tượng con bên trong -> Tạo folder tương ứng
        local subChildren = {}
        pcall(function()
            subChildren = child:GetChildren()
        end)

        if #subChildren > 0 and (child:IsA("Folder") or child:IsA("Model") or child:IsA("Configuration") or child:IsA("StarterPlayerScripts") or child:IsA("StarterCharacterScripts") or child:IsA("ScreenGui") or child:IsA("Tool")) then
            local nextDirPath = currentDirPath .. "/" .. uniqueName
            ensureFolder(nextDirPath)
            dumpInstanceRecursive(child, nextDirPath, hierarchyList, depth + 1)
        elseif #subChildren > 0 then
            -- Quét tiếp các Script nằm ẩn bên trong Part/MeshPart mà không cần tạo quá nhiều folder rác
            dumpInstanceRecursive(child, currentDirPath, hierarchyList, depth + 1)
        end
    end
end

local function runExplorerDump()
    local explorerRoot = RootFolderName .. "/Explorer"
    ensureFolder(explorerRoot)

    local fullHierarchy = {
        GameName = RootFolderName,
        PlaceId = game.PlaceId,
        JobId = game.JobId,
        Timestamp = os.date("%Y-%m-%d %H:%M:%S"),
        Services = {}
    }

    for _, serviceName in ipairs(Config.TargetServices) do
        local ok, service = pcall(function()
            return game:GetService(serviceName)
        end)

        if ok and service then
            print("[Dumper] Đang quét nhánh Explorer: " .. serviceName)
            local serviceFolder = explorerRoot .. "/" .. sanitizeFileName(serviceName)
            ensureFolder(serviceFolder)

            local serviceHierarchy = {}
            dumpInstanceRecursive(service, serviceFolder, serviceHierarchy, 1)
            fullHierarchy.Services[serviceName] = serviceHierarchy
            task.wait() -- Giữ FPS ổn định, tránh crash client khi map lớn
        end
    end

    if Config.SaveProperties then
        local okJson, jsonString = pcall(function()
            return HttpService:JSONEncode(fullHierarchy)
        end)
        if okJson then
            pcall(writefile, RootFolderName .. "/_Explorer_Hierarchy.json", jsonString)
        end
    end

    print("[Dumper] Đã xuất xong toàn bộ cây Explorer vào: workspace/" .. explorerRoot)
end

-- ==========================================
-- 5. HÀM LƯU RIÊNG MỘT FOLDER BẤT KỲ TRONG EXPLORER
-- ==========================================
getgenv().SaveSpecificFolder = function(targetInstance)
    if typeof(targetInstance) ~= "Instance" then
        warn("[Dumper] Đối tượng truyền vào không phải là một Instance hợp lệ!")
        return
    end
    local customDir = RootFolderName .. "/Custom_" .. sanitizeFileName(targetInstance.Name)
    ensureFolder(customDir)
    
    local logTable = {}
    dumpInstanceRecursive(targetInstance, customDir, logTable, 1)
    
    if saveinstance then
        local rbxmPath = customDir .. "/" .. sanitizeFileName(targetInstance.Name) .. ".rbxm"
        pcall(function()
            saveinstance(targetInstance, rbxmPath)
        end)
    end
    print("[Dumper] Đã lưu riêng folder [" .. targetInstance:GetFullName() .. "] tại: workspace/" .. customDir)
end

-- ==========================================
-- KHỞI CHẠY (MAIN EXECUTION)
-- ==========================================
task.spawn(function()
    if Config.SaveRBXL then
        runSaveInstance()
    end
    if Config.DumpExplorerTree then
        runExplorerDump()
    end
end)
