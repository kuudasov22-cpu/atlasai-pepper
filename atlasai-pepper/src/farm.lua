--[[ src/farm.lua
 Фарм-цикл: автофарм мёда на Pepper Patch.
 Приоритеты (простой ИИ выбора цели): конверт при полной сумке → спринклеры →
 марки (Pollen/Honey Mark) → токены (Token Link, Inferno, бусты) →
 огонь/Inferno/Fire Mask → ближайшая необработанная группа цветов → паттерн.
 Всё перемещение — ходьба (Humanoid:MoveTo), без полётов.
]]

local function dwellFrames(count)
    for _ = 1, count do
        if not running then return end
        faceFieldCenter() -- только стоя: не мешает ходьбе
        doClick()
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

    if not hivePos then hivePos = getHivePos() end
    local onField = (root.Position - fieldCenter).Magnitude <= FIELD_RADIUS
    local bagFull = config.convert and getBag() >= (config.convertAt / 100 - 0.01)
    local nearHive = hivePos and (root.Position - hivePos).Magnitude <= 20

    -- Уже у улья с полной сумкой → конвертим сразу, без похода на поле
    if bagFull and nearHive and tick() >= convertBlockUntil then
        state = "converting"
        local ok = tryConvert()
        if ok then
            convertCount = convertCount + 1
            sprinklersPlaced = false
            return
        end
        convertBlockUntil = tick() + CONVERT_RETRY_DELAY
        print("[FARM] Convert failed — farming anyway")
        task.wait(0.4)
        return
    end

    -- Полная сумка на поле → идём к улью по маршруту, конверт, идём назад
    if bagFull and onField and tick() >= convertBlockUntil then
        print(string.format("[FARM] Bag full (%.0f%%) — going to hive", getBag() * 100))
        state = "to hive"
        if travelToHive() then
            task.wait(0.3)
            state = "converting"
            local ok = tryConvert()
            if ok then
                convertCount = convertCount + 1
            else
                convertBlockUntil = tick() + CONVERT_RETRY_DELAY
            end
            task.wait(0.4)
        else
            warn("[FARM] Could not reach hive — keep farming")
            convertBlockUntil = tick() + CONVERT_RETRY_DELAY
        end
        sprinklersPlaced = false
        if running and getBag() <= 0.04 then
            print("[FARM] Going back to Pepper Patch")
            travelToField()
        elseif running then
            print("[FARM] Bag not empty — staying at hive to retry convert")
        end
        return
    end

    -- Полная сумка, но мы между ульем и полем → идём к улью, не на поле
    if bagFull and not onField and not nearHive and tick() >= convertBlockUntil then
        state = "to hive"
        travelToHive()
        return
    end

    -- Полная сумка у улья, но конверт отложен — стоим у улья, не уходим с полной сумкой
    if bagFull and nearHive and tick() < convertBlockUntil then
        state = "waiting to convert"
        task.wait(0.3)
        return
    end

    if not onField then
        if not travelToField() then task.wait(0.3) end
        return
    end

    if config.sprinkler and not sprinklersPlaced then
        state = "sprinklers"
        placeSprinklers()
        sprinklersPlaced = true -- ставим один раз за визит, не зацикливаемся
        return
    end

    -- Бусты-марки: встаём в Pollen Mark / Honey Mark и стоим в нём, пока он есть
    if config.marks ~= false then
        local mark = findMark()
        if mark then
            state = "mark: " .. mark.kind
            print("[FARM] Standing in " .. mark.kind .. " mark")
            navTo(groundPoint(mark.position), 3.5, WALK_TIME_FACTOR, farmFrame, false)
            local mt0 = tick()
            while running and tick() - mt0 < 12 do
                local r = getRoot()
                if not r then break end
                if config.convert and getBag() >= (config.convertAt / 100 - 0.01) then break end
                local m = findMark()
                if not m then break end
                local mp = groundPoint(m.position)
                local flat = Vector3.new(r.Position.X - mp.X, 0, r.Position.Z - mp.Z).Magnitude
                if flat > 3 then
                    pcall(function() hum:MoveTo(mp) end)
                else
                    pcall(function() hum:MoveTo(r.Position) end)
                end
                faceFieldCenter()
                doClick()
                task.wait(CLICK_INTERVAL)
            end
            return
        end
    end

    -- Токены (Token Link первый, потом Inferno и бусты)
    if config.tokens then
        local token = findBestToken()
        if token then
            state = "token: " .. token.Name
            navTo(token.Position, TOKEN_ARRIVE_RADIUS, WALK_TIME_FACTOR, farmFrame, false)
            addToBlacklist(token.Position, 4)
            tokenCollected = tokenCollected + 1
            cachedToken = nil
            lastTokenScan = 0
            return
        end
    end

    -- Огонь / Inferno / Fire Mask (Ignite): стоим в огне, пока он есть.
    -- Огонь живёт 4 с и собирает пыльцу — надо стоять в нём и кликать.
    if config.fires then
        local flame = findNearestFlame()
        if flame then
            state = "fire/inferno"
            local fpos = flame.Position
            navTo(groundPoint(fpos), FLAME_ARRIVE_RADIUS, WALK_TIME_FACTOR, farmFrame, false)
            local ft0 = tick()
            while running and tick() - ft0 < 2.5 do
                local r = getRoot()
                if not r then break end
                if config.convert and getBag() >= (config.convertAt / 100 - 0.01) then break end
                local gp = groundPoint(fpos)
                local flat = Vector3.new(r.Position.X - gp.X, 0, r.Position.Z - gp.Z).Magnitude
                if flat > 2.5 then
                    pcall(function() hum:MoveTo(gp) end)
                else
                    pcall(function() hum:MoveTo(r.Position) end)
                end
                faceFieldCenter()
                doClick()
                task.wait(CLICK_INTERVAL)
            end
            return
        end
    end

    -- Adaptive: ближайшая группа цветов (ячейка поля) по оценке ИИ
    if config.pattern == "Adaptive" then
        local flower = pickFlower()
        if flower then
            local fp = flower.Position
            state = string.format("flower %.0f,%.0f", fp.X, fp.Z)
            navTo(groundPoint(fp), FLOWER_ARRIVE_RADIUS, WALK_TIME_FACTOR, farmFrame, false)
            addToBlacklist(fp, BLACKLIST_FLOWER_RADIUS)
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

    navTo(target, FARM_ARRIVE_RADIUS, WALK_TIME_FACTOR, farmFrame, false)

    if (config.pattern == "Center" or config.pattern == "Precise") and running then
        while running do
            local r = getRoot()
            if not r or not fieldCenter then break end
            if (r.Position - fieldCenter).Magnitude > FIELD_RADIUS then break end
            if config.tokens and findBestToken() then break end
            if config.convert and getBag() >= (config.convertAt / 100 - 0.01) then break end
            faceFieldCenter()
            doClick()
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
