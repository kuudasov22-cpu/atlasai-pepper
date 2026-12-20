# AtlasAI Pepper (BSS)

Скрипт для Bee Swarm Simulator в стиле Atlas, но только под одно поле — **Pepper Patch**.
Автофарм мёда: читает данные игры (`workspace.FlowerZones`, `workspace.Collectibles`)
и водит персонажа **ходьбой по земле** через `Humanoid:MoveTo`. Без полётов и телепортов.

## Использование

После загрузки проекта на GitHub:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/kuudasov22-cpu/atlasai-pepper/main/script.lua"))()
```

Репозиторий: `kuudasov22-cpu/atlasai-pepper`, ветка `main`.

Для локального теста в Xeno: положи `dist/atlasai.lua` в workspace Xeno под именем
`atlasai.lua` и выполни тот же `loadstring(game:HttpGet(...))` или просто текст `script.lua`.
Загрузчик сначала ищет локальный файл `atlasai.lua`.

## Возможности

- **START FARM / STOP FARM** — главный цикл фарма мёда.
- **Pattern**: `Adaptive` (ближайший цветок из `FlowerZones`), `CornerXSnake`, `Triangulate`,
  `Tight`, `Precise`, `Center`. Если цветов не нашли — работает `CornerXSnake`.
- **Auto Sprinkler** — 3 спринклера (слот 3) по кольцу вокруг центра поля.
- **Auto Convert** — при 50/75/90/100% сумки: идём к улью, держим ProximityPrompt «Make»,
  идём назад на поле.
- **Collect Tokens** — токены из `Collectibles`, приоритет Inferno.
- **Collect Fires/Inferno** — части `flame/fire/inferno` рядом с полем.
- **Face Field Center** — персонаж поворачивается лицом к центру поля (без камеры).
- **Travel via Route** — дорога к полю и к улью по `pepper_route.txt`
  (84 точки + флаги прыжка, прыжок делается до движения к точке).
- **Jump Assist** — прыжок при застревании на уступе/стене.
- Настройки сохраняются в `atlasai_pepper.cfg` (writefile/readfile).
- Логи в F9: `[FARM]`, `[ROUTE]`, `[FIELD]`, `[CFG]`.

## Структура проекта

```
atlasai-pepper/
├── script.lua            # загрузчик (loadstring + HttpGet)
├── build.js              # сборка dist/atlasai.lua из src/*.lua (node build.js)
├── dist/
│   └── atlasai.lua       # собранный скрипт (его качает script.lua)
├── src/
│   ├── config.lua        # константы, config, state
│   ├── util.lua          # персонаж, сумка, прыжок, чёрный список
│   ├── field.lua         # чтение Pepper Patch, границы, цветы, паттерны
│   ├── move.lua          # ходьба MoveTo, шаг вбок, прыжки, маршрут
│   ├── collect.lua       # клики, токены, огонь, спринклеры, конверт
│   ├── farm.lua          # farmStep / farmLoop
│   ├── store.lua         # сохранение/загрузка конфига
│   └── ui.lua            # GUI и старт
└── README.md
```

## Сборка

Правь файлы в `src/`, затем:

```
node build.js
```

Готовый файл — `dist/atlasai.lua`. Закоммить и запушь — GitHub сразу раздаст его по raw-ссылке.

## Ограничения и заметки

- `PathfindingService`, ремоуты, `fireclickdetector`, `firetouchinterest` не используются.
- `VirtualInputManager` используется только для резерва (клик, Space, клавиша 3, E).
- Скрипт-чит: за использование в публичных серверах BSS возможен бан.
- В игре не тестировался: Lua-интерпретатора на машине нет. После запуска проверь в F9:
  `[FIELD] Pepper Patch found` и `[FIELD] Flower parts found: N`.
