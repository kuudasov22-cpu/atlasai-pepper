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
local function findNearestFlame()
    local root = getRoot()
    if not root then return nil end
    local rootPos = root.Position
    local best, bestDist = nil, math.huge
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            local name = obj.Name:lower()
            if name:find("flame") or name:find("inferno") or name:find("fire") then
                local dist = (obj.Position - rootPos).Magnitude
                local distToField = fieldCenter and (obj.Position - fieldCenter).Magnitude or 999
                if dist < INFERNO_RADIUS and distToField < FIELD_SCAN_RADIUS and dist < bestDist then
                    best, bestDist = obj, dist
                end
            end
        end
    end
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
local function findConvertPrompt()
    local root = getRoot()
    local c = getChar()
    if c then
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.ActionText:lower():find("make") then
                return d
            end
        end
    end
    if root then
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.ActionText:lower():find("make") then
                local parent = d.Parent
                if parent and parent:IsA("BasePart") and (parent.Position - root.Position).Magnitude < 30 then
                    return d
                end
            end
        end
    end
    return nil
end

local function tryConvert()
    local prompt = findConvertPrompt()
    if not prompt then
        warn("[FARM] Convert prompt not found")
        return false
    end
    local ok = pcall(function()
        prompt:InputHoldBegin()
        task.wait(0.5)
        prompt:InputHoldEnd()
    end)
    if not ok then
        vimKey(Enum.KeyCode.E, true)
        task.wait(0.5)
        vimKey(Enum.KeyCode.E, false)
    end
    return true
end
