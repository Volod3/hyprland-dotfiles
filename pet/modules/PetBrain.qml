import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: brain

    property var cfg: ({})

    function obj(v) { return (v && typeof v === "object" && typeof v.length !== "number") ? v : ({}) }
    function isList(v) { return v !== null && typeof v === "object" && typeof v.length === "number" }

    readonly property var bc: obj(cfg ? cfg.brain : null)
    readonly property bool enabled: bc.enabled === true
    readonly property string url: String(bc.url || "http://127.0.0.1:11434").replace(/\/+$/, "")
    readonly property string model: String(bc.model || "ifm/k2-horizon:0.9b")
    readonly property string petName: (cfg && cfg.name) ? String(cfg.name) : "Mimi"
    readonly property int maxTokens: bc.maxTokens !== undefined ? Number(bc.maxTokens) : 120
    readonly property real temperature: bc.temperature !== undefined ? Number(bc.temperature) : 0.8
    readonly property int historyTurns: bc.history !== undefined ? Number(bc.history) : 6
    readonly property bool think: bc.think === true
    readonly property bool toolsWanted: bc.tools !== false
    property bool toolsBroken: false
    readonly property int toolSteps: bc.toolSteps !== undefined ? Math.max(1, Number(bc.toolSteps)) : 5
    property var canDo: null
    readonly property var toolActions: actionsInChat ? chatTagActions.filter(a => a !== "look") : []
    readonly property bool useTools: toolsWanted && !toolsBroken
                                     && (lookTool || commandNames.length > 0 || toolActions.length > 0)
    readonly property int timeoutMs: bc.timeoutMs !== undefined ? Number(bc.timeoutMs) : 90000
    readonly property var keepAlive: bc.keepAlive !== undefined ? bc.keepAlive : "10m"
    readonly property var emptyReplies: {
        const v = bc.emptyReply
        const list = isList(v) ? Array.prototype.slice.call(v).map(String) : (typeof v === "string" ? [v] : ["…meow?"])
        return list.map(s => s.trim()).filter(s => s.length)
    }
    function emptyReply() {
        const l = emptyReplies
        return l.length ? l[Math.floor(Math.random() * l.length)] : ""
    }

    readonly property string historyFile: bc.historyFile !== undefined ? String(bc.historyFile) : "chat_history.json"
    readonly property int historyKeep: bc.historyKeep !== undefined ? Number(bc.historyKeep) : 500
    readonly property bool logEvents: enabled && bc.logEvents === true
    readonly property bool eventsInContext: bc.eventsInContext !== false
    readonly property int eventsContext: bc.eventsContext !== undefined ? Number(bc.eventsContext) : 5
    readonly property string historyPath: {
        const f = historyFile.trim()
        if (!enabled || !f.length) return ""
        if (f.startsWith("/")) return f
        if (f.startsWith("~/")) return Quickshell.env("HOME") + f.slice(1)
        return Quickshell.shellPath(f.replace(/^\.\//, ""))
    }

    readonly property var commands: {
        const src = obj(bc.commands)
        const out = ({})
        for (const k in src) {
            const v = src[k]
            const name = String(k).trim().toLowerCase()
            if (!name.length || !/^[a-z0-9_-]+$/.test(name)) continue
            if (typeof v === "string" || isList(v)) out[name] = { cmd: v, desc: "" }
            else if (v && typeof v === "object" && v.cmd !== undefined) out[name] = { cmd: v.cmd, desc: String(v.desc || "") }
        }
        return out
    }
    readonly property var commandNames: Object.keys(commands)

    readonly property var lookCfg: obj(bc.look)
    readonly property bool lookEnabled: enabled && lookCfg.enabled === true
    readonly property real lookScale: lookCfg.scale !== undefined ? Number(lookCfg.scale) : 0.5
    readonly property int lookQuality: lookCfg.quality !== undefined ? Number(lookCfg.quality) : 70
    readonly property var lookOnEvents: isList(lookCfg.onEvents) ? Array.prototype.slice.call(lookCfg.onEvents).map(String) : []
    readonly property bool lookInChat: lookEnabled && lookCfg.inChat !== false
    readonly property bool lookTool: lookEnabled && !lookInChat
    readonly property int lookCooldownMs: lookCfg.cooldownMs !== undefined ? Number(lookCfg.cooldownMs) : 120000
    property real lastLook: 0

    readonly property var autoCfg: obj(bc.autonomy)
    readonly property bool autoEnabled: enabled && autoCfg.enabled === true
    readonly property var allowedActions: {
        const a = autoCfg.actions
        const list = isList(a) ? Array.prototype.slice.call(a).map(String)
                               : ["dance", "sleep", "wake", "hop", "flip", "travel", "look", "say", "nothing"]
        return list.map(s => s.trim().toLowerCase()).filter(s => s.length)
    }
    readonly property bool actionsInChat: autoEnabled && autoCfg.inChat !== false
    readonly property var actionDesc: ({
        dance: "dance", sleep: "take a nap", wake: "wake up", hop: "jump", flip: "do a backflip",
        travel: "run to another workspace", look: "look at the user's screen", say: "just say something",
        nothing: "do nothing", poke: "be happy", shatter: "shatter into pieces", hide: "hide"
    })
    function actionLine(action, arg) {
        const a = String(action || "").toLowerCase()
        if (a === "run") return "Opening " + arg + " for you! 🐾"
        const lines = {
            dance: "Dance time! 💃", sleep: "Nap time… 💤", wake: "I'm awake, nya!", hop: "Hop! 🐾",
            flip: "Backflip! ✨", travel: "Off to another desktop!", look: "Let me peek at your screen 👀",
            poke: "Yay! 💗", hide: "Bye-bye!", shatter: "Goodbye, cruel world…"
        }
        return lines[a] || ""
    }

    readonly property var actionNames: ({
        dance: "dance", sleep: "sleep", wake: "wake up", hop: "hop", flip: "do a flip",
        travel: "run to another workspace", look: "look at the screen", say: "say something",
        nothing: "do nothing", poke: "be happy", shatter: "break into pieces", hide: "hide", run: "run"
    })

    readonly property string basePrompt: bc.system !== undefined && String(bc.system).trim().length
        ? String(bc.system).split("{name}").join(petName)
        : ("You are " + petName + ", a tiny cat girl who lives on a Linux (Hyprland) desktop and runs around on top of windows. "
           + "Keep every reply very short: one or two sentences, under 25 words. "
           + "You are playful and cute and sometimes say \"nya\" or \"meow\". No lists, headings or markdown. "
           + "Always reply in the same language the user writes to you in.")

    readonly property var chatTagActions: allowedActions.filter(a => a !== "say" && a !== "nothing" && (a !== "look" || lookTool))
    readonly property string tagsPrompt: {
        let p = ""
        if (lookInChat)
            p += " The user's messages come with a screenshot of their screen taken at that moment, so you CAN see it. "
                 + "Use it when the user asks about the screen or when it is relevant; otherwise just chat."
        if (!useTools && actionsInChat && chatTagActions.length)
            p += " If YOU want to do something, add ONE tag in square brackets at the very end of your reply: "
                 + chatTagActions.map(a => "[" + a + "] (" + (actionDesc[a] || a) + ")").join(", ")
                 + ". Do not add a tag if you don't want to do anything."
        if (useTools) {
            if (lookTool)
                p += " You CAN see the user's screen: whenever the user asks you to look at it or asks what is on it, "
                     + "call the look_at_screen tool. Never say that you can't see the screen."
            if (commandNames.length)
                p += " When the user asks you to open a program, call the open_program tool."
            if (toolActions.length)
                p += " If YOU want to do something with your body, call the do_action tool."
            p += " After a tool returns its result, answer the user with a short reply."
            return p
        }
        if (lookTool)
            p += " You CAN see the user's screen: when the user asks you to look at it or asks about what is on it, "
                 + "reply with a very short phrase and add the tag [look] at the end — the screenshot will be sent to you right after. "
                 + "Never say that you can't see the screen."
        if (commandNames.length)
            p += " You can open programs for the user, but ONLY when the user asks you to: add the tag [run:NAME] where NAME is one of: "
                 + commandNames.map(n => n + (commands[n].desc ? " (" + commands[n].desc + ")" : "")).join(", ")
                 + ". Never invent other names."
        return p
    }
    readonly property string systemPrompt: basePrompt + tagsPrompt

    readonly property var toolDefs: {
        const t = []
        if (lookTool) t.push({ type: "function", function: {
            name: "look_at_screen",
            description: "Take a screenshot of the user's screen and look at it. Use it whenever the user asks you to look at the screen or asks what is on it.",
            parameters: { type: "object", properties: {}, required: [] } } })
        if (commandNames.length) t.push({ type: "function", function: {
            name: "open_program",
            description: "Open a program for the user. Only when the user asks for it.",
            parameters: { type: "object", required: ["name"], properties: {
                name: { type: "string", enum: commandNames,
                        description: commandNames.map(n => n + (commands[n].desc ? " = " + commands[n].desc : "")).join("; ") } } } } })
        if (toolActions.length) t.push({ type: "function", function: {
            name: "do_action",
            description: "Do something with your body on the desktop.",
            parameters: { type: "object", required: ["action"], properties: {
                action: { type: "string", enum: toolActions,
                          description: toolActions.map(a => a + " = " + (actionDesc[a] || a)).join("; ") } } } } })
        return t
    }

    function runTool(name, args) {
        let a = args || {}
        if (typeof a === "string") { try { a = JSON.parse(a) } catch (e) { a = {} } }
        if (name === "open_program") {
            const n = String(a.name || a.program || "").toLowerCase()
            if (commands[n] === undefined) return "Error: unknown program \"" + n + "\". Available: " + commandNames.join(", ")
            return runCommand(n) ? "Opened " + n + "." : "Error: could not open " + n + "."
        }
        if (name === "do_action") {
            const act = String(a.action || "").toLowerCase()
            if (toolActions.indexOf(act) < 0) return "Error: unknown action \"" + act + "\". Available: " + toolActions.join(", ")
            if (typeof canDo === "function" && !canDo(act)) return "You can't " + (actionDesc[act] || act) + " right now."
            wants([{ action: act, arg: "" }])
            return "Done: you " + (actionDesc[act] || act) + "."
        }
        return "Error: unknown tool " + name
    }

    function toolsToTags(calls) {
        const out = []
        for (let i = 0; i < calls.length; i++) {
            const f = calls[i] && calls[i].function
            if (!f) continue
            let a = f.arguments || {}
            if (typeof a === "string") { try { a = JSON.parse(a) } catch (e) { a = {} } }
            if (f.name === "look_at_screen" && lookTool) out.push({ action: "look", arg: "" })
            else if (f.name === "open_program") {
                const n = String(a.name || a.program || "").toLowerCase()
                if (commands[n] !== undefined) out.push({ action: "run", arg: n })
            }
        }
        return out
    }

    property bool busy: false
    property string partial: ""
    property var history: []
    property var xhr: null

    signal started()
    signal chunk(string textSoFar)
    signal finished(string text)
    signal failed(string reason)
    signal wants(var actions)
    signal decided(var choice)
    signal launched(string name)
    signal looked()

    function clean(t) {
        t = String(t || "").replace(/<think>[\s\S]*?<\/think>/g, "")
        const open = t.indexOf("<think>")
        if (open >= 0) t = t.slice(0, open)
        t = t.replace(/\[\s*[a-zA-Z_]+(\s*:\s*[^\]\n]*)?\s*\]/g, "").replace(/\[[a-zA-Z_:\s-]*$/, "")
        return t.replace(/\*\*|__|`/g, "").replace(/^\s+/, "")
    }

    function extractTags(raw) {
        const out = []
        const re = /\[\s*([a-zA-Z_]+)\s*(?::\s*([^\]\n]*?))?\s*\]/g
        let m
        while ((m = re.exec(String(raw || ""))) !== null) {
            const a = m[1].toLowerCase()
            const arg = (m[2] || "").trim().toLowerCase()
            if (a === "run") {
                if (commands[arg] !== undefined) out.push({ action: "run", arg: arg })
            } else if ((chatTagActions.indexOf(a) >= 0 || (a === "look" && lookTool)) && !out.some(o => o.action === a)) {
                out.push({ action: a, arg: "" })
            }
        }
        return out
    }

    function runCommand(name) {
        if (!enabled) return false
        const c = commands[String(name || "").toLowerCase()]
        if (!c) return false
        if (isList(c.cmd)) Quickshell.execDetached(Array.prototype.slice.call(c.cmd).map(String))
        else Quickshell.execDetached(["sh", "-c", String(c.cmd)])
        launched(String(name))
        return true
    }

    property bool historyLoaded: false

    function forget() {
        history = []
        saveHistory()
    }

    function loadHistory() {
        if (!historyPath.length) return
        let list = []
        try {
            const txt = histFile.text()
            if (txt && txt.trim().length) {
                const o = JSON.parse(txt)
                const arr = Array.isArray(o) ? o : (o && Array.isArray(o.messages) ? o.messages : [])
                list = arr.filter(m => m && (m.role === "user" || m.role === "assistant" || m.role === "event")
                                         && typeof m.content === "string")
                list = list.map(m => {
                    if (m.role !== "event" || typeof m.en !== "string") return m
                    return { role: "event", kind: m.kind, content: m.en, time: m.time }
                })
            }
        } catch (e) {
            console.warn("[pet brain] can't read " + historyPath + ": " + (e.message || e))
            return
        }
        history = list.slice(-historyKeep)
        historyLoaded = true
    }

    function saveHistory() {
        if (!historyPath.length) return
        histFile.setText(JSON.stringify({
            pet: petName, model: model, saved: new Date().toISOString(),
            messages: history.slice(-historyKeep)
        }, null, 2) + "\n")
    }

    function saveSoon() { if (historyPath.length) saveTimer.restart() }
    Timer { id: saveTimer; interval: 1500; onTriggered: brain.saveHistory() }

    FileView {
        id: histFile
        path: brain.historyPath
        blockLoading: true
        printErrors: false
        onLoaded: if (!brain.historyLoaded) brain.loadHistory()
        onSaveFailed: (err) => console.warn("[pet brain] can't save history to " + brain.historyPath + ": " + err)
    }
    onHistoryPathChanged: { historyLoaded = false; history = []; if (historyPath.length) loadHistory() }
    Component.onCompleted: loadHistory()

    function logEvent(text, kind) {
        if (!enabled) return
        const k = String(kind || "event")
        const t = String(text === undefined ? "" : text).trim()
        if (lookEnabled && lookOnEvents.indexOf(k) >= 0 && Date.now() - lastLook > lookCooldownMs)
            Qt.callLater(() => brain.look("Something just happened: " + t + "."))
        if (!logEvents || !t.length) return
        history = history.concat([{ role: "event", kind: k, content: t, time: new Date().toISOString() }])
                         .slice(-historyKeep)
        saveSoon()
    }

    function contextMessages() {
        const wantChat = historyTurns * 2
        const wantEv = eventsInContext ? eventsContext : 0
        const out = []
        let nc = 0, ne = 0
        for (let i = history.length - 1; i >= 0 && (nc < wantChat || ne < wantEv); i--) {
            const m = history[i]
            if ((m.role === "user" || m.role === "assistant") && !m.auto) {
                if (nc >= wantChat) continue
                out.push({ role: m.role, content: m.content })
                nc++
            } else {
                if (ne >= wantEv) continue
                out.push({ role: "system", content: m.role === "event"
                    ? "(Event: " + m.content + ")"
                    : "(You said on your own: " + m.content + ")" })
                ne++
            }
        }
        return out.reverse()
    }

    property int askSeq: 0
    function cancel() {
        askSeq++
        const x = xhr
        xhr = null
        busy = false
        timeoutTimer.stop()
        if (x) { try { x.abort() } catch (e) {} }
    }

    function fail(reason) {
        cancel()
        console.warn("[pet brain] " + reason)
        failed(reason)
    }

    function ask(text, remember, image, noTools) {
        if (!enabled) return
        const q = String(text === undefined ? "" : text).trim()
        if (!q.length) return
        cancel()

        const keep = remember !== false && remember !== "answer"
        const answerOnly = remember === "answer"
        const asked = new Date().toISOString()
        if (keep) lastUserText = q
        const msgs = [{ role: "system", content: systemPrompt }]
        const h = contextMessages()
        for (let i = 0; i < h.length; i++) msgs.push(h[i])
        const um = { role: "user", content: keep && image
            ? q + "\n\n(Attached: a screenshot of my screen right now.)" : q }
        if (image) um.images = [image]
        msgs.push(um)

        const withTools = useTools && keep && !noTools
        const token = ++brain.askSeq
        let used = []
        busy = true
        started()

        function step(n) {
            if (brain.askSeq !== token || !brain.enabled) return
            const x = new XMLHttpRequest()
            brain.xhr = x
            brain.partial = ""
            let seen = 0
            let buf = ""
            let calls = []
            const toolsNow = withTools && n < brain.toolSteps

            function toTags(error) {
                console.warn("[pet-brain] " + brain.model + " has no tools support, using tags")
                brain.toolsBroken = true
                brain.xhr = null
                Qt.callLater(() => brain.ask(q, remember, image))
            }

            function eat(text) {
                buf += text
                let nl
                while ((nl = buf.indexOf("\n")) >= 0) {
                    const line = buf.slice(0, nl).trim()
                    buf = buf.slice(nl + 1)
                    if (!line.length) continue
                    let o
                    try { o = JSON.parse(line) } catch (e) { continue }
                    if (o.error) {
                        if (toolsNow && /does not support tools/i.test(String(o.error))) { x.abort(); toTags(); return false }
                        brain.fail(String(o.error)); return false
                    }
                    if (o.message && o.message.tool_calls) calls = calls.concat(o.message.tool_calls)
                    if (o.message && o.message.content) {
                        brain.partial += o.message.content
                        brain.chunk(brain.clean(brain.partial))
                    }
                }
                return true
            }

            x.onreadystatechange = function() {
                if (x !== brain.xhr) return
                if (x.readyState === XMLHttpRequest.LOADING || x.readyState === XMLHttpRequest.DONE) {
                    const all = x.responseText || ""
                    const fresh = all.slice(seen)
                    seen = all.length
                    if (fresh.length && !eat(fresh)) return
                }
                if (x.readyState !== XMLHttpRequest.DONE) return

                if (x.status !== 200) {
                    let reason = x.status === 0
                        ? "Ollama doesn't answer (" + brain.url + "), is it running?"
                        : "Ollama: HTTP " + x.status
                    try { const o = JSON.parse(x.responseText); if (o.error) reason = String(o.error) } catch (e) {}
                    if (toolsNow && /does not support tools/i.test(reason)) { toTags(); return }
                    if (reason.indexOf("not found") >= 0) reason += ", try: ollama pull " + brain.model
                    brain.fail(reason)
                    return
                }
                eat("\n")
                console.log("[pet-brain] step " + (n + 1) + ": " + JSON.stringify(brain.partial)
                            + (calls.length ? "  tools: " + JSON.stringify(calls.map(c => c.function)) : ""))

                if (toolsNow && calls.length) {
                    msgs.push({ role: "assistant", content: brain.partial,
                                tool_calls: calls.map(c => ({ function: { name: c.function.name, arguments: c.function.arguments || {} } })) })
                    let shotNeeded = false
                    for (let i = 0; i < calls.length; i++) {
                        const f = calls[i].function || {}
                        used.push(f.name === "open_program" ? { action: "run", arg: String((f.arguments || {}).name || "") }
                                  : f.name === "do_action" ? { action: String((f.arguments || {}).action || ""), arg: "" }
                                  : { action: "look", arg: "" })
                        if (f.name === "look_at_screen" && brain.lookTool) {
                            shotNeeded = true
                            msgs.push({ role: "tool", tool_name: f.name, content: "Screenshot taken, it is in the next message." })
                        } else {
                            const r = brain.runTool(f.name, f.arguments)
                            console.log("[pet-brain]   " + f.name + " → " + r)
                            msgs.push({ role: "tool", tool_name: f.name, content: r })
                        }
                    }
                    brain.xhr = null
                    if (!shotNeeded) { Qt.callLater(() => step(n + 1)); return }
                    brain.shotForTool(function(b64) {
                        if (brain.askSeq !== token || !brain.enabled) return
                        if (b64) { brain.looked(); msgs.push({ role: "user", content: "(Screenshot of my screen from look_at_screen.)", images: [b64] }) }
                        else msgs.push({ role: "user", content: "(look_at_screen failed: could not take a screenshot.)" })
                        step(n + 1)
                    })
                    return
                }

                const tags = brain.extractTags(brain.partial)
                let answer = brain.clean(brain.partial).trim()
                const last = tags.length ? tags[0] : (used.length ? used[used.length - 1] : null)
                if (!answer.length && last) answer = brain.actionLine(last.action, last.arg)
                brain.xhr = null
                brain.busy = false
                timeoutTimer.stop()
                const now = new Date().toISOString()
                if (answerOnly && answer.length) {
                    brain.history = brain.history.concat([{ role: "assistant", content: answer, time: now }])
                                                 .slice(-brain.historyKeep)
                    brain.saveHistory()
                } else if (keep && answer.length) {
                    brain.history = brain.history.concat([
                        { role: "user", content: q, time: asked },
                        { role: "assistant", content: answer, time: now }
                    ]).slice(-brain.historyKeep)
                    brain.saveHistory()
                } else if (!keep && answer.length && brain.logEvents) {
                    brain.history = brain.history.concat([{ role: "assistant", auto: true, content: answer, time: now }])
                                                 .slice(-brain.historyKeep)
                    brain.saveSoon()
                }
                brain.finished(answer.length ? answer : brain.emptyReply())
                if (tags.length) brain.wants(tags)
            }

            x.open("POST", brain.url + "/api/chat")
            x.setRequestHeader("Content-Type", "application/json")
            x.send(JSON.stringify({
                model: brain.model, messages: msgs, stream: true, think: brain.think, keep_alive: brain.keepAlive,
                options: { num_predict: brain.maxTokens, temperature: brain.temperature },
                tools: toolsNow ? brain.toolDefs : undefined
            }))
            timeoutTimer.restart()
        }

        step(0)
    }

    Timer {
        id: timeoutTimer
        interval: brain.timeoutMs
        onTriggered: brain.fail("thinking for too long (brain.timeoutMs)")
    }

    property string lookReason: ""
    property string lookMode: ""
    property string pendingChat: ""

    function chat(text) {
        if (!enabled) return
        const q = String(text === undefined ? "" : text).trim()
        if (!q.length) return
        if (!lookInChat || shot.running) { ask(q); return }
        cancel()
        pendingChat = q
        lookMode = "chat"
        lastLook = Date.now()
        busy = true
        started()
        runShot()
    }

    property var shotCb: null
    function shotForTool(cb) {
        if (shot.running) { cb(""); return }
        shotCb = cb
        lookMode = "tool"
        lastLook = Date.now()
        runShot()
    }

    function runShot() {
        shot.command = ["sh", "-c",
            'command -v grim >/dev/null 2>&1 || { echo "NOGRIM"; exit 0; }; grim -s "$1" -t jpeg -q "$2" - | base64 -w0',
            "sh", String(lookScale), String(lookQuality)]
        shot.running = true
    }
    property bool lookAsked: false
    property string lastUserText: ""

    function look(reason, asked) {
        if (!lookEnabled || shot.running) { console.log("[pet-brain] look: skipped (look.enabled=" + lookEnabled + ", running=" + shot.running + ")"); return false }
        lastLook = Date.now()
        lookReason = String(reason || "")
        lookAsked = asked === true
        lookMode = ""
        runShot()
        return true
    }

    Process {
        id: shot
        stdout: StdioCollector {
            onStreamFinished: {
                const b64 = text.trim()
                if (brain.lookMode === "tool") {
                    brain.lookMode = ""
                    const cb = brain.shotCb
                    brain.shotCb = null
                    if (b64.length < 200) console.warn("[pet-brain] no screenshot for look_at_screen" + (b64 === "NOGRIM" ? ", grim is missing" : ""))
                    else console.log("[pet-brain] look_at_screen: screenshot " + Math.round(b64.length * 3 / 4 / 1024) + " KiB")
                    if (cb) cb(b64.length < 200 ? "" : b64)
                    return
                }
                if (brain.lookMode === "chat") {
                    brain.lookMode = ""
                    const q = brain.pendingChat
                    brain.pendingChat = ""
                    if (!brain.enabled) return
                    if (b64.length < 200) {
                        console.warn("[pet-brain] no screenshot for the chat" + (b64 === "NOGRIM" ? ", grim is missing" : ""))
                        brain.ask(q)
                    } else {
                        console.log("[pet-brain] chat + screenshot " + Math.round(b64.length * 3 / 4 / 1024) + " KiB → " + brain.model)
                        brain.ask(q, true, b64)
                    }
                    return
                }
                if (b64 === "NOGRIM") { brain.failed("grim is missing: sudo pacman -S grim"); return }
                if (b64.length < 200) { brain.failed("couldn't take a screenshot"); return }
                console.log("[pet-brain] look: screenshot " + Math.round(b64.length * 3 / 4 / 1024) + " KiB → " + brain.model)
                brain.looked()
                if (brain.lookAsked)
                    brain.ask("This image is a screenshot of the user's screen right now. "
                        + (brain.lookReason ? "The user asked you: \"" + brain.lookReason + "\". Answer it based on what you see. " : "Tell the user what you see. ")
                        + "Stay in character, keep it short, do not add tags.", "answer", b64)
                else
                    brain.ask((brain.lookReason ? brain.lookReason + " " : "")
                        + "This image is a screenshot of the user's screen right now. "
                        + "React to what you see, in character, in one short sentence.", false, b64)
            }
        }
    }

    property var decideXhr: null
    readonly property bool deciding: decideXhr !== null

    function decide(situation, actions) {
        if (!enabled || deciding) { decided(null); return }
        const list = actions.map(a => a + " (" + (actionDesc[a] || a) + ")").join(", ")
        const msgs = [{ role: "system", content: basePrompt + " Right now nobody is talking to you — you decide on your own what to do." }]
        const h = contextMessages()
        for (let i = 0; i < h.length; i++) msgs.push(h[i])
        msgs.push({ role: "user", content: situation + "\nPick exactly ONE action from: " + list + ".\n"
            + "Answer with JSON only: {\"action\": \"<one action from the list>\", \"say\": \"<a short phrase "
            + "in the language the user usually speaks to you, or an empty string>\"}" })

        const x = new XMLHttpRequest()
        decideXhr = x
        x.onreadystatechange = function() {
            if (x.readyState !== XMLHttpRequest.DONE || x !== brain.decideXhr) return
            brain.decideXhr = null
            decideTimer.stop()
            let choice = null
            if (x.status === 200) {
                try {
                    const o = JSON.parse(x.responseText)
                    choice = brain.parseChoice(o.message ? o.message.content : "", actions)
                } catch (e) {}
            } else {
                console.warn("[pet brain] free will: Ollama HTTP " + x.status)
            }
            brain.decided(choice)
        }
        x.open("POST", url + "/api/chat")
        x.setRequestHeader("Content-Type", "application/json")
        x.send(JSON.stringify({
            model: brain.model, messages: msgs, stream: false, format: "json", think: false,
            keep_alive: brain.keepAlive, options: { num_predict: 80, temperature: 0.9 }
        }))
        decideTimer.restart()
    }

    function parseChoice(content, actions) {
        const txt = String(content || "").replace(/<think>[\s\S]*?<\/think>/g, "")
        let action = "", say = "", parsed = false
        const j = txt.match(/\{[\s\S]*\}/)
        if (j) {
            try {
                const o = JSON.parse(j[0])
                action = String(o.action || "").trim().toLowerCase()
                say = String(o.say || "").trim()
                parsed = true
            } catch (e) {}
        }
        if (parsed && actions.indexOf(action) < 0) return null
        if (!parsed) {
            action = ""
            const low = txt.toLowerCase()
            for (let i = 0; i < actions.length; i++) if (low.indexOf(actions[i]) >= 0) { action = actions[i]; break }
        }
        if (!action.length) return null
        return { action: action, arg: "", say: say.slice(0, 160) }
    }

    Timer {
        id: decideTimer
        interval: Math.min(brain.timeoutMs, 45000)
        onTriggered: {
            const x = brain.decideXhr
            brain.decideXhr = null
            if (x) { try { x.abort() } catch (e) {} }
            brain.decided(null)
        }
    }

    onEnabledChanged: if (!enabled) {
        cancel()
        if (decideXhr) { const x = decideXhr; decideXhr = null; try { x.abort() } catch (e) {} }
        shot.running = false
    }
}
