--[[ src/collect.lua
 Клики инструментом, токены (Inferno в приоритете), огонь/Inferno,
 спринклеры (слот 3, 3 штуки), конверт у улья через ProximityPrompt.
]]

local function doClick()
    if tick() - lastClick < CLICK_INTERVAL then return end
    lastClick = tick()
    local root = getRoot()
    if not root or not fieldCenter then return end
    if (root.Position - fieldCenter).Magnitude > FIELD_RADIUS + 30 then return end

    local char = getChar()
    local tool = char and char:FindFirstChildOfClass("Tool")
    if tool then
        local ok = pcall(function() tool:Activate() end)
        if ok then return end
    end
    -- резерв: клик в центр экрана через VirtualInputManager
    local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
    if not vp then return end
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 0, true, game, 0)
    end)
    task.wait(0.02)
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 0, false, game, 0)
    end)
end

-- Каждый кадр фарма: лицом к центру поля + удар инструментом
local function farmFrame()
    faceFieldCenter()
    doClick()
end

-- ============ ТОКЕНЫ ============
local function findBestToken()
    if tick() - lastTokenScan < 0.3 then return cachedToken end
    lastTokenScan = tick()
    cleanBlacklist()

    local root = getRoot()
    if not root then cachedToken = nil; return nil end
    local rootPos = root.Position
    local collectibles = workspace:FindFirstChild("Collectibles")
    if not collectibles then cachedToken = nil; return nil end

    local best, bestScore = nil, -1
    for _, obj in ipairs(collectibles:GetChildren()) do
        if obj:IsA("BasePart") then
            local dist = (obj.Position - rootPos).Magnitude
            local distToField = fieldCenter and (obj.Position - fieldCenter).Magnitude or 999
            if dist <= TOKEN_RADIUS and distToField <= FIELD_SCAN_RADIUS then
                if not isBlacklisted(obj.Position) then
                    local prio = getTokenPriority(obj.Name)
                    local infernoBonus = obj.Name:lower():find("inferno") and 500 or 0
                    local score = prio * 2 + infernoBonus + distToField * 0.5 - dist * 0.3
                    if score > bestScore then
                        bestScore = score
                        best = obj
                    end
                end
            end
        end
    end
    cachedToken = best
    return best
end

-- ============ ОГОНЬ / INFERNO ============
-- Огонь игрока лежит в workspace.PlayerFlames (сцythe, Fire/Demon Bee, Inferno).
-- Раньше сканировался весь workspace по имени — долго и ловит мусор.
local function findNearestFlame()
    if tick() - lastFlameScan < 0.7 then return cachedFlame end
    lastFlameScan = tick()
    cachedFlame = nil
    local root = getRoot()
    if not root then return nil end
    local rootPos = root.Position
    local folder = workspace:FindFirstChild("PlayerFlames")
    if not folder then return nil end
    local best, bestDist = nil, math.huge
    for _, obj in ipairs(folder:GetChildren()) do
        if obj:IsA("BasePart") then
            local dist = (obj.Position - rootPos).Magnitude
            local distToField = fieldCenter and (obj.Position - fieldCenter).Magnitude or 999
            if dist < INFERNO_RADIUS and distToField < FIELD_SCAN_RADIUS and dist < bestDist then
                best, bestDist = obj, dist
            end
        end
    end
    cachedFlame = best
    return best
end

-- ============ СПРИНКЛЕРЫ (слот 3, 3 штуки) ============
local function placeSprinklers()
    if not fieldCenter then return false end
    local root = getRoot()
    if not root then return false end
    if (root.Position - fieldCenter).Magnitude > FIELD_RADIUS + 15 then return false end
    local half = 10
    if fieldInfo then
        half = math.clamp(math.min(
            (fieldInfo.maxX - fieldInfo.minX) / 2,
            (fieldInfo.maxZ - fieldInfo.minZ) / 2) * 0.35, 6, 16)
    end
    for i = 0, 2 do
        if not running then return true end
        local a = math.rad(120 * i)
        local target = groundPoint(Vector3.new(
            fieldCenter.X + math.cos(a) * half,
            fieldCenter.Y,
            fieldCenter.Z + math.sin(a) * half))
        walkTo(target, FARM_ARRIVE_RADIUS + 1, WALK_TIME_FACTOR, farmFrame, false)
        if not running then return true end
        vimKey(Enum.KeyCode.Three, true)
        task.wait(0.05)
        vimKey(Enum.KeyCode.Three, false)
        task.wait(0.3)
    end
    print("[FARM] 3 golden sprinklers placed")
    return true
end

-- ============ КОНВЕРТ ============
-- В BSS конверт — это кнопка PlayerGui.ScreenGui.ActivateButton ("Make Honey").
-- Пока идёт конверт, в ней текст "Stop Making Honey".
local function getHoneyButton()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end
    local b = pg:FindFirstChild("ActivateButton", true)
    if b and b:IsA("GuiButton") then return b end
    return nil
end

local function buttonText(btn)
    if not btn then return "" end
    local tb = btn:FindFirstChild("TextBox", true)
    if tb then return tostring(tb.Text) end
    local tl = btn:FindFirstChild("TextLabel", true)
    if tl then return tostring(tl.Text) end
    local ok, t = pcall(function() return btn.Text end)
    return ok and tostring(t) or ""
end

local function isMakingHoney()
    local txt = buttonText(getHoneyButton()):lower()
    return txt:find("stop") ~= nil
end

local function clickHoneyButton(btn)
    local pos = btn.AbsolutePosition + btn.AbsoluteSize / 2
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 0)
    end)
    task.wait(0.06)
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 0)
    end)
end

local function tryConvert()
    local btn = getHoneyButton()
    if btn then print("[FARM] Hive button text: " .. buttonText(btn)) end
    if isMakingHoney() then return true end

    local used = false
    if btn then
        clickHoneyButton(btn)
        used = true
    end
    task.wait(0.35)
    if not isMakingHoney() then
        -- резерв: клавиша E у улья
        vimKey(Enum.KeyCode.E, true)
        task.wait(0.3)
        vimKey(Enum.KeyCode.E, false)
        used = true
    end

    local startBag = getBag()
    local t0 = tick()
    local started = false
    while tick() - t0 < 2 and running do
        task.wait(0.1)
        if isMakingHoney() then started = true; break end
        if getBag() < startBag - 0.02 then started = true; break end
    end
    if not started then
        warn("[FARM] Convert did not start (button=" .. tostring(btn ~= nil) .. ")")
        return false
    end

    -- ждём, пока сумка опустеет
    t0 = tick()
    while running and tick() - t0 < CONVERT_WAIT do
        task.wait(0.25)
        if getBag() <= 0.02 then break end
        if not isMakingHoney() and tick() - t0 > 1 and getBag() < startBag then break end
    end
    print(string.format("[FARM] Convert done, bag now %.0f%%", getBag() * 100))
    return true
end
