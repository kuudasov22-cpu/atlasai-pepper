--[[ src/move.lua
 Ходьба по земле: Humanoid:MoveTo каждый кадр, направление к цели,
 шаг вбок при застревании. Прыжок — только на точке маршрута с флагом jump,
 один раз, с земли и с паузой JUMP_COOLDOWN (без двойных прыжков).
]]

local function newStepper()
    return { checkPos = nil, frames = 0, side = 1, sidestepPos = nil, sidestepFrames = 0 }
end

local function resetStepper(st)
    st.checkPos = nil
    st.frames = 0
    st.sidestepPos = nil
    st.sidestepFrames = 0
end

-- Один кадр движения к цели. Возвращает: "arrived" | "moving" | "stuck" | "nochar"
local function moveStep(st, target, arriveRadius, use3D)
    local root = getRoot()
    local hum = getHum()
    if not root or not hum then return "nochar" end

    local pos = root.Position
    local delta = target - pos
    local flatDelta = Vector3.new(delta.X, 0, delta.Z)
    local flatDist = flatDelta.Magnitude
    local dist = use3D and delta.Magnitude or flatDist

    if dist <= arriveRadius then
        pcall(function() hum:MoveTo(pos) end)
        resetStepper(st)
        return "arrived"
    end

    if st.sidestepPos then
        st.sidestepFrames = st.sidestepFrames + 1
        local sd = Vector3.new(st.sidestepPos.X - pos.X, 0, st.sidestepPos.Z - pos.Z).Magnitude
        if sd <= 1.5 or st.sidestepFrames >= SIDESTEP_FRAMES then
            st.sidestepPos = nil
            st.checkPos = pos
            st.frames = 0
            st.arrivedCount = (st.arrivedCount or 0) + 1
        else
            pcall(function() hum:MoveTo(st.sidestepPos) end)
            return "moving"
        end
    end

    hum:MoveTo(target)

    if not st.checkPos then st.checkPos = pos; st.frames = 0 end
    st.frames = st.frames + 1
    if st.frames >= STUCK_CHECK_FRAMES then
        local moved = Vector3.new(pos.X - st.checkPos.X, 0, pos.Z - st.checkPos.Z).Magnitude
        st.checkPos = pos
        st.frames = 0
        if moved < STUCK_MIN_MOVE and flatDist > 0.01 then
            local dir = flatDelta.Unit
            local perp = Vector3.new(-dir.Z, 0, dir.X) * st.side
            st.side = -st.side
            -- чем больше попыток обхода, тем шире шаг вбок
            local extra = math.min((st.arrivedCount or 0) + 1, 3)
            st.sidestepPos = Vector3.new(pos.X, pos.Y, pos.Z) + perp * (SIDESTEP_LENGTH * extra * 0.7) + dir * 1.5
            st.sidestepFrames = 0
            pcall(function() hum:MoveTo(st.sidestepPos) end)
            return "stuck", st.sidestepPos
        end
    end

    return "moving"
end

-- Ходьба до точки. Лимит кадров = из дистанции и WalkSpeed, не из таймера.
-- onFrame(root) вызывается каждый кадр (клики). Стоп по running=false.
local function walkTo(target, arriveRadius, factor, onFrame, use3D)
    local hum = getHum()
    local root = getRoot()
    if not hum or not root or not target then return false end
    local speed = math.max(hum.WalkSpeed or 16, 8)
    local dist = (target - root.Position).Magnitude
    local maxFrames = math.ceil(((dist / speed) * (factor or WALK_TIME_FACTOR) + 0.75) * 60)
    local st = newStepper()
    local frames = 0
    while frames < maxFrames and running do
        local res = moveStep(st, target, arriveRadius or FARM_ARRIVE_RADIUS, use3D)
        if res == "arrived" then return true end
        if res == "nochar" then return false end
        if onFrame then
            local r = getRoot()
            if r then onFrame(r) end
        end
        frames = frames + 1
        task.wait()
    end
    resetStepper(st)
    return false
end

-- Ходьба с обходом стен: A* по сетке (navPlan), затем MoveTo по точкам пути.
-- Если A* не смог (нет Raycast или цель слишком далеко) — обычная ходьба напрямую.
local function navTo(target, arriveRadius, factor, onFrame, use3D)
    local arrive = arriveRadius or FARM_ARRIVE_RADIUS
    local root = getRoot()
    local hum = getHum()
    if not root or not hum or not target then return false end

    local function flatDist(a, b)
        return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
    end
    if flatDist(target, root.Position) <= arrive then return true end

    local factorN = factor or WALK_TIME_FACTOR
    local attempts = 0
    local replans = 0
    local noProgress = 0
    local lastPlanPos = nil

    while running and attempts < 4 and replans < 10 do
        attempts = attempts + 1
        root = getRoot()
        hum = getHum()
        if not root or not hum then return false end
        local pos = root.Position
        if flatDist(target, pos) <= arrive then return true end

        local path = navPlan(pos, target)
        if not path or #path == 0 then
            -- A* не смог: идём напрямую старым способом
            return walkTo(target, arrive, factorN, onFrame, use3D)
        end

        if lastPlanPos and flatDist(pos, lastPlanPos) < 2 then
            noProgress = noProgress + 1
        else
            noProgress = 0
        end
        lastPlanPos = pos
        if noProgress >= 3 then
            return false
        end

        local speed = math.max(hum.WalkSpeed or 16, 8)
        local pathLen = 0
        local prev = pos
        for _, p in ipairs(path) do
            pathLen = pathLen + flatDist(p, prev)
            prev = p
        end
        local frames = 0
        local maxFrames = math.ceil(((pathLen / speed) * factorN + 4) * 60)

        local idx = 1
        local st = newStepper()
        local stuckCount = 0
        local reached = false

        while frames < maxFrames and running do
            root = getRoot()
            hum = getHum()
            if not root or not hum then return false end
            pos = root.Position
            if flatDist(target, pos) <= arrive then
                pcall(function() hum:MoveTo(pos) end)
                return true
            end

            local wp = path[idx]
            if not wp then
                reached = true
                break
            end

            if flatDist(wp, pos) <= 2.2 then
                idx = idx + 1
                st = newStepper()
                stuckCount = 0
            else
                -- уступ впереди: один прыжок с земли, с паузой JUMP_COOLDOWN
                if wp.Y > pos.Y + 1.4 and not isAirborne(hum) and tick() - lastJump >= JUMP_COOLDOWN then
                    lastJump = tick()
                    pcall(function() hum.Jump = true end)
                end
                local res = moveStep(st, wp, 1.6, false)
                if res == "arrived" then
                    idx = idx + 1
                    st = newStepper()
                    stuckCount = 0
                elseif res == "nochar" then
                    return false
                elseif res == "stuck" then
                    stuckCount = stuckCount + 1
                    if not isAirborne(hum) and tick() - lastJump >= JUMP_COOLDOWN then
                        lastJump = tick()
                        pcall(function() hum.Jump = true end)
                    end
                    if stuckCount >= 3 then break end
                end
            end

            if onFrame then onFrame(root) end
            frames = frames + 1
            task.wait()
        end

        if not running then return false end
        root = getRoot()
        if root and flatDist(target, root.Position) <= arrive + 1 then
            local h = getHum()
            if h and root then pcall(function() h:MoveTo(root.Position) end) end
            return true
        end
        if reached then
            -- дошли до конца пути, но цель чуть дальше: ещё один короткий план
            replans = replans + 1
            attempts = attempts - 1
        else
            -- застряли или вышло время: перепланируем от текущей позиции
            replans = replans + 1
            attempts = attempts - 1
            task.wait(0.05)
        end
    end
    return false
end

-- ============ МАРШРУТ ============
local function loadRoute()
    local ok, content = pcall(function() return readfile(ROUTE_FILE) end)
    if not ok or not content or content == "" then
        print("[ROUTE] No route file " .. ROUTE_FILE .. " — travel by straight walk")
        routePoints = {}
        return false
    end
    routePoints = {}
    for line in content:gmatch("[^\r\n]+") do
        local x, y, z, j = line:match("([%-%d%.]+),([%-%d%.]+),([%-%d%.]+),([01])")
        if x then
            table.insert(routePoints, {
                x = tonumber(x), y = tonumber(y), z = tonumber(z), jump = (j == "1"),
            })
        end
    end
    local jumps = 0
    for _, p in ipairs(routePoints) do if p.jump then jumps = jumps + 1 end end
    print(string.format("[ROUTE] Loaded %d points (%d jump) from %s", #routePoints, jumps, ROUTE_FILE))
    return #routePoints > 0
end

local function nearestRouteIndex(pos)
    local best, bestD = nil, math.huge
    for i, p in ipairs(routePoints) do
        local d = (Vector3.new(p.x, p.y, p.z) - pos).Magnitude
        if d < bestD then bestD = d; best = i end
    end
    return best, bestD
end

-- Один прыжок: только с земли и не чаще JUMP_COOLDOWN.
local function routeJump(hum)
    if not hum then return false end
    if isAirborne(hum) then return false end
    if tick() - lastJump < JUMP_COOLDOWN then return false end
    lastJump = tick()
    pcall(function() hum.Jump = true end)
    return true
end

-- Проход по точкам маршрута от from до to с шагом step (+1 / -1).
-- Возвращает true, если маршрут пройден, false — если застряли (тогда идём напрямую).
local function followRoute(from, to, step, label)
    local fails = 0
    local i = from
    local guard = 0
    while guard < 400 do
        guard = guard + 1
        if not running then return false end
        if (step > 0 and i > to) or (step < 0 and i < to) then break end
        -- Идём к улью: остановиться у своего улья, не проходить мимо к соседнему
        if step < 0 and hivePos then
            local hr = getRoot()
            if hr and (hr.Position - hivePos).Magnitude <= HIVE_ARRIVE_RADIUS then
                return true
            end
        end
        local p = routePoints[i]
        if p then
            local target = Vector3.new(p.x, p.y, p.z)
            local radius = p.jump and JUMP_ARRIVE_RADIUS or POINT_ARRIVE_RADIUS

            -- Прыжок на точке с флагом jump: один раз, без повторов и без Space.
            if p.jump then
                local hum = getHum()
                if hum then
                    routeJump(hum)
                    local airFrames = 0
                    while airFrames < 6 and running do
                        task.wait()
                        hum = getHum()
                        if not hum or isAirborne(hum) then break end
                        airFrames = airFrames + 1
                    end
                end
            end

            -- Идём к точке по A*-сетке: стены и углы обходятся, а не таранятся.
            local ok = navTo(target, radius, ROUTE_TIME_FACTOR, nil, false)
            if not ok and running then
                local hum = getHum()
                if hum then routeJump(hum) end
                task.wait(0.15)
                ok = navTo(target, radius + 2, ROUTE_TIME_FACTOR, nil, false)
            end

            if ok or not running then
                fails = 0
            else
                warn(string.format("[ROUTE] %s point %d/%d skipped", label, i, to))
                fails = fails + 1
                if fails >= 3 then
                    -- Три точки подряд не дались: прыгаем к опорной точке дальше по маршруту.
                    local skipTo = i + step * 4
                    local done = false
                    if (step > 0 and skipTo <= to) or (step < 0 and skipTo >= to) then
                        local fp = routePoints[skipTo]
                        if fp then
                            local ft = Vector3.new(fp.x, fp.y, fp.z)
                            if navTo(ft, POINT_ARRIVE_RADIUS + 3, ROUTE_TIME_FACTOR, nil, false) then
                                i = skipTo
                                fails = 0
                                done = true
                            end
                        end
                    end
                    if not done then
                        warn(string.format("[ROUTE] %s: stuck near point %d — walking direct", label, i))
                        return false
                    end
                end
            end
        end
        i = i + step
    end
    return true
end

-- Поворот персонажа лицом к центру поля.
-- Вызывать только когда персонаж стоит (в dwell), не во время ходьбы.
local function faceFieldCenter()
    if not config.faceCenter then return end
    local root = getRoot()
    if not root or not fieldCenter then return end
    local pos = root.Position
    local look = Vector3.new(fieldCenter.X, pos.Y, fieldCenter.Z)
    if Vector3.new(look.X - pos.X, 0, look.Z - pos.Z).Magnitude < 2 then return end
    pcall(function() root.CFrame = CFrame.lookAt(pos, look) end)
end

local function travelToField()
    local root = getRoot()
    if not root or not fieldCenter then return false end
    if (root.Position - fieldCenter).Magnitude <= FIELD_RADIUS then return true end

    if config.routeTravel and #routePoints > 0 then
        local idx, d = nearestRouteIndex(root.Position)
        if idx and d > 12 then
            local p1 = routePoints[1]
            state = "to route start"
            navTo(Vector3.new(p1.x, p1.y, p1.z), ROUTE_START_RADIUS, ROUTE_TIME_FACTOR, nil, false)
            idx = 1
        end
        if idx then
            state = "route to field"
            print(string.format("[ROUTE] to field from point %d/%d", idx, #routePoints))
            followRoute(idx, #routePoints, 1, "toField")
        end
    end

    root = getRoot()
    if root and (root.Position - fieldCenter).Magnitude <= FIELD_RADIUS then return true end

    -- Прямой заход в поле (с повтором при застревании)
    for _ = 1, 2 do
        if not running then break end
        state = "to field"
        if navTo(groundPoint(fieldCenter), FIELD_RADIUS * 0.6, ROUTE_TIME_FACTOR + 1, nil, false) then break end
        root = getRoot()
        if root and (root.Position - fieldCenter).Magnitude <= FIELD_RADIUS then break end
    end
    root = getRoot()
    return root and fieldCenter and (root.Position - fieldCenter).Magnitude <= FIELD_RADIUS
end

local function travelToHive()
    local root = getRoot()
    if not root or not hivePos then return false end
    if (root.Position - hivePos).Magnitude <= HIVE_ARRIVE_RADIUS then return true end

    if config.routeTravel and #routePoints > 0 then
        local idx, d = nearestRouteIndex(root.Position)
        if idx then
            if d > 12 then
                local p = routePoints[idx]
                state = "to route"
                navTo(Vector3.new(p.x, p.y, p.z), 6, ROUTE_TIME_FACTOR, nil, false)
            end
            -- Конец маршрута — точка, ближайшая к своему улью (а не всегда точка 1)
            local hiveIdx = nearestRouteIndex(hivePos)
            local endIdx = 1
            if hiveIdx then endIdx = math.min(hiveIdx, idx) end
            if running and idx > endIdx then
                state = "route to hive"
                print(string.format("[ROUTE] to hive from point %d/%d (stop at %d)", idx, #routePoints, endIdx))
                followRoute(idx, endIdx, -1, "toHive")
            end
        end
    end

    state = "to hive"
    for _ = 1, 2 do
        if not running then break end
        root = getRoot()
        if root and (root.Position - hivePos).Magnitude <= HIVE_ARRIVE_RADIUS then break end
        if navTo(groundPoint(hivePos), 8, ROUTE_TIME_FACTOR + 1, nil, false) then break end
        root = getRoot()
        if root and (root.Position - hivePos).Magnitude <= HIVE_ARRIVE_RADIUS + 2 then break end
    end
    root = getRoot()
    return root and (root.Position - hivePos).Magnitude <= HIVE_ARRIVE_RADIUS + 4
end
