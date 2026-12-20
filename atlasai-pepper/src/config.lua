--[[ src/config.lua
 Константы, настройки (config) и общее состояние (state).
 Никаких полётов: движение — ходьба Humanoid:MoveTo по земле.
]]

local Players = game:GetService("Players")
local VirtualInputManager = game:GetService("VirtualInputManager")
local LocalPlayer = Players.LocalPlayer

local VERSION = "2.10.1"
local FIELD_NAME = "Pepper Patch"
local CONFIG_FILE = "atlasai_pepper.cfg"
local ROUTE_FILE = "pepper_route.txt"

-- Радиусы и пороги
local FIELD_RADIUS = 55            -- радиус "на поле" от центра
local CLICK_INTERVAL = 0.12
local TOKEN_RADIUS = 80
local BLACKLIST_DURATION = 12
local BLACKLIST_RADIUS = 5
local BLACKLIST_FLOWER_RADIUS = 8   -- ячейка цветов, чтобы не дёргаться на одном месте
local FLOWER_CELL_SIZE = 9         -- размер ячейки поля для Adaptive
local INFERNO_RADIUS = 35
local FIELD_SCAN_RADIUS = 90
local ROOT_HEIGHT = 3.0

-- Навигация: только расстояние и скорость, без таймеров
local POINT_ARRIVE_RADIUS = 3.0
local JUMP_ARRIVE_RADIUS = 3.5
local ROUTE_START_RADIUS = 5.0
local FARM_ARRIVE_RADIUS = 4.0
local FLOWER_ARRIVE_RADIUS = 3.0
local TOKEN_ARRIVE_RADIUS = 4.0
local FLAME_ARRIVE_RADIUS = 3.5
local STUCK_CHECK_FRAMES = 12
local STUCK_MIN_MOVE = 0.8
local SIDESTEP_LENGTH = 4.5
local SIDESTEP_FRAMES = 22
local ROUTE_TIME_FACTOR = 2.5
local WALK_TIME_FACTOR = 3
local JUMP_COOLDOWN = 1.6          -- пауза между прыжками (без двойных прыжков), сек
local CLIMB_TAKEOFF_RADIUS = 1.4   -- точка разбега прыжка: идём точно в неё
local CLIMB_ARRIVE_RADIUS = 3.0    -- точка приземления на верху
local CLIMB_RUNUP_TIME = 0.25      -- разбег перед прыжком, сек
local CLIMB_MAX_SPAN = 28          -- макс. длина одного прыжка по земле, стадов
local CLIMB_MAX_RISE = 18          -- макс. подъём одного прыжка, стадов
local CONVERT_WAIT = 90            -- сколько ждать конвертацию мёда, сек
local HIVE_ARRIVE_RADIUS = 18      -- радиус "у своего улья"
local CONVERT_RETRY_DELAY = 4      -- пауза перед повтором конверта, сек
local FLAME_RADIUS = 35

local PATTERNS = { "Adaptive", "CornerXSnake", "Triangulate", "Tight", "Precise", "Center" }
local CONVERT_VALUES = { 50, 75, 90, 100 }

local TOKEN_PRIORITY = {
    ["Token Link"] = 400,
    ["Inferno"] = 300,
    ["Instant Conversion"] = 220,
    ["Pollen Mark"] = 200,
    ["Honey Mark"] = 200,
    ["Rage"] = 120,
    ["Melody"] = 110,
    ["Focus"] = 100,
    ["Red Bomb"] = 80,
    ["Buzz Bomb"] = 70,
    ["Blue Bomb"] = 60,
    ["Bomb"] = 50,
    ["Star Jelly"] = 40,
    ["Snowflake"] = 30,
    ["Ticket"] = 20,
    ["Honey"] = 10,
}

local DEFAULTS = {
    pattern = "Adaptive",
    sprinkler = true,
    convert = true,
    convertAt = 100,
    tokens = true,
    fires = true,
    faceCenter = true,
    routeTravel = true,
    marks = true,
}

local config = {}
for k, v in pairs(DEFAULTS) do config[k] = v end

-- Общее состояние
local running = false
local state = "idle"
local fieldCenter = nil
local fieldInfo = nil
local patternPoints = {}
local patternIndex = 1
local routePoints = {}
local hivePos = nil
local sprinklersPlaced = false
local blacklist = {}
local cachedToken = nil
local lastTokenScan = 0
local lastClick = 0
local lastFieldSearch = 0
local lastFlowerScan = 0
local flowers = {}
local tokenCollected = 0
local convertCount = 0
local convertBlockUntil = 0
local cachedFlame = nil
local lastFlameScan = 0
local cachedMark = nil
local lastMarkScan = 0
local lastJump = 0
