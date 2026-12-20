--[[ src/util.lua
 Мелкие помощники: персонаж, сумка, улей, клавиши, прыжок, чёрный список.
]]

local function getChar()
    local c = LocalPlayer.Character
    if c and c:FindFirstChild("HumanoidRootPart") then return c end
    return nil
end

local function getHum()
    local c = getChar(); if not c then return nil end
    return c:FindFirstChildOfClass("Humanoid")
end

local function getRoot()
    local c = getChar(); if not c then return nil end
    return c.HumanoidRootPart
end

local function getBag()
    local c = getChar()
    if not c then return 0 end
    local label = c:FindFirstChild("ProgressLabel", true)
    if not label then return 0 end
    local text = tostring(label.Text):gsub(",", "")
    local cur, mx = text:match("(%d+)%s*/%s*(%d+)")
    if cur and mx and tonumber(mx) > 0 then
        return tonumber(cur) / tonumber(mx)
    end
    return 0
end

local function getHivePos()
    local ok, v = pcall(function() return LocalPlayer.SpawnPos.Value end)
    if ok and typeof(v) == "CFrame" then return v.Position end
    local hc = workspace:FindFirstChild("Honeycombs")
    if hc then
        for _, h in ipairs(hc:GetChildren()) do
            local owner = h:FindFirstChild("Owner")
            if owner and tostring(owner.Value) == LocalPlayer.Name then
                local sp = h:FindFirstChild("SpawnPos")
                if sp and typeof(sp.Value) == "CFrame" then return sp.Value.Position end
                if h:IsA("BasePart") then return h.Position end
                if h:IsA("Model") and h.PrimaryPart then return h.PrimaryPart.Position end
            end
        end
    end
    -- резерв: первая точка маршрута — это сторона улья
    if #routePoints > 0 then
        local p1 = routePoints[1]
        return Vector3.new(p1.x, p1.y, p1.z)
    end
    return nil
end

local function vimKey(keyCode, down)
    pcall(function()
        VirtualInputManager:SendKeyEvent(down, keyCode, false, game)
    end)
end

local function groundPoint(p)
    return Vector3.new(p.X, p.Y + ROOT_HEIGHT, p.Z)
end

local function isAirborne(hum)
    return hum ~= nil and hum.FloorMaterial == Enum.Material.Air
end

local function stopMove()
    local hum = getHum()
    local root = getRoot()
    if hum and root then
        pcall(function() hum:MoveTo(root.Position) end)
    end
end

local function cleanBlacklist()
    local now = tick()
    for i = #blacklist, 1, -1 do
        if now - blacklist[i].time > BLACKLIST_DURATION then
            table.remove(blacklist, i)
        end
    end
end

local function isBlacklisted(pos)
    for _, entry in ipairs(blacklist) do
        if (entry.position - pos).Magnitude < (entry.radius or BLACKLIST_RADIUS) then
            return true
        end
    end
    return false
end

local function addToBlacklist(pos, radius)
    table.insert(blacklist, { position = pos, time = tick(), radius = radius })
end

local function getTokenPriority(name)
    local lower = name:lower()
    local best = 1
    for key, score in pairs(TOKEN_PRIORITY) do
        if lower:find(key:lower(), 1, true) and score > best then best = score end
    end
    return best
end
