# 🌌 Hyprland dotfiles — «dark glass»

Робочий стіл на **Arch Linux + Hyprland (Lua-конфіг) + Quickshell** у стилі «темне скло»:
анімовані паралакс-шпалери з візуалізатором музики, 6 тем, що перефарбовують увесь інтерфейс,
бокова панель як у KDE, буфер обміну, екран блокування, OSD, меню пристроїв і ще купа всього.

![Небо й хмари](screenshots/sky.png)

| Неон Сіті | Синтвейв |
|---|---|
| ![](screenshots/neon-city.png) | ![](screenshots/neon-sunset.png) |
| **Північне сяйво** | **Зоряні гори** |
| ![](screenshots/aurora.png) | ![](screenshots/mountains.png) |

## Інтерфейс

| Бокова панель (Win) | Меню тем (Pause) |
|---|---|
| ![](screenshots/ui/sidepanel.png) | ![](screenshots/ui/themes-menu.png) |
| **Налаштування (Win+I)** | **Буфер обміну (Win+V)** |
| ![](screenshots/ui/settings.png) | ![](screenshots/ui/clipboard.png) |
| **Система (waybar)** | **Мережа** |
| ![](screenshots/ui/panel-sys.png) | ![](screenshots/ui/panel-net.png) |
| **Bluetooth** | **Звук** |
| ![](screenshots/ui/panel-bt.png) | ![](screenshots/ui/panel-audio.png) |
| **Календар** | **Флешки й пристрої** |
| ![](screenshots/ui/panel-cal.png) | ![](screenshots/ui/panel-dev.png) |
| **Меню живлення (Win+M)** | **OSD гучності** |
| ![](screenshots/ui/panel-power.png) | ![](screenshots/ui/osd.png) |

## Оболонка nshell

![](screenshots/ui/nshell-bar.png)

**Вигляд під себе:** `Win+I` → «Шрифти й панель» — шрифт інтерфейсу, заголовків і годинника (Onest, Manrope, Rubik, Nunito, Unbounded, крапковий…), розмір тексту, висота панелі, скло з розмиттям, хвилька звуку. Шрифти лежать у `.local/share/fonts/nshell` (усі вільні, OFL, з українськими літерами).

![](screenshots/ui/nshell-fonts.png)

Один процес Quickshell замість waybar, swaync, wofi і п'яти окремих вікон: панель, бокова панель, пошук
(програми, налаштування, калькулятор), сповіщення, OSD, буфер, теми, налаштування з пошуком.

| Бокова панель | Пошук | Меню kitty |
|---|---|---|
| ![](screenshots/ui/nshell-dash.png) | ![](screenshots/ui/nshell-launcher.png) | ![](screenshots/ui/kitty-menu.png) |

Вона ввімкнена типово. Керування:

```bash
~/.config/wallpapers_QS/tools/nsh restart                      # перезапустити оболонку (ще: log, mem)
~/.config/wallpapers_QS/tools/theme set nothing                # чорно-біла тема з крапковим місяцем
~/.config/wallpapers_QS/tools/nsh rollback                     # повернути waybar і swaync
sudo ~/.config/wallpapers_QS/system/nshell-root                # екран входу в кольорах теми + ліміт заряду одразу при старті
```

## Термінал (kitty + fish)

- **Правий клік**: копіювати, вставити, скопіювати вивід останньої команди чи весь екран, увійти в bash. У програмах, що самі ловлять мишу, — **Shift+правий клік**.
- **Ctrl+Alt+B** або `bash`: увійти в bash; ще раз **Ctrl+Alt+B**, `exit` чи **Ctrl+D** — назад у fish. Тека й експортовані змінні переходять разом з тобою.
- `b <команда>`: виконати одну команду в bash.
- Команда, яку fish не розуміє (`for … do … done`, `$((2+2))`, `[[ … ]]`, `<(…)`), сама виконується через bash. Вимкнути: `set -U bash_redirect off`.

## Що всередині

| Тека | Що це |
|---|---|
| `.config/hypr` | Hyprland **0.57+ з Lua-конфігом** (`hyprland.lua`), hypridle, hyprpaper |
| `.config/wallpapers_QS` | Усі вікна на Quickshell: |
| ├ `bg_parallax_MDRG` | паралакс-шпалери + годинник, плеєр, візуалізатор (cava), що «виростає» з-за гір / будинків |
| ├ `bg_sidepanel` | бокова панель (натиснути й відпустити **Win**) |
| ├ `bg_popups` | вікна мережі / Bluetooth / системи / живлення з waybar |
| ├ `bg_clipboard` | історія буфера обміну з картинками (**Win+V**) |
| ├ `bg_themes` | меню тем з анімаціями (**Pause**) |
| ├ `bg_lock`, `bg_welcome`, `bg_osd` | екран блокування, заставка входу, OSD гучності / яскравості / флешок |
| ├ `bg_pet` | улюблениця на робочому столі (необов'язково, мозок — Ollama) |
| ├ `tools/` | бекенди: `theme`, `clipd`, `powerd` (економія, ліміт заряду), `devices` (флешки), `gamemode`, `osdctl`, `lock` |
| ├ `sddm-theme/glass` | тема екрана входу SDDM |
| └ `boot-splash/archglass` | заставка завантаження Plymouth |
| `.config/quickshell-settings` | вікно налаштувань (**Win+I**): теми, дисплеї, курсор, диски, батарея… |
| └ `nshell` | нова оболонка (див. вище) |
| `.config/waybar` | стара верхня панель (для `nsh rollback`) |
| `.config/kitty`, `.config/fish`, `.config/bash`, `.config/fastfetch` | термінал, оболонки, fetch |
| `.config/swaync`, `wofi`, `wlogout`, `cava`, `btop`, `mpv`, `gtk-3.0/4.0` | решта |
| `.local/share/icons/Glass`, `Minimal` | курсори |

## Встановлення

> Потрібен **Arch Linux** (або похідний) і **Hyprland ≥ 0.57** (з підтримкою `hyprland.lua`).

```bash
git clone https://github.com/Volod3/hyprland-dotfiles.git
cd hyprland-dotfiles
./install.sh
```

Скрипт:
1. ставить потрібні пакети через `pacman` (пропустити — `./install.sh --no-pkgs`);
2. **переносить твої старі конфіги** у `~/.config-backup-<дата>` і копіює нові;
3. підставляє твій `$HOME` і ім'я користувача в шляхи;
4. вмикає тему «Зоряні гори» і робить `fish` оболонкою.

Тему входу SDDM і заставку завантаження Plymouth ставить `./install.sh --extras` (потрібен `sudo`).

Потім вийди з сесії й обери **Hyprland**.

### Вручну (без скрипта)

```bash
cp -r .config/* ~/.config/
cp -r .local/* ~/.local/
grep -rIl /home/voltimeter ~/.config | xargs sed -i "s|/home/voltimeter|$HOME|g"
~/.config/wallpapers_QS/tools/theme set mountains
```

## Клавіші

| Клавіші | Дія |
|---|---|
| **Win** (натиснути й відпустити) | бокова панель |
| **Win+Q** | термінал (kitty) |
| **Win+C** | закрити вікно |
| **Win+Space** / **Win+R** | пошук: програми, налаштування, калькулятор |
| **Win+D** | файли (Dolphin) |
| **Win+V** | буфер обміну |
| **Win+N** | сповіщення |
| **Win+I** | налаштування |
| **Win+L** | заблокувати екран |
| **Win+M** / кнопка живлення | меню живлення |
| **Pause** | меню тем |
| **Win+F** / **F11** | на весь екран |
| **Win+Shift+F** | розгорнути |
| **Win+H** / **Win+PgDown** | згорнути вікно (повернути — запустити програму ще раз, значок 󰖰 у панелі або **Win+Shift+H**) |
| **Win+Shift+V** | плаваюче вікно |
| **Win+Alt+P** | псевдоплитка |
| **Win+1…0** / **Win+Shift+1…0** | робочий стіл / перенести вікно |
| **Win+A** / **Win+Shift+A** | прихований стіл / перенести туди |
| **Win+ЛКМ** / **Win+ПКМ** | перетягнути / змінити розмір |
| **Win+Shift+стрілки** | змінити розмір |
| **Print** | знімок екрана |
| **Shift+Print** / **Win+Shift+S** | знімок зони |
| **Fn-клавіші** | тачпад вкл/викл (Fn+F10 на ASUS), «у літаку», екрани, калькулятор, сон, блокування — стандартні назви, працюють на більшості ноутбуків |

## Теми

6 тем: **Nothing**, **Небо й хмари**, **Неон Сіті**, **Зоряні гори**, **Синтвейв**, **Північне сяйво**.
Тема міняє шпалери і кольори waybar, сповіщень, бокової панелі, вікон Quickshell, kitty та рамок вікон.

```bash
~/.config/wallpapers_QS/tools/theme list        # усі теми
~/.config/wallpapers_QS/tools/theme set neon    # застосувати
~/.config/wallpapers_QS/tools/theme next        # наступна
```

Теми описані в `~/.config/wallpapers_QS/themes/themes.json`.
Якщо міняєш шари шпалер, перерахуй лінію, з-за якої росте візуалізатор:
`python ~/.config/wallpapers_QS/tools/themes/ridge.py` (потрібні `python-numpy`, `python-pillow`).

## Миша

Win+I → **Миша й тачпад**: чутливість, швидкість колесика й тачпада окремо, і **кнопки миші** — бічні / середня /
додаткові кнопки й комбінації з Win·Ctrl·Alt·Shift на дії (столи, згортання, буфер, знімок, гучність, медіа…)
або **свою команду чи скрипт**. Кнопку можна просто натиснути в полі — вибереться сама.

## Зимовий режим ❄️

Win+I → **Теми → Зимовий режим**: *Авто* (з 1 грудня до кінця лютого), *Завжди* або *Вимкнено*, і скільки снігу.
Сніг падає на робочому столі (позаду вікон) і на екрані блокування, унизу поволі наростає замет,
на панелі, боковій панелі, віконцях і **на самих вікнах** лежать снігові шапки з бурульками —
усе вмикається окремо в налаштуваннях.
`~/.config/wallpapers_QS/tools/winter mode on|auto|off`

## Звук, Мережа, Bluetooth

Win+I → **Звук**: куди йде звук і мікрофон (клік по пристрою), гучність, **«одразу перемикати на нові навушники»**
(вимкнеш — звук лишиться на динаміках), те саме для мікрофона. **Мережа**: дротове / Wi-Fi, підключити / відключити.
**Bluetooth**: увімкнути, видимість для телефона, пристрої з кнопками *Підключити · Авто · Забути*.
Кнопки «Налаштування» у вікнах на панелі відкривають саме ці сторінки.

## Само підлаштовується під залізо

- **Ноутбук чи ПК**: на ПК без батареї зникають налаштування батареї, кришки, тачпада, дискретної відеокарти, підсвітки.
- **Підсвітка клавіатури**: якщо є — повзунок, якщо кольорова (ASUS) — ще й вибір кольору та ефекти.
- **Батарея / зарядка / датчик температури** шукаються за типом пристрою (Intel / AMD / ARM, будь-які назви).
- **Bluetooth**: кнопка 󰑓 біля пристрою — автопідключення (навушники, колонка…); агент спарювання (blueman, без іконки) — телефон спокійно спарюється з ПК.

## Під своє залізо

Конфіг писався під ноутбук ASUS TUF (Intel + NVIDIA GTX 1650, 1920×1080@144). Що варто перевірити:

- `~/.config/hypr/hyprland.lua`: `hl.monitor` на початку (назва і частота твого екрана) і `kb_layout` (розкладки, за замовчуванням us, ua);
- `~/.config/hypr/gpu-env.lua`: змінні для гібридної графіки, генерує `tools/powerd` (Win+I → Живлення → Відеокарта);
- `~/.config/hypr/user-settings.lua`: NumLock та інше, що міняється через **Win+I**;
- **ліміт заряду батареї** (80 %) і підсвітка клавіатури працюють там, де ядро їх підтримує;
- `tools/remote-desktop` (VNC через Tailscale) і `claude-phone.service` — особисті штуки, можна не вмикати;
- улюблениці потрібен [Ollama](https://ollama.com) з будь-якою невеликою моделлю, інакше вона просто гуляє екраном.

## Оновити репозиторій зі своїх конфігів

```bash
./sync.sh && git add -A && git commit -m "оновлення" && git push
```

## Не працює?

```bash
qs log -p ~/.config/wallpapers_QS/bg_parallax_MDRG/shell.qml   # помилки шпалер (так само для інших bg_*)
hyprctl configerrors                                            # помилки конфіга Hyprland
```
