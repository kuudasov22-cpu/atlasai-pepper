--[[ src/field.lua
 Чтение данных поля Pepper Patch: зона в workspace.FlowerZones,
 границы по цветам, части цветов, геометрические паттерны.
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

local function computeFieldInfo(zone)
    if not zone then return nil end
    if zone:IsA("BasePart") then
        local p, s = zone.Position, zone.Size
        return {
            center = p,
            minX = p.X - s.X / 2, maxX = p.X + s.X / 2,
            minZ = p.Z - s.Z / 2, maxZ = p.Z + s.Z / 2,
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

local function scanFlowers()
    flowers = {}
    local zone = findFieldZone()
    if not zone then return end
    for _, d in ipairs(zone:GetDescendants()) do
        if d:IsA("BasePart") and d.Name:lower():find("flower") then
            table.insert(flowers, d)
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
        print("[FIELD] Pepper Patch found: center=" .. tostring(fieldCenter))
        scanFlowers()
        print(string.format("[FIELD] Flower parts found: %d", #flowers))
    else
        warn("[FIELD] Pepper Patch not found in workspace.FlowerZones")
    end
    return fieldCenter ~= nil
end

-- Adaptive: ближайший цветок по данным игры (не по экрану)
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
    local best, bestScore = nil, -math.huge
    for _, f in ipairs(flowers) do
        if f.Parent then
            local fp = f.Position
            if not isBlacklisted(fp) then
                local d = (fp - pos).Magnitude
                local df = fieldCenter and (fp - fieldCenter).Magnitude or 999
                if df <= FIELD_RADIUS + 35 then
                    local score = -d - df * 0.15
                    if score > bestScore then
                        bestScore = score
                        best = f
                    end
                end
            end
        end
    end
    return best
end
