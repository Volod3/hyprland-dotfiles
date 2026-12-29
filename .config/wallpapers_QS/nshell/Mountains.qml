import Quickshell
import QtQuick

// Тема «Зоряні гори»: що ожило на столі. Win+I → Теми → «Приколи теми» → «Зоряні гори»: rider — сноубордист, alive — жива гора, both — разом.
Scope {
    readonly property string pick: String(S.user["mountains.toy"] || "both")
    LazyLoader { active: pick !== "rider"; Alive { floor: ride.item ? ride.item.strip * 0.67 : 0 } }
    LazyLoader { id: ride; active: pick !== "alive"; Rider {} }
}
