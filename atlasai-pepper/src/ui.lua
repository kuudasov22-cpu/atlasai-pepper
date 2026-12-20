--[[ src/ui.lua
 GUI AtlasAI Pepper v2.5: стиль CS-читов — компактное тёмное окно,
 вкладки MAIN / FARM / CONFIG, квадратные чекбоксы, селекторы со стрелками,
 акцент-оранжевый, перетаскивание за шапку, сворачивание.
 В конце — старт: загрузка конфига, поиск поля, загрузка маршрута.
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ACCENT = Color3.fromRGB(255, 138, 28)
local ACCENT_DIM = Color3.fromRGB(86, 46, 12)
local BG = Color3.fromRGB(12, 13, 16)
local PANEL = Color3.fromRGB(21, 23, 28)
local ROW = Color3.fromRGB(27, 30, 36)
local ROW_HOVER = Color3.fromRGB(36, 40, 48)
local BORDER = Color3.fromRGB(44, 48, 58)
local TEXT = Color3.fromRGB(234, 237, 242)
local MUTED = Color3.fromRGB(126, 133, 146)
local DIM = Color3.fromRGB(90, 96, 108)
local DANGER = Color3.fromRGB(235, 70, 70)
local DANGER_DIM = Color3.fromRGB(120, 34, 34)
local TRACK = Color3.fromRGB(40, 44, 54)
local WIDTH = 372
local HEADER_H = 38
local TAB_H = 30
local ROW_H = 30

local function corner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 6)
    c.Parent = parent
    return c
end

local function stroke(parent, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or BORDER
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = parent
    return s
end

local function tween(obj, time, props)
    pcall(function()
        TweenService:Create(obj, TweenInfo.new(time or 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
    end)
end

local function label(parent, text, size, color, font, xAlign)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Text = text or ""
    l.TextSize = size or 11
    l.TextColor3 = color or TEXT
    l.Font = font or Enum.Font.Gotham
    l.TextXAlignment = xAlign or Enum.TextXAlignment.Left
    l.Parent = parent
    return l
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
corner(main, 6)
stroke(main, Color3.fromRGB(70, 74, 86), 1)

-- ============ ШАПКА ============
local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, HEADER_H)
header.BackgroundColor3 = PANEL
header.BorderSizePixel = 0
header.Parent = main
corner(header, 6)

local headerLine = Instance.new("Frame")
headerLine.Size = UDim2.new(1, 0, 0, 2)
headerLine.Position = UDim2.new(0, 0, 1, -2)
headerLine.BackgroundColor3 = ACCENT
headerLine.BorderSizePixel = 0
headerLine.Parent = header

local logoBar = Instance.new("Frame")
logoBar.Size = UDim2.new(0, 3, 0, 16)
logoBar.Position = UDim2.new(0, 10, 0, 10)
logoBar.BackgroundColor3 = ACCENT
logoBar.BorderSizePixel = 0
logoBar.Parent = header

local title = label(header, "ATLAS AI", 14, ACCENT, Enum.Font.GothamBlack)
title.Size = UDim2.new(0, 90, 0, 18)
title.Position = UDim2.new(0, 20, 0, 9)

local title2 = label(header, "// PEPPER PATCH", 11, MUTED, Enum.Font.GothamBold)
title2.Size = UDim2.new(0, 160, 0, 18)
title2.Position = UDim2.new(0, 88, 0, 10)

local verLabel = label(header, "v" .. VERSION, 10, DIM, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
verLabel.Size = UDim2.new(0, 40, 0, 18)
verLabel.Position = UDim2.new(1, -70, 0, 10)

local collapseBtn = Instance.new("TextButton")
collapseBtn.Size = UDim2.new(0, 22, 0, 22)
collapseBtn.Position = UDim2.new(1, -30, 0, 8)
collapseBtn.BackgroundColor3 = ROW
collapseBtn.BorderSizePixel = 0
collapseBtn.Text = "–"
collapseBtn.TextColor3 = TEXT
collapseBtn.TextSize = 15
collapseBtn.Font = Enum.Font.GothamBold
collapseBtn.AutoButtonColor = false
collapseBtn.Parent = header
corner(collapseBtn, 4)
collapseBtn.MouseEnter:Connect(function() tween(collapseBtn, 0.1, { BackgroundColor3 = ROW_HOVER }) end)
collapseBtn.MouseLeave:Connect(function() tween(collapseBtn, 0.1, { BackgroundColor3 = ROW }) end)

-- Перетаскивание окна за шапку (Draggable устарел и не используется)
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

-- ============ ВКЛАДКИ ============
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, 0, 0, TAB_H)
tabBar.Position = UDim2.new(0, 0, 0, HEADER_H)
tabBar.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
tabBar.BorderSizePixel = 0
tabBar.Parent = main

local tabLine = Instance.new("Frame")
tabLine.Size = UDim2.new(1, 0, 0, 1)
tabLine.Position = UDim2.new(0, 0, 1, -1)
tabLine.BackgroundColor3 = BORDER
tabLine.BorderSizePixel = 0
tabLine.Parent = tabBar

local TABS = {}
local TAB_ORDER = { "main", "farm", "config" }
local TAB_NAMES = { main = "MAIN", farm = "FARM", config = "CONFIG" }
local collapsible = {}
local activeTab = "main"
local collapsed = false

local function applySize()
    if collapsed then
        main.Size = UDim2.new(0, WIDTH, 0, HEADER_H)
        return
    end
    local page = TABS[activeTab]
    local h = page and page.h or 60
    main.Size = UDim2.new(0, WIDTH, 0, HEADER_H + TAB_H + h)
end

local function showTab(name)
    if not TABS[name] then return end
    activeTab = name
    for id, page in pairs(TABS) do
        page.frame.Visible = (id == name)
    end
    for id, btn in pairs(collapsible) do
        local on = (id == name)
        btn.BackgroundColor3 = on and Color3.fromRGB(28, 30, 36) or Color3.fromRGB(16, 18, 22)
        btn.TextColor3 = on and ACCENT or MUTED
        local line = btn:FindFirstChild("TabLine")
        if line then line.BackgroundColor3 = on and ACCENT or Color3.fromRGB(16, 18, 22) end
    end
    applySize()
end

local function addTabButton(id, index)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1 / #TAB_ORDER, -2, 1, -1)
    btn.Position = UDim2.new((index - 1) / #TAB_ORDER, 1, 0, 0)
    btn.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
    btn.BorderSizePixel = 0
    btn.Text = TAB_NAMES[id]
    btn.TextColor3 = MUTED
    btn.TextSize = 11
    btn.Font = Enum.Font.GothamBold
    btn.AutoButtonColor = false
    btn.Parent = tabBar

    local line = Instance.new("Frame")
    line.Name = "TabLine"
    line.Size = UDim2.new(1, 0, 0, 2)
    line.Position = UDim2.new(0, 0, 1, -2)
    line.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
    line.BorderSizePixel = 0
    line.Parent = btn

    btn.MouseEnter:Connect(function()
        if activeTab ~= id then btn.TextColor3 = TEXT end
    end)
    btn.MouseLeave:Connect(function()
        if activeTab ~= id then btn.TextColor3 = MUTED end
    end)
    btn.MouseButton1Click:Connect(function()
        showTab(id)
    end)
    collapsible[id] = btn
    return btn
end

-- ============ СТРАНИЦЫ ============
local refreshers = {}

local function addPage(id)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 10)
    frame.Position = UDim2.new(0, 0, 0, HEADER_H + TAB_H)
    frame.BackgroundTransparency = 1
    frame.Visible = false
    frame.Parent = main
    local page = { id = id, frame = frame, y = 10, h = 0 }
    TABS[id] = page
    return page
end

local function finishPage(page, pad)
    page.h = page.y + (pad or 8)
    page.frame.Size = UDim2.new(1, 0, 0, page.h)
    applySize()
end

-- Тонкий разделитель-заголовок секции
local function addSection(page, text)
    local lbl = label(page.frame, text, 9, ACCENT, Enum.Font.GothamBold)
    lbl.Size = UDim2.new(1, -24, 0, 12)
    lbl.Position = UDim2.new(0, 14, 0, page.y + 2)
    page.y = page.y + 16

    local line = Instance.new("Frame")
    line.Size = UDim2.new(1, -28, 0, 1)
    line.Position = UDim2.new(0, 14, 0, page.y)
    line.BackgroundColor3 = BORDER
    line.BorderSizePixel = 0
    line.Parent = page.frame
    page.y = page.y + 7
end

-- Базовая строка
local function addRow(page, labelText)
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, -24, 0, ROW_H)
    row.Position = UDim2.new(0, 12, 0, page.y)
    row.BackgroundColor3 = ROW
    row.BorderSizePixel = 0
    row.Text = ""
    row.AutoButtonColor = false
    row.Parent = page.frame
    corner(row, 4)

    local lbl = label(row, labelText, 11, TEXT, Enum.Font.GothamMedium)
    lbl.Size = UDim2.new(1, -96, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.TextTruncate = Enum.TextTruncate.AtEnd

    row.MouseEnter:Connect(function() tween(row, 0.1, { BackgroundColor3 = ROW_HOVER }) end)
    row.MouseLeave:Connect(function() tween(row, 0.1, { BackgroundColor3 = ROW }) end)

    page.y = page.y + ROW_H + 4
    return row
end

-- Чекбокс (квадрат с галочкой-заливкой)
local function addCheck(page, labelText, key)
    local row = addRow(page, labelText)

    local box = Instance.new("Frame")
    box.Size = UDim2.new(0, 16, 0, 16)
    box.Position = UDim2.new(1, -28, 0.5, -8)
    box.BackgroundColor3 = Color3.fromRGB(14, 16, 20)
    box.BorderSizePixel = 0
    box.Parent = row
    corner(box, 3)
    local boxStroke = stroke(box, Color3.fromRGB(70, 76, 90), 1)

    local tick = Instance.new("Frame")
    tick.Size = UDim2.new(1, -6, 1, -6)
    tick.Position = UDim2.new(0, 3, 0, 3)
    tick.BackgroundColor3 = ACCENT
    tick.BorderSizePixel = 0
    tick.Visible = false
    tick.Parent = box
    corner(tick, 2)

    local function refresh()
        local on = config[key] and true or false
        tick.Visible = on
        boxStroke.Color = on and ACCENT or Color3.fromRGB(70, 76, 90)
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

-- Селектор: название слева, значение и стрелки ‹ › справа
local function addSelector(page, labelText, getValue, onStep)
    local row = addRow(page, labelText)

    local val = label(row, tostring(getValue()), 11, ACCENT, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
    val.Size = UDim2.new(0, 112, 1, 0)
    val.Position = UDim2.new(1, -142, 0, 0)

    local function refresh()
        val.Text = tostring(getValue())
    end

    local function arrow(text, x, dir)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 18, 0, 22)
        b.Position = UDim2.new(1, x, 0.5, -11)
        b.BackgroundColor3 = Color3.fromRGB(38, 42, 52)
        b.BorderSizePixel = 0
        b.Text = text
        b.TextColor3 = TEXT
        b.TextSize = 15
        b.Font = Enum.Font.GothamBold
        b.AutoButtonColor = false
        b.Parent = row
        corner(b, 3)
        b.MouseEnter:Connect(function() tween(b, 0.1, { BackgroundColor3 = Color3.fromRGB(52, 57, 70) }) end)
        b.MouseLeave:Connect(function() tween(b, 0.1, { BackgroundColor3 = Color3.fromRGB(38, 42, 52) }) end)
        b.MouseButton1Click:Connect(function()
            onStep(dir)
            refresh()
            saveConfig()
        end)
        return b
    end
    arrow("‹", -166, -1)
    arrow("›", -12, 1)

    table.insert(refreshers, refresh)
    refresh()
    return row
end

local function refreshToggles()
    for _, fn in ipairs(refreshers) do
        local ok, err = pcall(fn)
        if not ok then warn("[UI] refresh error: " .. tostring(err)) end
    end
end

-- ============ ВКЛАДКА MAIN ============
local mainPage = addPage("main")

local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 72)
statusCard.Position = UDim2.new(0, 12, 0, mainPage.y)
statusCard.BackgroundColor3 = PANEL
statusCard.BorderSizePixel = 0
statusCard.Parent = mainPage.frame
corner(statusCard, 4)
stroke(statusCard, BORDER, 1)

local dot = Instance.new("Frame")
dot.Size = UDim2.new(0, 8, 0, 8)
dot.Position = UDim2.new(0, 12, 0, 12)
dot.BackgroundColor3 = MUTED
dot.BorderSizePixel = 0
dot.Parent = statusCard
corner(dot, 4)

local statusLabel = label(statusCard, "IDLE", 12, TEXT, Enum.Font.GothamBold)
statusLabel.Size = UDim2.new(1, -110, 0, 18)
statusLabel.Position = UDim2.new(0, 26, 0, 7)
statusLabel.TextTruncate = Enum.TextTruncate.AtEnd

local bagLabel = label(statusCard, "Bag 0%", 12, ACCENT, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
bagLabel.Size = UDim2.new(0, 84, 0, 18)
bagLabel.Position = UDim2.new(1, -94, 0, 7)

local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -24, 0, 8)
barBg.Position = UDim2.new(0, 12, 0, 30)
barBg.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
barBg.BorderSizePixel = 0
barBg.ClipsDescendants = true
barBg.Parent = statusCard
corner(barBg, 4)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = ACCENT
barFill.BorderSizePixel = 0
barFill.Parent = barBg
corner(barFill, 4)
local BAR_GREEN = Color3.fromRGB(255, 138, 28)
local BAR_GOLD = Color3.fromRGB(255, 70, 70)

local statsLabel = label(statusCard, "Flowers 0  ·  Tokens 0  ·  Converts 0  ·  Route 0", 9, MUTED, Enum.Font.Gotham)
statsLabel.Size = UDim2.new(1, -24, 0, 12)
statsLabel.Position = UDim2.new(0, 12, 0, 43)

local hintLabel = label(statusCard, "Field: searching...", 9, DIM, Enum.Font.Gotham)
hintLabel.Size = UDim2.new(1, -24, 0, 12)
hintLabel.Position = UDim2.new(0, 12, 0, 56)
hintLabel.TextTruncate = Enum.TextTruncate.AtEnd

mainPage.y = mainPage.y + 80

local startBtn = Instance.new("TextButton")
startBtn.Size = UDim2.new(1, -24, 0, 38)
startBtn.Position = UDim2.new(0, 12, 0, mainPage.y)
startBtn.BackgroundColor3 = ACCENT
startBtn.BorderSizePixel = 0
startBtn.Text = "START FARM"
startBtn.TextColor3 = Color3.fromRGB(16, 10, 2)
startBtn.TextSize = 14
startBtn.Font = Enum.Font.GothamBlack
startBtn.AutoButtonColor = false
startBtn.Parent = mainPage.frame
corner(startBtn, 4)

mainPage.y = mainPage.y + 46
finishPage(mainPage, 8)

-- ============ ВКЛАДКА FARM ============
local farmPage = addPage("farm")

addSection(farmPage, "PATTERN")
addSelector(farmPage, "Walking Pattern", function() return config.pattern end, function(dir)
    local idx = 1
    for i, p in ipairs(PATTERNS) do if p == config.pattern then idx = i end end
    idx = (idx - 1 + dir) % #PATTERNS + 1
    config.pattern = PATTERNS[idx]
    buildPattern()
end)
addSelector(farmPage, "Convert At", function() return tostring(config.convertAt) .. "%" end, function(dir)
    local idx = 1
    for i, v in ipairs(CONVERT_VALUES) do if v == config.convertAt then idx = i end end
    idx = (idx - 1 + dir) % #CONVERT_VALUES + 1
    config.convertAt = CONVERT_VALUES[idx]
end)

addSection(farmPage, "OPTIONS")
addCheck(farmPage, "Auto Sprinkler (slot 3)", "sprinkler")
addCheck(farmPage, "Auto Convert at Hive", "convert")
addCheck(farmPage, "Collect Tokens (Inferno first)", "tokens")
addCheck(farmPage, "Collect Fires / Inferno", "fires")
addCheck(farmPage, "Face Field Center", "faceCenter")
addCheck(farmPage, "Travel via Route", "routeTravel")

finishPage(farmPage, 8)

-- ============ ВКЛАДКА CONFIG ============
local configPage = addPage("config")

local function addAction(page, text, xOffset, w, color, hoverColor, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, w, 0, 32)
    b.Position = UDim2.new(0, 12 + xOffset, 0, page.y)
    b.BackgroundColor3 = color
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = TEXT
    b.TextSize = 11
    b.Font = Enum.Font.GothamBold
    b.AutoButtonColor = false
    b.Parent = page.frame
    corner(b, 4)
    stroke(b, BORDER, 1)
    b.MouseEnter:Connect(function() tween(b, 0.1, { BackgroundColor3 = hoverColor }) end)
    b.MouseLeave:Connect(function() tween(b, 0.1, { BackgroundColor3 = color }) end)
    b.MouseButton1Click:Connect(function()
        local ok, err = pcall(callback)
        if not ok then warn("[UI] button error: " .. tostring(err)) end
    end)
    return b
end

local ACTION_W = (WIDTH - 24 - 8) / 2
addAction(configPage, "RELOAD FIELD + ROUTE", 0, ACTION_W, ROW, ROW_HOVER, function()
    refreshField()
    loadRoute()
    hivePos = getHivePos()
    print("[UI] Field and route reloaded")
end)
addAction(configPage, "SAVE CONFIG", ACTION_W + 8, ACTION_W, ROW, ROW_HOVER, function()
    saveConfig()
end)
configPage.y = configPage.y + 40

addSection(configPage, "INFO")
local help = label(configPage.frame,
    "Legit walk: Humanoid:MoveTo only. No jumps in field, no double jumps, no teleport.\n" ..
    "Convert: VIM click → button handlers → key E.\n" ..
    "F9 logs: [FARM] [ROUTE] [FIELD] [CFG].",
    9, MUTED, Enum.Font.Gotham)
help.Size = UDim2.new(1, -28, 0, 56)
help.Position = UDim2.new(0, 14, 0, configPage.y)
help.TextWrapped = true
help.TextYAlignment = Enum.TextYAlignment.Top
configPage.y = configPage.y + 60

finishPage(configPage, 8)

-- Кнопки вкладок создаём после страниц, чтобы они были поверх
for i, id in ipairs(TAB_ORDER) do
    addTabButton(id, i)
end
showTab("main")

-- ============ СВОРАЧИВАНИЕ ============
collapseBtn.MouseButton1Click:Connect(function()
    collapsed = not collapsed
    tabBar.Visible = not collapsed
    for _, page in pairs(TABS) do
        page.frame.Visible = (not collapsed) and (page.id == activeTab)
    end
    collapseBtn.Text = collapsed and "+" or "–"
    applySize()
end)

-- ============ ЛОГИКА ============
local function setStartVisual(isRunning)
    if isRunning then
        startBtn.Text = "STOP FARM"
        startBtn.BackgroundColor3 = DANGER
        startBtn.TextColor3 = Color3.fromRGB(255, 240, 240)
        dot.BackgroundColor3 = ACCENT
    else
        startBtn.Text = "START FARM"
        startBtn.BackgroundColor3 = ACCENT
        startBtn.TextColor3 = Color3.fromRGB(16, 10, 2)
        dot.BackgroundColor3 = MUTED
    end
end

startBtn.MouseEnter:Connect(function()
    local c = running and DANGER or ACCENT
    tween(startBtn, 0.1, { BackgroundColor3 = Color3.fromRGB(
        math.min(255, c.R * 255 + 22), math.min(255, c.G * 255 + 22), math.min(255, c.B * 255 + 22)) })
end)
startBtn.MouseLeave:Connect(function()
    tween(startBtn, 0.1, { BackgroundColor3 = running and DANGER or ACCENT })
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
        pcall(function()
            local bag = getBag()
            local pct = math.floor(bag * 100 + 0.5)
            local st = string.upper(tostring(state))
            if st ~= lastStateText then
                lastStateText = st
                statusLabel.Text = st
            end
            local bagText = "Bag " .. pct .. "%"
            if bagLabel.Text ~= bagText then bagLabel.Text = bagText end
            tween(barFill, 0.2, { Size = UDim2.new(math.clamp(bag, 0, 1), 0, 1, 0) })
            local full = bag >= (config.convertAt / 100 - 0.01)
            if full ~= wasFull then
                wasFull = full
                barFill.BackgroundColor3 = full and BAR_GOLD or BAR_GREEN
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
    end
end)

refreshField()
loadRoute()
print("[AtlasAI] v" .. VERSION .. " loaded. Single field: " .. FIELD_NAME .. ".")
