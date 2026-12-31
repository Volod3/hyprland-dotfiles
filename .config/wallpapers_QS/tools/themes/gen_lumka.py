#!/usr/bin/env python3
"""Люмка — світлячок-ліхтарниця, пет Voltix. Малюнок повністю наш: контури описані тут числами.
    gen_lumka.py [тека]   →  частини тіла (*.svg), rig.json (де яка лежить і довкола чого крутиться), face.png для панелі
Полотно 400×500, ноги стоять на y=488, дивиться трохи вправо. Рух додає bg_pet/Puppet.qml."""
import json, os, re, subprocess, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/.config/wallpapers_QS/bg_pet/lumka")
INK = "#14202e"
DEFS = """
<linearGradient id="hair" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#17505c"/><stop offset=".55" stop-color="#1f7d80"/><stop offset="1" stop-color="#5fd3b4"/></linearGradient>
<linearGradient id="hairB" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0f3844"/><stop offset=".6" stop-color="#155a63"/><stop offset="1" stop-color="#3aa594"/></linearGradient>
<linearGradient id="skin" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffe3cd"/><stop offset="1" stop-color="#f8cdb0"/></linearGradient>
<linearGradient id="coat" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3b4676"/><stop offset="1" stop-color="#262d52"/></linearGradient>
<linearGradient id="coatD" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2c3560"/><stop offset="1" stop-color="#1d2342"/></linearGradient>
<linearGradient id="scarf" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffc857"/><stop offset="1" stop-color="#e8913a"/></linearGradient>
<linearGradient id="boot" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#a8623c"/><stop offset="1" stop-color="#6f3b28"/></linearGradient>
<radialGradient id="bulb" cx=".45" cy=".42" r=".62"><stop offset="0" stop-color="#fffbe0"/><stop offset=".35" stop-color="#ffe58a"/><stop offset=".75" stop-color="#ffb52e"/><stop offset="1" stop-color="#d97a16"/></radialGradient>
<radialGradient id="halo"><stop offset="0" stop-color="#ffdf80" stop-opacity=".75"/><stop offset=".35" stop-color="#ffc04a" stop-opacity=".32"/><stop offset=".7" stop-color="#ffab30" stop-opacity=".08"/><stop offset="1" stop-color="#ffab30" stop-opacity="0"/></radialGradient>
<linearGradient id="iris" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7a3a0c"/><stop offset=".45" stop-color="#e08a1c"/><stop offset="1" stop-color="#ffe27a"/></linearGradient>
<linearGradient id="wing" x1="0" y1="1" x2="1" y2="0"><stop offset="0" stop-color="#bffbe6" stop-opacity=".78"/><stop offset=".6" stop-color="#8fe9e6" stop-opacity=".5"/><stop offset="1" stop-color="#b9c8ff" stop-opacity=".42"/></linearGradient>
"""
L = f'stroke="{INK}" stroke-width="5" stroke-linejoin="round" stroke-linecap="round"'
T = f'stroke="{INK}" stroke-width="3.4" stroke-linejoin="round" stroke-linecap="round"'


def eye(x, look=2):
    return f"""<ellipse cx="{x}" cy="186" rx="18.5" ry="24" fill="#fff"/>
<ellipse cx="{x+look}" cy="188" rx="15.5" ry="21.5" fill="url(#iris)"/><ellipse cx="{x+look}" cy="187" rx="7.5" ry="12" fill="#3a1a08"/>
<circle cx="{x+look-6}" cy="177" r="6" fill="#fff"/><circle cx="{x+look+6}" cy="199" r="3.2" fill="#fff" opacity=".9"/>"""


def lash(x, s):
    return (f'<path d="M{x-21*s} 182 C{x-17*s} 163 {x-4*s} 158 {x+8*s} 160 C{x+17*s} 162 {x+21*s} 170 {x+22*s} 177 C{x+13*s} 168 {x-8*s} 164 {x-21*s} 182Z" fill="{INK}"/>'
            f'<path d="M{x-19*s} 176 L{x-28*s} 171" stroke="{INK}" stroke-width="4" stroke-linecap="round"/>')


def leg(x):
    return f"""<path d="M{x-15} 372 L{x-14} 440 L{x+15} 440 L{x+15} 372Z" fill="#fff1dc" {L}/>
<path d="M{x-13} 392H{x+13}V403H{x-13}ZM{x-13} 414H{x+13}V425H{x-13}Z" fill="#2fa39a"/>
<path d="M{x-20} 432 C{x-21} 448 {x-22} 466 {x-23} 476 C{x-23} 486 {x-18} 488 {x-10} 488 H{x+27} C{x+36} 488 {x+37} 476 {x+31} 468 C{x+26} 461 {x+19} 459 {x+19} 450 V432Z" fill="url(#boot)" {L}/>
<path d="M{x-23} 477 H{x+34}" fill="none" {T}/><path d="M{x-22} 430 H{x+21} V443 H{x-22}Z" fill="#c98556" {L}/>
<path d="M{x-6} 455 L{x+8} 452 M{x-5} 465 L{x+13} 461" stroke="#ffd58a" stroke-width="3.4" stroke-linecap="round"/>"""


def arm(x, s, coat):
    return f"""<circle cx="{x+15*s}" cy="374" r="12" fill="url(#skin)" {L}/><path d="M{x+18*s} 364 q{5*s} -6 {8*s} 0" fill="url(#skin)" {T}/>
<path d="M{x-12*s} 292 C{x-14*s} 314 {x-9*s} 342 {x-3*s} 362 C{x+8*s} 371 {x+25*s} 370 {x+33*s} 359 C{x+31*s} 334 {x+24*s} 306 {x+13*s} 288 C{x+4*s} 280 {x-9*s} 281 {x-12*s} 292Z" fill="url(#{coat})" {L}/>
<path d="M{x-5*s} 349 C{x+7*s} 358 {x+22*s} 357 {x+32*s} 347" stroke="#ffc857" stroke-width="4" fill="none" stroke-linecap="round"/>"""


def wing(flip, up):
    a = ('M200 300 C150 262 78 214 34 206 C8 202 2 226 14 250 C34 290 118 324 196 318Z' if up else
         'M198 314 C150 322 92 336 60 362 C42 378 54 398 78 398 C122 396 172 360 202 326Z')
    v = ('M192 305 C140 282 80 244 36 226 M176 303 C130 292 74 270 34 252 M120 268 L104 292 M82 244 L66 270' if up else
         'M190 320 C150 336 104 356 74 380 M150 336 L148 364 M116 352 L112 378')
    g = f'<path d="{a}" fill="url(#wing)" stroke="#e8fff8" stroke-width="3.4" stroke-linejoin="round"/><path d="{v}" stroke="#e8fff8" stroke-width="2.2" opacity=".75" fill="none" stroke-linecap="round"/>'
    return f'<g transform="translate(400 0) scale(-1 1)">{g}</g>' if flip else g


# ім'я: (кістка, малюнок, рамка x y w h)
HEAD = ("M116 168 C114 112 150 82 202 82 C256 82 290 114 289 168 C288 206 272 236 244 252 C224 263 184 264 162 253 C134 238 118 208 116 168Z")
PARTS = {
    "halo": ("tail", '<circle cx="132" cy="376" r="120" fill="url(#halo)"/>', (12, 256, 240, 240)),
    "wing-ul": ("wingL", wing(0, 1), (0, 194, 210, 134)),
    "wing-ll": ("wingL2", wing(0, 0), (44, 306, 166, 100)),
    "wing-ur": ("wingR", wing(1, 1), (190, 194, 210, 134)),
    "wing-lr": ("wingR2", wing(1, 0), (190, 306, 166, 100)),
    "tail": ("tail", f"""<path d="M186 340 C164 332 148 336 136 346" stroke="{INK}" stroke-width="13" fill="none" stroke-linecap="round"/><path d="M186 340 C164 332 148 336 136 346" stroke="#3b4676" stroke-width="5" fill="none" stroke-linecap="round"/>
<path d="M142 340 C120 338 100 354 98 378 C97 402 114 418 134 416 C156 414 168 396 166 374 C164 356 156 342 142 340Z" fill="url(#bulb)" {L}/>
<path d="M101 370 C120 378 146 376 165 366 M100 390 C120 398 146 396 164 386" stroke="#c96f12" stroke-width="3.4" fill="none" stroke-linecap="round" opacity=".8"/>
<path d="M150 337 C139 334 126 340 120 349 C133 356 151 354 161 350 C160 344 156 339 150 337Z" fill="#2c3560" {L}/><path d="M112 366 C114 360 118 356 122 355" stroke="#fff" stroke-width="4" fill="none" stroke-linecap="round"/>""", (90, 326, 108, 98)),
    "hair-back": ("head", f"""<path d="M200 62 C132 60 90 106 92 172 C93 214 84 244 70 262 C88 264 100 260 108 254 C104 268 98 276 90 284 C116 286 136 276 146 264 C176 276 228 276 256 262 C264 276 284 286 312 282 C302 274 298 264 296 252 C304 258 318 262 334 258 C318 240 312 212 312 172 C312 104 268 62 200 62Z" fill="url(#hairB)" {L}/>""", (62, 54, 280, 238)),
    "leg-b": ("legB", leg(178), (146, 364, 76, 132)),
    "leg-f": ("legF", leg(222), (190, 364, 76, 132)),
    "arm-b": ("armB", arm(246, 1, "coatD"), (228, 276, 62, 116)),
    "coat": ("body", f"""<path d="M172 268 C156 284 148 318 142 352 C139 368 135 382 131 391 C152 402 174 398 186 392 L200 397 L214 392 C230 399 250 401 270 391 C264 380 262 366 258 350 C253 318 246 284 230 268Z" fill="url(#coat)" {L}/>
<path d="M200 282 V396" fill="none" {T}/><path d="M141 372 C160 382 176 380 188 375 M212 375 C226 381 246 382 262 372" stroke="#ffc857" stroke-width="4" fill="none" stroke-linecap="round"/>
<path d="M152 338 C160 341 168 341 176 339 M225 339 C234 341 242 341 249 338" fill="none" {T}/>
<circle cx="211" cy="312" r="5.4" fill="#ffd97a" {T}/><circle cx="212" cy="336" r="5.4" fill="#ffd97a" {T}/><circle cx="213" cy="360" r="5.4" fill="#ffd97a" {T}/>""", (124, 260, 154, 146)),
    "arm-f": ("armF", arm(156, -1, "coat"), (112, 276, 62, 116)),
    "scarf-tail": ("scarf", f"""<path d="M172 284 C150 290 128 292 104 284 C98 296 102 308 108 316 C132 322 158 318 180 304Z" fill="url(#scarf)" {L}/><path d="M108 316 L98 320 M104 306 L93 309 M103 296 L92 296" stroke="#ffc857" stroke-width="5" stroke-linecap="round"/><path d="M124 291 L126 319" stroke="#c9682a" stroke-width="4"/><path d="M138 291 L141 317" stroke="#c9682a" stroke-width="4"/>""", (86, 276, 102, 50)),
    "scarf": ("body", f"""<path d="M154 262 C152 282 160 298 200 300 C240 298 250 282 246 262 C226 274 176 274 154 262Z" fill="url(#scarf)" {L}/><path d="M168 285 C184 293 218 293 234 284" stroke="#c9682a" stroke-width="3.4" fill="none" stroke-linecap="round"/><path d="M164 278 C154 284 154 298 166 304 C178 306 186 296 183 286Z" fill="#ffc857" {L}/>""", (146, 254, 110, 58)),
    "head": ("head", f"""<path d="{HEAD}" fill="url(#skin)" {L}/><ellipse cx="146" cy="216" rx="16" ry="9" fill="#ff9d86" opacity=".6"/><ellipse cx="258" cy="216" rx="16" ry="9" fill="#ff9d86" opacity=".6"/>
<g fill="#ffcf5e"><circle cx="138" cy="211" r="2.6"/><circle cx="147" cy="217" r="2.6"/><circle cx="156" cy="211" r="2.6"/><circle cx="249" cy="211" r="2.6"/><circle cx="258" cy="217" r="2.6"/><circle cx="267" cy="211" r="2.6"/></g><path d="M205 211 q4 3 7 0" fill="none" {T}/>""", (108, 76, 190, 194)),
    "eyes-open": ("face", eye(168) + eye(240) + lash(168, 1) + lash(240, -1), (134, 150, 142, 66)),
    "eyes-wide": ("face", "".join(f'<ellipse cx="{x}" cy="186" rx="22" ry="28" fill="#fff" {L}/><circle cx="{x+1}" cy="187" r="9.5" fill="#e08a1c"/><circle cx="{x+1}" cy="187" r="5" fill="#3a1a08"/><circle cx="{x-3}" cy="182" r="3.2" fill="#fff"/>' for x in (168, 240)), (134, 150, 142, 72)),
    "eyes-shut": ("face", f'<path d="M149 190 C157 200 178 200 187 189 M221 189 C230 200 251 200 259 190" stroke="{INK}" stroke-width="5.4" fill="none" stroke-linecap="round"/><path d="M151 193 l-7 5 M257 193 l7 5" fill="none" {T}/>', (134, 150, 142, 66)),
    "eyes-joy": ("face", f'<path d="M149 195 C156 173 179 173 187 194 M221 194 C229 173 252 173 259 195" stroke="{INK}" stroke-width="6" fill="none" stroke-linecap="round"/>', (134, 150, 142, 66)),
    "eyes-dizzy": ("face", f'<path d="M154 174 L182 200 M182 174 L154 200 M226 174 L254 200 M254 174 L226 200" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>', (134, 150, 142, 66)),
    "brows": ("face", f'<path d="M152 150 C160 144 172 143 180 146 M228 146 C236 143 248 144 256 150" stroke="#123f4a" stroke-width="5" fill="none" stroke-linecap="round"/>', (146, 138, 118, 18)),
    "mouth-smile": ("face", f'<path d="M190 229 C196 237 212 238 219 228" stroke="{INK}" stroke-width="4.6" fill="none" stroke-linecap="round"/>', (180, 220, 50, 32)),
    "mouth-open": ("face", f'<path d="M187 225 C196 229 212 229 221 224 C221 243 212 249 204 249 C195 249 187 242 187 225Z" fill="#9c2f3d" {T}/><path d="M194 243 C199 236 210 236 215 242 C209 249 199 249 194 243Z" fill="#ff8f93"/><path d="M193 228 l4 7 l4 -6Z" fill="#fff"/>', (180, 218, 50, 34)),
    "mouth-oh": ("face", f'<ellipse cx="205" cy="234" rx="8" ry="10" fill="#9c2f3d" {T}/>', (180, 220, 50, 32)),
    "mouth-wave": ("face", f'<path d="M187 234 q6 -8 11 0 t11 0 t11 -1" stroke="{INK}" stroke-width="4.6" fill="none" stroke-linecap="round"/>', (180, 220, 50, 32)),
    "bangs": ("head", f"""<path d="M200 66 C144 62 102 98 100 158 C99 184 104 204 112 220 C117 206 121 192 124 178 C128 186 132 192 138 196 C139 176 146 156 158 142 C158 152 160 160 165 166 C175 152 186 142 196 136 C194 146 195 154 199 160 C214 154 232 144 243 130 C246 142 252 154 261 164 C264 158 265 152 265 146 C274 162 278 180 279 198 C284 194 287 188 289 180 C290 194 292 208 296 220 C303 204 306 182 304 158 C300 98 256 66 200 66Z" fill="url(#hair)" {L}/>
<path d="M136 122 C150 100 172 88 196 86 M214 86 C226 88 238 92 247 98" stroke="#9cf0d6" stroke-width="7" fill="none" stroke-linecap="round" opacity=".6"/><path d="M158 142 C164 128 172 118 182 110 M243 130 C240 120 235 112 228 106" stroke="#0f3f4b" stroke-width="3" fill="none" stroke-linecap="round" opacity=".7"/>""", (92, 58, 220, 170)),
    "clip": ("head", f'<path d="M262 118 l6 10 l12 1 l-8 9 l3 12 l-12 -5 l-10 6 l1 -12 l-9 -8 l12 -3Z" fill="#ffd25e" {T}/>', (238, 110, 48, 46)),
    "antenna-l": ("antL", f'<path d="M168 76 C160 46 140 26 112 24" stroke="{INK}" stroke-width="8" fill="none" stroke-linecap="round"/><path d="M168 76 C160 46 140 26 112 24" stroke="#2a8a8a" stroke-width="3" fill="none" stroke-linecap="round"/><circle cx="108" cy="25" r="13" fill="url(#bulb)" {L}/><circle cx="104" cy="21" r="3.6" fill="#fff"/>', (88, 4, 92, 82)),
    "antenna-r": ("antR", f'<path d="M234 74 C242 44 264 24 292 26" stroke="{INK}" stroke-width="8" fill="none" stroke-linecap="round"/><path d="M234 74 C242 44 264 24 292 26" stroke="#2a8a8a" stroke-width="3" fill="none" stroke-linecap="round"/><circle cx="297" cy="28" r="13" fill="url(#bulb)" {L}/><circle cx="293" cy="24" r="3.6" fill="#fff"/>', (224, 6, 92, 80)),
}
# кістка: (батько, точка обертання)
BONES = {"body": (None, (200, 372)), "head": ("body", (200, 262)), "face": ("head", (204, 200)), "antL": ("head", (168, 78)), "antR": ("head", (234, 76)),
         "legB": (None, (180, 376)), "legF": (None, (222, 376)), "armB": ("body", (246, 294)), "armF": ("body", (156, 294)), "tail": ("body", (184, 340)),
         "scarf": ("body", (172, 294)), "wingL": ("body", (194, 306)), "wingL2": ("body", (194, 320)), "wingR": ("body", (206, 306)), "wingR2": ("body", (206, 320))}
ORDER = ["wing-ll", "wing-lr", "wing-ul", "wing-ur", "halo", "tail", "hair-back", "leg-b", "leg-f", "arm-b", "scarf-tail", "coat", "scarf", "head",
         "mouth-smile", "mouth-open", "mouth-oh", "mouth-wave", "eyes-open", "eyes-wide", "eyes-shut", "eyes-joy", "eyes-dizzy", "bangs", "brows", "antenna-l", "antenna-r", "clip", "arm-f"]


def svg(body, box):
    used = set(re.findall(r"url\(#(\w+)\)", body))
    defs = "".join(d for d in DEFS.strip().splitlines() if re.search(r'id="(\w+)"', d)[1] in used)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{" ".join(map(str, box))}" width="{box[2]}" height="{box[3]}"><defs>{defs}</defs>{body}</svg>\n'


def main():
    os.makedirs(OUT, exist_ok=True)
    for n, (_, body, box) in PARTS.items():
        open(f"{OUT}/{n}.svg", "w").write(svg(body, box))
    rig = {"name": "Люмка", "size": [400, 500], "ground": 488, "bones": {k: {"in": p, "at": at} for k, (p, at) in BONES.items()},
           "parts": [{"id": n, "bone": PARTS[n][0], "box": PARTS[n][2]} for n in ORDER]}
    json.dump(rig, open(OUT + "/rig.json", "w"), ensure_ascii=False, indent=1)
    hide = {"mouth-open", "mouth-oh", "mouth-wave", "eyes-wide", "eyes-shut", "eyes-joy", "eyes-dizzy"}
    whole = "".join(f'<g>{PARTS[n][1]}</g>' for n in ORDER if n not in hide)
    face = "".join(f'<g>{PARTS[n][1]}</g>' for n in ORDER if n not in hide | {"halo"})
    for name, body, box, w in (("whole", whole, (0, 0, 400, 500), 800), ("face", f'<rect x="60" y="20" width="280" height="280" fill="#232a4d"/><circle cx="200" cy="170" r="190" fill="url(#halo)"/>' + face, (60, 20, 280, 280), 512)):
        subprocess.run(["rsvg-convert", "-w", str(w), "-o", f"{OUT}/{name}.png"], input=svg(body, box).encode(), check=True)
    os.replace(OUT + "/face.png", os.path.join(OUT, "..", "face.png"))


main()
