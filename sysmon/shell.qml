import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    SysPanel { id: panel }

    IpcHandler {
        target: "sysmon"
        function toggle(): void { panel.toggle() }
        function show(): void { panel.open = true }
        function hide(): void { panel.open = false }
    }
}
