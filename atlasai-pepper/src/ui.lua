--[[ src/ui.lua
 GUI в стиле Atlas: кнопки-тумблеры, паттерн, статус.
 В конце — старт: загрузка конфига, поиск поля, загрузка маршрута.
]]

local gui = Instance.new("ScreenGui")
gui.Name = "AtlasAIPepper"
gui.ResetOnSpawn = false
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local main = Instance.new("Frame")
main.Size = UDim2.new(0, 330, 0, 640)
main.Position = UDim2.new(0, 20, 0, 40)
main.BackgroundColor3 = Color3.fromRGB(14, 14, 16)
main.BorderSizePixel = 0
main.Active = true
main.Draggable = true
main.Parent = gui
local mc = Instance.new("UICorner")
mc.CornerRadius = UDim.new(0, 8)
mc.Parent = main
local ms = Instance.new("UIStroke")
ms.Color = Color3.fromRGB(72, 140, 96)
ms.Thickness = 1
ms.Parent = main

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundColor3 = Color3.fromRGB(20, 42, 28)
title.BorderSizePixel = 0
title.Text = "  AtlasAI Pepper v" .. VERSION .. " — Legit Walk"
title.TextColor3 = Color3.fromRGB(220, 255, 225)
title.TextSize = 11
title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = main
local tc = Instance.new("UICorner")
tc.CornerRadius = UDim.new(0, 8)
tc.Parent = title

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 24)
status.Position = UDim2.new(0, 10, 0, 36)
status.BackgroundColor3 = Color3.fromRGB(22, 22, 24)
status.BorderSizePixel = 0
status.Text = "State: idle | Bag: 0%"
status.TextColor3 = Color3.fromRGB(170, 215, 180)
status.TextSize = 10
status.Font = Enum.Font.Gotham
status.Parent = main
local sc = Instance.new("UICorner")
sc.CornerRadius = UDim.new(0, 4)
sc.Parent = status

local info = Instance.new("TextLabel")
info.Size = UDim2.new(1, -20, 0, 18)
info.Position = UDim2.new(0, 10, 0, 62)
info.BackgroundTransparency = 1
info.Text = "Field: ? | Flowers: 0 | Tokens: 0 | Converts: 0 | Route: 0"
info.TextColor3 = Color3.fromRGB(140, 185, 150)
info.TextSize = 9
info.Font = Enum.Font.Gotham
info.Parent = main

local function makeBtn(text, y, color, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -20, 0, 30)
    b.Position = UDim2.new(0, 10, 0, y)
    b.BackgroundColor3 = color
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = Color3.fromRGB(220, 255, 225)
    b.TextSize = 11
    b.Font = Enum.Font.GothamBold
    b.Parent = main
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = b
    b.MouseButton1Click:Connect(function()
        local ok, err = pcall(callback)
        if not ok then warn("[UI] button error: " .. tostring(err)) end
    end)
    return b
end

local function toggleText(label, value)
    return label .. ": " .. (value and "ON" or "OFF")
end

local startBtn
startBtn = makeBtn("START FARM", 86, Color3.fromRGB(34, 70, 40), function()
    if not running then
        running = true
        startBtn.Text = "STOP FARM"
        startBtn.BackgroundColor3 = Color3.fromRGB(82, 36, 36)
        state = "starting"
        hivePos = getHivePos()
        sprinklersPlaced = false
        blacklist = {}
        tokenCollected = 0
        convertCount = 0
        patternIndex = 1
        cachedToken = nil
        if not fieldCenter then refreshField() end
        buildPattern()
        print(string.format("[FARM] START FARM. fieldCenter=%s speed=%.0f",
            tostring(fieldCenter), getHum() and (getHum().WalkSpeed or 0) or 0))
        task.spawn(farmLoop)
    else
        running = false
        startBtn.Text = "START FARM"
        startBtn.BackgroundColor3 = Color3.fromRGB(34, 70, 40)
        state = "idle"
        stopMove()
        print("[FARM] STOP FARM pressed")
    end
end)

local patternBtn
patternBtn = makeBtn("", 122, Color3.fromRGB(34, 48, 62), function()
    local idx = 1
    for i, p in ipairs(PATTERNS) do if p == config.pattern then idx = i end end
    config.pattern = PATTERNS[idx % #PATTERNS + 1]
    buildPattern()
    patternBtn.Text = "Pattern: " .. config.pattern
end)

local sprinklerBtn, convertBtn, convertAtBtn, tokensBtn, firesBtn, faceBtn, routeBtn, jumpBtn

local function refreshToggles()
    sprinklerBtn.Text = toggleText("Auto Sprinkler", config.sprinkler)
    convertBtn.Text = toggleText("Auto Convert", config.convert)
    convertAtBtn.Text = "Convert at: " .. tostring(config.convertAt) .. "%"
    tokensBtn.Text = toggleText("Collect Tokens (Inferno first)", config.tokens)
    firesBtn.Text = toggleText("Collect Fires/Inferno", config.fires)
    faceBtn.Text = toggleText("Face Field Center", config.faceCenter)
    routeBtn.Text = toggleText("Travel via Route", config.routeTravel)
    jumpBtn.Text = toggleText("Jump Assist (ledges, keep OFF)", config.jumpAssist)
end

sprinklerBtn = makeBtn("", 156, Color3.fromRGB(30, 42, 34), function()
    config.sprinkler = not config.sprinkler; refreshToggles(); saveConfig()
end)
convertBtn = makeBtn("", 190, Color3.fromRGB(30, 42, 34), function()
    config.convert = not config.convert; refreshToggles(); saveConfig()
end)
convertAtBtn = makeBtn("", 224, Color3.fromRGB(34, 48, 62), function()
    local idx = 1
    for i, v in ipairs(CONVERT_VALUES) do if v == config.convertAt then idx = i end end
    config.convertAt = CONVERT_VALUES[idx % #CONVERT_VALUES + 1]
    refreshToggles(); saveConfig()
end)
tokensBtn = makeBtn("", 258, Color3.fromRGB(30, 42, 34), function()
    config.tokens = not config.tokens; refreshToggles(); saveConfig()
end)
firesBtn = makeBtn("", 292, Color3.fromRGB(30, 42, 34), function()
    config.fires = not config.fires; refreshToggles(); saveConfig()
end)
faceBtn = makeBtn("", 326, Color3.fromRGB(30, 42, 34), function()
    config.faceCenter = not config.faceCenter; refreshToggles(); saveConfig()
end)
routeBtn = makeBtn("", 360, Color3.fromRGB(30, 42, 34), function()
    config.routeTravel = not config.routeTravel; refreshToggles(); saveConfig()
end)
jumpBtn = makeBtn("", 394, Color3.fromRGB(30, 42, 34), function()
    config.jumpAssist = not config.jumpAssist; refreshToggles(); saveConfig()
end)

makeBtn("Reload Field + Route", 428, Color3.fromRGB(40, 58, 80), function()
    refreshField()
    loadRoute()
end)

makeBtn("Save Config", 462, Color3.fromRGB(40, 58, 80), function()
    saveConfig()
end)

local help = Instance.new("TextLabel")
help.Size = UDim2.new(1, -20, 0, 130)
help.Position = UDim2.new(0, 10, 0, 498)
help.BackgroundTransparency = 1
help.Text = "Atlas-style single field macro (Pepper Patch).\n• Walks with Humanoid:MoveTo, reads workspace.FlowerZones + workspace.Flowers.\n• Adaptive = nearest flower in Pepper Patch bounds; if none — pattern.\n• Travel to field/hive by pepper_route.txt with jump flags.\n• F9 logs: [FARM] [ROUTE] [FIELD] [CFG]."
help.TextColor3 = Color3.fromRGB(115, 155, 125)
help.TextSize = 9
help.Font = Enum.Font.Gotham
help.TextWrapped = true
help.TextXAlignment = Enum.TextXAlignment.Left
help.TextYAlignment = Enum.TextYAlignment.Top
help.Parent = main

loadConfig()
refreshToggles()
patternBtn.Text = "Pattern: " .. config.pattern

task.spawn(function()
    while gui.Parent do
        task.wait(0.2)
        status.Text = string.format("State: %s | Bag: %.0f%%", state, getBag() * 100)
        info.Text = string.format("Field: %s | Flowers: %d | Tokens: %d | Converts: %d | Route: %d",
            fieldCenter and "found" or "nil", #flowers, tokenCollected, convertCount, #routePoints)
    end
end)

refreshField()
loadRoute()
print("[AtlasAI] v" .. VERSION .. " loaded. Single field: " .. FIELD_NAME .. ".")
