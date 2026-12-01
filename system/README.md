# Системні файли (root)

Не ставляться install.sh автоматично — копіюй вручну через sudo:

| Файл | Куди | Навіщо |
|---|---|---|
| dgpu-power | /usr/local/bin/ (+ `/etc/sudoers.d/dgpu-power`: `USER ALL=(root) NOPASSWD: /usr/local/bin/dgpu-power`) | повністю вимикає NVIDIA в «Економії» (tools/powerd) |
| UPower.conf: `CriticalPowerAction=PowerOff` | /etc/UPower/UPower.conf | на 2% — вимкнення, а не сон (на цьому ASUS сигнал «батарея критична» будить ноутбук зі сну за секунди) |
| 50-hyprland-lid.conf | /etc/systemd/logind.conf.d/ | кришка без сеансу (екран входу, TTY): від батареї — сон, на зарядці — нічого. У сеансі Hyprland тримає блокування handle-lid-switch і кришку обробляє сам (Win+I → Живлення) |
| 50-timedate-wheel.rules | /etc/polkit-1/rules.d/ | Win+I → «Дата й час»: часовий пояс, автоматичний час і ручне встановлення без пароля (група wheel, лише активний локальний сеанс) |
| remote-access-root | /usr/local/bin/ (+ `/etc/sudoers.d/remote-access`: `USER ALL=(root) NOPASSWD: /usr/local/bin/remote-access-root`) | автовхід SDDM, автозапуск Tailscale, SSH через Tailscale — для Win+I → Мережа → «Віддалений доступ» (tools/remote-access) |
| 99-dgpu-noseat.rules | /etc/udev/rules.d/ | Hyprland не підхоплює NVIDIA після ввімкнення (якщо нема /etc/dgpu-external), щоб «Економія» могла вимкнути її знову |
| 61-gpu-links.rules | /etc/udev/rules.d/ | /dev/dri/igpu і /dev/dri/dgpu для AQ_DRM_DEVICES |
| 20-igpu-only.conf | /etc/X11/xorg.conf.d/ | Xorg екрана входу не тримає NVIDIA |
| zram-generator.conf | /etc/systemd/ | стиснена пам'ять (пакунок zram-generator) |
| 99-zram.conf | /etc/sysctl.d/ | налаштування пам'яті для zram |
| no-zswap.conf | /etc/tmpfiles.d/ | zswap вимкнено (поруч із zram не потрібен) |
