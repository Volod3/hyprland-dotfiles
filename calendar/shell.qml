import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    CalPanel { id: panel }

    IpcHandler {
        target: "calendar"
        function toggle(): void { panel.toggle() }
        function show(): void { panel.open = true }
        function hide(): void { panel.open = false }
    }
}
