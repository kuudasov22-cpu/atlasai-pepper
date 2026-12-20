# AtlasAI Pepper (BSS)

Скрипт для Bee Swarm Simulator в стиле Atlas, но только под одно поле — **Pepper Patch**.
Автофарм мёда: читает данные игры (`workspace.FlowerZones`, `workspace.Collectibles`)
и водит персонажа **ходьбой по земле** через `Humanoid:MoveTo`. Без полётов и телепортов.

## Использование

После загрузки проекта на GitHub:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/kuudasov22-cpu/atlasai-pepper/main/atlasai-pepper/script.lua"))()
```

Репозиторий: `kuudasov22-cpu/atlasai-pepper`, ветка `main`, файлы лежат в подпапке `atlasai-pepper/`.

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

## Changelog

### 2.3.0
- Конверт: после клика VIM добавлен резерв — прямой вызов обработчиков кнопки Make Honey (`getconnections`/`firesignal`), затем клавиша E. В логе видно, какой способ сработал.
- Прыжки: убраны прыжки при застревании и повторный Space. Прыжок только на точке маршрута с флагом `jump`, один раз, с земли и с паузой 1.6 с (без двойных прыжков).
- Мувмент: поворот `CFrame.lookAt` больше не выполняется каждый кадр при ходьбе (из-за него персонаж дёргался на месте).
- Adaptive: цветы группируются в ячейки 9 стадов, ИИ выбирает лучшую ячейку (близость + число цветов + штраф за край), чтобы реально ходить по полю.
- Токены: поддержка токенов-моделей. Маршрут: пропуск застрявших точек, при 3 неудачах — прямой заход в поле.
- Конверт с полной сумкой между ульем и полем: идём к улью, а не на поле.

### 2.2.0
- Конверт у улья: нажимается кнопка `PlayerGui...ActivateButton` ("Make Honey") кликом через VirtualInputManager,
  резерв — клавиша E. Раньше искался ProximityPrompt со словом "make" и не находился.
- Если сумка полная и игрок уже у улья — конверт сразу, без похода на поле.
- Если конверт не сработал — пауза 25 с вместо беготни улей↔поле.
- Позиция улья: `LocalPlayer.SpawnPos.Value.Position` (`.p` убран), резерв — `workspace.Honeycombs`.
- Прыжки в поле удалены полностью, кнопка Jump Assist убрана.
- Огонь: `workspace.PlayerFlames` (вместо сканирования всего workspace по имени).
- Маршрут: прибытие в точку по горизонтали (раньше 3D-дистанция могла не сходиться по высоте).
- Сумка: запятые в числе убираются перед разбором.

### 2.1.0
- Цветы берутся из `workspace.Flowers` и фильтруются по границам зоны `FlowerZones["Pepper Patch"]`.
  Раньше поиск шёл только внутри зоны и находил 0 цветов — Adaptive не работал.
- Прыжки в поле выключены полностью.
- Спринклеры ставятся один раз за визит на поле, без повторов.
- Границы поля считаются по углам зоны с учётом поворота.
- Чёрный список цветов/токенов: 8 с, радиус 5.

## Ограничения и заметки

- `PathfindingService`, ремоуты, `fireclickdetector`, `firetouchinterest` не используются.
- `VirtualInputManager` используется только для резерва (клик, Space, клавиша 3, E).
- Скрипт-чит: за использование в публичных серверах BSS возможен бан.
- В игре не тестировался: Lua-интерпретатора на машине нет. После запуска проверь в F9:
  `[FIELD] Pepper Patch found` и `[FIELD] Flower parts found: N`.
