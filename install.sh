#!/usr/bin/env bash
# Voltix — встановлення однією командою (Arch Linux та похідні) / one-command install (Arch Linux and derivatives)
#
#   curl -fsSL https://raw.githubusercontent.com/Volod3/hyprland-dotfiles/main/install.sh | bash
#
# Та сама команда вдруге — оновлення: твої налаштування, обране й власні звуки лишаються.
# Run it again to update: your settings, favourites and own sounds are kept.
#
# З ключами / with options:  curl -fsSL …/install.sh | bash -s -- --yes
#   -y, --yes      не питати підтверджень (для перезавантаження теж не питає — і не перезавантажує)
#   --no-pkgs      не ставити пакунки (не Arch: постав їх сам, список нижче)
#   --no-login     не чіпати екран входу й системні служби
#   --restore      повернути конфіги, що були до Voltix, і попередній екран входу
#   -h, --help     ця довідка
set -Eeuo pipefail

GIT_URL="${VOLTIX_URL:-https://github.com/Volod3/hyprland-dotfiles}"
OLD_HOME="/home/voltimeter"                      # шлях, під який написані конфіги; замінюється на твій $HOME
STATE="$HOME/.local/state/voltix"
LOG="$STATE/install.log"
CFG="$HOME/.config"

# теки конфігів, які належать Voltix (усе інше в ~/.config не чіпаємо)
DIRS=(hypr kitty fish bash fastfetch cava gtk-3.0 gtk-4.0 quickshell-settings theme-switch wallpapers_QS)

# твоє: при оновленні повертається на місце
KEEP=(
    hypr/user-settings.json hypr/user-settings.lua hypr/touchpad.lua hypr/custom.lua
    fish/fish_variables
    quickshell-settings/overrides.json
    wallpapers_QS/bg_sidepanel/favorites.json wallpapers_QS/bg_sidepanel/sidepanel.json
    wallpapers_QS/bt-autoconnect.json
    wallpapers_QS/bg_pet/pal.json wallpapers_QS/bg_pet/skills.json wallpapers_QS/bg_pet/own
    wallpapers_QS/bg_pet/wear.json wallpapers_QS/bg_pet/cast
    wallpapers_QS/sounds/config.json wallpapers_QS/sounds/custom wallpapers_QS/sounds/original
    wallpapers_QS/bg_parallax_MDRG/assets/parallax_backgrounds/reflux
)

PKGS=(
    # стіл
    hyprland quickshell xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
    hypridle hyprpaper hyprsunset hyprpicker hyprpolkitagent sddm mesa
    # термінал
    kitty fish fastfetch cava btop
    # службове
    git curl jq socat libnotify wl-clipboard grim slurp brightnessctl ddcutil playerctl
    udisks2 upower polkit rtkit pciutils usbutils iw xdg-user-dirs xdg-utils
    # звук, мережа, Bluetooth
    pipewire pipewire-pulse pipewire-alsa wireplumber pavucontrol
    networkmanager nm-connection-editor bluez bluez-utils blueman ocean-sound-theme
    # Qt / KDE
    qt6-5compat qt6-multimedia qt6-multimedia-ffmpeg qt6-svg qt6-wayland qt6-imageformats
    breeze breeze-icons breeze-cursors breeze-gtk plasma-integration dolphin kate ark filelight kio-extras
    # тулзи оболонки
    python python-pillow python-numpy python-scipy ffmpeg
    # пет: персонажів малює з 3D-моделей node + браузер (свій Chrome/Chromium або легкий headless, докачується сам)
    nodejs npm
    # шрифти (решта лежить у репозиторії)
    ttf-jetbrains-mono-nerd ttf-nerd-fonts-symbols noto-fonts noto-fonts-emoji
)

YES=0; DO_PKGS=1; DO_LOGIN=1; RESTORE=0; STEP=0; NOTES=()

case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in uk*) UK=1 ;; *) UK=0 ;; esac
t()    { if [ "$UK" = 1 ]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }
step() { STEP=$((STEP + 1)); printf '\n\e[1;36m[%s] %s\e[0m\n' "$STEP" "$(t "$1" "$2")"; }
info() { printf '    %s\n' "$(t "$1" "$2")"; }
note() { NOTES+=("$(t "$1" "$2")"); }
die()  { printf '\n\e[1;31m✗ %s\e[0m\n' "$(t "$1" "$2")" >&2; trap - ERR; exit 1; }
has()  { command -v "$1" >/dev/null 2>&1; }
# питання з клавіатури навіть тоді, коли сам скрипт прийшов через «curl | bash»
ask()  {
    [ "$YES" = 1 ] && return 0
    { true </dev/tty; } 2>/dev/null || return 1
    local a; printf '\n\e[1m%s\e[0m ' "$(t "$1" "$2")" >/dev/tty; read -r a </dev/tty || return 1
    case "$a" in ''|[yYтТ]*) return 0 ;; *) return 1 ;; esac
}
# мережа буває рвана: кілька спроб, уже завантажене вдруге не качається
retry() {
    local i
    for i in 1 2 3 4 5; do
        "$@" && return 0
        [ "$i" = 5 ] || { printf '\n'; info "не вийшло, пробую ще раз ($((i + 1)) з 5)…" "failed, trying again ($((i + 1)) of 5)…"; sleep $((i * 3)); }
    done
    return 1
}
rollback() {     # зірвалось посеред конфігів — повернути все, як було
    local d; SWAP=0
    for d in "${DIRS[@]}"; do
        [ -e "$BK/$d" ] || [ -L "$BK/$d" ] || continue
        if [ -e "$CFG/$d" ]; then mkdir -p "$BK/.partial"; mv "$CFG/$d" "$BK/.partial/"; fi
        mv "$BK/$d" "$CFG/"
    done
    printf '  %s\n' "$(t "Попередні конфіги повернуто на місце." "Your previous configs were put back.")" >&2
}
failed() {
    printf '\n\e[1;31m✗ %s\e[0m\n' "$(t "Зупинилось на рядку $1. Журнал: $LOG" "Stopped at line $1. Log: $LOG")" >&2
    if [ "${SWAP:-0}" = 1 ]; then rollback; fi
    [ -d "${BK:-/nonexistent}" ] && printf '  %s\n' "$(t "Твої старі конфіги цілі: $BK" "Your old configs are safe in $BK")" >&2
    printf '  %s\n' "$(t "Команду можна запустити ще раз — вона продовжить з того, що є." "It is safe to run the command again.")" >&2
}

# ───────── перевірки ─────────
check() {
    [ "$(id -u)" != 0 ] || die "Запусти від звичайного користувача, не від root: пароль sudo спитає сам." \
                               "Run this as a normal user, not root: sudo will ask for the password itself."
    [ "$(uname -m)" = x86_64 ] || die "Потрібен x86_64." "x86_64 is required."
    if [ "$DO_PKGS" = 1 ]; then
        has pacman || die "Це не Arch. Постав пакунки сам і запусти з --no-pkgs: ${PKGS[*]}" \
                          "This is not Arch. Install these packages yourself and use --no-pkgs: ${PKGS[*]}"
    fi
    has sudo || die "Потрібен sudo (і твій користувач у групі wheel)." "sudo is required (with your user in the wheel group)."
    local free; free=$(df --output=avail -BM "$HOME" | tail -n1 | tr -dc 0-9)
    [ "$free" -gt 5000 ] || die "Мало місця: потрібно близько 5 ГБ, є ${free} МБ." "Not enough space: about 5 GB needed, ${free} MB free."
}

sudo_start() {
    sudo -v </dev/tty 2>/dev/null || sudo -v || die "sudo не дав прав." "sudo refused."
    ( while kill -0 $$ 2>/dev/null; do sudo -n true 2>/dev/null || true; sleep 50; done ) </dev/null >/dev/null 2>&1 &      # щоб не питав пароль удруге посеред роботи
    SUDO_PID=$!
}

# ───────── пакунки ─────────
packages() {
    step "Пакунки (офіційні репозиторії, без AUR)" "Packages (official repositories only, no AUR)"
    local list=("${PKGS[@]}")
    # не воювати з тим, що вже стоїть
    if ! pacman -Qq tlp >/dev/null 2>&1 && ! pacman -Qq tuned-ppd >/dev/null 2>&1; then list+=(power-profiles-daemon); fi
    if ! has google-chrome-stable && ! has firefox && ! has chromium && ! has brave && ! has vivaldi-stable && ! has zen-browser; then list+=(firefox); fi
    if pacman -Qq pulseaudio >/dev/null 2>&1; then
        info "pulseaudio поступається місцем pipewire-pulse" "pulseaudio is replaced by pipewire-pulse"
        sudo pacman -Rdd --noconfirm $(pacman -Qq | grep -E '^pulseaudio(-|$)' | grep -v '^pulseaudio-qt$')
    fi
    # лише разом з оновленням системи: часткове оновлення Arch не підтримує
    retry sudo pacman -Syu --needed --noconfirm "${list[@]}" \
        || die "pacman не зміг поставити пакунки (причина вище). Конфіги ще не змінювались — запусти команду ще раз пізніше." \
               "pacman could not install the packages (see above). No configs were changed; run the command again later."
}

# ───────── файли ─────────
fetch() {
    local here; here="$(cd "$(dirname "${BASH_SOURCE[0]:-/nonexistent}")" 2>/dev/null && pwd || true)"
    # запустили з клону? (через «curl | bash» шляху нема, а домашня тека теж має .config — тож звіряємо й решту)
    if [ -n "$here" ] && [ "$here" != "$HOME" ] && [ -f "$here/install.sh" ] && [ -f "$here/defaults/user-settings.json" ] \
       && [ -d "$here/.config/wallpapers_QS/nshell" ]; then REPO="$here"; return; fi
    REPO="$HOME/.local/share/voltix"
    step "Завантажую Voltix (~350 МБ)" "Downloading Voltix (~350 MB)"
    has git || retry sudo pacman -S --needed --noconfirm git
    if [ -d "$REPO/.git" ]; then
        retry git -C "$REPO" fetch -q --depth 1 "$GIT_URL" main && git -C "$REPO" reset -q --hard FETCH_HEAD
    else
        clone() { [ ! -e "$REPO.part" ] || mv "$REPO.part" "$(mktemp -d)/"; git clone -q --depth 1 "$GIT_URL" "$REPO.part" && mv "$REPO.part" "$REPO"; }
        mkdir -p "$(dirname "$REPO")"
        retry clone || die "Не вдалося завантажити $GIT_URL. Перевір інтернет і запусти ще раз." "Could not download $GIT_URL. Check your connection and run again."
    fi
    info "$REPO" "$REPO"
}
complete() {     # завантажене — ціле? перевіряємо до того, як чіпати конфіги
    local d
    for d in "${DIRS[@]}"; do [ -d "$REPO/.config/$d" ] || die "Завантажена копія неповна: немає $d у $REPO." "The download is incomplete: $d is missing in $REPO."; done
    [ "$(cd "$REPO/.config" && pwd -P)" != "$(cd "$CFG" 2>/dev/null && pwd -P)" ] || die "Джерело й ціль — та сама тека." "Source and target are the same folder."
}

layout() {      # розкладка з установленої системи; типово англійська + українська
    local x v
    x=$(localectl status 2>/dev/null | sed -n 's/.*X11 Layout: *//p')
    v=$(sed -n 's/^KEYMAP=//p' /etc/vconsole.conf 2>/dev/null | tr -d '"' | sed 's/[-_.].*//')
    [ "$x" != "(unset)" ] || x=""
    case "$x" in *,*) echo "$x" | tr -d ' '; return ;; esac
    [ -n "$x" ] && [ "$x" != us ] || x="$v"
    if [ -n "$x" ] && [ "$x" != us ] && [ "$x" != ua ] && [ -f "/usr/share/X11/xkb/symbols/$x" ]; then echo "$x,us"
    elif [ "$UK" = 1 ] || [ "$x" = ua ]; then echo "us,ua"
    elif [ -n "$x" ]; then echo "us"
    else echo "us,ua"; fi
}

configs() {
    step "Конфіги" "Configs"
    local first=1 d f n
    [ -d "$CFG/wallpapers_QS/nshell" ] && first=0
    BK="$HOME/.config-backup-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$CFG" "$BK" "$HOME/.local/bin" "$HOME/.local/share/icons" "$HOME/.local/share/fonts"
    SWAP=1
    for d in "${DIRS[@]}"; do
        if [ -e "$CFG/$d" ] || [ -L "$CFG/$d" ]; then mv "$CFG/$d" "$BK/"; fi
        cp -a "$REPO/.config/$d" "$CFG/"
    done
    [ -f "$CFG/chrome-flags.conf" ] && cp -a "$CFG/chrome-flags.conf" "$BK/"       # його далі веде tools/powerd
    [ -f "$CFG/kdeglobals" ] && cp -a "$CFG/kdeglobals" "$BK/"
    cp -a "$REPO/.local/share/icons/." "$HOME/.local/share/icons/"
    cp -a "$REPO/.local/share/fonts/." "$HOME/.local/share/fonts/"
    fc-cache -f >/dev/null 2>&1 || true
    [ "$first" = 0 ] || ln -sfn "$BK" "$STATE/original-backup"        # до нього повертає --restore, скільки б оновлень не було

    # шляхи
    if [ "$HOME" != "$OLD_HOME" ]; then
        for d in "${DIRS[@]}"; do [ -d "$CFG/$d" ] && grep -rIlZ "$OLD_HOME" "$CFG/$d" 2>/dev/null || true; done \
            | xargs -0 -r sed -i "s|$OLD_HOME|$HOME|g"
    fi

    # згенероване під чужий ПК — геть: оболонка створить своє
    rm -f "$CFG/hypr/gpu-env.lua" "$CFG/hypr/user-settings.lua" "$CFG/hypr/hypridle.conf" "$CFG/hypr/hyprsunset.conf" "$CFG/hypr/hyprpaper.conf"

    if [ "$first" = 1 ]; then
        cp "$REPO/defaults/user-settings.json" "$CFG/hypr/user-settings.json"
        cp "$REPO/defaults/favorites.json" "$CFG/wallpapers_QS/bg_sidepanel/favorites.json"
        python3 - "$CFG/hypr/user-settings.json" "$(layout)" <<'P'
import json, sys
p, kb = sys.argv[1:]
d = json.load(open(p)); d["hypr"]["input:kb_layout"] = kb
json.dump(d, open(p, "w"), ensure_ascii=False, indent=2)
P
        sed -i "s|\"name\": \"voltimeter\"|\"name\": \"$USER\"|" "$CFG/wallpapers_QS/bg_sidepanel/sidepanel.json"
        local b
        for b in google-chrome-stable firefox chromium brave vivaldi-stable zen-browser; do has "$b" && break; done
        if [ "$b" != google-chrome-stable ] && has "$b"; then
            sed -i "s|\"google-chrome-stable\"|\"$b\"|" "$CFG/hypr/hyprland.lua"      # Win+B
        fi
    else
        info "оновлення: повертаю твої налаштування" "update: putting your settings back"
        for f in "${KEEP[@]}"; do
            [ -e "$BK/$f" ] || continue
            mkdir -p "$(dirname "$CFG/$f")"
            if [ -d "$BK/$f" ]; then mkdir -p "$CFG/$f"; cp -a "$BK/$f/." "$CFG/$f/"; else cp -a "$BK/$f" "$CFG/$f"; fi
        done
        b=$(sed -n 's/.*mainMod .. " + B".*minimizeRun .. "\([^"]*\)".*/\1/p' "$BK/hypr/hyprland.lua" | head -n1)
        [ -z "$b" ] || sed -i "s|\"google-chrome-stable\"|\"$b\"|" "$CFG/hypr/hyprland.lua"
    fi
    sed -i "s|\"format\": \"Voltimeter\"|\"format\": \"${USER^}\"|" "$CFG/fastfetch/config.jsonc"
    sed -i "s/voltimeter@voltimeter-pc/$USER@$(uname -n)/g; s/voltimeter-pc/$(uname -n)/g" "$CFG"/quickshell-settings/{Settings.qml,index.json} "$CFG"/wallpapers_QS/i18n/*.json
    grep -q 'hypr/custom.lua' "$CFG/hypr/hyprland.lua" || cat >> "$CFG/hypr/hyprland.lua" <<'L'

hl.config({ ecosystem = { no_update_news = true } })      -- без вікна новин Hyprland після кожного оновлення
-- твоє: ~/.config/hypr/custom.lua — оновлення Voltix цей файл не чіпає
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/custom.lua")
L

    # темні програми KDE (Dolphin, Kate, Ark), якщо кольорів ще не вибрано
    if [ ! -f "$CFG/kdeglobals" ] && [ -f /usr/share/color-schemes/BreezeDark.colors ]; then
        { cat /usr/share/color-schemes/BreezeDark.colors; printf '\n[Icons]\nTheme=breeze-dark\n'; } > "$CFG/kdeglobals"
    fi

    chmod +x "$CFG"/wallpapers_QS/tools/* "$CFG"/wallpapers_QS/bg_popups/popctl "$CFG"/theme-switch/bin/* \
             "$CFG"/quickshell-settings/bin/* "$CFG"/kitty/menuctl "$CFG"/wallpapers_QS/system/nshell-root 2>/dev/null || true
    LC_ALL=C.UTF-8 xdg-user-dirs-update >/dev/null 2>&1 || true

    local th=mountains
    [ "$first" = 1 ] || th=$(sed -n 's/.*"id": *"\([^"]*\)".*/\1/p' "$BK/wallpapers_QS/themes/current.json" 2>/dev/null | head -n1)
    export THEME_QUIET=1
    "$CFG/wallpapers_QS/tools/theme" set "${th:-mountains}" >/dev/null 2>&1 || "$CFG/wallpapers_QS/tools/theme" set mountains >/dev/null
    "$CFG/quickshell-settings/bin/usettings" regen >/dev/null 2>&1 || true
    "$CFG/wallpapers_QS/tools/winter" apply >/dev/null 2>&1 || true
    # blueman — лише запити на спарювання, без другої іконки
    gsettings set org.blueman.general plugin-list "['!StatusIcon', '!ShowConnected', '!AutoConnect', '!PowerManager', '!ConnectionNotifier']" 2>/dev/null || true
    SWAP=0
    info "старі конфіги: $BK" "old configs: $BK"
}

# ───────── пет: Міку й Мамбо малюються з 3D-моделей на цьому ПК ─────────
pets() {
    step "Пет: малюю персонажів (кілька хвилин)" "Pet: rendering the characters (a few minutes)"
    if ! has node || ! has npm; then
        note "Пет без персонажів: нема nodejs/npm. Постав їх і запусти ~/.config/wallpapers_QS/tools/pet-build" \
             "The pet has no characters: nodejs/npm are missing. Install them and run ~/.config/wallpapers_QS/tools/pet-build"
        return 0
    fi
    if ! "$CFG/wallpapers_QS/tools/pet-build" --if-changed; then
        note "Персонажів пета не вдалося намалювати (причина вище). Спробуй пізніше: ~/.config/wallpapers_QS/tools/pet-build" \
             "Could not render the pet characters (see above). Try later: ~/.config/wallpapers_QS/tools/pet-build"
    fi
    return 0
}

# ───────── перевірка до того, як чіпати вхід ─────────
verify() {
    step "Перевіряю" "Checking"
    local bad=() c out
    for c in Hyprland qs sddm kitty fish python3 hypridle wpctl; do has "$c" || bad+=("$c"); done
    [ ${#bad[@]} = 0 ] || die "Не вистачає програм: ${bad[*]}" "Missing programs: ${bad[*]}"
    python3 -c 'import PIL, numpy' || die "Не працює python-pillow або python-numpy." "python-pillow or python-numpy is broken."
    [ -f "$CFG/wallpapers_QS/themes/current.json" ] || die "Тема не застосувалась." "The theme was not applied."
    if out=$(Hyprland --verify-config --config "$CFG/hypr/hyprland.lua" 2>&1); then info "конфіг Hyprland справний" "Hyprland config is valid"
    else printf '%s\n' "$out" | tail -n 15; die "Hyprland не приймає конфіг (вище — чому). Екран входу не змінено." "Hyprland rejects the config (see above). The login screen was not changed."; fi
}

# ───────── екран входу й служби ─────────
login() {
    step "Екран входу й служби" "Login screen and services"
    sudo "$CFG/wallpapers_QS/system/nshell-root" >>"$LOG" 2>&1
    local cur u net=""
    cur=$(basename "$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null || true)" .service)
    if [ "$cur" != sddm ]; then
        if [ -n "$cur" ] && [ "$cur" != display-manager ]; then
            echo "$cur" | sudo tee /var/lib/nshell/old-dm >/dev/null
            sudo systemctl disable "$cur" >/dev/null 2>&1 || true
            note "Екран входу $cur замінено на SDDM (повернути: --restore)." "Login screen $cur was replaced by SDDM (undo: --restore)."
        else echo none | sudo tee /var/lib/nshell/old-dm >/dev/null; fi
        sudo systemctl enable sddm >/dev/null 2>&1
    fi
    sudo systemctl set-default graphical.target >/dev/null 2>&1
    # перший вхід — одразу в Hyprland; якщо SDDM уже пам'ятає сеанс, переписати його теж
    printf '[Last]\nSession=/usr/share/wayland-sessions/hyprland.desktop\nUser=%s\n' "$USER" | sudo tee /var/lib/sddm/state.conf >/dev/null
    sudo chown sddm:sddm /var/lib/sddm/state.conf

    # мережа: увімкнути NetworkManager, лише якщо нею ще ніхто не керує, — інакше можна лишитись без інтернету
    for u in systemd-networkd iwd dhcpcd connman netctl; do systemctl is-enabled -q "$u" 2>/dev/null && net="$net $u"; done
    if ! systemctl is-enabled -q NetworkManager 2>/dev/null; then
        if [ -z "$net" ]; then sudo systemctl enable NetworkManager >/dev/null 2>&1
        else note "Мережею керує${net}. Інтернет працює, але меню Wi-Fi на панелі потребує NetworkManager: sudo systemctl disable$net && sudo systemctl enable NetworkManager" \
                  "The network is managed by${net}. It keeps working, but the Wi-Fi menu needs NetworkManager: sudo systemctl disable$net && sudo systemctl enable NetworkManager"; fi
    fi
    sudo systemctl enable bluetooth >/dev/null 2>&1 || true
    if pacman -Qq power-profiles-daemon >/dev/null 2>&1; then sudo systemctl enable power-profiles-daemon >/dev/null 2>&1 || true; fi
    if lspci 2>/dev/null | grep -Ei 'vga|3d|display' | grep -qi nvidia && [ ! -d /sys/module/nvidia_drm ]; then
        note "Є відеокарта NVIDIA без фірмового драйвера. Для ігор постав його: https://wiki.archlinux.org/title/NVIDIA" \
             "NVIDIA card found without the proprietary driver. For games install it: https://wiki.archlinux.org/title/NVIDIA"
    fi
    info "після ввімкнення — SDDM, а далі Hyprland" "boots into SDDM, then Hyprland"
}

restore() {
    local b d dm
    b=$(readlink -f "$STATE/original-backup" 2>/dev/null || true)
    [ -d "$b" ] || die "Резервної копії не знайдено." "No backup found."
    ask "Повернути конфіги з $b? [Y/n]" "Restore configs from $b? [Y/n]" || exit 0
    sudo_start
    local cur; cur="$HOME/.config-voltix-$(date +%Y%m%d-%H%M%S)"; mkdir -p "$cur"
    for d in "${DIRS[@]}"; do [ -e "$CFG/$d" ] && mv "$CFG/$d" "$cur/"; done
    cp -a "$b/." "$CFG/"
    dm=$(cat /var/lib/nshell/old-dm 2>/dev/null || true)
    sudo "$cur/wallpapers_QS/system/nshell-root" remove >/dev/null 2>&1 || true
    sudo rm -f /etc/sddm.conf.d/10-nothing.conf
    if [ -n "$dm" ]; then sudo systemctl disable sddm >/dev/null 2>&1 || true; [ "$dm" = none ] || sudo systemctl enable "$dm" >/dev/null 2>&1; fi
    rm -f "$STATE/original-backup"
    info "Готово. Voltix відкладено в $cur; пакунки лишились." "Done. Voltix was moved to $cur; packages were kept."
}

main() {
    local a
    for a in "$@"; do
        case "$a" in
            -y|--yes)   YES=1 ;;
            --no-pkgs)  DO_PKGS=0 ;;
            --no-login) DO_LOGIN=0 ;;
            --restore)  RESTORE=1 ;;
            -h|--help)  sed -n '2,15s/^# \{0,1\}//p' "${BASH_SOURCE[0]:-/dev/null}" 2>/dev/null || true; exit 0 ;;
            *) die "Не знаю ключа $a (є --help)." "Unknown option $a (see --help)." ;;
        esac
    done
    USER="${USER:-$(id -un)}"; SUDO_PID=""
    mkdir -p "$STATE"
    check
    trap 'failed $LINENO' ERR
    trap '[ -n "$SUDO_PID" ] && kill "$SUDO_PID" 2>/dev/null || true' EXIT
    [ "$RESTORE" = 1 ] && { restore; exit 0; }

    printf '\n\e[1mVoltix\e[0m — %s\n\n' "$(t "робочий стіл для Hyprland" "a desktop shell for Hyprland")"
    info "• оновить систему й поставить пакунки з офіційних репозиторіїв" "• updates the system and installs packages from the official repositories"
    info "• поставить конфіги; старі відкладе в ~/.config-backup-<дата>" "• installs the configs; old ones go to ~/.config-backup-<date>"
    [ "$DO_LOGIN" = 0 ] || info "• увімкне екран входу SDDM із темою Voltix" "• turns on the SDDM login screen with the Voltix theme"
    info "• повернути все назад: ця сама команда з ключем --restore" "• undo: the same command with --restore"
    info "• намалює пета (Міку й Мамбо) з 3D-моделей — кілька хвилин" "• renders the desktop pet (Miku and Mambo) from 3D models, a few minutes"
    info "• мова — із системи: українська, англійська або російська (міняється в Win+I)" "• the interface follows your system language: English, Ukrainian or Russian (change it in Win+I)"
    ask "Починаємо? [Y/n]" "Continue? [Y/n]" || die "Скасовано. (Без термінала додай --yes.)" "Cancelled. (Without a terminal add --yes.)"

    exec > >(tee -a "$LOG") 2>&1
    sudo_start
    [ "$DO_PKGS" = 0 ] || packages
    fetch
    complete
    configs
    pets
    verify
    [ "$DO_LOGIN" = 0 ] || login
    [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && "$CFG/wallpapers_QS/tools/nsh" restart >/dev/null 2>&1 || true

    printf '\n\e[1;32m✓ %s\e[0m\n' "$(t "Готово. Після перезавантаження ввійди — і ти у Voltix." "Done. Reboot, log in, and you are in Voltix.")"
    info "Win — бокова панель · Win+Q — термінал · Win+Space — пошук · Pause — теми · Win+I — налаштування" \
         "Win: side panel · Win+Q: terminal · Win+Space: search · Pause: themes · Win+I: settings"
    for a in ${NOTES[@]+"${NOTES[@]}"}; do printf '    \e[33m!\e[0m %s\n' "$a"; done
    if [ "$YES" = 0 ] && ask "Перезавантажити зараз? [Y/n]" "Reboot now? [Y/n]"; then sudo systemctl reboot; fi
}

main "$@"
