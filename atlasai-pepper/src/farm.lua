--[[ src/farm.lua
 Фарм-цикл: автофарм мёда на Pepper Patch.
 Порядок приоритетов: конверт при полной сумке → спринклеры → токены (Inferno) →
 огонь/Inferno → Adaptive цветок → геометрический паттерн.
 Всё перемещение — ходьба (Humanoid:MoveTo), без полётов.
]]

local function dwellFrames(count)
    for _ = 1, count do
        if not running then return end
        farmFrame()
        task.wait(CLICK_INTERVAL)
    end
end

local function farmStep()
    local root = getRoot()
    local hum = getHum()
    if not root or not hum then task.wait(0.3); return end

    if not fieldCenter then
        if tick() - lastFieldSearch > 2 then
            lastFieldSearch = tick()
            refreshField()
        end
        if not fieldCenter then state = "no field"; task.wait(0.3); return end
    end

    local onField = (root.Position - fieldCenter).Magnitude <= FIELD_RADIUS

    -- Полная сумка на поле → идём к улью по маршруту, конверт, идём назад
    if config.convert and onField and getBag() >= (config.convertAt / 100 - 0.01) then
        print(string.format("[FARM] Bag full (%.0f%%) — going to hive", getBag() * 100))
        state = "to hive"
        travelToHive()
        if running then
            task.wait(0.6)
            state = "converting"
            if tryConvert() then convertCount = convertCount + 1 end
            task.wait(1.0)
        end
        sprinklersPlaced = false
        if running then
            print("[FARM] Convert done — going back to Pepper Patch")
            travelToField()
        end
        return
    end

    if not onField then
        travelToField()
        return
    end

    if config.sprinkler and not sprinklersPlaced then
        state = "sprinklers"
        placeSprinklers()
        sprinklersPlaced = true -- ставим один раз за визит, не зацикливаемся
        return
    end

    -- Токены (Inferno в приоритете)
    if config.tokens then
        local token = findBestToken()
        if token then
            state = "token: " .. token.Name
            walkTo(token.Position, TOKEN_ARRIVE_RADIUS, WALK_TIME_FACTOR, farmFrame, false)
            addToBlacklist(token.Position)
            tokenCollected = tokenCollected + 1
            cachedToken = nil
            lastTokenScan = 0
            return
        end
    end

    -- Огонь / Inferno
    if config.fires then
        local flame = findNearestFlame()
        if flame then
            state = "fire/inferno"
            walkTo(groundPoint(flame.Position), FLAME_ARRIVE_RADIUS, WALK_TIME_FACTOR, farmFrame, false)
            dwellFrames(4)
            return
        end
    end

    -- Adaptive: ближайший цветок по данным игры
    if config.pattern == "Adaptive" then
        local flower = pickFlower()
        if flower then
            local fp = flower.Position
            state = string.format("flower %.0f,%.0f", fp.X, fp.Z)
            walkTo(groundPoint(fp), FLOWER_ARRIVE_RADIUS, WALK_TIME_FACTOR, farmFrame, false)
            addToBlacklist(fp)
            dwellFrames(4)
            return
        end
        state = "Adaptive (pattern)"
    end

    -- Геометрический паттерн
    if #patternPoints == 0 then
        buildPattern()
        if #patternPoints == 0 then state = "no pattern"; task.wait(0.4); return end
    end
    if patternIndex > #patternPoints then patternIndex = 1 end
    local target = patternPoints[patternIndex]
    local shown = patternIndex
    patternIndex = patternIndex + 1
    if patternIndex > #patternPoints then patternIndex = 1 end
    state = string.format("%s %d/%d", config.pattern, shown, #patternPoints)

    walkTo(target, FARM_ARRIVE_RADIUS, WALK_TIME_FACTOR, farmFrame, false)

    if (config.pattern == "Center" or config.pattern == "Precise") and running then
        while running do
            local r = getRoot()
            if not r or not fieldCenter then break end
            if (r.Position - fieldCenter).Magnitude > FIELD_RADIUS then break end
            if config.tokens and findBestToken() then break end
            if config.convert and getBag() >= (config.convertAt / 100 - 0.01) then break end
            farmFrame()
            task.wait(CLICK_INTERVAL)
        end
    else
        dwellFrames(3)
    end
end

local function farmLoop()
    print("[FARM] farmLoop started")
    while running do
        local ok, err = pcall(farmStep)
        if not ok then
            warn("[FARM] farmStep error: " .. tostring(err))
            task.wait(0.3)
        end
    end
    print("[FARM] farmLoop ended")
    state = "idle"
end
