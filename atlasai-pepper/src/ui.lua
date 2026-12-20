--[[ src/ui.lua
 GUI AtlasAI Pepper: тёмная карточка, акцент-зелёный, прогресс сумки,
 переключатели-свитчи, сворачивание окна.
 В конце — старт: загрузка конфига, поиск поля, загрузка маршрута.
]]

local TweenService = game:GetService("TweenService")

local ACCENT = Color3.fromRGB(46, 230, 107)
local ACCENT_DIM = Color3.fromRGB(22, 105, 52)
local BG = Color3.fromRGB(11, 13, 17)
local CARD = Color3.fromRGB(20, 24, 30)
local CARD_HOVER = Color3.fromRGB(28, 34, 42)
local CARD2 = Color3.fromRGB(30, 42, 36)
local TEXT = Color3.fromRGB(236, 245, 239)
local MUTED = Color3.fromRGB(128, 143, 134)
local DANGER = Color3.fromRGB(235, 72, 72)
local DANGER_DIM = Color3.fromRGB(110, 36, 36)
local TRACK_OFF = Color3.fromRGB(46, 54, 64)
local WIDTH = 344
local HEADER_H = 58

local function corner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = parent
    return c
end

local function stroke(parent, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or Color3.fromRGB(50, 62, 54)
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = parent
    return s
end

local function tween(obj, time, props)
    pcall(function()
        TweenService:Create(obj, TweenInfo.new(time or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
    end)
end

local pg = LocalPlayer:WaitForChild("PlayerGui")
local oldGui = pg:FindFirstChild("AtlasAIPepper")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "AtlasAIPepper"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = pg

local main = Instance.new("Frame")
main.Size = UDim2.new(0, WIDTH, 0, HEADER_H)
main.Position = UDim2.new(0, 20, 0, 36)
main.BackgroundColor3 = BG
main.BorderSizePixel = 0
main.Parent = gui
corner(main, 14)
stroke(main, Color3.fromRGB(40, 120, 66), 1)

-- ============ ЗАГОЛОВОК ============
local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, HEADER_H)
header.BackgroundColor3 = Color3.fromRGB(15, 34, 22)
header.BorderSizePixel = 0
header.Parent = main
corner(header, 14)
local headerGrad = Instance.new("UIGradient")
headerGrad.Color = ColorSequence.new(Color3.fromRGB(22, 74, 42), Color3.fromRGB(12, 20, 16))
headerGrad.Rotation = 25
headerGrad.Parent = header

local logoDot = Instance.new("Frame")
logoDot.Size = UDim2.new(0, 10, 0, 10)
logoDot.Position = UDim2.new(0, 14, 0, 24)
logoDot.BackgroundColor3 = ACCENT
logoDot.BorderSizePixel = 0
logoDot.Parent = header
corner(logoDot, 5)
stroke(logoDot, ACCENT, 1, 0.4)

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Size = UDim2.new(1, -102, 0, 22)
title.Position = UDim2.new(0, 32, 0, 9)
title.Text = "AtlasAI Pepper"
title.TextColor3 = TEXT
title.TextSize = 16
title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header

local subtitle = Instance.new("TextLabel")
subtitle.BackgroundTransparency = 1
subtitle.Size = UDim2.new(1, -102, 0, 14)
subtitle.Position = UDim2.new(0, 32, 0, 31)
subtitle.Text = "Pepper Patch  •  Legit Walk  •  v" .. VERSION
subtitle.TextColor3 = Color3.fromRGB(150, 200, 165)
subtitle.TextSize = 9
subtitle.Font = Enum.Font.Gotham
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Parent = header

local collapseBtn = Instance.new("TextButton")
collapseBtn.Size = UDim2.new(0, 26, 0, 26)
collapseBtn.Position = UDim2.new(1, -38, 0, 16)
collapseBtn.BackgroundColor3 = Color3.fromRGB(24, 44, 32)
collapseBtn.BorderSizePixel = 0
collapseBtn.Text = "–"
collapseBtn.TextColor3 = TEXT
collapseBtn.TextSize = 16
collapseBtn.Font = Enum.Font.GothamBold
collapseBtn.AutoButtonColor = false
collapseBtn.Parent = header
corner(collapseBtn, 7)

-- Перетаскивание окна за заголовок (Draggable устарел и не используется)
local UserInputService = game:GetService("UserInputService")
local dragging = false
local dragStartPos = nil
local dragStartMain = nil
header.Active = true
header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStartPos = input.Position
        dragStartMain = main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if not dragging then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - dragStartPos
        main.Position = UDim2.new(
            dragStartMain.X.Scale, dragStartMain.X.Offset + delta.X,
            dragStartMain.Y.Scale, dragStartMain.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

-- ============ ТЕЛО ============
local body = Instance.new("Frame")
body.Position = UDim2.new(0, 0, 0, HEADER_H)
body.Size = UDim2.new(1, 0, 0, 0)
body.BackgroundTransparency = 1
body.Parent = main

local y = 10

-- ---------- Карточка статуса ----------
local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 94)
statusCard.Position = UDim2.new(0, 12, 0, y)
statusCard.BackgroundColor3 = CARD
statusCard.BorderSizePixel = 0
statusCard.Parent = body
corner(statusCard, 10)
stroke(statusCard, Color3.fromRGB(36, 46, 40), 1)

local dot = Instance.new("Frame")
dot.Size = UDim2.new(0, 8, 0, 8)
dot.Position = UDim2.new(0, 14, 0, 14)
dot.BackgroundColor3 = MUTED
dot.BorderSizePixel = 0
dot.Parent = statusCard
corner(dot, 4)

local statusLabel = Instance.new("TextLabel")
statusLabel.BackgroundTransparency = 1
statusLabel.Size = UDim2.new(1, -110, 0, 18)
statusLabel.Position = UDim2.new(0, 28, 0, 9)
statusLabel.Text = "IDLE"
statusLabel.TextColor3 = TEXT
statusLabel.TextSize = 12
statusLabel.Font = Enum.Font.GothamBold
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.TextTruncate = Enum.TextTruncate.AtEnd
statusLabel.Parent = statusCard

local bagLabel = Instance.new("TextLabel")
bagLabel.BackgroundTransparency = 1
bagLabel.Size = UDim2.new(0, 84, 0, 18)
bagLabel.Position = UDim2.new(1, -96, 0, 9)
bagLabel.Text = "Bag 0%"
bagLabel.TextColor3 = ACCENT
bagLabel.TextSize = 12
bagLabel.Font = Enum.Font.GothamBold
bagLabel.TextXAlignment = Enum.TextXAlignment.Right
bagLabel.Parent = statusCard

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -28, 0, 10)
barBg.Position = UDim2.new(0, 14, 0, 36)
barBg.BackgroundColor3 = Color3.fromRGB(34, 42, 50)
barBg.BorderSizePixel = 0
barBg.ClipsDescendants = true
barBg.Parent = statusCard
corner(barBg, 5)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
barFill.BorderSizePixel = 0
barFill.Parent = barBg
corner(barFill, 5)
local barGrad = Instance.new("UIGradient")
local BAR_GREEN = ColorSequence.new(Color3.fromRGB(28, 200, 92), Color3.fromRGB(90, 255, 150))
local BAR_GOLD = ColorSequence.new(Color3.fromRGB(255, 170, 40), Color3.fromRGB(255, 225, 110))
barGrad.Color = BAR_GREEN
barGrad.Parent = barFill

local statsLabel = Instance.new("TextLabel")
statsLabel.BackgroundTransparency = 1
statsLabel.Size = UDim2.new(1, -28, 0, 14)
statsLabel.Position = UDim2.new(0, 14, 0, 54)
statsLabel.Text = "Flowers 0  ·  Tokens 0  ·  Converts 0  ·  Route 0"
statsLabel.TextColor3 = MUTED
statsLabel.TextSize = 9
statsLabel.Font = Enum.Font.Gotham
statsLabel.TextXAlignment = Enum.TextXAlignment.Left
statsLabel.Parent = statusCard

local hintLabel = Instance.new("TextLabel")
hintLabel.BackgroundTransparency = 1
hintLabel.Size = UDim2.new(1, -28, 0, 14)
hintLabel.Position = UDim2.new(0, 14, 0, 70)
hintLabel.Text = "Field: searching..."
hintLabel.TextColor3 = Color3.fromRGB(100, 116, 108)
hintLabel.TextSize = 9
hintLabel.Font = Enum.Font.Gotham
hintLabel.TextXAlignment = Enum.TextXAlignment.Left
hintLabel.TextTruncate = Enum.TextTruncate.AtEnd
hintLabel.Parent = statusCard

y = y + 104

-- ---------- Кнопка START ----------
local startBtn = Instance.new("TextButton")
startBtn.Size = UDim2.new(1, -24, 0, 42)
startBtn.Position = UDim2.new(0, 12, 0, y)
startBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
startBtn.BorderSizePixel = 0
startBtn.Text = "START FARM"
startBtn.TextColor3 = Color3.fromRGB(8, 24, 14)
startBtn.TextSize = 14
startBtn.Font = Enum.Font.GothamBold
startBtn.AutoButtonColor = false
startBtn.Parent = body
corner(startBtn, 10)
local startGrad = Instance.new("UIGradient")
startGrad.Color = ColorSequence.new(Color3.fromRGB(60, 245, 125), Color3.fromRGB(24, 190, 88))
startGrad.Rotation = 90
startGrad.Parent = startBtn

y = y + 52

-- ---------- Секции и строки ----------
local function addSection(text)
    local lbl = Instance.new("TextLabel")
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim2.new(1, -24, 0, 16)
    lbl.Position = UDim2.new(0, 16, 0, y + 4)
    lbl.Text = text
    lbl.TextColor3 = Color3.fromRGB(110, 130, 118)
    lbl.TextSize = 9
    lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = body
    y = y + 24
end

local refreshers = {}

local function addRow(labelText)
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, -24, 0, 34)
    row.Position = UDim2.new(0, 12, 0, y)
    row.BackgroundColor3 = CARD
    row.BorderSizePixel = 0
    row.Text = ""
    row.AutoButtonColor = false
    row.Parent = body
    corner(row, 9)

    local lbl = Instance.new("TextLabel")
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim2.new(1, -110, 1, 0)
    lbl.Position = UDim2.new(0, 14, 0, 0)
    lbl.Text = labelText
    lbl.TextColor3 = TEXT
    lbl.TextSize = 11
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    row.MouseEnter:Connect(function()
        tween(row, 0.12, { BackgroundColor3 = CARD_HOVER })
    end)
    row.MouseLeave:Connect(function()
        tween(row, 0.12, { BackgroundColor3 = CARD })
    end)

    y = y + 38
    return row
end

-- Строка со свитчем (вкл/выкл)
local function addToggle(labelText, key)
    local row = addRow(labelText)

    local track = Instance.new("Frame")
    track.Size = UDim2.new(0, 40, 0, 22)
    track.Position = UDim2.new(1, -52, 0.5, -11)
    track.BackgroundColor3 = TRACK_OFF
    track.BorderSizePixel = 0
    track.Parent = row
    corner(track, 11)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 18, 0, 18)
    knob.Position = UDim2.new(0, 2, 0.5, -9)
    knob.BackgroundColor3 = Color3.fromRGB(235, 240, 236)
    knob.BorderSizePixel = 0
    knob.ZIndex = 2
    knob.Parent = track
    corner(knob, 9)

    local function refresh()
        local on = config[key] and true or false
        tween(track, 0.15, { BackgroundColor3 = on and ACCENT_DIM or TRACK_OFF })
        tween(knob, 0.15, { Position = on and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9) })
    end
    table.insert(refreshers, refresh)
    refresh()

    row.MouseButton1Click:Connect(function()
        config[key] = not config[key]
        refresh()
        saveConfig()
    end)
    return row
end

-- Строка-селектор (значение справа)
local function addSelector(labelText, getValue, onClick)
    local row = addRow(labelText)

    local val = Instance.new("TextLabel")
    val.BackgroundTransparency = 1
    val.Size = UDim2.new(0, 150, 1, 0)
    val.Position = UDim2.new(1, -162, 0, 0)
    val.Text = tostring(getValue())
    val.TextColor3 = ACCENT
    val.TextSize = 11
    val.Font = Enum.Font.GothamBold
    val.TextXAlignment = Enum.TextXAlignment.Right
    val.Parent = row

    local arrow = Instance.new("TextLabel")
    arrow.BackgroundTransparency = 1
    arrow.Size = UDim2.new(0, 14, 1, 0)
    arrow.Position = UDim2.new(1, -16, 0, 0)
    arrow.Text = "›"
    arrow.TextColor3 = MUTED
    arrow.TextSize = 16
    arrow.Font = Enum.Font.GothamBold
    arrow.Parent = row

    local function refresh()
        val.Text = tostring(getValue())
    end
    table.insert(refreshers, refresh)

    row.MouseButton1Click:Connect(function()
        onClick()
        refresh()
    end)
    return row
end

local function refreshToggles()
    for _, fn in ipairs(refreshers) do
        local ok, err = pcall(fn)
        if not ok then warn("[UI] refresh error: " .. tostring(err)) end
    end
end

addSection("FARM SETTINGS")

addSelector("Pattern", function() return config.pattern end, function()
    local idx = 1
    for i, p in ipairs(PATTERNS) do if p == config.pattern then idx = i end end
    config.pattern = PATTERNS[idx % #PATTERNS + 1]
    buildPattern()
    saveConfig()
end)

addToggle("Auto Sprinkler (slot 3)", "sprinkler")
addToggle("Auto Convert at Hive", "convert")

addSelector("Convert at", function() return tostring(config.convertAt) .. "%" end, function()
    local idx = 1
    for i, v in ipairs(CONVERT_VALUES) do if v == config.convertAt then idx = i end end
    config.convertAt = CONVERT_VALUES[idx % #CONVERT_VALUES + 1]
    saveConfig()
end)

addToggle("Collect Tokens (Inferno first)", "tokens")
addToggle("Collect Fires / Inferno", "fires")
addToggle("Face Field Center", "faceCenter")
addToggle("Travel via Route", "routeTravel")

-- ---------- Кнопки действий (2 в ряд) ----------
local function addAction(text, xOffset, color, hoverColor, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.5, -18, 0, 34)
    b.Position = UDim2.new(0, 12 + xOffset, 0, y)
    b.BackgroundColor3 = color
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = TEXT
    b.TextSize = 11
    b.Font = Enum.Font.GothamBold
    b.AutoButtonColor = false
    b.Parent = body
    corner(b, 9)
    b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundColor3 = hoverColor }) end)
    b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundColor3 = color }) end)
    b.MouseButton1Click:Connect(function()
        local ok, err = pcall(callback)
        if not ok then warn("[UI] button error: " .. tostring(err)) end
    end)
    return b
end

local ACTION_W = (WIDTH - 24 - 8) / 2
local reloadBtn = addAction("Reload Field + Route", 0, CARD2, CARD_HOVER, function()
    refreshField()
    loadRoute()
    hivePos = getHivePos()
    print("[UI] Field and route reloaded")
end)
reloadBtn.Size = UDim2.new(0, ACTION_W, 0, 34)
local saveBtn = addAction("Save Config", ACTION_W + 8, CARD2, CARD_HOVER, function()
    saveConfig()
end)
saveBtn.Size = UDim2.new(0, ACTION_W, 0, 34)

y = y + 44

-- ---------- Подсказка ----------
local help = Instance.new("TextLabel")
help.BackgroundTransparency = 1
help.Size = UDim2.new(1, -24, 0, 58)
help.Position = UDim2.new(0, 14, 0, y)
help.Text = "Walks with Humanoid:MoveTo. No jumps in field, no double jumps.\nConvert: VIM click → button handlers → key E. F9 logs: [FARM] [ROUTE] [FIELD] [CFG]."
help.TextColor3 = Color3.fromRGB(96, 112, 104)
help.TextSize = 8
help.Font = Enum.Font.Gotham
help.TextWrapped = true
help.TextXAlignment = Enum.TextXAlignment.Left
help.TextYAlignment = Enum.TextYAlignment.Top
help.Parent = body

y = y + 66

body.Size = UDim2.new(1, 0, 0, y)
main.Size = UDim2.new(0, WIDTH, 0, HEADER_H + y)

-- ---------- Сворачивание ----------
local collapsed = false
collapseBtn.MouseButton1Click:Connect(function()
    collapsed = not collapsed
    body.Visible = not collapsed
    collapseBtn.Text = collapsed and "+" or "–"
    main.Size = UDim2.new(0, WIDTH, 0, collapsed and HEADER_H or (HEADER_H + y))
end)

-- ============ ЛОГИКА ============
local function setStartVisual(isRunning)
    if isRunning then
        startBtn.Text = "STOP FARM"
        startGrad.Color = ColorSequence.new(Color3.fromRGB(255, 120, 110), Color3.fromRGB(205, 50, 50))
        startBtn.TextColor3 = Color3.fromRGB(255, 240, 240)
        dot.BackgroundColor3 = ACCENT
    else
        startBtn.Text = "START FARM"
        startGrad.Color = ColorSequence.new(Color3.fromRGB(60, 245, 125), Color3.fromRGB(24, 190, 88))
        startBtn.TextColor3 = Color3.fromRGB(8, 24, 14)
        dot.BackgroundColor3 = MUTED
    end
end

startBtn.MouseEnter:Connect(function()
    tween(startBtn, 0.12, { BackgroundColor3 = Color3.fromRGB(225, 225, 225) })
end)
startBtn.MouseLeave:Connect(function()
    tween(startBtn, 0.12, { BackgroundColor3 = Color3.fromRGB(255, 255, 255) })
end)

startBtn.MouseButton1Click:Connect(function()
    local ok, err = pcall(function()
        if not running then
            running = true
            setStartVisual(true)
            state = "starting"
            hivePos = getHivePos()
            sprinklersPlaced = false
            blacklist = {}
            tokenCollected = 0
            convertCount = 0
            convertBlockUntil = 0
            cachedFlame = nil
            lastJump = 0
            patternIndex = 1
            cachedToken = nil
            if not fieldCenter then refreshField() end
            buildPattern()
            print(string.format("[FARM] START FARM. fieldCenter=%s speed=%.0f",
                tostring(fieldCenter), getHum() and (getHum().WalkSpeed or 0) or 0))
            task.spawn(farmLoop)
        else
            running = false
            setStartVisual(false)
            state = "idle"
            stopMove()
            print("[FARM] STOP FARM pressed")
        end
    end)
    if not ok then
        running = false
        setStartVisual(false)
        warn("[UI] start error: " .. tostring(err))
    end
end)

loadConfig()
refreshToggles()

local wasFull = false
local lastStateText, lastStats, lastHint = "", "", ""
task.spawn(function()
    while gui.Parent do
        task.wait(0.15)
        local ok = pcall(function()
            local bag = getBag()
            local pct = math.floor(bag * 100 + 0.5)
            local st = string.upper(tostring(state))
            if st ~= lastStateText then
                lastStateText = st
                statusLabel.Text = st
            end
            bagLabel.Text = "Bag " .. pct .. "%"
            tween(barFill, 0.2, { Size = UDim2.new(math.clamp(bag, 0, 1), 0, 1, 0) })
            local full = bag >= (config.convertAt / 100 - 0.01)
            if full ~= wasFull then
                wasFull = full
                barGrad.Color = full and BAR_GOLD or BAR_GREEN
            end
            local stats = string.format("Flowers %d  ·  Tokens %d  ·  Converts %d  ·  Route %d",
                #flowers, tokenCollected, convertCount, #routePoints)
            if stats ~= lastStats then
                lastStats = stats
                statsLabel.Text = stats
            end
            local hint
            if fieldCenter then
                hint = "Field: Pepper Patch found  ·  Hive: " .. (hivePos and "found" or "searching...")
            else
                hint = "Field: Pepper Patch not found — press Reload"
            end
            if hint ~= lastHint then
                lastHint = hint
                hintLabel.Text = hint
            end
        end)
        if not ok then
            -- тихо: не спамим в консоль каждый кадр
        end
    end
end)

refreshField()
loadRoute()
print("[AtlasAI] v" .. VERSION .. " loaded. Single field: " .. FIELD_NAME .. ".")
