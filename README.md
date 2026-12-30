# Steal a Specimen

Roblox-игра: покупай существ, ставь их на базу, скрещивай, открывай яйца и воруй у соседей.
Проект целиком в коде (Luau + [Rojo](https://rojo.space)), готовый файл места — `StealASpecimen.rbxl`.

## Запуск

**Через Roblox Studio (ПК/Mac):** открыть `StealASpecimen.rbxl` → Play. Публикация: File → Publish to Roblox.

**Без Studio:** нужна уже созданная игра на create.roblox.com и ключ Open Cloud; команда описана в `tools/publish.sh`.

После публикации:
1. Поставьте **максимум 8 игроков** на сервер (на карте 8 баз). Девятого игра вежливо отправит на другой сервер.
2. Чтобы прогресс сохранялся и при тестах в Studio, включите Game Settings → Security → *Enable Studio Access to API Services*.
   На настоящих серверах сохранения работают сразу.

## Устройство

| Папка | Что внутри |
|---|---|
| `src/shared/Config` | Баланс: существа, цены, яйца, мутации, улучшения, задания, события, способности. **Начинать правки отсюда** |
| `src/shared/SpecimenModels.luau` | Внешний вид всех 107 существ и 5 черт |
| `src/server/Services` | Вся логика и проверки: данные, экономика, базы, кражи, мутации, яйца, rebirth, задания (`QuestService`), события (`EventService`), награды и промокоды (`RewardService`), охрана и гаджеты (`GearService`), обмен (`TradeService`), босс (`BossService`), Луна (`MoonService`), покупки за Robux (`StoreService`) |
| `src/client` | Интерфейс, анимации, эффекты (`FX`, `SpecimenFX`), звуки (`Sounds`). Денег и шансов клиент не считает, только показывает |
| `tools/MapBuilder.luau` | Генератор карты → `assets/Map.rbxm` |
| `tests` | Сценарные тесты на симуляторе Roblox |

Новое существо: строка в `Specimens.luau` + функция `D.ИмяId` в `SpecimenModels.luau`; особое движение — строка в `Abilities.luau`.
Детали модели с именами `Eye`, `Head`, `HeadEye`, `Leg1/2`, `WingL/R`, `Tail`, `Orbit` анимируются сами.
Облик базы по уровням лаборатории — папки `Stages/Lab1…Lab5` и `Floor2` в `buildBase` (`tools/MapBuilder.luau`).

## Сборка и тесты

`tools/build.sh` (нужны `rojo` 7.4 и `lune` 0.8) печёт карту, гоняет тесты и собирает место.
Карта — около 10 900 деталей (мелочи с тегом `Detail` клиент убирает на телефонах) и ещё до 160 на каждую полностью улучшенную базу. Если на слабых телефонах будет тормозить, уменьшите числа в `scatter` (конец `buildDecor`).
`tools/preview.mjs` рисует карту и интерфейс в PNG без Roblox, `tools/render.mjs` — то же с тенями и свечением, `tools/egg_video.sh` — видео сцены яйца.

Симулятор исполняет настоящие скрипты игры, но не физику, не рендер и не звук: их нужно смотреть в самом Roblox.
Правки карты, сделанные в Studio, перезапишутся при следующей сборке — сохраняйте изменённую модель `Map` в `assets/Map.rbxm` и не запускайте `bake_map`.

## Свои звуки яйца

`sounds/*.ogg` созданы скриптом `tools/make_sounds.py`. Roblox не умеет хранить звук внутри файла места, поэтому:
1. Загрузите файлы на create.roblox.com → Development Items → Audio.
2. Впишите полученные id вида `rbxassetid://123` в `CustomSounds` в `default.project.json` (или в Studio: SoundService → CustomSounds).

Пока id пустой или звук не загрузился, играет замена из встроенных звуков Roblox.

## Стартовая площадь

`buildStart` в `tools/MapBuilder.luau`: доски HOW TO PLAY и RULES, два топа, телепорт к базе. Сюда игрок попадает при входе, после смерти — сразу на свою базу.
Стрелки к текущей цели рисует `GuideController`, сами цели — `GOALS` в `UIController`.

## Награды, промокоды, снаряжение

Ежедневные награды и подарки — `Config/Rewards`, охрана базы и гаджеты — `Config/Gear`, босс, месть и обмен — числа в `Config/GameConfig`.
Промокоды — `src/server/Codes.luau`: файл серверный, игроки его не видят.
Сезонное яйцо — поле `season` в `Config/Eggs`: с 15 декабря по 15 января. В остальное время сервер убирает и яйцо, и площадку.

## Защита и производительность

- Цены, деньги, шансы, кражи, обмен и покупки считает только сервер; каждый запрос проверяется по типу и частоте (`Net`).
- `GuardService`: скорость, телепорт и полёт. Нарушителя возвращает на место, за непрерывные нарушения отключает. **Любой перенос игрока сервером делать через `GuardService.teleport`.**
- `PlayerDataService`: запись занята одним сервером; если её перехватил другой, игрок отключается и копий существ не возникает.
- `QualityController`: при низком FPS уменьшает дальность анимаций, затем выключает тени.
- На карте 8 баз: в настройках игры размер сервера должен быть 8.

## Покупки за Robux

Пока товар не создан в вашей игре на Roblox, на его кнопке написано SOON и купить его нельзя.
1. Опубликовать игру. create.roblox.com → ваша игра → Monetization → **Developer Products** → Create.
2. Назвать товар точно как в таблице и назначить цену. Сервер сам найдёт его по названию и включит кнопку (проверка раз в 5 минут).
3. Если кнопка так и осталась SOON: скопировать номер товара (⋯ → Copy Asset ID) в поле `id` в `src/shared/Config/Products.luau`.

Первые шесть навсегда; их можно продавать и как Passes, тогда номер пропуска вписывается в `id` вручную.

| Название | Что даёт | Советуемая цена, R$ |
|---|---|---|
| 2x Money | Your specimens earn twice as much, forever | 40 |
| VIP | +25% income and a golden VIP tag | 35 |
| Auto Collect | Cash flies to you from any place on the map | 30 |
| +4 Platforms | Four extra platforms | 30 |
| Fast Runner | +15% speed, even while stealing | 30 |
| Defense Pack | Bear traps, laser door and guard dog | 35 |
| Pocket Cash | 30 minutes of income | 10 |
| Cash Case | 3 hours of income | 20 |
| Cash Vault | 12 hours of income | 35 |
| Server Luck | x1.5 egg luck for everyone, 15 minutes | 25 |
| Gadget Pack | 3 Drinks, 3 Hooks and 3 Cloaks | 15 |
| Mega Shield | +10 minutes of base shield | 15 |
| Star Pegasus | Эксклюзивное существо | 30 |
| Royal Griffin | Эксклюзивное существо | 35 |
| Diamond Dragon | Эксклюзивное существо | 40 |

Эксклюзивных существ нельзя украсть, продать за игровые деньги или пустить в мутацию; они остаются после Rebirth, обменять их можно.

Яйца напрямую за Robux не продаются. Денежные наборы и Server Luck помогают открывать яйца, поэтому игрокам из стран, где платные случайные предметы запрещены, они не показываются (`PolicyService`).

![Новые места](docs/update-places.jpg)
![Новые окна](docs/update-ui.jpg)

![Старт](docs/start.png)
![Башня](docs/tower.png)
![Карта](docs/map.png)
![Существа](docs/specimens.png)

Позы шести видов с собственной анимацией (`src/shared/SpecimenPoses`): покой, ходьба, особое движение.

![Анимации](docs/new-animations.png)

Существа из яиц (поле `egg` в `Config/Specimens`): больше нигде не встречаются, по четыре на яйцо.

![Из яиц](docs/egg-specimens.png)

Только за Robux:

![Эксклюзивы](docs/store-specimens.png)
![Магазин](docs/store.png)
