--[[ src/field.lua
 Чтение данных поля Pepper Patch.
 В BSS: workspace.FlowerZones содержит зоны полей (часть "Pepper Patch"),
 цветы — части в workspace.Flowers. Зону и цветы берём по факту, из данных игры.
]]

local function findFieldZone()
    local zones = workspace:FindFirstChild("FlowerZones")
    if zones then
        local field = zones:FindFirstChild(FIELD_NAME)
        if field then return field end
        for _, obj in ipairs(zones:GetChildren()) do
            if obj.Name:lower():find("pepper") then return obj end
        end
    end
    return nil
end

-- Границы поля в мировых координатах (учитываем поворот зоны)
local function zoneWorldBounds(part)
    local cf = part.CFrame
    local s = part.Size / 2
    local minX, maxX = math.huge, -math.huge
    local minZ, maxZ = math.huge, -math.huge
    for _, sx in ipairs({ -1, 1 }) do
        for _, sz in ipairs({ -1, 1 }) do
            local corner = cf * Vector3.new(s.X * sx, 0, s.Z * sz)
            if corner.X < minX then minX = corner.X end
            if corner.X > maxX then maxX = corner.X end
            if corner.Z < minZ then minZ = corner.Z end
            if corner.Z > maxZ then maxZ = corner.Z end
        end
    end
    return minX, maxX, minZ, maxZ
end

local function computeFieldInfo(zone)
    if not zone then return nil end
    if zone:IsA("BasePart") then
        local minX, maxX, minZ, maxZ = zoneWorldBounds(zone)
        return {
            center = Vector3.new((minX + maxX) / 2, zone.Position.Y, (minZ + maxZ) / 2),
            minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ,
        }
    end
    local minX, maxX, minZ, maxZ, sumY, n = math.huge, -math.huge, math.huge, -math.huge, 0, 0
    for _, d in ipairs(zone:GetDescendants()) do
        if d:IsA("BasePart") then
            local p = d.Position
            if p.X < minX then minX = p.X end
            if p.X > maxX then maxX = p.X end
            if p.Z < minZ then minZ = p.Z end
            if p.Z > maxZ then maxZ = p.Z end
            sumY = sumY + p.Y
            n = n + 1
        end
    end
    if n == 0 then
        local ok, c = pcall(function() return zone:GetPivot().Position end)
        if not ok or not c then return nil end
        return { center = c, minX = c.X - 15, maxX = c.X + 15, minZ = c.Z - 15, maxZ = c.Z + 15 }
    end
    return {
        center = Vector3.new((minX + maxX) / 2, sumY / n, (minZ + maxZ) / 2),
        minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ,
    }
end

local function inFieldBounds(pos, margin)
    if not fieldInfo then return false end
    margin = margin or 6
    return pos.X >= fieldInfo.minX - margin and pos.X <= fieldInfo.maxX + margin
        and pos.Z >= fieldInfo.minZ - margin and pos.Z <= fieldInfo.maxZ + margin
end

-- Цветы Pepper Patch: части из workspace.Flowers внутри границ поля
local function scanFlowers()
    flowers = {}
    if not fieldInfo then return end
    local folder = workspace:FindFirstChild("Flowers")
    if folder then
        for _, d in ipairs(folder:GetChildren()) do
            if d:IsA("BasePart") and inFieldBounds(d.Position, 6) then
                table.insert(flowers, d)
            end
        end
        return
    end
    -- резерв, если папки Flowers нет: ищем части-цветы внутри зоны
    local zone = findFieldZone()
    if zone and not zone:IsA("BasePart") then
        for _, d in ipairs(zone:GetDescendants()) do
            if d:IsA("BasePart") and d.Name:lower():find("flower") then
                table.insert(flowers, d)
            end
        end
    end
end

local function buildPattern()
    patternPoints = {}
    patternIndex = 1
    if not fieldInfo then return end
    local c = fieldInfo.center
    local cx, cy, cz = c.X, c.Y + ROOT_HEIGHT, c.Z
    local margin = 4
    local halfX = math.max((fieldInfo.maxX - fieldInfo.minX) / 2 - margin, 4)
    local halfZ = math.max((fieldInfo.maxZ - fieldInfo.minZ) / 2 - margin, 4)
    local name = config.pattern
    if name == "Center" or name == "Adaptive" then
        table.insert(patternPoints, Vector3.new(cx, cy, cz))
    elseif name == "Precise" then
        table.insert(patternPoints, Vector3.new(cx, cy, cz + 2))
    elseif name == "Tight" then
        local r = math.min(halfX, halfZ, 9) * 0.6
        for i = 0, 3 do
            local a = math.rad(45 + i * 90)
            table.insert(patternPoints, Vector3.new(cx + math.cos(a) * r, cy, cz + math.sin(a) * r))
        end
    elseif name == "Triangulate" then
        local r = math.min(halfX, halfZ) * 0.8
        for i = 0, 2 do
            local a = math.rad(90 + i * 120)
            table.insert(patternPoints, Vector3.new(cx + math.cos(a) * r, cy, cz + math.sin(a) * r))
        end
    else -- CornerXSnake: змейка по рядам от угла к углу
        local rows = 5
        local stepZ = (halfZ * 2) / (rows - 1)
        for i = 0, rows - 1 do
            local z = (cz - halfZ) + i * stepZ
            local x1, x2
            if i % 2 == 0 then x1, x2 = cx - halfX, cx + halfX
            else x1, x2 = cx + halfX, cx - halfX end
            table.insert(patternPoints, Vector3.new(x1, cy, z))
            table.insert(patternPoints, Vector3.new(x2, cy, z))
        end
    end
end

local function refreshField()
    local zone = findFieldZone()
    fieldInfo = computeFieldInfo(zone)
    fieldCenter = fieldInfo and fieldInfo.center or nil
    buildPattern()
    if fieldCenter then
        print(string.format("[FIELD] Pepper Patch found: center=%s size=%.0fx%.0f",
            tostring(fieldCenter),
            fieldInfo.maxX - fieldInfo.minX, fieldInfo.maxZ - fieldInfo.minZ))
        scanFlowers()
        print(string.format("[FIELD] Flowers in Pepper Patch: %d", #flowers))
    else
        warn("[FIELD] Pepper Patch not found in workspace.FlowerZones")
    end
    return fieldCenter ~= nil
end

-- Adaptive (ИИ выбора цели): цветы группируются в ячейки поля.
-- Оценка ячейки: близость + число цветов в ней + бонус за неисследованность − штраф за край поля.
-- Так персонаж реально ходит по полю, а не топчется на одном цветке.
local function pickFlower()
    local root = getRoot()
    if not root then return nil end
    if tick() - lastFlowerScan > 3 then
        lastFlowerScan = tick()
        scanFlowers()
    end
    if #flowers == 0 then return nil end
    cleanBlacklist()
    local pos = root.Position
    local cells = {}
    for _, f in ipairs(flowers) do
        if f.Parent then
            local fp = f.Position
            local df = fieldCenter and (fp - fieldCenter).Magnitude or 999
            if df <= FIELD_RADIUS + 25 then
                local key = math.floor(fp.X / FLOWER_CELL_SIZE) .. ":" .. math.floor(fp.Z / FLOWER_CELL_SIZE)
                local c = cells[key]
                if not c then
                    c = { x = 0, y = 0, z = 0, n = 0 }
                    cells[key] = c
                end
                c.x = c.x + fp.X
                c.y = c.y + fp.Y
                c.z = c.z + fp.Z
                c.n = c.n + 1
            end
        end
    end
    local best, bestScore = nil, -math.huge
    for _, c in pairs(cells) do
        local cp = Vector3.new(c.x / c.n, c.y / c.n, c.z / c.n)
        if not isBlacklisted(cp) then
            local d = (cp - pos).Magnitude
            local df = fieldCenter and (cp - fieldCenter).Magnitude or 0
            local score = -d - df * 0.05 + math.min(c.n, 12) * 0.4 + math.random() * 2.5
            if score > bestScore then
                bestScore = score
                best = { Position = cp, Name = "Flowers", flowers = c.n }
            end
        end
    end
    return best
end
