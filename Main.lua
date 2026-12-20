-- Mm2Scripts/Main.lua
-- Универсальный загрузчик всех .lua файлов из репозитория

local HttpService = game:GetService("HttpService")

local REPO = "mtelefon920-arch/Mm2Scripts"
local BRANCH = "main"
local RAW_BASE = "https://raw.githubusercontent.com/" .. REPO .. "/refs/heads/" .. BRANCH .. "/"
local TREE_API = "https://api.github.com/repos/" .. REPO .. "/git/trees/" .. BRANCH .. "?recursive=1"

-- Если GitHub API недоступен (лимит запросов), загрузим хотя бы это:
local FALLBACK = {
    "Injector/RoleVision.lua",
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

                    -- Не грузим сам Main.lua повторно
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

    -- Сортировка: сначала ядро (RoleVision), потом остальные по алфавиту
    table.sort(files, function(a, b)
        local aCore = string.find(string.lower(a), "rolevision", 1, true) ~= nil
        local bCore = string.find(string.lower(b), "rolevision", 1, true) ~= nil

        if aCore ~= bCore then
            return aCore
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