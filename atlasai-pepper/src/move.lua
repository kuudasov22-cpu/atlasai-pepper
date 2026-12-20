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

-- Один прыжок: только с земли и не чаще JUMP_COOLDOWN (без двойных прыжков).
-- Способы по очереди, пока персонаж не оторвался от земли:
-- 1) hum.Jump, 2) ChangeState(Jumping), 3) клавиша Space через VirtualInputManager.
local function routeJump(hum)
    if not hum then return false end
    if isAirborne(hum) then return false end
    if tick() - lastJump < JUMP_COOLDOWN then return false end
    lastJump = tick()
    pcall(function() hum.Jump = true end)
    task.wait(0.06)
    local h = getHum()
    if not running or not h or isAirborne(h) then return true end
    pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end)
    task.wait(0.06)
    h = getHum()
    if not running or not h or isAirborne(h) then return true end
    vimKey(Enum.KeyCode.Space, true)
    task.wait(0.06)
    vimKey(Enum.KeyCode.Space, false)
    return true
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
            -- Цель выше нас (уступ/угол): прыгаем, прижимаясь к цели, без шага вбок.
            -- Если прыжок не помог, следующий срыв застревания даст шаг вбок.
            if target.Y > pos.Y + 2.0 and routeJump(hum) then
                pcall(function() hum:MoveTo(target) end)
                st.checkPos = pos
                st.frames = 0
                return "stuck"
            end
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

-- Ходьба к цели: сначала прямо (walkTo), при застревании — обход через A*.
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

    -- 1) Идём напрямую: быстро и без остановок (в поле стен нет)
    if walkTo(target, arrive, math.min(factorN, 1.6), onFrame, use3D) then return true end
    if not running then return false end

    -- 2) Застряли: A* обход по сетке (до 2 попыток)
    local attempts = 0
    while running and attempts < 2 do
        attempts = attempts + 1
        root = getRoot()
        hum = getHum()
        if not root or not hum then return false end
        local pos = root.Position
        if flatDist(target, pos) <= arrive then return true end

        local path = navPlan(pos, target)
        if not path or #path == 0 then return false end

        local speed = math.max(hum.WalkSpeed or 16, 8)
        local pathLen = 0
        local prev = pos
        for _, p in ipairs(path) do
            pathLen = pathLen + flatDist(p, prev)
            prev = p
        end
        local frames = 0
        local maxFrames = math.ceil(((pathLen / speed) * factorN + 2) * 60)

        local idx = 1
        local st = newStepper()
        local stuckCount = 0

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
            if not wp then break end

            if flatDist(wp, pos) <= 2.2 then
                idx = idx + 1
                st = newStepper()
                stuckCount = 0
            else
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
    end
    root = getRoot()
    return root and flatDist(target, root.Position) <= arrive + 1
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

-- ============ ПРЫЖОК В УГОЛ (группа прыжковых точек = один прыжок) ============
-- В маршруте полёт записан 2-3 точками с флагом jump. Это ОДИН прыжок:
-- разбег в точке до группы, приземление в последней точке группы.
-- Бот идёт точно в точку разбега, разбегается в сторону приземления, прыгает
-- с земли (один раз, без двойного) и в полёте прижимается к точке приземления —
-- так он заходит в угол и забирается на уступ. Шаг вбок не делается.
local function jumpGroup(tk, ld, topY)
    if not tk or not ld then return false end
    local tkx, tkz, tky = tk.x, tk.z, tk.y
    local ldx, ldz, ldy = ld.x, ld.z, ld.y
    local needY = math.max(ldy, topY or ldy) - 1.5
    local rise = math.max(needY - tky, 0)
    local maxJumps = math.clamp(math.ceil(rise / 11) + 1, 1, 3)
    local attempts = 0
    local drift = false -- после неудачной попытки прыгаем от стены, не возвращаясь в разбег
    local phase = "toTakeoff" -- toTakeoff | air | onTop
    local runStart = nil
    local pressPos = nil
    local pressT = 0
    local airStart = 0
    local airOK = false
    local t0 = tick()
    local maxTime = 3 + maxJumps * (JUMP_COOLDOWN + 1.5) + 6
    print(string.format("[ROUTE] climb jump %.1f,%.1f,%.1f -> %.1f,%.1f,%.1f (need Y %.1f, max %d)",
        tkx, tky, tkz, ldx, ldy, ldz, needY, maxJumps))

    while running and tick() - t0 < maxTime do
        local root = getRoot()
        local hum = getHum()
        if not root or not hum then return false end
        local pos = root.Position
        local flatTake = Vector3.new(tkx - pos.X, 0, tkz - pos.Z).Magnitude
        local flatLand = Vector3.new(ldx - pos.X, 0, ldz - pos.Z).Magnitude

        if phase == "air" then
            if isAirborne(hum) then
                airOK = true
                -- в полёте: прижимаемся к точке приземления (в угол)
                pcall(function() hum:MoveTo(Vector3.new(ldx, pos.Y, ldz)) end)
            elseif tick() - airStart < 0.5 then
                -- прыжок только начался: ждём отрыва и жмём к приземлению
                pcall(function() hum:MoveTo(Vector3.new(ldx, pos.Y, ldz)) end)
            elseif pos.Y >= needY then
                phase = "onTop"
            else
                -- приземлились, но не на верху: ещё прыжок
                print(string.format("[ROUTE] jump #%d landed at Y %.1f (need %.1f), air=%s",
                    attempts, pos.Y, needY, tostring(airOK)))
                if attempts >= maxJumps then break end
                drift = true
                phase = "toTakeoff"
                runStart = nil
                pressPos = nil
            end
        elseif phase == "onTop" then
            if flatLand <= CLIMB_ARRIVE_RADIUS then
                pcall(function() hum:MoveTo(pos) end)
                print(string.format("[ROUTE] climb jump ok, Y %.1f (need %.1f)", pos.Y, needY))
                return true
            end
            pcall(function() hum:MoveTo(Vector3.new(ldx, pos.Y, ldz)) end)
        else -- toTakeoff
            if not drift and flatTake > CLIMB_TAKEOFF_RADIUS then
                -- идём точно в точку разбега (без шага вбок)
                runStart = nil
                pressPos = nil
                pcall(function() hum:MoveTo(Vector3.new(tkx, pos.Y, tkz)) end)
            elseif isAirborne(hum) then
                pcall(function() hum:MoveTo(Vector3.new(ldx, pos.Y, ldz)) end)
            elseif tick() - lastJump < JUMP_COOLDOWN then
                -- пауза между прыжками
                runStart = nil
                pressPos = nil
                pcall(function()
                    if drift then hum:MoveTo(pos)
                    else hum:MoveTo(Vector3.new(tkx, pos.Y, tkz)) end
                end)
            else
                -- разбег в сторону приземления (в угол/в стену)
                pcall(function() hum:MoveTo(Vector3.new(ldx, pos.Y, ldz)) end)
                if not runStart then
                    runStart = tick()
                    pressPos = pos
                    pressT = tick()
                end
                local moved = Vector3.new(pos.X - pressPos.X, 0, pos.Z - pressPos.Z).Magnitude
                if moved >= 1.0 then pressPos = pos; pressT = tick() end
                local pressed = tick() - pressT >= 0.25 -- упёрлись в стену/угол
                if tick() - runStart >= CLIMB_RUNUP_TIME or pressed then
                    if routeJump(hum) then
                        attempts = attempts + 1
                        airOK = false
                        phase = "air"
                        airStart = tick()
                        runStart = nil
                        pressPos = nil
                        print(string.format("[ROUTE] jump #%d from %.1f,%.1f,%.1f, land dist %.1f, pressed=%s",
                            attempts, pos.X, pos.Y, pos.Z, flatLand, tostring(pressed)))
                    end
                end
            end
        end
        task.wait()
    end
    local r = getRoot()
    warn(string.format("[ROUTE] climb jump FAILED: Y %.1f (need %.1f), attempts %d/%d, pos %.1f,%.1f,%.1f",
        r and r.Position.Y or -1, needY, attempts, maxJumps,
        r and r.Position.X or 0, r and r.Position.Y or 0, r and r.Position.Z or 0))
    return false
end

-- Последняя точка группы подряд идущих прыжковых точек от i в направлении step.
-- Группа рвётся, если прыжок стал бы длиннее CLIMB_MAX_SPAN или выше CLIMB_MAX_RISE.
local function jumpGroupEnd(i, to, step)
    local tk = routePoints[i - step] or routePoints[i]
    local last = i
    while true do
        local nb = last + step
        if (step > 0 and nb > to) or (step < 0 and nb < to) then break end
        local nxt = routePoints[nb]
        if not nxt or not nxt.jump then break end
        local span = Vector3.new(nxt.x - tk.x, 0, nxt.z - tk.z).Magnitude
        local rise = nxt.y - tk.y
        if span > CLIMB_MAX_SPAN or rise > CLIMB_MAX_RISE then break end
        last = nb
    end
    return last
end

-- Проход по точкам маршрута от from до to с шагом step (+1 / -1).
-- Обычные точки — прямой ход (walkTo). Группа прыжковых точек — один прыжок
-- (jumpGroup: разбег → прыжок в угол → приземление). При неудаче — запасной
-- проход по точкам и A*.
local function followRoute(from, to, step, label)
    local i = from
    local guard = 0
    local failStreak = 0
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
            if p.jump then
                local last = jumpGroupEnd(i, to, step)
                local tk = routePoints[i - step] or p
                local ld = routePoints[last]
                local after = routePoints[last + step]
                local topY = nil
                if after and not after.jump then topY = after.y end
                if ld.y > tk.y + 2.0 then
                    -- подъём: один прыжок из точки разбега в точку приземления
                    local ok = jumpGroup(tk, ld, topY)
                    if ok then
                        i = last + step
                        failStreak = 0
                    else
                        failStreak = failStreak + 1
                        warn(string.format("[ROUTE] %s jump %d-%d failed", label, i, last))
                        -- запасной вариант: по точкам, как раньше
                        local k = i
                        while true do
                            if not running then break end
                            local q = routePoints[k]
                            local target = Vector3.new(q.x, q.y, q.z)
                            local ok2 = walkTo(target, JUMP_ARRIVE_RADIUS, ROUTE_TIME_FACTOR, nil, false)
                            if not ok2 and running then
                                local hum = getHum()
                                if hum then routeJump(hum) end
                                task.wait(0.1)
                                ok2 = walkTo(target, JUMP_ARRIVE_RADIUS + 2.5, ROUTE_TIME_FACTOR, nil, false)
                            end
                            if not ok2 and running then
                                navTo(target, JUMP_ARRIVE_RADIUS + 1.5, ROUTE_TIME_FACTOR, nil, false)
                            end
                            if running then
                                local hum = getHum()
                                if hum then routeJump(hum) end
                            end
                            if not ok2 and running then
                                warn(string.format("[ROUTE] %s point %d/%d skipped", label, k, to))
                            end
                            if k == last then break end
                            k = k + step
                        end
                        i = last + step
                    end
                else
                    -- спуск: прыжок не нужен, просто идём в точку приземления
                    local target = Vector3.new(ld.x, ld.y, ld.z)
                    local ok2 = walkTo(target, POINT_ARRIVE_RADIUS + 1.5, ROUTE_TIME_FACTOR, nil, false)
                    if not ok2 and running then
                        ok2 = navTo(target, POINT_ARRIVE_RADIUS + 2, ROUTE_TIME_FACTOR, nil, false)
                    end
                    if not ok2 and running then
                        warn(string.format("[ROUTE] %s group %d-%d skipped", label, i, last))
                    end
                    i = last + step
                end
            else
                local target = Vector3.new(p.x, p.y, p.z)
                local ok = walkTo(target, POINT_ARRIVE_RADIUS, ROUTE_TIME_FACTOR, nil, false)
                if not ok and running then
                    local hum = getHum()
                    if hum then routeJump(hum) end
                    task.wait(0.1)
                    ok = walkTo(target, POINT_ARRIVE_RADIUS + 2.5, ROUTE_TIME_FACTOR, nil, false)
                end
                if not ok and running then
                    -- Не дошли (уступ/угол у улья): прыгаем в точку, прижимаясь к ней
                    local r = getRoot()
                    if r then
                        local topY = p.y
                        local nxt = routePoints[i + step]
                        if nxt and not nxt.jump and nxt.y > topY then topY = nxt.y end
                        local tk = { x = r.Position.X, y = r.Position.Y, z = r.Position.Z }
                        ok = jumpGroup(tk, p, topY)
                    end
                end
                if not ok and running then
                    -- застряли на точке: один раз пробуем обход A*
                    ok = navTo(target, POINT_ARRIVE_RADIUS + 1.5, ROUTE_TIME_FACTOR, nil, false)
                end
                if ok then
                    failStreak = 0
                else
                    failStreak = failStreak + 1
                    if running then
                        warn(string.format("[ROUTE] %s point %d/%d skipped", label, i, to))
                    end
                end
                i = i + step
            end
        else
            i = i + step
        end
        if failStreak >= 3 then
            warn(string.format("[ROUTE] %s aborted near point %d/%d (3 fails)", label, i, to))
            return false
        end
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
