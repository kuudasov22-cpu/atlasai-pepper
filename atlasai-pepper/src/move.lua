--[[ src/move.lua
 Ходьба по земле: Humanoid:MoveTo каждый кадр, направление к цели,
 проверка по расстоянию, шаг вбок при застревании, прыжок на уступе.
 Плюс проход по маршруту pepper_route.txt (координаты + флаги прыжка).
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
            st.sidestepPos = Vector3.new(pos.X, pos.Y, pos.Z) + perp * SIDESTEP_LENGTH + dir * 1.5
            st.sidestepFrames = 0
            pcall(function() hum:MoveTo(st.sidestepPos) end)
            return "stuck", st.sidestepPos
        end
    end

    return "moving"
end

-- Ходьба до точки. Лимит кадров = из дистанции и WalkSpeed, не из таймера.
-- onFrame(root) вызывается каждый кадр (клики/поворот). Стоп по running=false.
local function walkTo(target, arriveRadius, factor, onFrame, use3D)
    local hum = getHum()
    local root = getRoot()
    if not hum or not root or not target then return false end
    local speed = math.max(hum.WalkSpeed or 16, 8)
    local dist = (target - root.Position).Magnitude
    local maxFrames = math.ceil(((dist / speed) * (factor or WALK_TIME_FACTOR) + 0.75) * 60)
    local st = newStepper()
    local frames = 0
    local stuckStreak = 0
    local lastJumpFrame = -9999
    while frames < maxFrames and running do
        local res = moveStep(st, target, arriveRadius or FARM_ARRIVE_RADIUS, use3D)
        if res == "arrived" then return true end
        if res == "nochar" then return false end
        if res == "stuck" then
            stuckStreak = stuckStreak + 1
            -- Прыжок только если шаг вбок не помог 2 раза подряд и прошёл кулдаун
            if config.jumpAssist and stuckStreak >= JUMP_STUCK_NEEDED
                and (frames - lastJumpFrame) >= JUMP_COOLDOWN_FRAMES then
                local h = getHum()
                if h and not isAirborne(h) then
                    doJump(h)
                    lastJumpFrame = frames
                end
            end
        end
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

-- Проход по точкам маршрута от from до to с шагом step (+1 / -1)
local function followRoute(from, to, step, label)
    for i = from, to, step do
        if not running then return false end
        local p = routePoints[i]
        if p then
            local target = Vector3.new(p.x, p.y, p.z)
            local radius = p.jump and JUMP_ARRIVE_RADIUS or POINT_ARRIVE_RADIUS
            local st = newStepper()
            local hum = getHum()
            local root = getRoot()
            if not hum or not root then return false end
            local speed = math.max(hum.WalkSpeed or 16, 8)
            local dist = (target - root.Position).Magnitude
            local maxFrames = math.ceil(((dist / speed) * ROUTE_TIME_FACTOR + 1.5) * 60)
            local frames = 0
            local jumpTries = 0

            -- Прыжок ДО движения к точке с флагом jump
            if p.jump then
                doJump(hum)
                jumpTries = 1
                local airFrames = 0
                while airFrames < 8 and running do
                    task.wait()
                    hum = getHum()
                    if not hum or isAirborne(hum) then break end
                    airFrames = airFrames + 1
                end
                if hum and not isAirborne(hum) then
                    vimKey(Enum.KeyCode.Space, true)
                    task.wait()
                    vimKey(Enum.KeyCode.Space, false)
                end
            end

            while frames < maxFrames and running do
                hum = getHum()
                if not hum then break end
                local res = moveStep(st, target, radius, true)
                if res == "arrived" or res == "nochar" then break end
                if res == "stuck" and not isAirborne(hum) and jumpTries < 3 then
                    jumpTries = jumpTries + 1
                    doJump(hum)
                end
                frames = frames + 1
                task.wait()
            end
            if frames >= maxFrames and running then
                warn(string.format("[ROUTE] %s point %d/%d timeout, next point", label, i, to))
            end
        end
    end
    return true
end

-- Поворот персонажа лицом к центру поля (только поворот, без движения)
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
            walkTo(Vector3.new(p1.x, p1.y, p1.z), ROUTE_START_RADIUS, ROUTE_TIME_FACTOR, nil, true)
            idx = 1
        end
        if idx then
            state = "route to field"
            print(string.format("[ROUTE] to field from point %d/%d", idx, #routePoints))
            followRoute(idx, #routePoints, 1, "toField")
        end
    end

    if fieldCenter then
        state = "to field"
        walkTo(groundPoint(fieldCenter), FIELD_RADIUS * 0.6, ROUTE_TIME_FACTOR, nil, false)
    end
    root = getRoot()
    return root and fieldCenter and (root.Position - fieldCenter).Magnitude <= FIELD_RADIUS
end

local function travelToHive()
    local root = getRoot()
    if not root or not hivePos then return false end
    if (root.Position - hivePos).Magnitude <= 12 then return true end

    if config.routeTravel and #routePoints > 0 then
        local idx, d = nearestRouteIndex(root.Position)
        if idx then
            if d > 12 then
                local p = routePoints[idx]
                state = "to route"
                walkTo(Vector3.new(p.x, p.y, p.z), 6, ROUTE_TIME_FACTOR, nil, true)
            end
            if running and idx > 1 then
                state = "route to hive"
                print(string.format("[ROUTE] to hive from point %d/%d", idx, #routePoints))
                followRoute(idx, 1, -1, "toHive")
            end
        end
    end

    state = "to hive"
    walkTo(groundPoint(hivePos), 8, ROUTE_TIME_FACTOR, nil, false)
    root = getRoot()
    return root and (root.Position - hivePos).Magnitude <= 15
end
