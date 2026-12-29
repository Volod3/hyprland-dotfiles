import Quickshell

// Вікно налаштувань окремо від оболонки (запасний шлях, якщо nshell не працює):  qs -p ~/.config/quickshell-settings/shell.qml
// Звичайно його відкриває nshell (Win+I); саме вікно — Settings.qml.
ShellRoot {
    Settings { onCloseReq: Qt.quit() }
}
