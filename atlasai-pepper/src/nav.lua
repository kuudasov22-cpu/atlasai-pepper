--[[ src/nav.lua
 Навигация в обход стен: A* по сетке на реальной геометрии карты.
 Без PathfindingService и без ремоутов: только workspace:Raycast (чтение карты)
 и Humanoid:MoveTo (ходьба). Сетка 4 стада, высота земли берётся лучом вниз.
]]

local NAV_CELL = 4
local NAV_MAX_DIM = 64        -- макс. клеток по одной оси (64*4 = 256 стадов)
local NAV_MARGIN = 5          -- запас клеток вокруг старта и цели
local NAV_STEP_UP = 4.5       -- макс. подъём на клетку без прыжка
local NAV_STEP_DOWN = 14      -- макс. спуск на клетку
local NAV_JUMP_UP = 9.5       -- макс. подъём на клетку с прыжком
local NAV_SKY_Y = 700
local NAV_RAY_LEN = 1400
local NAV_MAX_EXPAND = 6000

local NAV_DIRS = {
    { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
    { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 },
}

local function navClamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local navParams = nil
local function navGetParams()
    if navParams ~= nil then return navParams or nil end
    navParams = false
    local ok, rp = pcall(function()
        local p = RaycastParams.new()
        local okE = pcall(function() p.FilterType = Enum.RaycastFilterType.Exclude end)
        if not okE then p.FilterType = Enum.RaycastFilterType.Blacklist end
        p.IgnoreWater = true
        return p
    end)
    if ok and rp then navParams = rp end
    return navParams or nil
end

-- Не считать препятствиями цветы, токены, огонь и самого персонажа
local function navRefreshFilter()
    local rp = navGetParams()
    if not rp then return end
    local list = {}
    local char = LocalPlayer and LocalPlayer.Character
    if char then table.insert(list, char) end
    for _, name in ipairs({ "Flowers", "Collectibles", "PlayerFlames" }) do
        local f = workspace:FindFirstChild(name)
        if f then table.insert(list, f) end
    end
    pcall(function() rp.FilterDescendantsInstances = list end)
end

local function navRayDown(x, z, rp)
    local hit = workspace:Raycast(
        Vector3.new(x, NAV_SKY_Y, z),
        Vector3.new(0, -NAV_RAY_LEN, 0),
        rp)
    if hit and hit.Position then return hit.Position.Y end
    return nil
end

-- План пути от startPos до goalPos. Возвращает список точек (Vector3) или nil.
local function navPlan(startPos, goalPos)
    if not RaycastParams or type(workspace.Raycast) ~= "function" then return nil end
    local rp = navGetParams()
    if not rp then return nil end
    navRefreshFilter()

    local cell = NAV_CELL
    local minX = math.min(startPos.X, goalPos.X) - NAV_MARGIN * cell
    local maxX = math.max(startPos.X, goalPos.X) + NAV_MARGIN * cell
    local minZ = math.min(startPos.Z, goalPos.Z) - NAV_MARGIN * cell
    local maxZ = math.max(startPos.Z, goalPos.Z) + NAV_MARGIN * cell
    local nx = math.ceil((maxX - minX) / cell) + 1
    local nz = math.ceil((maxZ - minZ) / cell) + 1
    if nx < 3 or nz < 3 or nx > NAV_MAX_DIM or nz > NAV_MAX_DIM then return nil end

    local function cellId(ix, iz) return (iz - 1) * nx + ix end
    local function cellX(ix) return minX + (ix - 0.5) * cell end
    local function cellZ(iz) return minZ + (iz - 0.5) * cell end

    local yCap = math.max(startPos.Y, goalPos.Y) + 45
    local floorY = {}

    local function groundAt(ix, iz)
        if ix < 1 or ix > nx or iz < 1 or iz > nz then return nil end
        local id = cellId(ix, iz)
        local v = floorY[id]
        if v == nil then
            local gy = navRayDown(cellX(ix), cellZ(iz), rp)
            if gy == nil or gy > yCap then gy = false end
            v = gy or false
            floorY[id] = v
        end
        if v == false then return nil end
        return v
    end

    local startIX = navClamp(math.floor((startPos.X - minX) / cell) + 1, 1, nx)
    local startIZ = navClamp(math.floor((startPos.Z - minZ) / cell) + 1, 1, nz)
    local startGY = groundAt(startIX, startIZ)
    local charGY = startPos.Y - ROOT_HEIGHT
    if not startGY or math.abs(startGY - charGY) > 7 then
        -- Луч попал в крышу/декор над персонажем: берём высоту по персонажу
        startGY = charGY
        floorY[cellId(startIX, startIZ)] = startGY
    end

    -- Цель: клетка цели или ближайшая соседняя с землёй
    local goalIX = navClamp(math.floor((goalPos.X - minX) / cell) + 1, 1, nx)
    local goalIZ = navClamp(math.floor((goalPos.Z - minZ) / cell) + 1, 1, nz)
    local goalGY = groundAt(goalIX, goalIZ)
    if not goalGY then
        local bestD = math.huge
        for dz = -2, 2 do
            for dx = -2, 2 do
                local gy = groundAt(goalIX + dx, goalIZ + dz)
                if gy then
                    local d = math.sqrt(dx * dx + dz * dz)
                    if d < bestD then
                        bestD = d
                        goalIX = goalIX + dx
                        goalIZ = goalIZ + dz
                        goalGY = gy
                    end
                end
            end
        end
    end
    if not goalGY then return nil end

    local startId = cellId(startIX, startIZ)
    local goalId = cellId(goalIX, goalIZ)
    if startId == goalId then
        return { Vector3.new(goalPos.X, startGY + ROOT_HEIGHT, goalPos.Z) }
    end

    -- Бинарная куча для открытого списка
    local heap = {}
    local function heapPush(node, f)
        local i = #heap + 1
        heap[i] = { node = node, f = f }
        while i > 1 do
            local p = math.floor(i / 2)
            if heap[p].f <= heap[i].f then break end
            heap[p], heap[i] = heap[i], heap[p]
            i = p
        end
    end
    local function heapPop()
        local top = heap[1]
        local last = table.remove(heap)
        if #heap > 0 and last then
            heap[1] = last
            local i = 1
            while true do
                local l, r = i * 2, i * 2 + 1
                local m = i
                if l <= #heap and heap[l].f < heap[m].f then m = l end
                if r <= #heap and heap[r].f < heap[m].f then m = r end
                if m == i then break end
                heap[i], heap[m] = heap[m], heap[i]
                i = m
            end
        end
        return top and top.node
    end

    local function heur(ix, iz)
        local dx = math.abs(ix - goalIX)
        local dz = math.abs(iz - goalIZ)
        if dx > dz then dx, dz = dz, dx end
        return (dz + 0.4142 * dx)
    end

    local gScore = { [startId] = 0 }
    local came = {}
    local closed = {}
    heapPush(startId, heur(startIX, startIZ))
    local expanded = 0
    local reached = false

    while #heap > 0 and expanded < NAV_MAX_EXPAND do
        local cur = heapPop()
        if cur and not closed[cur] then
            closed[cur] = true
            expanded = expanded + 1
            if cur == goalId then
                reached = true
                break
            end
            local cix = (cur - 1) % nx + 1
            local ciz = math.floor((cur - 1) / nx) + 1
            local cy = (cur == startId) and startGY or groundAt(cix, ciz)
            if cy then
                local g = gScore[cur]
                for _, d in ipairs(NAV_DIRS) do
                    local nix, niz = cix + d[1], ciz + d[2]
                    local ny = groundAt(nix, niz)
                    if ny then
                        local dy = ny - cy
                        if dy <= NAV_JUMP_UP and dy >= -NAV_STEP_DOWN then
                            local okStep = true
                            if d[1] ~= 0 and d[2] ~= 0 then
                                -- не срезать углы: обе соседние клетки должны быть проходимы
                                local oy1 = groundAt(cix + d[1], ciz)
                                local oy2 = groundAt(cix, ciz + d[2])
                                if not oy1 or not oy2 then
                                    okStep = false
                                else
                                    local d1, d2 = oy1 - cy, oy2 - cy
                                    if d1 > NAV_STEP_UP or d1 < -NAV_STEP_DOWN
                                        or d2 > NAV_STEP_UP or d2 < -NAV_STEP_DOWN then
                                        okStep = false
                                    end
                                end
                            end
                            if okStep then
                                local nid = cellId(nix, niz)
                                if not closed[nid] then
                                    local cost = (d[1] ~= 0 and d[2] ~= 0) and 1.4142 or 1
                                    if dy > NAV_STEP_UP then
                                        -- подъём с прыжком: дороже, но разрешён
                                        cost = cost + (dy - NAV_STEP_UP) * 0.7 + 0.6
                                    elseif dy > 0 then
                                        cost = cost + dy * 0.05
                                    end
                                    local ng = g + cost
                                    local old = gScore[nid]
                                    if not old or ng < old then
                                        gScore[nid] = ng
                                        came[nid] = cur
                                        heapPush(nid, ng + heur(nix, niz) * 1.05)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if not reached then return nil end

    -- Восстановление пути
    local pts = {}
    local cur = goalId
    local guard = 0
    while cur and cur ~= startId and guard < 10000 do
        guard = guard + 1
        local ix = (cur - 1) % nx + 1
        local iz = math.floor((cur - 1) / nx) + 1
        local gy = groundAt(ix, iz) or startGY
        table.insert(pts, 1, { ix = ix, iz = iz, y = gy })
        cur = came[cur]
    end
    if cur ~= startId or #pts == 0 then return nil end

    -- Проверка прямой линии между клетками (для сглаживания пути)
    local function straightOk(aIx, aIz, aY, bIx, bIz)
        local dx = bIx - aIx
        local dz = bIz - aIz
        local steps = math.max(math.abs(dx), math.abs(dz))
        if steps <= 1 then return true end
        local prevY = aY
        for s = 1, steps - 1 do
            local t = s / steps
            local ix = math.floor(aIx + dx * t + 0.5)
            local iz = math.floor(aIz + dz * t + 0.5)
            local gy = groundAt(ix, iz)
            if not gy then return false end
            local dy = gy - prevY
            if dy > NAV_JUMP_UP or dy < -NAV_STEP_DOWN then return false end
            prevY = gy
        end
        local ey = groundAt(bIx, bIz)
        if not ey then return false end
        local dy = ey - prevY
        return dy <= NAV_JUMP_UP and dy >= -NAV_STEP_DOWN
    end

    -- Сглаживание: тянем верёвку от старта к цели
    local outPts = {}
    local anchorIX, anchorIZ, anchorY = startIX, startIZ, startGY
    local idx = 1
    while idx <= #pts do
        local pick = idx
        for j = #pts, idx, -1 do
            local c = pts[j]
            if straightOk(anchorIX, anchorIZ, anchorY, c.ix, c.iz) then
                pick = j
                break
            end
        end
        local c = pts[pick]
        table.insert(outPts, Vector3.new(cellX(c.ix), c.y + ROOT_HEIGHT, cellZ(c.iz)))
        anchorIX, anchorIZ, anchorY = c.ix, c.iz, c.y
        idx = pick + 1
    end

    -- Последняя точка — сама цель (на земле цели)
    local last = outPts[#outPts]
    if last then
        local gy = goalGY
        outPts[#outPts] = Vector3.new(goalPos.X, gy + ROOT_HEIGHT, goalPos.Z)
    end
    return outPts
end
