--[[
 AtlasAI Pepper — loader (script.lua)
 Как у Atlas: одна строка loadstring + HttpGet.

 Использование в Xeno после загрузки репозитория на GitHub:
   loadstring(game:HttpGet("https://raw.githubusercontent.com/kuudasov22-cpu/atlasai-pepper/main/atlasai-pepper/script.lua"))()

 Если файл atlasai.lua уже лежит в workspace Xeno (локальный тест),
 загрузчик возьмёт его без интернета.
]]

local REPO_URL = "https://raw.githubusercontent.com/kuudasov22-cpu/atlasai-pepper/main/atlasai-pepper/"
local LOCAL_FILES = { "atlasai.lua", "AtlasAI/dist/atlasai.lua" }

local src = nil
if isfile then
    for _, f in ipairs(LOCAL_FILES) do
        local ok, content = pcall(readfile, f)
        if ok and content and #content > 0 then
            src = content
            print("[AtlasAI] loaded local file: " .. f)
            break
        end
    end
end

if not src then
    src = game:HttpGet(REPO_URL .. "dist/atlasai.lua")
end

local fn, err = loadstring(src)
if not fn then
    error("[AtlasAI] compile error: " .. tostring(err))
end
fn()
