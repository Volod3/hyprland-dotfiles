import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "components"
import "pages"

// Центр налаштувань Hyprland «Азур» — окремий Quickshell-застосунок.
// Запуск: ~/.config/theme-switch/bin/hypr-settings (або qs -p цей файл)
Scope {
    id: root
    signal closeReq()
    property string find: ""             // підсвітити й прокрутити до цього пункту (пошук)

    property int page: 4
    property var titles: ["Комбінації клавіш", "Оформлення", "Ефекти та ігровий режим", "Про систему",
                          "Живлення та сон", "Екран", "Клавіатура", "Миша й тачпад", "Вікна", "Сповіщення", "Диски", "Теми",
                          "Звук", "Мережа", "Bluetooth", "Мова, дата й час", "Віддалений доступ", "Шрифти й панель", "Підсвітка", "Пет"]
    property bool shown: true              // оболонка тримає вікно напоготові й лише показує / ховає
    property var subtitles: [
        "гарячі клавіші з ~/.config/hypr/hyprland.lua — лише перегляд",
        "відступи, рамка, заокруглення, прозорість, розмиття",
        "ігровий режим, шпалери, знімки екрана",
        "оболонка Voltix, дистрибутив, залізо й версії",
        "затемнення, вимкнення екрана, блокування, сон, режим живлення",
        "дисплеї й монітори, яскравість, масштаб, нічний режим, частота",
        "розкладки, перемикання мови, повтор клавіш",
        "чутливість, прокрутка, тачпад",
        "фокус, розмітка, курсор, затемнення неактивних",
        "«Не турбувати» і центр сповіщень",
        "місце на диску, файли, флешки",
        "шпалери й кольори всього інтерфейсу · швидко — Pause",
        "куди йде звук, мікрофон, автоперемикання на навушники",
        "дротове з'єднання, Wi-Fi, збережені мережі",
        "пристрої, автопідключення, видимість для телефона",
        "мова інтерфейсу, час з інтернету, часовий пояс, годинник на панелі",
        "Tailscale, автовхід, керування з телефона",
        "шрифти, розмір тексту й панелі, скло, хвилька звуку",
        "світлодіодна стрічка: екран, колір або ефект — Hyperion",
        "Мамбо на столі: розмір, голос, характер, тема, розмова"
    ]

    // ── описи нових сторінок (pages/SchemaPage.qml) ──
    readonly property var minutes: ({ mul: 60, suffix: " хв", from: 0, step: 1, zeroText: "ніколи" })
    function m(o) { return Object.assign({}, minutes, o) }
    readonly property var powerSchema: [
        { title: "Енергозбереження екрана", icon: "\uf186", items: [
            m({ type: "slider", key: "idle.dim", label: "Затемнити екран через", to: 30 }),
            m({ type: "slider", key: "idle.dpms", label: "Вимкнути екран через", to: 60 }),
            m({ type: "slider", key: "idle.lock", label: "Заблокувати через", to: 60 }),
            m({ type: "slider", key: "idle.suspend", label: "Сон (suspend) через", to: 120 }),
            { needs: "hw.battery", type: "toggle", key: "idle.ac_suspend", label: "Засинати й на зарядці", hint: "вимкнено — від мережі ПК не засинає (щоб був доступний з телефона); від батареї — засинає" },
            { type: "toggle", key: "idle.lock_before_sleep", label: "Блокувати перед сном", hint: "після пробудження — екран блокування з паролем" },
            { type: "toggle", key: "misc:mouse_move_enables_dpms", label: "Будити вимкнений екран рухом миші", hint: "лише вимкнений екран; зі СНУ миша не будить (клавіатура, кришка, кнопка живлення)" },
            { type: "toggle", key: "misc:key_press_enables_dpms", label: "Будити екран клавішею" }
        ]},
        { title: "Після увімкнення ПК", icon: "\uf011", items: [
            { type: "toggle", key: "remote.autologin", label: "Автоматичний вхід", hint: "без екрана входу SDDM: ПК сам входить у сеанс. Пароль гаманця (KWallet, Chrome) — той, що вводиш на екрані блокування" },
            { type: "toggle", key: "remote.autologin_lock", label: "Одразу блокувати після автовходу", hint: "без цього будь-хто з ноутбуком у руках потрапить у твій сеанс. Розблокувати — паролем (і через VNC)" },
            { type: "toggle", key: "boot.film", label: "Фільм входу", hint: "раз після ввімкнення: чорна діра, схід сонця й вітання · клавіша пропускає" },
            { type: "toggle", key: "boot.film_sound", label: "Звук фільму", hint: "Aphex Twin — Pulsewidth у всіх темах, гучність — як у звуків інтерфейсу" },
            { type: "button", label: "Подивитися фільм зараз", text: "Показати", cmd: "NSHELL_FILM=1 qs -p ~/.config/wallpapers_QS/bg_welcome/shell.qml" }
        ]},
        { needs: "hw.lid", title: "Коли закриваєш кришку", icon: "\uf109", items: [
            { type: "choice", key: "lid.battery", label: "Від батареї", options: [
                { v: "suspend", t: "Сон" }, { v: "lock", t: "Блокування" }, { v: "screen", t: "Вимкнути екран" }, { v: "nothing", t: "Нічого" } ] },
            { type: "choice", key: "lid.ac", label: "Від мережі", options: [
                { v: "suspend", t: "Сон" }, { v: "lock", t: "Блокування" }, { v: "screen", t: "Вимкнути екран" }, { v: "nothing", t: "Нічого" } ] }
        ]},
        { title: "Режим живлення", icon: "\uf0e7", items: [
            { type: "choice", key: "power.profile", label: "Профіль", options: [
                { v: "power-saver", t: "Економія" }, { v: "balanced", t: "Баланс" }, { v: "performance", t: "Потужність" } ] },
            { needs: "hw.battery", type: "choice", key: "power.on_battery", label: "Коли відключаєш зарядку", hint: "профіль перемкнеться сам", options: [
                { v: "keep", t: "Не міняти" }, { v: "balanced", t: "Баланс" }, { v: "power-saver", t: "Економія" } ] },
            { needs: "hw.battery", type: "choice", key: "power.on_ac", label: "Коли підключаєш зарядку", options: [
                { v: "keep", t: "Не міняти" }, { v: "balanced", t: "Баланс" }, { v: "performance", t: "Потужність" } ] },
            { needs: "hw.battery", type: "choice", key: "power.critical_action", label: "Коли заряд 3%", hint: "сповіщення — на 20%, 10% і 5%. Якщо сон не втримається (батарея будить ноутбук), він вимкнеться через 30 с", options: [
                { v: "suspend", t: "Сон" }, { v: "poweroff", t: "Вимкнути" }, { v: "none", t: "Нічого" } ] },
            { needs: "hw.battery", type: "slider", key: "power.low_battery", label: "Економія, коли заряд нижче", from: 0, to: 50, step: 5, suffix: "%", zeroText: "ніколи" },
            { needs: "hw.battery", type: "toggle", key: "notify.battery_osd", label: "Сповіщати про зарядку", hint: "спливаюче вікно та звук при підключенні/відключенні зарядки" },
            { type: "button", label: "Батарея, процеси, навантаження", text: "Відкрити", cmd: "qs -p ~/.config/wallpapers_QS/nshell/shell.qml ipc call popup toggle sys" }
        ]},
        { title: "Що вимикає «Економія»", icon: "\uf06c", items: [
            { needs: "hw.highhz", type: "toggle", key: "eco.hz60", label: "Екран 60 Гц", labelKey: "label.eco_hz60", hintKey: "hint.eco_hz60" },
            { type: "toggle", key: "eco.effects", label: "Без розмиття й тіней", hint: "розмиття під вікнами — найважча робота для відеокарти" },
            { type: "toggle", key: "eco.static_wallpaper", label: "Статичні шпалери", hint: "паралакс і хвилька cava зупиняються" },
            { type: "toggle", key: "eco.hide_pet", label: "Ховати пета", hint: "і вивантажувати модель Ollama з пам'яті" },
            { needs: "hw.turbo", type: "toggle", key: "eco.no_turbo", label: "Без турбобусту процесора", hint: "трохи повільніше, але холодніше й набагато економніше" },
            { needs: "hw.kbdlight", type: "toggle", key: "eco.kbd_light", label: "Гасити підсвітку клавіатури" },
            { needs: "hw.dgpu", type: "toggle", key: "eco.dgpu_off", label: "Повністю вимикати NVIDIA", hint: "найбільша економія (~3–4 Вт): BIOS не дає їй засинати самій. Після «Економії» вмикається знову" },
            { type: "toggle", key: "eco.ambilight", label: "Вимикати динамічну підсвітку", hint: "інакше вона працює далі, але вдвічі рідше бере кадри екрана" },
            { type: "toggle", key: "eco.snow", label: "Без снігу на вікнах", hint: "взимку: шапки на вікнах і замет унизу столу зникають, поки триває економія" },
            { type: "toggle", key: "eco.deep", label: "Глибока економія", hint: "диск і незайняті пристрої засинають, відеочіп Intel — до 2/3 частоти; USB не чіпається" },
            { needs: "hw.backlight", type: "slider", key: "eco.brightness", label: "Обмежити яскравість до", from: 0, to: 100, step: 5, suffix: "%", zeroText: "не змінювати" }
        ]},
        { title: "Батарея без втрати краси", icon: "\uf1e6", items: [
            { type: "choice", key: "perf.border_anim", label: "Рамка вікон, що переливається",
              hint: "поки крутиться, екран перемальовується 144 рази/с без зупинки (~10% процесора). Зупинена — ті самі кольори, просто нерухомо",
              options: [ { v: "always", t: "Завжди" }, { v: "ac", t: "Лише на зарядці" }, { v: "off", t: "Нерухома" } ] },
            { type: "toggle", key: "perf.wall_pause", label: "Пауза шпалер під вікнами",
              hint: "паралакс, хвилька й самоплив замирають, поки шпалери закриті вікнами — непомітно, але не жере" },
            { type: "choice", key: "perf.snow_behind", label: "Сніг за вікнами",
              hint: "коли вікна закривають стіл. На весь екран (F11) зупиняється завжди",
              options: [ { v: "never", t: "Падає завжди" }, { v: "battery", t: "Замирає від батареї" }, { v: "always", t: "Замирає завжди" } ] },
            { needs: "hw.highhz", type: "toggle", key: "perf.battery_hz60", label: "60 Гц від батареї", hint: "і в «Балансі»; на зарядці — знову максимум" },
            { needs: "hw.battery", type: "toggle", key: "perf.ambilight_battery", label: "Вимикати підсвітку й у «Балансі» від батареї", hint: "типово підсвітка гасне лише в «Економії»; на зарядці вмикається знову" },
            { needs: "hw.dgpu", type: "toggle", key: "perf.dgpu_battery", label: "Вимикати NVIDIA від батареї", hint: "і в «Балансі», не лише в «Економії»: −3–4 Вт, довше працює від батареї. На зарядці й під час гри вмикається знову" },
        ]},
        { title: "Google Chrome", icon: "\uf268", items: [
            { type: "choice", key: "chrome.mode", label: "Режим вікон",
              hint: "Wayland — рідний: менше жере, без «скляних» рамок навколо меню. X11 — запасний варіант. Діє після перезапуску Chrome",
              options: [ { v: "wayland", t: "Wayland" }, { v: "x11", t: "X11 (XWayland)" } ] },
            { type: "toggle", key: "chrome.hwvideo", label: "Апаратне відео", hint: "YouTube декодує відеочіп Intel, а не процесор (AV1 вимикається — Intel UHD його не вміє)" },
            { type: "button", label: "Щось невидиме не пропускає кліки?", hint: "наведи мишу на ту ділянку й натисни Win+Ctrl+X — покаже, що там, і прибере",
              text: "Перевірити зараз", cmd: "~/.config/wallpapers_QS/tools/whatsthere" }
        ]},
        { needs: "hw.dgpu", title: "Відеокарта", icon: "\uf26c", items: [
            { type: "note", label: "Робочий стіл (Hyprland, панелі, шпалери)", hintKey: "hint.gpu_desktop" },
            { type: "choice", key: "gpu.apps", label: "Програми та ігри", hintKey: "gpu.info", options: [
                { v: "auto", t: "Авто" }, { v: "igpu", t: "Вбудована" }, { v: "dgpu", t: "Дискретна", tKey: "label.gpu_dgpu" } ] },
            { type: "note", label: "Як це працює", hint: "діє на програми, запущені після зміни; в «Економії» — завжди вбудована" },
            { type: "toggle", key: "gpu.external", label: "Зовнішній монітор (HDMI / USB-C)", hint: "ці роз'єми під'єднані до NVIDIA. Увімкнено — монітор працює, але NVIDIA ніколи не вимикається. Діє після перевходу в сеанс" }
        ]},
        { needs: "hw.chargelimit", title: "Захист батареї", icon: "\uf240", items: [
            { type: "choice", key: "battery.limit", label: "Заряджати до", hintKey: "battery.info", options: [
                { v: "60", t: "60%" }, { v: "80", t: "80% (типово)" }, { v: "90", t: "90%" }, { v: "100", t: "100%" } ] },
            { type: "note", label: "Навіщо", hint: "батарея, що стоїть на 100%, старіє швидше; 80% — запас на відключення світла і довге життя батареї" },
            { type: "button", label: "Потрібна повна батарея в дорогу?", hint: "до 100% лише цього разу — після відключення зарядки ліміт повернеться",
              text: "Зарядити до 100% один раз", cmd: "~/.config/wallpapers_QS/tools/powerd full-once" }
        ]}
    ]
    readonly property var themeFont: ({ v: "theme", t: "Шрифт теми" })      // у кожної теми свій (shared/Skin.qml)
    readonly property var fontList: [ themeFont, { v: "Geologica", t: "Geologica" }, { v: "Onest", t: "Onest" }, { v: "Wix Madefor Display", t: "Wix Madefor" }, { v: "Geist", t: "Geist" }, { v: "Manrope", t: "Manrope" }, { v: "Rubik", t: "Rubik" }, { v: "Nunito", t: "Nunito" }, { v: "Golos Text", t: "Golos" },
                                      { v: "Montserrat", t: "Montserrat" }, { v: "Inter", t: "Inter" }, { v: "Comfortaa", t: "Comfortaa" }, { v: "JetBrainsMono Nerd Font", t: "JetBrains Mono" } ]
    readonly property var ledSchema: [
        { title: "Стрічка за монітором", icon: "\uf0eb", items: [
            { type: "toggle", key: "led.on", label: "Динамічна підсвітка", hintKey: "led.status" },
            { type: "choice", key: "led.mode", label: "Що показує", options: [ { v: "screen", t: "Екран" }, { v: "color", t: "Колір" }, { v: "effect", t: "Ефект" } ] },
            { when: ["led.mode", "color"], type: "colors", key: "led.color", label: "Колір",
              options: ["#ffffff", "#ffb46b", "#ff8a00", "#ff2d2d", "#ff3ea5", "#9b4dff", "#2f6bff", "#00c2ff", "#00d98b", "#7ddc1f"] },
            { when: ["led.mode", "effect"], type: "chips", key: "led.effect", label: "Ефект", optionsKey: "led.effects" },
            { type: "button", label: "Перевірити стрічку", hint: "червоний, зелений, синій, білий — по секунді", text: "Блимнути", cmd: "~/.config/wallpapers_QS/tools/ambilight test" }
        ]},
        { title: "Світло", icon: "\uf185", items: [
            { type: "slider", key: "led.brightness", label: "Яскравість", from: 5, to: 100, step: 5, suffix: "%" },
            { type: "slider", key: "led.saturation", label: "Насиченість", from: 0, to: 200, step: 10, suffix: "%", hint: "100% — як на екрані" },
            { type: "slider", key: "led.temperature", label: "Теплота білого", from: 2700, to: 9000, step: 100, suffix: " K", hint: "менше — тепліше, 6600 — без змін" }
        ]},
        { when: ["led.mode", "screen"], title: "Реакція на екран", icon: "\uf108", items: [
            { type: "slider", key: "led.smooth", label: "Плавність переходів", from: 0, to: 600, step: 50, suffix: " мс", zeroText: "миттєво", hint: "менше — різкіше йде за картинкою; після зміни стрічка на мить гасне" },
            { type: "slider", key: "led.fps", label: "Кадрів за секунду", from: 10, to: 60, step: 5, hint: "нерухомий екран однаково майже нічого не коштує" },
            { type: "toggle", key: "led.border", label: "Не враховувати чорні смуги", hint: "у фільмах стрічка бере колір із самої картинки" }
        ]},
        { needs: "hw.battery", title: "Від батареї", icon: "\uf240", items: [
            { type: "toggle", key: "perf.ambilight_battery", label: "Вимикати без зарядки" },
            { type: "toggle", key: "eco.ambilight", label: "Вимикати в режимі економії" }
        ]}
    ]
    readonly property var petSchema: [
        { title: "Мамбо", icon: "\uf1b0", items: [
            { type: "toggle", key: "pet.on", label: "Показувати на столі", hint: "сховати можна й з її меню (права кнопка)" },
            { type: "slider", key: "pet.height", label: "Розмір", from: 120, to: 320, step: 10, suffix: " px" },
            { type: "toggle", key: "pet.themed", label: "Під тему", hint: "сяйво, відтінок і колір сердечок і зірочок — з поточної теми" },
            { type: "toggle", key: "pet.above", label: "Поверх вікон на весь екран" },
            { type: "note", label: "Як з нею гратися", hint: "погладити — поводи мишкою по голові або клацни · кинути — потягни за тіло · сильно об край — вдариться й посидить із зірочками" }
        ]},
        { title: "Голос", icon: "\uf028", items: [
            { type: "toggle", key: "pet.voice", label: "Голос" },
            { when: ["pet.voice", "true"], type: "slider", key: "pet.volume", label: "Гучність", from: 5, to: 100, step: 5, suffix: "%" },
            { when: ["pet.voice", "true"], type: "choice", key: "pet.chatter", label: "Муркоче сама", options: [
                { v: "often", t: "Часто" }, { v: "normal", t: "Іноді" }, { v: "rare", t: "Рідко" }, { v: "never", t: "Ніколи" } ] }
        ]},
        { title: "Поведінка", icon: "\uf004", items: [
            { type: "toggle", key: "pet.roam", label: "Гуляє сама" },
            { when: ["pet.roam", "true"], type: "choice", key: "pet.pace", label: "Характер", options: [
                { v: "calm", t: "Спокійна" }, { v: "normal", t: "Звичайна" }, { v: "lively", t: "Непосида" } ] },
            { when: ["pet.roam", "true"], type: "toggle", key: "pet.fly", label: "Перелітає з вікна на вікно" },
            { type: "toggle", key: "pet.climb", label: "Стоїть на вікнах", hint: "інакше ходить лише низом екрана" },
            { type: "toggle", key: "pet.desks", label: "Ходить за тобою між робочими столами" },
            { type: "slider", key: "pet.nap", label: "Засинає, якщо не чіпати", from: 0, to: 60, step: 5, suffix: " хв", zeroText: "ніколи" },
            { type: "toggle", key: "pet.dance", label: "Танцює під музику" },
            { when: ["pet.dance", "true"], type: "toggle", key: "pet.titles", label: "Називає пісню" }
        ]},
        { title: "Розмова", icon: "\uf086", items: [
            { type: "toggle", key: "pet.mind", label: "Може говорити", hint: "локальна модель через Ollama — розмова не йде в хмару" },
            { when: ["pet.mind", "true"], type: "toggle", key: "pet.internet", label: "Шукає в інтернеті", hint: "погода, новини, ціни" },
            { when: ["pet.mind", "true"], type: "toggle", key: "pet.terminal", label: "Дивиться стан ПК командами", hint: "лише безпечні: df, uptime, ping…" },
            { when: ["pet.mind", "true"], type: "button", label: "Почати розмову з чистого аркуша", text: "Забути розмову", cmd: "~/.config/wallpapers_QS/tools/pet forget" }
        ]},
        { title: "Кадри", icon: "\uf1b2", items: [
            { type: "button", label: "Перемалювати Мамбо з 3D-моделі", hint: "кілька хвилин; знадобиться, якщо кадри пошкодились", text: "Перемалювати", cmd: "~/.config/wallpapers_QS/tools/pet build" }
        ]}
    ]
    readonly property var lookSchema: [
        { title: "Шрифти", icon: "\uf031", items: [
            { type: "fonts", key: "ui.font", label: "Основний шрифт", hint: "панель, меню, налаштування, сповіщення", sample: "Привіт, їжаче", options: fontList },
            { type: "fonts", key: "ui.font_head", label: "Заголовки", sample: "Налаштування",
              options: [ themeFont, { v: "", t: "Як основний" }, { v: "Handjet", t: "Крапковий" }, { v: "Unbounded", t: "Unbounded" }, { v: "Montserrat", t: "Montserrat" }, { v: "Comfortaa", t: "Comfortaa" }, { v: "Rubik", t: "Rubik" } ] },
            { type: "fonts", key: "ui.font_digits", label: "Годинник", sample: "12:45",
              options: [ themeFont, { v: "Doto", t: "Крапковий" }, { v: "", t: "Як основний" }, { v: "Unbounded", t: "Unbounded" }, { v: "Montserrat", t: "Montserrat" }, { v: "Comfortaa", t: "Comfortaa" }, { v: "JetBrainsMono Nerd Font", t: "JetBrains Mono" } ] },
            { type: "fonts", key: "ui.font_bar", label: "Верхня панель", sample: "1 2 3 80%",
              options: [ { v: "", t: "Як основний" }, { v: "JetBrainsMono Nerd Font", t: "JetBrains Mono" }, { v: "Onest", t: "Onest" }, { v: "Manrope", t: "Manrope" }, { v: "Rubik", t: "Rubik" }, { v: "Montserrat", t: "Montserrat" } ] },
            { type: "slider", key: "ui.text", label: "Розмір тексту", from: 90, to: 115, step: 5, suffix: "%" }
        ]},
        { title: "Панель", icon: "\uf0c9", items: [
            { type: "slider", key: "ui.bar", label: "Висота панелі", from: 32, to: 56, step: 2, suffix: " px" },
            { type: "toggle", key: "ui.wave", label: "Хвилька звуку", hint: "на панелі, поки щось грає" },
            { type: "toggle", key: "ui.glass", label: "Напівпрозоре скло", hint: "крізь панелі й вікна видно розмиті шпалери; вимкнено — трохи легше для відеокарти" }
        ]}
    ]
    readonly property var themesSchema: [
        { title: "Теми робочого столу", icon: "\uf1fc", items: [
            { type: "themes", key: "theme", label: "Шпалери й кольори всього інтерфейсу", hint: "клік — перемкнути з анімацією; швидке меню — клавіша Pause / Break" }
        ]},
        { title: "Приколи теми", icon: "\uf005", items: [
            { type: "toggle", key: "fx.toy", label: "Предмет теми на столі", hint: "у кожної теми свій: небо-платівка (схопи зорі й крути), чарки, літачок, касета, Glyph Matrix; у «Неон Сіті» нема" },
            { type: "toggle", key: "fx.side", label: "Сценка в боковій панелі", hint: "світлодіодне табло з понгом, дощ і неон, гори, дорога, келих чи небо; оживає від кліку" },
            { type: "toggle", key: "fx.skin", label: "Панелі з матеріалу теми", hint: "діоди, неонова трубка, зоряне скло, екран касетника, рожевий напій; вимкнено — скрізь рідке скло" }
        ]},
        { title: "Тема Nothing", icon: "\uf111", items: [
            { type: "toggle", key: "nothing.lights", label: "Світло Glyph", hint: "краї екрана блимають у такт звукам; гучність і яскравість — смугою світла" },
            { type: "toggle", key: "nothing.matrix", label: "Glyph Matrix на столі", hint: "15 іграшок: клік — наступна, утримати — дія" }
        ]},
        { title: "Зимовий режим", icon: "\uf2dc", items: [
            { type: "choice", key: "winter.mode", label: "Сніг і зимовий вайб",
              hint: "сніг, замет, снігові шапки",
              options: [ { v: "auto", t: "Авто (грудень – лютий)" }, { v: "on", t: "Завжди" }, { v: "off", t: "Вимкнено" } ] },
            { type: "slider", key: "winter.snow", label: "Скільки снігу падає", from: 10, to: 100, step: 5, suffix: "%" },
            { type: "toggle", key: "winter.windows", label: "Сніг на вікнах", hint: "накопичується на верхніх краях; у грі та на весь екран його немає" },
            { type: "toggle", key: "winter.floor", label: "Замет унизу робочого столу", hint: "поволі наростає, поки йде сніг" },
            { type: "toggle", key: "snow.panels", label: "Сніг на бічній панелі" },
            { type: "toggle", key: "snow.scoop", label: "Згрібати мишкою", hint: "проведи курсором по снігу — він розлетиться, а потім набереться знову" },
            { type: "slider", key: "snow.max", label: "Ліміт на вікнах", hint: "товще за це сніг не набирається; між вікнами — не вище за проміжок", from: 6, to: 40, step: 2, suffix: " px" },
            { type: "slider", key: "snow.floor_max", label: "Ліміт замету внизу", from: 20, to: 140, step: 4, suffix: " px" },
            { type: "choice", key: "snow.minutes", label: "Як швидко набирається",
              options: [ { v: "1", t: "За хвилину" }, { v: "3", t: "Швидко" }, { v: "6", t: "Звичайно" }, { v: "20", t: "Поволі" } ] }
        ]}
    ]
    readonly property var disksSchema: [
        { title: "Місце на диску", icon: "\uf0a0", items: [
            { type: "button", label: "Що займає місце — уся система", hint: "Filelight: кольорова карта папок і файлів за розміром", text: "Відкрити", cmd: "filelight /" },
            { type: "button", label: "Що займає місце — домашня тека", text: "Відкрити", cmd: "filelight ~" },
            { type: "button", label: "Файли", hint: "Dolphin", text: "Відкрити", cmd: "dolphin" },
            { type: "button", label: "Диски й навантаження", hint: "заповненість, швидкість, процеси", text: "Відкрити", cmd: "qs -p ~/.config/wallpapers_QS/nshell/shell.qml ipc call popup toggle sys" }
        ]},
        { title: "Флешки й знімні диски", icon: "\uf287", items: [
            { type: "choice", key: "devices.onconnect", label: "Коли підключаєш флешку", options: [
                { v: "menu", t: "Меню пристроїв" }, { v: "files", t: "Відкрити файли" }, { v: "none", t: "Нічого" } ] },
            { type: "toggle", key: "devices.automount", label: "Монтувати автоматично", hint: "щойно підключиш — з'явиться у Dolphin і в меню флешок на панелі" },
            { type: "button", label: "Меню пристроїв", hint: "від'єднати безпечно, прогрес запису", text: "Відкрити", cmd: "qs -p ~/.config/wallpapers_QS/nshell/shell.qml ipc call popup open dev" },
            { type: "button", label: "Форматувати флешку", hint: "меню флешок → «Форматувати»: exFAT / FAT32 / NTFS / ext4, назва, один клік", text: "Відкрити", cmd: "qs -p ~/.config/wallpapers_QS/nshell/shell.qml ipc call popup open dev" }
        ]}
    ]
    readonly property var displaySchema: [
        { title: "Дисплеї", icon: "\uf108", items: [
            { type: "displays", key: "monitors", label: "Монітори", hint: "як у KDE: роздільність, частота, масштаб, розташування другого екрана, дзеркало, поворот" }
        ]},
        { title: "Екран", icon: "\uf108", items: [
            { needs: "hw.backlight", type: "slider", key: "display.brightness", label: "Яскравість", from: 1, to: 100, suffix: "%" },
            { type: "choice", key: "display.scale", label: "Масштаб", hint: "розмір усього на екрані", options: [
                { v: 1, t: "100%" }, { v: 1.25, t: "125%" }, { v: 1.5, t: "150%" }, { v: 2, t: "200%" } ] },
            { type: "choice", key: "misc:vrr", label: "Адаптивна частота (VRR)", options: [
                { v: 0, t: "Вимк" }, { v: 1, t: "Завжди" }, { v: 2, t: "В іграх" } ] }
        ]},
        { title: "Нічний режим", icon: "\uf186", items: [
            { type: "toggle", key: "night.enabled", label: "Нічне світло", hint: "тепліші кольори — менше синього ввечері (hyprsunset)" },
            { type: "toggle", key: "night.schedule", label: "За розкладом", hint: "вмикається й вимикається саме у вказаний час" },
            { type: "time", key: "night.from", label: "Вмикати о", hint: "коліщатко / клік — змінити", presets: ["19:00", "20:00", "21:00", "22:00"] },
            { type: "time", key: "night.to", label: "Вимикати о", hint: "ПКМ — назад", presets: ["06:00", "07:00", "08:00"] },
            { type: "slider", key: "night.temp", label: "Температура кольору", hint: "менше — тепліше", from: 2500, to: 6500, step: 100, suffix: " K" }
        ]}
    ]
    readonly property var keyboardSchema: [
        { title: "Розкладки", icon: "\uf11c", items: [
            { type: "layouts", key: "input:kb_layout", label: "Розкладки", hint: "порядок = порядок перемикання" },
            { type: "choice", key: "input:kb_options", label: "Перемикання мови", options: [
                { v: "grp:alt_shift_toggle", t: "Alt+Shift" }, { v: "grp:ctrl_shift_toggle", t: "Ctrl+Shift" },
                { v: "grp:caps_toggle", t: "CapsLock" }, { v: "grp:win_space_toggle", t: "Win+Space" } ] }
        ]},
        { title: "Набір тексту", icon: "\uf031", items: [
            { type: "slider", key: "input:repeat_delay", label: "Затримка перед повтором", from: 150, to: 1000, step: 10, suffix: " мс" },
            { type: "slider", key: "input:repeat_rate", label: "Швидкість повтору", from: 5, to: 60, suffix: " /с" },
            { type: "toggle", key: "input:numlock_by_default", label: "Num Lock увімкнений одразу", hint: "у системі, на екрані входу, на екрані блокування і в консолях (спитає пароль)" }
        ]},
        { title: "Підсвітка клавіатури", icon: "\uf11c", items: [
            { type: "kbdlight", key: "kbd", label: "" }
        ]}
    ]
    readonly property var mouseSchema: [
        { title: "Миша", icon: "\uf245", items: [
            { type: "slider", key: "input:sensitivity", label: "Чутливість", from: -1, to: 1, step: 0.05, decimals: 2 },
            { type: "choice", key: "input:accel_profile", label: "Прискорення", options: [ { v: "", t: "Адаптивне" }, { v: "flat", t: "Без прискорення" } ] },
            { type: "toggle", key: "input:natural_scroll", label: "Природна прокрутка (миша)" },
            { type: "slider", key: "input:scroll_factor", label: "Чутливість колесика (швидкість прокрутки)", from: 0.2, to: 3, step: 0.1, decimals: 1, suffix: "×" },
            { type: "toggle", key: "input:left_handed", label: "Для лівші (поміняти кнопки)" },
            { type: "choice", key: "input:follow_mouse", label: "Фокус вікна", options: [
                { v: 1, t: "За мишею" }, { v: 2, t: "Клік" }, { v: 0, t: "Не міняти" } ] }
        ]},
        { needs: "hw.touchpad", title: "Тачпад", icon: "\uf0a6", items: [
            { needs: "hw.touchpad", type: "toggle", key: "touchpad.enabled", label: "Сенсорна панель", hint: "також клавіша зі значком тачпада на ноутбуці (Fn + …)" },
            { type: "toggle", key: "input:touchpad:tap-to-click", label: "Дотик = клік" },
            { type: "toggle", key: "input:touchpad:natural_scroll", label: "Природна прокрутка" },
            { type: "toggle", key: "input:touchpad:disable_while_typing", label: "Вимикати, коли друкуєш" },
            { type: "toggle", key: "input:touchpad:drag_lock", label: "Фіксація перетягування" },
            { type: "slider", key: "input:touchpad:scroll_factor", label: "Швидкість прокрутки тачпада", from: 0.2, to: 3, step: 0.1, decimals: 1, suffix: "×" }
        ]},
        { title: "Курсор", icon: "\uf245", items: [
            { type: "cursors", key: "cursor.theme", label: "Тема курсора", hint: "діє одразу; деякі вже відкриті програми підхоплять після перезапуску" },
            { type: "slider", key: "cursor.size", label: "Розмір", from: 16, to: 64, step: 4, suffix: " px" },
            { type: "toggle", key: "cursor:hide_on_key_press", label: "Ховати курсор, коли друкуєш" },
            { type: "slider", key: "cursor:inactive_timeout", label: "Ховати нерухомий курсор через", from: 0, to: 30, step: 1, suffix: " с", zeroText: "ніколи" }
        ]},
        { title: "Кнопки миші", icon: "󰍽", items: [
            { type: "mousebinds", key: "mouse.binds", label: "" }
        ]}
    ]
    readonly property var windowsSchema: [
        { title: "Поведінка вікон", icon: "\uf2d2", items: [
            { type: "choice", key: "general:layout", label: "Розмітка", options: [
                { v: "dwindle", t: "Плитки" }, { v: "master", t: "Головне + стос" }, { v: "scrolling", t: "Стрічка" } ] },
            { type: "toggle", key: "general:resize_on_border", label: "Змінювати розмір, тягнучи за край" },
            { type: "toggle", key: "misc:focus_on_activate", label: "Перемикатись на вікно, що просить уваги" },
            { type: "toggle", key: "binds:workspace_back_and_forth", label: "Повторне натискання столу — назад" },
            { type: "toggle", key: "misc:animate_manual_resizes", label: "Анімувати зміну розміру" }
        ]},
        { title: "Панелі Quickshell", icon: "\uf0b2", items: [
            { type: "note", label: "Перетягування", hint: "буфер обміну й ці налаштування можна тягати за смужку вгорі вікна; подвійний клік по ній — на місце" },
            { type: "button", label: "Повернути вікна на місце", hint: "буфер обміну — праворуч під панеллю, налаштування — по центру", text: "Скинути",
              cmd: "rm -f ~/.cache/qs-winpos-*.json; qs -p ~/.config/wallpapers_QS/nshell/shell.qml ipc call clipboard close; ~/.config/theme-switch/bin/hypr-settings restart" }
        ]},
        { title: "Неактивні вікна", icon: "\uf06e", items: [
            { type: "toggle", key: "decoration:dim_inactive", label: "Затемнювати неактивні вікна" },
            { type: "slider", key: "decoration:dim_strength", label: "Сила затемнення", from: 0, to: 1, step: 0.05, decimals: 2 }
        ]}
    ]
    readonly property var effectsSchema: [
        { title: "Ігровий режим", icon: "\uf11b", items: [
            { type: "toggle", key: "game.on", label: "Ігровий режим", hintKey: "game.status" },
            { type: "toggle", key: "game.auto", label: "Вмикати сам, коли запускаєш гру",
              hint: "закрив гру — ефекти, шпалери й пет повертаються самі" },
            { type: "note", label: "Що робить", hint: "без ефектів і живих шпалер, більше пам'яті, гра — перша в черзі, «Потужність»" },
            { type: "toggle", key: "game.background", label: "Притишити інші програми", hint: "браузер, редактор і месенджери поступаються грі процесором і диском" },
            { type: "toggle", key: "game.latency", label: "Найменша затримка", hint: "кадр одразу на екран; при різких рухах картинка може «рватися»" },
            { needs: "hw.dgpu", type: "toggle", key: "gpu.games", label: "Ігри — на дискретній відеокарті", hint: "Steam та ігри з меню запускаються на NVIDIA; у «Економії» — на вбудованій" }
        ]},
        { title: "Шпалери й теми", icon: "\uf03e", items: [
            { type: "button", label: "Теми та шпалери", hint: "6 тем з анімованими шпалерами · швидко — клавіша Pause", text: "Відкрити",
              cmd: "~/.config/theme-switch/bin/hypr-settings page 11" },
            { type: "button", label: "Перезапустити шпалери", hint: "якщо шпалери зависли або зникли", text: "Перезапустити",
              cmd: "kill $(ps -eo pid=,args= | awk '$2==\"qs\" && $4 ~ /bg_parallax_MDRG\\/shell.qml$/ {print $1}') 2>/dev/null; sleep 0.6; setsid -f ~/.config/wallpapers_QS/tools/qsrun ~/.config/wallpapers_QS/bg_parallax_MDRG/shell.qml >/dev/null 2>&1" }
        ]},
        { title: "Знімки екрана", icon: "\uf030", items: [
            { type: "button", label: "Знімок частини екрана", hint: "клік по вікну або своя рамка · Win+Shift+S чи Shift+Print", text: "Зняти",
              cmd: "~/.config/wallpapers_QS/tools/shot region" },
            { type: "note", label: "Весь екран", hint: "клавіша Print. Кожен знімок зберігається в «Знімки вікон», копіюється в буфер і є в історії буфера (Win+V)" },
            { type: "button", label: "Папка зі знімками", text: "Відкрити",
              cmd: "d=\"$(xdg-user-dir PICTURES)/Знімки вікон\"; [ -d \"$d\" ] || d=\"$(xdg-user-dir PICTURES)/Screenshots\"; xdg-open \"$d\"" }
        ]}
    ]
    readonly property var audioSchema: [
        { title: "Вихід — куди йде звук", icon: "\uf028", items: [
            { type: "slider", key: "audio.vol_out", label: "Гучність", from: 0, to: 150, step: 1, suffix: "%" },
            { type: "list", key: "audio.out", optionsKey: "audio.sinks_list", label: "Пристрій виводу", empty: "немає пристроїв виводу" },
            { type: "toggle", key: "audio.autoswitch_out", label: "Одразу перемикати на нові навушники / колонки",
              hint: "вимкнено — звук лишається, де був (наприклад, на динаміках), доки сам не вибереш" }
        ]},
        { title: "Вхід — мікрофон", icon: "\uf130", items: [
            { type: "slider", key: "audio.vol_in", label: "Чутливість мікрофона", from: 0, to: 150, step: 1, suffix: "%" },
            { type: "list", key: "audio.in", optionsKey: "audio.sources_list", label: "Мікрофон", empty: "мікрофонів не знайдено" },
            { type: "toggle", key: "audio.autoswitch_in", label: "Одразу перемикати на мікрофон нової гарнітури",
              hint: "увага: мікрофон Bluetooth-навушників помітно погіршує якість музики в них" }
        ]},
        { title: "Ще", icon: "\uf1de", items: [
            { type: "button", label: "Звук програм окремо, порти, профілі", hint: "pavucontrol — розширене керування", text: "Відкрити", cmd: "pavucontrol" },
            { type: "button", label: "Швидке вікно звуку", hint: "те саме, що клік по гучності на панелі", text: "Відкрити",
              cmd: "qs -p ~/.config/wallpapers_QS/nshell/shell.qml ipc call popup open audio" }
        ]}
    ]
    readonly property var netSchema: [
        { title: "З'єднання", icon: "󰈀", items: [
            { type: "note", label: "Зараз", hintKey: "net.status" },
            { type: "list", optionsKey: "net.list", actKey: "net.action", label: "", empty: "немає мережевих з'єднань" }
        ]},
        { title: "Wi-Fi", icon: "\uf1eb", items: [
            { needs: "hw.wifi", type: "toggle", key: "net.wifi", label: "Wi-Fi", hint: "бездротові мережі — у вікні мережі на панелі" },
            { type: "note", label: "Адаптер", hintKey: "net.wifi_note" }
        ]},
        { title: "Ще", icon: "\uf1de", items: [
            { type: "button", label: "Вікно мережі", hint: "підключитися до Wi-Fi, швидкість, IP, копіювати адресу", text: "Відкрити",
              cmd: "qs -p ~/.config/wallpapers_QS/nshell/shell.qml ipc call popup open net" },
            { type: "button", label: "Розширені налаштування з'єднань", hint: "статичний IP, DNS, VPN, точка доступу", text: "Відкрити",
              cmd: "nm-connection-editor || kitty -e nmtui" }
        ]}
    ]
    readonly property var btSchema: [
        { needs: "hw.bluetooth", title: "Bluetooth", icon: "\uf293", items: [
            { type: "toggle", key: "bt.power", label: "Bluetooth увімкнено" },
            { type: "toggle", key: "bt.discoverable", label: "Видимий для інших пристроїв", hintKey: "bt.status" }
        ]},
        { needs: "hw.bluetooth", title: "Мої пристрої", icon: "\uf025", items: [
            { type: "list", optionsKey: "bt.devices", actKey: "bt.action", label: "",
              empty: "ще немає спарених пристроїв — натисни «Додати пристрій»" },
            { type: "note", label: "«Авто» — автопідключення", hint: "пристрій підключається сам, щойно його ввімкнеш і він поруч (навушники, колонка, геймпад)" }
        ]},
        { needs: "hw.bluetooth", title: "Ще", icon: "\uf1de", items: [
            { type: "button", label: "Додати пристрій", hint: "пошук поруч і спарювання — у вікні Bluetooth на панелі", text: "Відкрити",
              cmd: "qs -p ~/.config/wallpapers_QS/nshell/shell.qml ipc call popup open bt" },
            { type: "button", label: "Надіслати файл на телефон", text: "Відкрити", cmd: "blueman-sendto || bluedevil-sendfile" }
        ]}
    ]
    readonly property var remoteSchema: [
        { title: "Tailscale", icon: "\uf0ac", items: [
            { type: "note", label: "Зараз", hintKey: "remote.ts_status" },
            { type: "toggle", key: "remote.ts_now", label: "Tailscale зараз", hint: "вимкни, коли не потрібен: без з'єднання він не навантажує мережу й батарею. Увага: якщо зараз керуєш з телефона — зв'язок обірветься" },
            { type: "toggle", key: "remote.tailscale", label: "Запускати разом із системою", hint: "без нього після перезавантаження доступу здалеку не буде" }
        ]},
        { title: "Керування з телефона", icon: "\uf10b", items: [
            { type: "note", label: "Як це працює", hint: "усе — лише через Tailscale: з інтернету чи чужої Wi-Fi ПК не видно, тільки з твоїх пристроїв" },
            { type: "toggle", key: "remote.vnc", label: "Керування екраном (VNC)", hint: "на телефоні: AVNC / RealVNC Viewer → voltimeter-pc:5900" },
            { type: "toggle", key: "remote.ssh", label: "SSH через Tailscale", hint: "термінал з телефона (Termius) → voltimeter@voltimeter-pc. Працює, навіть якщо графіка не запустилась" },
            { type: "toggle", key: "remote.claude_phone", label: "Claude з телефона", hint: "застосунок Claude → Code → «ПК вдома». Стартує разом із системою, ще до входу" }
        ]}
    ]
    readonly property var timeSchema: [
        { title: "Мова", icon: "\uf1ab", items: [
            { type: "choice", key: "ui.lang", label: "Мова інтерфейсу", hint: "Language · Язык — міняється одразу, у всіх вікнах", options: [
                { v: "auto", t: "Як у системі" }, { v: "uk", t: "Українська", own: true }, { v: "en", t: "English" }, { v: "ru", t: "Русский" } ] }
        ]},
        { title: "Час", icon: "\uf017", items: [
            { type: "note", label: "Зараз", hintKey: "time.status" },
            { type: "toggle", key: "time.ntp", label: "Автоматично з інтернету", hint: "точний час із серверів NTP (systemd-timesyncd); без інтернету годинник іде сам" },
            { type: "button", label: "Синхронізувати зараз", hint: "якщо час збився — взяти з інтернету негайно", text: "Оновити",
              cmd: "~/.config/quickshell-settings/bin/usettings time-sync" },
            { type: "time", key: "time.manual", label: "Встановити вручну", hint: "лише коли «Автоматично з інтернету» вимкнено" }
        ]},
        { title: "Часовий пояс", icon: "\uf0ac", items: [
            { type: "choice", key: "time.zone", label: "Швидкий вибір", options: [
                { v: "Europe/Kyiv", t: "Київ" }, { v: "Europe/Warsaw", t: "Варшава" }, { v: "Europe/London", t: "Лондон" }, { v: "UTC", t: "UTC" } ] },
            { type: "text", key: "time.zone", label: "Будь-який інший", hint: "назва з бази поясів, напр. America/New_York, Asia/Tokyo — Enter, щоб застосувати" }
        ]},
        { title: "Годинник на панелі", icon: "\uf017", items: [
            { type: "choice", key: "time.clock", label: "Що показувати", options: [
                { v: "hm", t: "09:41" }, { v: "hms", t: "09:41:07" }, { v: "date", t: "вт 01.12  09:41" } ] }
        ]}
    ]
    readonly property var notifySchema: [
        { title: "Сповіщення", icon: "\uf0f3", items: [
            { type: "toggle", key: "notify.dnd", label: "Не турбувати", hint: "сповіщення не спливатимуть, але лишаться в центрі" },
            { type: "button", label: "Центр сповіщень", text: "Відкрити", cmd: "~/.config/wallpapers_QS/tools/notifyctl -t" }
        ]},
        { title: "Звуки інтерфейсу", icon: "\uf028", items: [
            { type: "toggle", key: "sound.enabled", label: "Звуки", hint: "помилки, флешки, зарядка, знімки екрана, блокування, теми — у стилі поточної теми" },
            { type: "toggle", key: "sound.volumeFeedback", label: "Звук при зміні гучності", hint: "нота на кожній сходинці: гучніше — вище" },
            { type: "choice", key: "sound.volumeStyle", label: "Звучання гучності", hint: "одразу грає", options: [
                { v: "theme", t: "Як у теми" }, { v: "crystal", t: "Кришталь" }, { v: "bubble", t: "Бульбашка" }, { v: "wood", t: "Дерево" }, { v: "tick", t: "Тихий дотик" } ] },
            { type: "choice", key: "sound.connect", label: "Флешка, пристрої, зарядка", hint: "звук підключення", options: [
                { v: "kde", t: "KDE Plasma" }, { v: "theme", t: "Як у теми" } ] },
            { type: "toggle", key: "sound.notify", label: "Звук сповіщень", hint: "Telegram і Discord мають свій — тоді буде два" },
            { type: "slider", key: "sound.volume", label: "Гучність звуків", from: 5, to: 100, step: 5, suffix: "%" },
            { type: "button", label: "Прослухати всі звуки теми", hint: "по черзі, ~20 с", text: "Грати", cmd: "~/.config/wallpapers_QS/tools/sfx test" }
        ]}
    ]

    // ── пошук: індекс з описів сторінок (той самий файл читає лаунчер) ──
    readonly property var index: {
        const pages = [[2, effectsSchema], [4, powerSchema], [5, displaySchema], [6, keyboardSchema], [7, mouseSchema], [8, windowsSchema], [9, notifySchema],
                       [10, disksSchema], [11, themesSchema], [12, audioSchema], [13, netSchema], [14, btSchema], [15, timeSchema], [16, remoteSchema], [17, lookSchema], [18, ledSchema], [19, petSchema]]
        const out = titles.map((t, i) => ({ n: i, t: t, p: ["Розділ"], h: [subtitles[i]] }))
        for (const [n, sc] of pages) for (const sec of sc) for (const it of sec.items || [])
            if (it.label) out.push({ n: n, t: it.label, p: [titles[n], sec.title], h: [it.hint || "", sec.title] })
        return out
    }
    property int hit: 0
    readonly property var hits: {
        const q = searchF.text.trim().toLowerCase().split(/\s+/).filter(x => x)
        if (!q.length) return []
        const sc = x => { let w = 0; const t = x.t.toLowerCase(), h = String(x.h || "").toLowerCase()
                          for (const k of q) { const i = t.indexOf(k); if (i === 0) w += 10; else if (i > 0) w += t[i - 1] === " " ? 8 : 5; else if (h.indexOf(k) >= 0) w += 2; else return 0 } return w }
        return index.map(x => ({ n: x.n, id: x.p.length > 1 ? x.t : "", t: Tr.t(x.t), p: x.p.map(s => Tr.t(s)).join(" · "), h: x.h.map(s => Tr.t(s)).join(" ") })).map(x => [sc(x), x]).filter(a => a[0] > 0).sort((a, b) => b[0] - a[0]).slice(0, 40).map(a => a[1])
    }
    function goHit(x) { if (!x) return; root.find = ""; root.page = x.n; root.find = x.id }

    function handleEscape() {
        if (searchF.text !== "") { searchF.text = ""; return }
        if (root.page === 0 && keybinds.item && keybinds.item.query !== "") {
            keybinds.item.clearSearch();
            return;
        }
        root.closeReq();
    }

    // нова мова — перечитати й те, що пишуть скрипти (комбінації, стан)
    Connections { target: Tr; function onLangChanged() { bridge.refreshAll() } }
    FileView { id: idxOut; path: Quickshell.env("HOME") + "/.config/quickshell-settings/index.json"; printErrors: false }
    readonly property var br: bridge
    Bridge {
        id: bridge
        dir: (Quickshell.env("HOME") + "/.config/quickshell-settings")
    }

    // Керування ззовні (для биндів і тестів):
    //   qs ipc -p ~/.config/quickshell-settings/shell.qml call settings openPage 2


    PanelWindow {
        id: win
        visible: root.shown || panel.opacity > 0.01
        screen: { const o = Quickshell.env("NSHELL_SCREEN"); return (o && Quickshell.screens.find(x => x.name === o)) || Quickshell.screens[0] }

        implicitWidth: 940
        implicitHeight: 720
        color: "transparent"
        anchors { top: true; left: true }      // позицію задає ручка вгорі (типово — по центру екрана)
        margins { top: ((screen ? screen.height : 1080) - 720) / 2; left: ((screen ? screen.width : 1920) - 940) / 2 }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "glass"
        WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        mask: Region { width: root.shown ? win.width : 0; height: root.shown ? win.height : 0 }
        WlrLayershell.exclusionMode: ExclusionMode.Ignore

        Shortcut {
            sequence: "Escape"
            onActivated: root.handleEscape()
        }

        // ------------------------------------------------ тінь навколо скла ---
        Item {
            id: frame
            anchors.fill: parent
            anchors.margins: 20

            // ручка: перетягнути вікно налаштувань (подвійний клік — знову по центру)
            DragHandle { win: win; key: "settings"; defX: ((win.screen ? win.screen.width : 1920) - 940) / 2
                         defY: ((win.screen ? win.screen.height : 1080) - 720) / 2; color: Theme.text; accent: Theme.accent; z: 100 }

            // --------------------------------------------------- скло ------
            Rectangle {
                id: panel
                anchors.fill: parent
                radius: 26
                color: "transparent"
                Backdrop { id: bd; screen: win.screen; active: win.visible; onReadyChanged: if (ready) ncs.run(nav, 14, 10) }
                Cascade { id: ncs }
                Liquid { backdrop: bd; tint: Theme.a(Theme.bg1, Theme.glass ? 0.52 : 1); r: 26; band: 24; bend: 56; glow: Theme.a(Theme.accent, 0.3); shine: panel.up; at: Qt.point(win.margins.left + 20, win.margins.top + 20) }

                // поява: картка м'яко підростає
                readonly property bool up: bd.ready && root.shown
                opacity: up ? 1 : root.shown && bd.warm ? 0.01 : 0; scale: up ? 1 : root.shown ? 0.88 : 0.94
                Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
                layer.enabled: opacity < 1 || scale < 1; layer.smooth: true

                // ================================================= сайдбар ===
                Item {
                    id: side
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.margins: 12
                    width: 226

                    // пошук по всіх налаштуваннях
                    Rectangle {
                        id: logo
                        x: 10; y: 14; width: parent.width - 20; height: 40; radius: 20
                        color: Theme.panel
                        Glass { rim: 0.4; lens: 5 }
                        Glyph { x: 15; height: parent.height; text: "\uf002"; color: Theme.textMute; font.pixelSize: Theme.px(13) }
                        TextInput {
                            id: searchF
                            anchors.fill: parent; anchors.leftMargin: 40; anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter; clip: true; focus: true
                            color: Theme.text; font.family: Theme.mono; font.pixelSize: Theme.px(13)
                            selectionColor: Theme.accent; selectedTextColor: Theme.bg0
                            Component.onCompleted: forceActiveFocus()
                            onTextChanged: root.hit = 0
                            Keys.onDownPressed: root.hit = Math.min(root.hits.length - 1, root.hit + 1)
                            Keys.onUpPressed: root.hit = Math.max(0, root.hit - 1)
                            Keys.onReturnPressed: root.goHit(root.hits[root.hit])
                            Text { visible: !searchF.text; height: parent.height; verticalAlignment: Text.AlignVCenter; text: Tr.t("Пошук"); color: Theme.textMute; font: searchF.font }
                        }
                    }
                    Flickable {
                        visible: searchF.text !== ""
                        x: 10; width: parent.width - 20
                        anchors.top: logo.bottom; anchors.topMargin: 12; anchors.bottom: sideFoot.top; anchors.bottomMargin: 8
                        contentHeight: hitCol.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                        Column {
                            id: hitCol; width: parent.width; spacing: 2
                            Text { visible: root.hits.length === 0; text: Tr.t("Нічого не знайдено"); color: Theme.textMute; font.family: Theme.mono; font.pixelSize: Theme.px(12); padding: 12 }
                            Repeater {
                                model: root.hits
                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    width: hitCol.width; height: 48; radius: 14
                                    color: root.hit === index || hma.containsMouse ? Theme.panelHi : "transparent"
                                    Column {
                                        x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 20; spacing: 2
                                        Text { width: parent.width; elide: Text.ElideRight; text: modelData.t; color: Theme.text; font.family: Theme.mono; font.pixelSize: Theme.px(12); font.weight: Font.DemiBold }
                                        Text { width: parent.width; elide: Text.ElideRight; text: modelData.p; color: Theme.textMute; font.family: Theme.mono; font.pixelSize: Theme.px(10) }
                                    }
                                    MouseArea { id: hma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.goHit(modelData) }
                                }
                            }
                        }
                    }

                    // вибраний пункт — крапля скла, що плавно переїжджає
                    Rectangle {
                        id: drop
                        visible: nav.visible && navRep.count > 0
                        readonly property int at: { for (let i = 0; i < navRep.count; i++) if (navRep.model[i].p === root.page) return i; return 0 }
                        x: nav.x; width: nav.width; height: nav.itemH; radius: Math.min(14, height / 2)
                        y: nav.y + at * (nav.itemH + nav.spacing)
                        color: Theme.a(Theme.accent, 0.20)
                        Behavior on y { SpringAnimation { spring: 4; damping: 0.4; epsilon: 0.2 } }
                        Glass { rim: 0.5; lens: 6 }
                    }
                    // навігація
                    Column {
                        id: nav
                        visible: searchF.text === ""
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        anchors.top: logo.bottom
                        anchors.topMargin: 12
                        // висота пункту й проміжки підлаштовуються, щоб останній не налазив на плашку теми внизу
                        // (пунктів стало 17 — мінімум 28 px уже не вміщався)
                        readonly property int count: navRep.count
                        readonly property real room: sideFoot.y - nav.y - 12
                        spacing: room / Math.max(1, count) < 30 ? 2 : 4
                        readonly property real itemH: Math.max(22, Math.min(40, (room - spacing * (count - 1)) / Math.max(1, count)))

                        Repeater {
                            id: navRep
                            // p — номер сторінки (порядок у меню — як у «Параметрах системи» KDE)
                            model: [
                                { "p": 4, "icon": "\uf0e7", "label": "Живлення та сон" },
                                { "p": 13, "icon": "\uf1eb", "label": "Мережа" },
                                { "p": 14, "icon": "\uf293", "label": "Bluetooth", "hw": "hw.bluetooth" },
                                { "p": 12, "icon": "\uf028", "label": "Звук" },
                                { "p": 5, "icon": "\uf108", "label": "Екран" },
                                { "p": 18, "icon": "\uf0eb", "label": "Підсвітка", "hw": "hw.led" },
                                { "p": 6, "icon": "\uf11c", "label": "Клавіатура" },
                                { "p": 7, "icon": "\uf245", "label": "Миша й тачпад" },
                                { "p": 8, "icon": "\uf2d2", "label": "Вікна" },
                                { "p": 10, "icon": "\uf0a0", "label": "Диски" },
                                { "p": 11, "icon": "\uf03e", "label": "Теми" },
                                { "p": 1, "icon": "\uf1fc", "label": "Оформлення" },
                                { "p": 17, "icon": "\uf031", "label": "Шрифти й панель" },
                                { "p": 19, "icon": "\uf1b0", "label": "Пет" },
                                { "p": 2, "icon": "\uf11b", "label": "Ефекти та ігри" },
                                { "p": 9, "icon": "\uf0f3", "label": "Сповіщення" },
                                { "p": 0, "icon": "\uf084", "label": "Комбінації клавіш" },
                                { "p": 16, "icon": "\uf108", "label": "Віддалений доступ" },
                                { "p": 15, "icon": "\uf017", "label": "Мова, дата й час" },
                                { "p": 3, "icon": "\uf2db", "label": "Про систему" }
                            ].filter(x => !x.hw || Vals.v[x.hw] !== false || x.p === root.page)          // сторінок для заліза, якого нема, у меню не видно

                            Item {
                                required property var modelData
                                required property int index
                                width: nav.width
                                height: nav.itemH

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Math.min(14, height / 2)
                                    color: Theme.a(Theme.text, navMa.containsMouse && root.page !== modelData.p ? 0.07 : 0)
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                }

                                Glyph {
                                    id: navIcon
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 20                                   // однакова ширина — назви пунктів починаються рівно

                                    text: modelData.icon
                                    color: root.page === modelData.p ? Theme.accent : Theme.textMute
                                    Behavior on color { ColorAnimation { duration: 220 } }
                                    scale: root.page === modelData.p ? 1.18 : navMa.containsMouse ? 1.1 : 1
                                    Behavior on scale { SpringAnimation { spring: 4.5; damping: 0.24; epsilon: 0.004 } }
                                    
                                    font.pixelSize: Theme.px(14)
                                }

                                Text {
                                    anchors.left: navIcon.right
                                    anchors.leftMargin: 10
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Tr.t(modelData.label)
                                    color: root.page === modelData.p ? Theme.text : Theme.textDim
                                    font.family: Theme.mono
                                    font.pixelSize: Theme.px(13)
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    id: navMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.find = ""; root.page = modelData.p }
                                }
                            }
                        }
                    }

                    // низ сайдбара: тема, версія, підказка
                    Column {
                        id: sideFoot
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 14
                        spacing: 7

                        Rectangle {
                            width: parent.width
                            height: 30
                            radius: 15
                            color: Theme.panel
                            Glass { rim: 0.35; lens: 5 }

                            Rectangle {
                                id: themeDot
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7
                                height: 7
                                radius: 3.5
                                color: Theme.accent
                            }
                            Text {
                                anchors.left: themeDot.right
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: Theme.name.length ? Tr.t(Theme.name) + Tr.t(" · Pause — змінити") : Tr.t("Тема")
                                color: Theme.textDim
                                font.family: Theme.mono
                                font.pixelSize: Theme.px(11)
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            text: Tr.t("Esc — закрити")
                            color: Theme.textMute
                            font.family: Theme.mono
                            font.pixelSize: Theme.px(11)
                        }
                    }
                }

                // ================================================== контент ===
                Item {
                    id: main
                    anchors.left: side.right
                    anchors.leftMargin: 22
                    anchors.right: parent.right
                    anchors.rightMargin: 22
                    anchors.top: parent.top
                    anchors.topMargin: 18
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 14

                    Item {
                        id: header
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: 62

                        Text {
                            id: pageTitle
                            anchors.left: parent.left
                            anchors.top: parent.top
                            text: Tr.t(root.titles[root.page])
                            color: Theme.text
                            font.family: Theme.dot
                            font.variableAxes: Skin.headAxes
                            font.weight: Skin.headW
                            font.pixelSize: Theme.hx(23)
                        }
                        Text {
                            anchors.left: parent.left
                            anchors.top: pageTitle.bottom
                            anchors.topMargin: 2
                            text: Tr.t(root.subtitles[root.page])
                            color: Theme.textMute
                            font.family: Theme.mono
                            font.pixelSize: Theme.px(11)
                        }

                        Rectangle {
                            id: closeBtn
                            anchors.right: parent.right
                            anchors.top: parent.top
                            width: 30
                            height: 30
                            radius: 15
                            color: closeMa.containsMouse ? Theme.a(Theme.danger, 0.22) : Theme.panel
                            Glass { rim: 0.4; lens: 5 }
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                anchors.centerIn: parent
                                text: "\u2715"
                                color: closeMa.containsMouse ? Theme.danger : Theme.textMute
                                font.family: Theme.mono
                                font.pixelSize: Theme.px(12)
                            }

                            MouseArea {
                                id: closeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.closeReq()
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: Theme.strokeSoft
                        }
                    }

                    Item {
                        id: pageHost
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: header.bottom
                        anchors.topMargin: 14
                        anchors.bottom: statusBar.top
                        anchors.bottomMargin: 10

                        component Pg: Loader {
                            id: pg
                            property int n: 0
                            readonly property bool on: root.shown && root.page === n        // закрите вікно нічого не оновлює
                            property bool seen: on
                            onOnChanged: if (on) { seen = true; wave() }
                            onLoaded: if (on) wave()
                            Cascade { id: pcs }                     // рядки сторінки підпливають по черзі
                            function wave() { if (item && item.flow) pcs.run(item.flow, 26, 18) }
                            anchors.fill: parent
                            active: seen; asynchronous: true
                            visible: on
                            opacity: on && status === Loader.Ready ? 1 : 0
                            Behavior on opacity { enabled: pg.on; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            transform: Translate { y: pg.on ? 0 : 12; Behavior on y { enabled: pg.on; NumberAnimation { duration: 340; easing.type: Easing.OutQuint } } }
                        }
                        Pg { id: keybinds; n: 0; sourceComponent: Component { KeybindsPage { bridge: root.br } } }
                        Pg { n: 1; sourceComponent: Component { AppearancePage { bridge: root.br } } }
                        Pg { n: 2; sourceComponent: Component { SchemaPage { schema: root.effectsSchema; find: root.page === 2 ? root.find : ""; live: true } } }
                        Pg { n: 4; sourceComponent: Component { SchemaPage { schema: root.powerSchema; find: root.page === 4 ? root.find : "" } } }
                        Pg { n: 5; sourceComponent: Component { SchemaPage { schema: root.displaySchema; find: root.page === 5 ? root.find : "" } } }
                        Pg { n: 6; sourceComponent: Component { SchemaPage { schema: root.keyboardSchema; find: root.page === 6 ? root.find : "" } } }
                        Pg { n: 7; sourceComponent: Component { SchemaPage { schema: root.mouseSchema; find: root.page === 7 ? root.find : "" } } }
                        Pg { n: 8; sourceComponent: Component { SchemaPage { schema: root.windowsSchema; find: root.page === 8 ? root.find : "" } } }
                        Pg { n: 9; sourceComponent: Component { SchemaPage { schema: root.notifySchema; find: root.page === 9 ? root.find : "" } } }
                        Pg { n: 10; sourceComponent: Component { SchemaPage { schema: root.disksSchema; find: root.page === 10 ? root.find : "" } } }
                        Pg { n: 11; sourceComponent: Component { SchemaPage { schema: root.themesSchema; find: root.page === 11 ? root.find : "" } } }
                        Pg { n: 12; sourceComponent: Component { SchemaPage { schema: root.audioSchema; find: root.page === 12 ? root.find : ""; live: true } } }
                        Pg { n: 13; sourceComponent: Component { SchemaPage { schema: root.netSchema; find: root.page === 13 ? root.find : ""; live: true } } }
                        Pg { n: 14; sourceComponent: Component { SchemaPage { schema: root.btSchema; find: root.page === 14 ? root.find : ""; live: true } } }
                        Pg { n: 15; sourceComponent: Component { SchemaPage { schema: root.timeSchema; find: root.page === 15 ? root.find : ""; live: true } } }
                        Pg { n: 16; sourceComponent: Component { SchemaPage { schema: root.remoteSchema; find: root.page === 16 ? root.find : ""; live: true } } }
                        Pg { n: 17; sourceComponent: Component { SchemaPage { schema: root.lookSchema; find: root.page === 17 ? root.find : "" } } }
                        Pg { n: 18; sourceComponent: Component { SchemaPage { schema: root.ledSchema; find: root.page === 18 ? root.find : ""; live: true } } }
                        Pg { n: 19; sourceComponent: Component { SchemaPage { schema: root.petSchema; find: root.page === 19 ? root.find : "" } } }
                        Pg { n: 3; sourceComponent: Component { SystemPage { bridge: root.br } } }
                    }

                    Item {
                        id: statusBar
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 26

                        Rectangle {
                            id: statusDot
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            visible: bridge.busy || bridge.status !== ""     // без повідомлення — без зайвої крапки
                            color: bridge.status === ""
                                ? Theme.textMute
                                : (bridge.statusOk ? Theme.ok : Theme.danger)

                            SequentialAnimation on opacity {
                                running: bridge.busy
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.25; duration: 460 }
                                NumberAnimation { to: 1.0; duration: 460 }
                            }
                        }

                        Text {
                            anchors.left: statusDot.right
                            anchors.leftMargin: 8
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: bridge.busy ? (bridge.status !== "" ? bridge.status : Tr.t("Виконую…")) : bridge.status
                            color: bridge.status === ""
                                ? Theme.textMute
                                : (bridge.statusOk ? Theme.textDim : Theme.danger)
                            font.family: Theme.mono
                            font.pixelSize: Theme.px(11)
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }

    // стан читаємо після появи вікна, щоб анімація відкриття йшла без ривків
    property bool wrote: false
    Timer { id: refT; interval: 450; onTriggered: { bridge.refreshAll(); if (!root.wrote) { root.wrote = true; idxOut.setText(JSON.stringify(root.index)) } } }      // index.json — для пошуку налаштувань у пошуку програм
    onShownChanged: if (shown) refT.restart()
    Component.onCompleted: {
        if (shown) refT.restart();
        console.log("[hypr-settings] shellDir=" + (Quickshell.env("HOME") + "/.config/quickshell-settings"));
    }
}
