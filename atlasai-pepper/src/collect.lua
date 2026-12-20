--[[ src/collect.lua
 Клики инструментом, токены (Inferno в приоритете), огонь/Inferno,
 спринклеры (слот 3, 3 штуки), конверт у улья (кнопка Make Honey).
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

-- Каждый кадр движения/фарма: только удар инструментом.
-- Поворот через CFrame делается отдельно (faceFieldCenter), когда персонаж стоит:
-- если менять CFrame каждый кадр при ходьбе, персонаж дёргается на месте.
local function farmFrame()
    doClick()
end

-- ============ ТОКЕНЫ ============
local function tokenPart(obj)
    if obj:IsA("BasePart") then return obj end
    if obj:IsA("Model") then
        if obj.PrimaryPart then return obj.PrimaryPart end
        return obj:FindFirstChildWhichIsA("BasePart", true)
    end
    return nil
end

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
        local part = tokenPart(obj)
        if part then
            local tp = part.Position
            local dist = (tp - rootPos).Magnitude
            local distToField = fieldCenter and (tp - fieldCenter).Magnitude or 999
            if dist <= TOKEN_RADIUS and distToField <= FIELD_SCAN_RADIUS then
                if not isBlacklisted(tp) then
                    local prio = getTokenPriority(obj.Name)
                    -- Приоритет важнее расстояния: Token Link > Inferno > бусты и т.д.
                    local score = prio * 3 - dist * 0.3 + distToField * 0.1
                    if score > bestScore then
                        bestScore = score
                        best = part
                    end
                end
            end
        end
    end
    cachedToken = best
    return best
end

-- ============ ОГОНЬ / INFERNO ============
-- Огонь игрока лежит в workspace.PlayerFlames (scythe, Fire/Demon Bee, Inferno).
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

-- ============ МАРКИ-БУСТЫ (Pollen Mark / Honey Mark) ============
-- Марк — объект на поле (живёт ~7 с). В нём надо стоять: даёт бафф на сбор/конверт.
local function markKind(name)
    local l = name:lower()
    if l:find("pollen", 1, true) and l:find("mark", 1, true) then return "pollen" end
    if l:find("honey", 1, true) and l:find("mark", 1, true) then return "honey" end
    return nil
end

local function findMark()
    if tick() - lastMarkScan < 0.35 then return cachedMark end
    lastMarkScan = tick()
    cachedMark = nil
    local root = getRoot()
    if not root then return nil end
    local rootPos = root.Position
    local best, bestDist = nil, math.huge
    local function consider(obj)
        if obj:IsA("BasePart") then
            local kind = markKind(obj.Name)
            if kind then
                local p = obj.Position
                local distToField = fieldCenter and (p - fieldCenter).Magnitude or 999
                if distToField <= FIELD_SCAN_RADIUS then
                    local d = (p - rootPos).Magnitude
                    if d < bestDist then
                        bestDist = d
                        best = { part = obj, position = p, kind = kind }
                    end
                end
            end
        end
    end
    for _, obj in ipairs(workspace:GetChildren()) do
        pcall(function()
            local l = obj.Name:lower()
            if l:find("mark", 1, true) then
                if obj:IsA("BasePart") then
                    consider(obj)
                else
                    for _, d in ipairs(obj:GetDescendants()) do consider(d) end
                end
            elseif obj:IsA("Folder") and (l:find("effect", 1, true) or l:find("token", 1, true)) then
                for _, d in ipairs(obj:GetChildren()) do consider(d) end
            end
        end)
    end
    cachedMark = best
    return best
end

-- ============ СПРИНКЛЕРЫ (слот 3, 3 золотых штуки) ============
-- Прыжок с земли для установки спринклера в воздухе.
-- Возвращает true, если персонаж оторвался от земли.
local function jumpForSprinkler()
    local hum = getHum()
    if not hum then return false end
    if isAirborne(hum) then return true end
    local jw = tick()
    while running and tick() - jw < JUMP_COOLDOWN + 0.5 do
        hum = getHum()
        if not hum then return false end
        if isAirborne(hum) then return true end
        if tick() - lastJump >= JUMP_COOLDOWN then
            lastJump = tick()
            pcall(function() hum.Jump = true end)
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
            vimKey(Enum.KeyCode.Space, true)
            task.wait(0.05)
            vimKey(Enum.KeyCode.Space, false)
            local aw = tick()
            while running and tick() - aw < 0.6 do
                task.wait(0.03)
                hum = getHum()
                if not hum or isAirborne(hum) then return true end
            end
        end
        task.wait(0.05)
    end
    return isAirborne(getHum())
end
-- Поставить спринклер: активировать инструмент (слот 3) или клик в центр экрана.
local function placeSprinklerClick()
    local char = getChar()
    local tool = char and char:FindFirstChildOfClass("Tool")
    if tool then
        local ok = pcall(function() tool:Activate() end)
        if ok then return end
    end
    local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
    if not vp then return end
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 0, true, game, 0)
    end)
    task.wait(0.04)
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(vp.X / 2, vp.Y / 2, 0, false, game, 0)
    end)
end

-- Первый спринклер — с земли. Второй и третий — в прыжке (иначе игра пишет
-- "слишком близко" и не даёт поставить 3 золотых спринклера).
local function placeSprinklers()
    if not fieldCenter then return false end
    local root = getRoot()
    if not root then return false end
    if (root.Position - fieldCenter).Magnitude > FIELD_RADIUS + 15 then return false end
    -- Кольцо шире, чем раньше: спринклеры стоят далеко друг от друга
    local ring = 10
    if fieldInfo then
        ring = math.clamp(math.min(
            (fieldInfo.maxX - fieldInfo.minX) / 2,
            (fieldInfo.maxZ - fieldInfo.minZ) / 2) * 0.5, 8, 20)
    end
    for i = 0, 2 do
        if not running then return true end
        local a = math.rad(90 + 120 * i)
        local target = groundPoint(Vector3.new(
            fieldCenter.X + math.cos(a) * ring,
            fieldCenter.Y,
            fieldCenter.Z + math.sin(a) * ring))
        -- Идём БЕЗ кликов: иначе старый спринклер в руке ставится на ходу
        navTo(target, FARM_ARRIVE_RADIUS + 1, WALK_TIME_FACTOR, nil, false)
        if not running then return true end

        -- Выбрать слот 3 (спринклер)
        vimKey(Enum.KeyCode.Three, true)
        task.wait(0.05)
        vimKey(Enum.KeyCode.Three, false)
        task.wait(0.25)

        if i > 0 then
            -- 2-й и 3-й: СНАЧАЛА прыжок, потом ставим (только в воздухе)
            local airborne = jumpForSprinkler()
            if not airborne then
                warn("[FARM] Sprinkler jump failed — placing on ground")
            end
            task.wait(0.05)
        end

        placeSprinklerClick()
        task.wait(0.2)

        -- Дождаться приземления перед следующей точкой
        local lw = tick()
        while running and tick() - lw < 1.5 do
            local h = getHum()
            if not h or not isAirborne(h) then break end
            task.wait(0.05)
        end
    end
    print("[FARM] 3 golden sprinklers placed (1st ground, 2nd and 3rd in jump)")
    return true
end

-- ============ КОНВЕРТ ============
-- В BSS конверт — кнопка PlayerGui.ScreenGui.ActivateButton ("Make Honey").
-- Пока идёт конверт, в ней текст "Stop Making Honey".
local function buttonText(btn)
    if not btn then return "" end
    local tb = btn:FindFirstChild("TextBox", true)
    if tb then return tostring(tb.Text) end
    local tl = btn:FindFirstChild("TextLabel", true)
    if tl then return tostring(tl.Text) end
    local ok, t = pcall(function() return btn.Text end)
    return ok and tostring(t) or ""
end

local function getHoneyButton()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end
    local b = pg:FindFirstChild("ActivateButton", true)
    if b and b:IsA("GuiButton") then return b end
    -- резерв: ищем любую кнопку с текстом Make Honey / Stop Making Honey
    local ok, found = pcall(function()
        for _, d in ipairs(pg:GetDescendants()) do
            if d:IsA("GuiButton") then
                local txt = buttonText(d):lower()
                if txt:find("make honey") or txt:find("stop making honey") then
                    return d
                end
            end
        end
        return nil
    end)
    if ok then return found end
    return nil
end

local function isMakingHoney()
    local txt = buttonText(getHoneyButton()):lower()
    return txt:find("stop") ~= nil
end

-- Способ 1: клик мышью через VirtualInputManager (с наведением курсора)
local function clickHoneyButton(btn)
    local pos = btn.AbsolutePosition + btn.AbsoluteSize / 2
    pcall(function()
        VirtualInputManager:SendMouseMovementEvent(pos.X, pos.Y, 0)
    end)
    task.wait(0.03)
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 0)
    end)
    task.wait(0.07)
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 0)
    end)
    return true
end

-- Способ 2 (резерв для Xeno): вызвать обработчики кнопки напрямую.
-- getconnections / firesignal — функции исполнителя (sUNC). Если их нет — пропускаем.
local function fireButtonSignals(btn)
    local fired = false
    if type(getconnections) == "function" then
        for _, evName in ipairs({ "MouseButton1Click", "Activated", "MouseButton1Down", "InputBegan" }) do
            local ok, ev = pcall(function() return btn[evName] end)
            if ok and ev then
                local ok2, conns = pcall(getconnections, ev)
                if ok2 and type(conns) == "table" then
                    for _, c in ipairs(conns) do
                        local fn = c and c.Function
                        if type(fn) == "function" then
                            pcall(fn)
                            fired = true
                        end
                    end
                end
            end
        end
    end
    if type(firesignal) == "function" then
        pcall(firesignal, btn.Activated)
        pcall(firesignal, btn.MouseButton1Click)
        fired = true
    end
    return fired
end

-- Способ 3: клавиша E (ProximityPrompt улья)
local function pressE()
    vimKey(Enum.KeyCode.E, true)
    task.wait(0.12)
    vimKey(Enum.KeyCode.E, false)
end

local function tryConvert()
    if not isMakingHoney() then
        local btn = getHoneyButton()
        if btn then print("[FARM] Hive button text: " .. buttonText(btn)) end
        local startBag = getBag()
        local method = "none"

        -- 1) клик мышью через VirtualInputManager
        if btn then
            clickHoneyButton(btn)
            method = "VIM click"
        end
        local t0 = tick()
        while tick() - t0 < 0.45 and running do
            task.wait(0.08)
            if isMakingHoney() or getBag() < startBag - 0.01 then break end
        end

        -- 2) резерв: напрямую вызвать обработчики кнопки
        if running and not isMakingHoney() and getBag() >= startBag - 0.01 and btn then
            local fired = fireButtonSignals(btn)
            if fired then method = "button handlers" end
            t0 = tick()
            while tick() - t0 < 0.45 and running do
                task.wait(0.08)
                if isMakingHoney() or getBag() < startBag - 0.01 then break end
            end
        end

        -- 3) резерв: клавиша E
        if running and not isMakingHoney() and getBag() >= startBag - 0.01 then
            pressE()
            method = "key E"
        end

        local started = false
        t0 = tick()
        while tick() - t0 < 3 and running do
            task.wait(0.1)
            if isMakingHoney() then started = true; break end
            if getBag() < startBag - 0.02 then started = true; break end
        end
        if not started then
            warn("[FARM] Convert did not start (button=" .. tostring(btn ~= nil) .. ", method=" .. method .. ")")
            return false
        end
        print("[FARM] Convert started via " .. method)
    else
        print("[FARM] Convert already running — waiting")
    end

    -- Ждём, пока сумка реально опустеет (до CONVERT_WAIT секунд).
    local lastBag = getBag()
    local stable = 0
    local t0 = tick()
    while running and tick() - t0 < CONVERT_WAIT do
        task.wait(0.25)
        local b = getBag()
        if b <= 0.01 then break end
        if b < lastBag - 0.002 then
            lastBag = b
            stable = 0
        else
            stable = stable + 0.25
            -- сумка стоит на месте 6 с и конверт не идёт — считаем, что закончили
            if stable >= 6 and not isMakingHoney() then break end
        end
    end
    local finalBag = getBag()
    if finalBag <= 0.03 then
        print(string.format("[FARM] Convert done, bag now %.0f%%", finalBag * 100))
        return true
    end
    warn(string.format("[FARM] Convert not finished, bag still %.0f%%", finalBag * 100))
    return false
end
