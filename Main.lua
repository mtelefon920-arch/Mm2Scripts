-- Mm2Scripts/Main.lua
-- Универсальный загрузчик всех .lua файлов из репозитория

local HttpService = game:GetService("HttpService")

local REPO = "mtelefon920-arch/Mm2Scripts"
local BRANCH = "main"
local RAW_BASE = "https://raw.githubusercontent.com/" .. REPO .. "/refs/heads/" .. BRANCH .. "/"
local TREE_API = "https://api.github.com/repos/" .. REPO .. "/git/trees/" .. BRANCH .. "?recursive=1"

-- Запасной список, если GitHub API недоступен
local FALLBACK = {
    "Injector/RoleVision.lua",
    "Injector/Speed.lua",
    "Injector/Jump.lua",
    "Injector/Panel.lua"
}

local function collectFiles()
    local files = {}

    local ok, body = pcall(function()
        return game:HttpGet(TREE_API .. "&t=" .. os.time())
    end)

    if ok and type(body) == "string" and #body > 0 then
        local decodedOk, data = pcall(function()
            return HttpService:JSONDecode(body)
        end)

        if decodedOk and type(data) == "table" and type(data.tree) == "table" then
            for _, item in ipairs(data.tree) do
                if type(item) == "table"
                    and item.type == "blob"
                    and type(item.path) == "string"
                    and item.path:match("%.lua$") then

                    local path = item.path
                    if string.lower(path) ~= "main.lua" then
                        table.insert(files, path)
                    end
                end
            end
        end
    end

    if #files == 0 then
        for _, path in ipairs(FALLBACK) do
            table.insert(files, path)
        end
    end

    -- Порядок: RoleVision -> остальные (Speed и т.д.) -> Panel в самом конце
    table.sort(files, function(a, b)
        local function priority(path)
            local lower = string.lower(path)
            if lower:find("panel", 1, true) then
                return 3
            end
            if lower:find("rolevision", 1, true) then
                return 1
            end
            if lower:find("speed", 1, true) then
                return 2
            end
            return 2
        end

        local pa, pb = priority(a), priority(b)
        if pa ~= pb then
            return pa < pb
        end
        return a < b
    end)

    return files
end

local function loadAll()
    local files = collectFiles()

    for _, path in ipairs(files) do
        local url = RAW_BASE .. path .. "?t=" .. os.time()

        local ok, err = pcall(function()
            loadstring(game:HttpGet(url))()
        end)

        if ok then
            print("[Main] Загружен: " .. path)
        else
            warn("[Main] Ошибка загрузки " .. path .. ": " .. tostring(err))
        end
    end
end

task.spawn(loadAll)