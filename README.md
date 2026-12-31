<div align="center">
<img src="screenshots/voltix.svg" width="130" alt="Voltix">

# Voltix

**жива оболонка для Hyprland** · 6 світів · рідке скло · Quickshell

</div>

> [!IMPORTANT]
> **Voltix побудований на основі конфіга [ZaZe0](https://github.com/ZaZe0).** Це форк: основа — робота ZaZe0, а Voltix — окремий проєкт, що виріс із неї з дозволу автора.
> Якщо побачиш у ZaZe0 схожий стіл — це оригінал, а не копія: ZaZe0 зробив його раніше, просто не викладав. Дякую за основу, дозвіл і допомогу! 💛
>
> **Voltix is based on the config by [ZaZe0](https://github.com/ZaZe0).** It is a fork: the foundation is ZaZe0's work, and Voltix is a separate project grown from it with the author's permission.
> If you see a similar desktop from ZaZe0, that is the original, not a copy: it was made earlier and simply wasn't published. Thank you for the foundation, the permission and the help! 💛

**Voltix** — робочий стіл на **Arch Linux + Hyprland (Lua-конфіг) + Quickshell** у стилі «рідке скло»:
анімовані паралакс-шпалери з візуалізатором музики, 6 тем, що перефарбовують увесь інтерфейс,
бокова панель як у KDE, буфер обміну, екран блокування, OSD, меню пристроїв і ще купа всього.

![Небо й хмари](screenshots/sky.png)

| Неон Сіті | Синтвейв |
|---|---|
| ![](screenshots/neon-city.png) | ![](screenshots/neon-sunset.png) |
| **Зоряні гори** | **Свої іграшки в кожної теми** |
| ![](screenshots/mountains.png) | ![](screenshots/ui/sky-disc.jpg) |

## Встановлення

На **Arch Linux** (або похідному: EndeavourOS, CachyOS…) — одна команда від звичайного користувача:

```bash
curl -fsSL https://raw.githubusercontent.com/Volod3/hyprland-dotfiles/main/install.sh | bash
```

Перезавантажся, увійди — і ти вже у Voltix. Скрипт сам:

- оновлює систему й ставить усе потрібне **лише з офіційних репозиторіїв** (без AUR; близько 1 ГБ пакунків і 350 МБ самої оболонки);
- ставить конфіги, а твої старі відкладає в `~/.config-backup-<дата>`;
- бере розкладку клавіатури із системи, вмикає екран входу SDDM із темою Voltix і одразу вибирає Hyprland;
- не чіпає мережу, якщо нею вже хтось керує, і завантажувач.
- малює пета (Міку й Мамбо) з 3D-моделей просто на твоєму ПК: кілька хвилин, потрібні `nodejs` і `npm` (ставляться самі) і будь-який Chrome/Chromium (якщо нема, сам докачується легкий `chrome-headless-shell`).

| | |
| --- | --- |
| Оновити | та сама команда; налаштування, обране й власні звуки лишаються |
| Повернути, як було | `~/.local/share/voltix/install.sh --restore` |
| Без запитань | `… \| bash -s -- --yes` |
| Без екрана входу й служб | `… \| bash -s -- --no-login` |
| Спершу прочитати | `git clone --depth 1 https://github.com/Volod3/hyprland-dotfiles && less hyprland-dotfiles/install.sh` |

**Мови:** українська, англійська й російська. Оболонка бере мову системи (якщо вона інша — англійську); перемкнути можна будь-коли в `Win+I` → «Мова, дата й час», без перезапуску. Переклади лежать у `.config/wallpapers_QS/i18n/`, перевірка нових текстів — `tools/tr.py check`.

Свої зміни до Hyprland пиши в `~/.config/hypr/custom.lua`: оновлення цей файл не чіпає. Журнал встановлення — `~/.local/state/voltix/install.log`.

**English.** On Arch Linux (or a derivative) run the command above as a normal user, reboot and log in: you land in Voltix. It uses only official packages, backs up your old configs to `~/.config-backup-<date>`, and `~/.local/share/voltix/install.sh --restore` undoes it. Run the same command again to update. The interface speaks English, Ukrainian and Russian: it follows your system language, and you can switch it any time in `Win+I` → “Language and time”.

## Інтерфейс

| Бокова панель (Win) | Меню тем (Pause) |
|---|---|
| ![](screenshots/ui/sidepanel.png) | ![](screenshots/ui/themes-menu.png) |
| **Налаштування (Win+I)** | **Буфер обміну (Win+V)** |
| ![](screenshots/ui/settings.png) | ![](screenshots/ui/clipboard.png) |
| **Система** | **Мережа** |
| ![](screenshots/ui/panel-sys.png) | ![](screenshots/ui/panel-net.png) |
| **Bluetooth** | **Звук** |
| ![](screenshots/ui/panel-bt.png) | ![](screenshots/ui/panel-audio.png) |
| **Календар** | **Флешки й пристрої** |
| ![](screenshots/ui/panel-cal.png) | ![](screenshots/ui/panel-dev.png) |
| **Меню живлення (Win+M)** | **OSD гучності** |
| ![](screenshots/ui/panel-power.png) | ![](screenshots/ui/osd.png) |

**Бокова панель у різних темах** — свої шрифти, кнопки, повзунки й жива сценка внизу:

![](screenshots/ui/sidepanel-themes.png)

## Оболонка nshell

![](screenshots/ui/nshell-bar.png)

**Вигляд під себе:** `Win+I` → «Шрифти й панель» — шрифт інтерфейсу, заголовків і годинника (типово «Шрифт теми» — у кожної свій: Geist Mono і крапковий Handjet у Nothing, Exo 2 з Jura в неоні, Play і Russo One в синтвейві, Montserrat у горах, Nunito в небі, Fira Sans Condensed з Oswald у Reflux; або один на всі: Geologica, Onest, Wix Madefor, Geist, Manrope, Rubik, Nunito, Unbounded, крапковий…), розмір тексту, висота панелі, скло з розмиттям, хвилька звуку. Шрифти лежать у `.local/share/fonts/nshell` (усі вільні, OFL, з українськими літерами).

![](screenshots/ui/nshell-fonts.png)

Один процес Quickshell замість waybar, swaync, wofi і п'яти окремих вікон: панель, бокова панель, пошук
(програми, налаштування, калькулятор), сповіщення, OSD, буфер, теми, налаштування з пошуком.

| Звук | Пошук | Меню kitty |
|---|---|---|
| ![](screenshots/ui/panel-audio.png) | ![](screenshots/ui/nshell-launcher.png) | ![](screenshots/ui/kitty-menu.png) |

**Логотип.** На панелі, в меню й на сторінці «Про систему» стоїть логотип твого дистрибутива: `shared/Distro.qml` читає `/etc/os-release` (понад 50 систем; невідома бере логотип «батька» з `ID_LIKE`, а як і того немає — пінгвіна). Перевірити інший: `NSHELL_OS=fedora`. Поруч — анімований логотип Voltix (`shared/VoltixLogo.qml`): у букву V б'є блискавка; клік — ще раз.

![](screenshots/ui/voltix-about.png)

**Рідке скло.** Вікна, меню й бокова панель справді заломлюють те, що під ними: край вигинає зображення, як лінза, грань ловить світло, а за курсором рухається відблиск (`shared/liquid.frag`, `Backdrop.qml`). Бульбашки й кнопки мають легшу версію без заломлення (`shared/glass.frag`). Шейдери збираються і на Mesa, і на NVIDIA.
**Рух.** Бульбашки панелі «випадають» з краю екрана, рядки вікон підпливають по черзі (`shared/Cascade.qml`), виділення перетікає між пунктами, іконки пружинять, вікна Hyprland відкриваються пружиною. У спокої оболонка майже нічого не малює.
**Закриття кліком повз.** Під відкритим вікном лежить прозорий шар (`nshell/Guard.qml`): клік поза вікном закриває його, а прокрутка й рух курсора — ні.
**Панель.** Бульбашки звисають з верхнього краю, видно всі 10 столів. Наведи на батарею — виїдуть температура, процесор і пам'ять. Звук: клік — вимкнути, правий клік — вікно звуку, коліщатко — гучність. Іконки вирівняні за самим малюнком (`shared/Glyph.qml`), цифри однакової ширини — нічого не зсувається. Підсвітка під курсором — скляна крапля, що перетікає між іконками.
**Знімки екрана** (`tools/shot`): `Win+Shift+S` — клік по вікну або своя рамка на «замороженому» екрані з лупою, `Print` — увесь екран. Унизу — великі картки з тим, що можна зробити; підсвічена та, що спрацює від кліку. Знімок завжди потрапляє в буфер і в історію (`Win+V`).

![](screenshots/ui/shot-actions.png)

**Звуки.** Кожна тема звучить своїм світом: арфа, легіт і пташки; неонова трубка й дощ; теплий синт із живою шириною імпульсу, нічний вітер і сова; касета, що розганяється й зупиняється; бар із келихами й монетами; а в Nothing — сухі 8-бітні сигнали кишенькового синтезатора. Усе синтезується з нуля (`tools/themes/sfx_gen.py`). Справжні звуки завантажуються лише на твій ПК, у `sounds/original` (у репозиторії їх немає): `sfx_nothing.py` бере звуки Nothing OS, `sfx_reflux.py` — трейлери гри, `game_reflux.py` — встановлену гру, `sfx_mountains.py` — короткі уривки «Pulsewidth» (Aphex Twin) з каналу R&S Records: для фільму входу в усіх темах і для «Зоряних гір» (без них фільм іде під музику теми). Кілька файлів `подія.ogg`, `подія-2.ogg`… — грає щоразу інший. Гучність грає ноту на кожній сходинці 5 % (`sfx_volume.py`, зразки скла й краплі — [Kenney, CC0](https://kenney.nl/assets/interface-sounds)). Свої файли: `sounds/custom/<тема>/<подія>.ogg`.

**Приколи теми.** На столі в кожної теми свій прилад із кількома іграшками. Клік — наступна, утримати (або правий клік) — дія, коліщатко — хвилини таймера чи дні, потягнути — струснути.

| Тема | Що на столі |
| --- | --- |
| Зоряні гори | небо-платівка: схопи зорі й крути — вони обертаються довкола годинника, лишають сліди, як на довгій витримці, а під рукою крутиться музика (швидше, повільніше, назад). Відпустиш з розмаху — грає далі; подвійний клік — пустити, клік — зупинити |
| Drunken Goddess Reflux | бар Femme: гра в чарки (що ти п'яніший, то більше пливе в очах і глухіша музика), келих-батарея, голографічна карта з передбаченням, монета на ставку, музичний автомат із пляшками-еквалайзером (на них можна грати), таймер «останнє замовлення» |
| Nothing | Glyph Matrix 25×25 із 15 іграшками; показує сповіщення, гучність, зарядку, флешку й знімок екрана |
| Синтвейв | касета-плеєр і кінескопний телевізор: гра «Нічна траса», годинник, батарея, еквалайзер, таймер |
| Небо | паперовий літачок: схопи, розмахнись і кинь — летить по-справжньому й рахує метри |
| Неон Сіті | стіл чистий |

Прилади малюють шейдери `shared/{bar,holo,crt}.frag` на спільній основі `nshell/Gizmo.qml`; небо — `bg_parallax_MDRG/wallpaper/{SkyDisc.qml,sky.frag}` (дані зір із самих шпалер робить `tools/themes/gen_sky.py`). Живий звук — `tools/deck`: процес є, лише поки грають. Під вікнами все завмирає. Малюнків гри в репозиторії немає. Вимкнути: `Win+I` → «Теми» → «Приколи теми».

## Теми

Після створення нових шарів паралаксу запусти `tools/themes/trim_layers.py`: він записує, де в картинці справді щось намальовано, і порожнє більше не малюється щокадру.

6 тем: **Nothing**, **Небо й хмари**, **Неон Сіті**, **Зоряні гори**, **Синтвейв**, **Drunken Goddess Reflux**.

Тема **Drunken Goddess Reflux** — фанатська, за [однойменною грою](https://store.steampowered.com/app/4150720/). Арт гри захищений авторським правом, тож у репозиторії його немає: коли вперше вибираєш тему, `tools/themes/gen_reflux.py` сам завантажує офіційні картинки зі сторінки гри в Steam і ріже їх на шари паралаксу (потрібен інтернет; OpenCV, якщо його нема, ставиться сам в окреме середовище). Звуки теми теж справжні: `sfx_reflux.py` нарізає їх з офіційних трейлерів гри (Steam і YouTube видавця) у `sounds/original/reflux` на твоєму ПК (потрібні `ffmpeg`, `yt-dlp`, `python-numpy`, `python-scipy`); у репозиторії їх немає. Якщо гру встановлено, `game_reflux.py` дістає з її файлів музику й справжні звуки: тему кожного раунду в трьох станах сп'яніння, автомат на 22 треки, вступну пісню для входу. Саму гру він не змінює, а музика лишається на твоєму ПК.
Тема міняє шпалери, звуки, іграшку на столі й кольори панелі, сповіщень, бокової панелі, вікон Quickshell, kitty та рамок вікон.

```bash
~/.config/wallpapers_QS/tools/theme list        # усі теми
~/.config/wallpapers_QS/tools/theme set neon    # застосувати
~/.config/wallpapers_QS/tools/theme next        # наступна
```

Теми описані в `~/.config/wallpapers_QS/themes/themes.json`.
Якщо міняєш шари шпалер, перерахуй лінію, з-за якої росте візуалізатор:
`python ~/.config/wallpapers_QS/tools/themes/ridge.py` (потрібні `python-numpy`, `python-pillow`).

## Пет на столі

На столі живе маленький 3D-персонаж: ходить по верхах вікон, стрибає між робочими столами, танцює під музику, ставить таймери й говорить через локальну модель (Ollama). Його можна схопити й кинути. Правий клік відкриває меню.

- **Персонажі:** **Міку** (Hatsune Miku) і **Мамбо** (Matikanetannhauser з Uma Musume). Перемикаються в меню «Персонаж» або командою `tools/pet cast mambo`.
- **Голос** перемикається окремо: меню «Голос» або `tools/pet voice miku|mambo|off`. Коли міняєш персонажа, голос міняється на його власний.
- **Картинок пета в репозиторії немає.** Тут лежать лише 3D-моделі (`bg_pet/make/models`), голоси (`bg_pet/voices`) і код, що малює анімації. Встановлення саме запускає `tools/pet-build` і за кілька хвилин малює всі рухи в `bg_pet/cast/`. Перемалювати вручну: `~/.config/wallpapers_QS/tools/pet build`.
- Свій вигляд із гіфки, webp або кадрів Shimeji: `tools/pet skin ФАЙЛ`. Він з'явиться в меню як ще один персонаж і в репозиторій не потрапить.
- Автори моделей і голосів, ліцензії: [`bg_pet/CREDITS.md`](.config/wallpapers_QS/bg_pet/CREDITS.md). Моделі тільки для некомерційного використання.

**English.** The desktop pet is a small 3D character, **Miku** or **Mambo**, that walks on your windows, dances to music and chats through a local model. Use the menu or `tools/pet cast …` / `tools/pet voice …` to switch the character and, separately, the voice. The repository holds only the models, voices and the renderer. The installer renders the animation frames on your PC with `tools/pet-build` (it needs nodejs, npm and a Chromium-based browser, or it downloads `chrome-headless-shell` itself). Model and voice credits are in `bg_pet/CREDITS.md`; non-commercial use only.

## Миша

Win+I → **Миша й тачпад**: чутливість, швидкість колесика й тачпада окремо, і **кнопки миші** — бічні / середня /
додаткові кнопки й комбінації з Win·Ctrl·Alt·Shift на дії (столи, згортання, буфер, знімок, гучність, медіа…)
або **свою команду чи скрипт**. Кнопку можна просто натиснути в полі — вибереться сама.

## Зимовий режим ❄️

Win+I → **Теми → Зимовий режим**: *Авто* (з 1 грудня до кінця лютого), *Завжди* або *Вимкнено*, і скільки снігу.
Сніг падає на робочому столі (позаду вікон) і на екрані блокування, унизу поволі наростає замет,
на боковій панелі й **на самих вікнах** лежать снігові шапки.

![](screenshots/ui/snow.png)

Сніг справжній на дотик: проведи по ньому курсором — він розлетиться крупинками, збереться в кучугуру збоку
і потроху насиплеться знову. Там само налаштовується, де він лежить, ліміт товщини на вікнах і внизу, швидкість
і чи можна його згрібати. У грі та на весь екран снігу на вікнах немає. Форма рахується одним шейдером
(`shared/Snow.qml`, `shared/snow.frag`), без текстур; коли сніг набрався до ліміту — перемальовування зупиняється.
`~/.config/wallpapers_QS/tools/winter mode on|auto|off`

## Звук, Мережа, Bluetooth

Win+I → **Звук**: куди йде звук і мікрофон (клік по пристрою), гучність, **«одразу перемикати на нові навушники»**
(вимкнеш — звук лишиться на динаміках), те саме для мікрофона. **Мережа**: дротове / Wi-Fi, підключити / відключити.
**Bluetooth**: увімкнути, видимість для телефона, пристрої з кнопками *Підключити · Авто · Забути*.
Кнопки «Налаштування» у вікнах на панелі відкривають саме ці сторінки.

## Само підлаштовується під залізо

- **Ноутбук чи ПК**: на ПК без батареї зникають налаштування батареї, кришки, тачпада, дискретної відеокарти, підсвітки.
- **Чого нема — того не видно**: без Bluetooth, Wi-Fi, мікрофона, батареї чи яскравості екрана зникають їхні кнопки на панелі, рядки у вікнах і сторінки налаштувань.
- **Розмір екрана**: годинник і панель самі підлаштовуються під малі екрани (перевірено на 1366×768).
- **Підсвітка клавіатури**: якщо є — повзунок яскравості; якщо ноутбук уміє (ASUS) — ще й ефект і колір. Кнопки в кольорах теми, палітра розкривається з рядка «Колір».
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

## Автори й подяка

- **[ZaZe0](https://github.com/ZaZe0)** — конфіг, з якого виріс Voltix, і допомога в роботі над ним.
- **[Volod3](https://github.com/Volod3)** — Voltix.
- Моделі й голоси пета: Project World (Міку, CC BY 4.0), MichelezRose (Мамбо, CC BY-NC 3.0) — подробиці в [`bg_pet/CREDITS.md`](.config/wallpapers_QS/bg_pet/CREDITS.md).

**Credits.** Voltix grew out of the config by [ZaZe0](https://github.com/ZaZe0), who also helped along the way.
