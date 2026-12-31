.pragma library
function parse(s) {
    let i = 0, note = "";
    const clean = c => c.replace(/^[\/*\s─═]+|[\s─═*\/]+$/g, "");
    function skip() {
        for (;;) {
            if (/[\s,]/.test(s[i] || "")) i++;
            else if (s.startsWith("//", i) || s.startsWith("/*", i)) {
                const line = s[i + 1] === "/";
                let e = s.indexOf(line ? "\n" : "*/", i + 2);
                if (e < 0) e = s.length;
                note = clean(s.slice(i + 2, e));
                i = line ? e : e + 2;
            } else return;
        }
    }
    function str() {
        const a = i++;
        while (i < s.length && s[i] !== '"') i += s[i] === "\\" ? 2 : 1;
        return JSON.parse(s.slice(a, ++i));
    }
    function value() {
        skip();
        const n = { start: i };
        if (s[i] === "{" || s[i] === "[") {
            const obj = s[i++] === "{";
            n.kids = []; n.obj = obj;
            for (;;) {
                note = ""; skip();
                if (i >= s.length) throw new Error("unclosed bracket");
                if (s[i] === (obj ? "}" : "]")) { i++; break; }
                const above = note;
                let key = n.kids.length;
                if (obj) { key = str(); skip(); if (s[i++] !== ":") throw new Error("expected ':' after " + key); }
                const c = value();
                const m = /^[ \t]*,?[ \t]*\/\/(.*)/.exec(s.slice(i, i + 300));
                c.key = key; c.note = m ? clean(m[1]) : above;
                n.kids.push(c);
            }
            n.value = obj ? {} : [];
            n.kids.forEach(c => n.value[c.key] = c.value);
        } else if (s[i] === '"') n.value = str();
        else {
            while (i < s.length && !/[\s,}\]\/]/.test(s[i])) i++;
            n.value = JSON.parse(s.slice(n.start, i));
        }
        n.end = i;
        return n;
    }
    return value();
}

function scanQml(src, root) {
    const found = [], lit = '("(?:[^"\\\\\\n]|\\\\.)*"|-?\\d+(?:\\.\\d+)?|true|false|\\[\\])';
    function each(re, fn) { const r = new RegExp(re, "g"); let m; while ((m = r.exec(src))) fn(m); }
    function add(group, key, d) {
        found.push({ path: [root].concat(group ? group.split(".").concat(key) : [key]), def: JSON.parse(d) });
    }
    const grouped = /function\s+opt\(\s*g\s*,/.test(src);
    const items = /function\s+opt\([^\n]*modelData/.test(src);
    if (grouped) each('\\b(?:opt|num)\\(\\s*"(\\w*)"\\s*,\\s*"(\\w+)"\\s*,\\s*' + lit, m => add(m[1], m[2], m[3]));
    else each('\\bopt\\(\\s*"(\\w+)"\\s*,\\s*' + lit, m => add(items ? "items.*" : "", m[1], m[2]));
    each('\\bfontOpt\\(\\s*"(\\w+)"\\s*,\\s*' + lit, m => add("font", m[1], m[2]));
    each('cfg\\.(\\w+) !== undefined \\? cfg\\.\\w+ : ' + lit, m => add("", m[1], m[2]));
    each('\\bnum\\(cfg\\.(\\w+),\\s*' + lit, m => add("", m[1], m[2]));
    each('cfg\\.(\\w+) (===|!==) (true|false)', m => add("", m[1], String(m[2] === "!==")));
    return found;
}

// change one value, touch nothing else. comments are sacred
function set(text, path, val) {
    let n = parse(text), d = 0;
    for (; d < path.length; d++) {
        const c = (n.kids || []).find(k => String(k.key) === String(path[d]));
        if (!c) break;
        n = c;
    }
    if (d === path.length) return text.slice(0, n.start) + JSON.stringify(val) + text.slice(n.end);
    if (!n.obj) throw new Error("can't add " + path.join("."));
    let v = val;
    for (let k = path.length - 1; k > d; k--) { const o = {}; o[path[k]] = v; v = o; }
    const pad = "  ".repeat(d + 1);
    const add = "\n" + pad + JSON.stringify(path[d]) + ": " + JSON.stringify(v) + (n.kids.length ? "," : "\n");
    return text.slice(0, n.start + 1) + add + text.slice(n.start + 1);
}

function rows(text, qml) {
    const tree = parse(text), out = [], seen = {};
    function walk(n, path) {
        const nested = n.kids && (n.obj || n.kids.some(c => c.kids));
        if (nested) n.kids.forEach(c => walk(c, path.concat(c.key)));
        else {
            const r = { path: path, id: path.join("."), value: n.value, note: n.note || "", inFile: true };
            seen[r.id] = r; out.push(r);
        }
    }
    walk(tree, []);
    qml.forEach(q => {
        let paths = [q.path];
        const star = q.path.indexOf("*");
        if (star >= 0) {
            const list = (tree.value[q.path[0]] || {}).items || [];
            paths = list.map((x, j) => q.path.map(p => p === "*" ? j : p));
        }
        paths.forEach(p => {
            const id = p.join(".");
            if (seen[id]) { seen[id].def = q.def; return; }
            const r = { path: p, id: id, value: q.def, def: q.def, note: "", inFile: false };
            seen[id] = r; out.push(r);
        });
    });
    return out;
}

function choices(note, cur) {
    if (typeof cur !== "string") return [];
    let list = (note.match(/"[\w-]+"/g) || []).map(x => x.slice(1, -1));
    if (list.indexOf(cur) < 0) {
        const m = /[\w-]+(?: \/ [\w-]+)+/.exec(note);
        list = m ? m[0].split(" / ") : [];
    }
    return list.length > 1 && list.indexOf(cur) >= 0 ? list : [];
}
