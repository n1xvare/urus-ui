# URUS UI

Стеклянное меню с колесом навигации, карточками-модулями и плавными анимациями. Копия референса «URUS ImGui Menu — Glass Panels, Smooth Animations», написанная на Luau.

![preview](preview.png)

## Установка через GitHub

1. Создай публичный репозиторий, например `URUS`.
2. Загрузи туда всё содержимое этой папки так, чтобы структура осталась такой:
   ```
   URUS.lua
   example.lua
   assets/icons.png
   assets/stripes.png
   assets/glow.png
   assets/shadow.png
   assets/checker.png
   assets/arc.png
   assets/gif/orb.png
   ```
3. Ссылки в `example.lua` уже указывают на `n1xvare/URUS-UI`.
4. Запусти в инжекторе:
   ```lua
   loadstring(game:HttpGet("https://raw.githubusercontent.com/n1xvare/URUS-UI/main/example.lua?t=" .. os.time()))()
   ```

При первом запуске картинки скачиваются с GitHub (`HttpGet` → `writefile` → `getcustomasset`) и кешируются в папке инжектора `workspace/URUS/assets/v1/`. Если ты обновил картинки, увеличь `AssetsVersion` в `CreateWindow`, и они скачаются заново.

Нужны функции инжектора: `writefile`, `isfile`, `isfolder`, `makefolder`, `getcustomasset`. Без них меню всё равно работает, но иконки не появятся, а полосы на карточках будут нарисованы кодом.

## Свои фото и гифки

```lua
-- фон всего окна (картинка или гифка из assets/ на GitHub)
URUS:CreateWindow({ AssetsURL = REPO .. "assets/", Background = { Image = "bg.png", Transparency = 0.85 } })

-- картинка / гифка внутри карточки
card:Image({ Image = "banner.png", Height = 120 })
card:Gif({ Image = "gif/orb.png", Frames = 30, Columns = 6, FrameSize = 128, FPS = 30, Height = 130 })

-- в любой свой ImageLabel
URUS:PlayGif(myImageLabel, { Image = "gif/orb.png", Frames = 30, Columns = 6, FrameSize = 128, FPS = 30 })
```
Гифку нужно сначала превратить в спрайтшит (сетку кадров), например на ezgif.com → «GIF to sprite sheet». Лист должен быть не больше 1024×1024: это лимит Roblox. `Image` может быть путём внутри `assets/`, полной ссылкой или Roblox ID.

## API

```lua
local Window = URUS:CreateWindow({
    Title = "Features", AssetsURL = "...", ToggleKey = Enum.KeyCode.RightShift,
    Acrylic = true, VersionText = "v1.0", Accent = Color3.fromRGB(180,110,236),
    Links = { { Icon = "discord", Text = "Discord", Url = "https://..." } },
})
local Page = Window:Page({ Title = "Triggerbot", Icon = "zap", Description = "..." })
local Tab  = Page:Tab("General")
local Card = Tab:Module({ Title = "...", Icon = "eye", Tag = "Filter", TagIcon = "filter",
                          Description = "...", Default = true, Danger = false, Flag = "id", Callback = function(on) end })

Card:Section("Limits")
Card:Checkbox({ Title, Default, Flag, Callback })
Card:Slider({ Title, Min, Max, Default, Increment, Suffix, Flag, Callback })
Card:Dropdown({ Title, Options = {"A", {Text="B", Icon="heart"}}, Default, Multi, Flag, Callback })
Card:Keybind({ Title, Default = Enum.KeyCode.E, Mode = "Hold"|"Toggle", Callback = function(state) end })
Card:ColorPicker({ Title, Default = Color3, Callback = function(color, transparency) end })
Card:Note({ Text, Danger }) / Card:Button({ Title, Callback }) / Card:Input({ Title, Placeholder, Callback })

URUS:Notify({ Title, Content, Icon, Duration })
URUS.Flags["id"]            -- текущее значение по флагу
URUS:SaveConfig("name") / URUS:LoadConfig("name")
Window:SelectPage(Page) / Window:Toggle() / Window:Destroy()
```
Каждый элемент можно поставить в нужную колонку через `Side = "Left"` / `"Right"`. По умолчанию элементы чередуются слева направо, как на видео.

Иконки: keyboard, crosshair, zap, eye, run, folder, gear, bell, help, search, filter, warning, trend, range, mouse, grid, priority, clock, cog, headphones, youtube, discord, tiktok, check, plus, x, pipette, user, heart, shield, target, layers, star, sliders, home, list, sparkles, palette, refresh, lock, info, bookmark, image, play, scale, ghost, swords и т.д. Вместо имени можно передать путь к своей картинке или Roblox ID.

## Что повторено из видео

- окно-стекло с размытием фона (Glass-деталь + DepthOfField, тот же приём, что в Fluent), тень, тонкая обводка;
- колесо слева: пункты стоят на дуге и прокручиваются по кругу, активный пункт в фиолетовой таблетке с чёрточкой на дуге; страницы листаются колёсиком мыши;
- хлебные крошки «Features / Страница», поиск сразу по всем страницам, кнопки уведомлений и помощи;
- вкладки с ездящей таблеткой;
- карточки в две колонки с диагональными полосами и свечением, чипом-тегом, шестерёнкой и переключателем; danger-карточка красная;
- раскрытие карточки на всю ширину, остальные карточки плавно переезжают;
- при смене страницы карточки «вытираются» справа налево по очереди, заголовок проявляется;
- чекбоксы, слайдеры с процентами, dropdown со значками и мультивыбором, keybind с Hold/Toggle, color picker (SV-квадрат, оттенок, прозрачность, пресеты, сохранённые цвета);
- футер Support / YouTube / Discord / TikTok и версия; тосты-уведомления.

Блюр стекла виден только на средних и высоких настройках графики. На низких окно остаётся тёмным полупрозрачным.
