--[[ src/store.lua
 Сохранение и загрузка настроек в atlasai_pepper.cfg (writefile/readfile).
]]

local function saveConfig()
    local lines = {}
    for k, v in pairs(config) do
        lines[#lines + 1] = tostring(k) .. "=" .. tostring(v)
    end
    table.sort(lines)
    local ok, err = pcall(function()
        writefile(CONFIG_FILE, table.concat(lines, "\n"))
    end)
    if ok then
        print("[CFG] Config saved to " .. CONFIG_FILE)
    else
        warn("[CFG] save failed: " .. tostring(err))
    end
end

local function loadConfig()
    local ok, content = pcall(function() return readfile(CONFIG_FILE) end)
    if not ok or not content or content == "" then return end
    for line in content:gmatch("[^\r\n]+") do
        local k, v = line:match("^([%w_]+)=(.*)$")
        if k and config[k] ~= nil then
            if type(config[k]) == "boolean" then
                config[k] = (v == "true")
            elseif type(config[k]) == "number" then
                config[k] = tonumber(v) or config[k]
            else
                config[k] = v
            end
        end
    end
    local okPattern = false
    for _, p in ipairs(PATTERNS) do if p == config.pattern then okPattern = true end end
    if not okPattern then config.pattern = "Adaptive" end
    local okConvert = false
    for _, v in ipairs(CONVERT_VALUES) do if v == config.convertAt then okConvert = true end end
    if not okConvert then config.convertAt = 100 end
    print("[CFG] Config loaded from " .. CONFIG_FILE)
end
