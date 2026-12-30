pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Програми (.desktop читає сам Quickshell), обране й частота запуску
Singleton {
    id: ap
    readonly property var list: DesktopEntries.applications.values.filter(e => !e.noDisplay)
    FileView { id: favF; path: S.qs + "/bg_sidepanel/favorites.json"; blockLoading: true; watchChanges: true; printErrors: false; onFileChanged: reload() }
    FileView { id: useF; path: S.home + "/.cache/nshell-usage.json"; blockLoading: true; printErrors: false }
    readonly property var favIds: { try { return JSON.parse(favF.text()).apps || [] } catch (e) { return [] } }
    property var usage: { try { return JSON.parse(useF.text()) } catch (e) { return ({}) } }
    // Quickshell дає назви мовою системи; якщо інтерфейс іншою — беремо її з тих самих .desktop через apps.py
    property var loc: ({})
    Connections { target: Tr; function onLangChanged() { ap.names() } }
    Component.onCompleted: names()
    function names() { np.running = false; if (Tr.lang !== Tr.system) np.running = true; else loc = ({}) }
    Process {
        id: np
        command: ["python3", S.qs + "/bg_sidepanel/tools/apps.py"]
        stdout: StdioCollector { onStreamFinished: { try { const o = {}; for (const a of JSON.parse(text)) o[a.id.replace(/\.desktop$/, "")] = a; ap.loc = o } catch (e) {} } }
    }
    function name(e) { const a = loc[key(e)]; return a ? a.name : e.name }
    function about(e) { const a = loc[key(e)]; return a ? a.comment : e.comment || e.genericName }
    function key(e) { return String(e.id).replace(/\.desktop$/, "") }
    readonly property var favs: favIds.map(i => list.find(e => key(e) === String(i).replace(/\.desktop$/, ""))).filter(x => x)
    function isFav(e) { return favIds.some(i => String(i).replace(/\.desktop$/, "") === key(e)) }
    function toggleFav(e) {
        const k = key(e), l = isFav(e) ? favIds.filter(i => String(i).replace(/\.desktop$/, "") !== k) : favIds.concat([k + ".desktop"])
        favF.setText(JSON.stringify({ apps: l }, null, 2) + "\n")
    }
    // через tools/minimize: згорнуту програму поверне, а не відкриє вдруге; gpu-env.sh — вибір відеокарти (powerd)
    function launch(e) {
        const u = Object.assign({}, usage); u[key(e)] = (u[key(e)] || 0) + 1; usage = u
        useF.setText(JSON.stringify(u))
        const exec = String(e.execString || "").replace(/%[fFuUdDnNickvm]/g, "").trim()
        const cmd = e.runInTerminal ? "kitty -e sh -c '" + exec.replace(/'/g, "'\\''") + "'" : exec
        const game = Array.from(e.categories || []).indexOf("Game") >= 0          // ігри та Steam — на потужній відеокарті
        Sh.close()
        Quickshell.execDetached([S.tools + "/minimize", "run", "--hint", key(e), "--hint", String(e.startupClass || ""), "--",
                                 "setsid", "-f", "sh", "-c", ". \"$HOME/.cache/" + (game ? "gpu-games.sh" : "gpu-env.sh") + "\" 2>/dev/null; " + cmd])
    }
}
