"""Build the README images in docs/images/ from sounds/catalog.json.

Usage: python tools/build_images.py

Writes banner.svg (hero), cast.svg (one card per character) and terminal.svg
(what /chatter prints). Every quote comes from the catalog, so the images stay
true to the clips. Run it after changing profiles.yaml and generate.py.
"""

from __future__ import annotations

import json
from html import escape
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "images"

SANS = "'Segoe UI', -apple-system, BlinkMacSystemFont, Helvetica, Arial, sans-serif"
MONO = "'Cascadia Mono', 'SF Mono', Menlo, Consolas, 'DejaVu Sans Mono', monospace"
FARSI = "Vazirmatn, Tahoma, 'Segoe UI', sans-serif"

BG, CARD, INK, MUTED, LINE = "#17171a", "#222226", "#ececef", "#9a9aa2", "#34343a"
DONE, DONE_SOFT, PERM, PERM_SOFT = "#5cc497", "#1f3a2e", "#f08a5d", "#42281c"
ACCENT = "#8d9bff"

# Card colour and the two lines shown for each character (index into its five lines).
CAST = {
    "default": ("#8d9bff", 0, 0),
    "drama-llama": ("#c084fc", 1, 0),
    "captain-sarcasm": ("#94a3b8", 0, 0),
    "khaleh-jan": ("#f472b6", 3, 2),
    "goal-machine": ("#22c55e", 0, 1),
    "captain-saltbeard": ("#f59e0b", 4, 2),
    "master-oom": ("#2dd4bf", 1, 2),
    "dr-actually": ("#38bdf8", 4, 0),
    "unit-b33p": ("#facc15", 0, 1),
}


def text_width(s: str, size: float) -> float:
    """Rough width of sans-serif text, good enough to size a bubble."""
    narrow = sum(1 for c in s if c in "il.,:;'!|ftjrI ")
    wide = sum(1 for c in s if c in "mwMWOGQ")
    return size * (0.56 * len(s) - 0.24 * narrow + 0.3 * wide)


def wrap(s: str, size: float, width: float) -> list[str]:
    lines, cur = [], ""
    for word in s.split():
        trial = f"{cur} {word}".strip()
        if cur and text_width(trial, size) > width:
            lines.append(cur)
            cur = word
        else:
            cur = trial
    return lines + [cur] if cur else lines


def lines_of(profile: dict, state: str, lang: str) -> list[str]:
    return [c["text"] for c in profile["clips"] if c["state"] == state and c["lang"] == lang]


def initials(name: str) -> str:
    parts = [p for p in name.replace(".", " ").replace("-", " ").split() if p]
    return (parts[0][0] + (parts[1][0] if len(parts) > 1 else "")).upper()


def bubble(x: float, y: float, text: str, state: str, size: float = 15, rtl: bool = False,
           tail: str = "left") -> str:
    fill, soft = (DONE, DONE_SOFT) if state == "done" else (PERM, PERM_SOFT)
    w = text_width(text, size) + 2 * 14 + (8 if rtl else 0)
    h = size + 20
    tx = x + 14 if not rtl else x + w - 14
    anchor = "start"  # in an rtl run, "start" is the right edge
    fam = FARSI if rtl else SANS
    direction = ' direction="rtl"' if rtl else ""
    tail_x = x + 18 if tail == "left" else x + w - 18
    return (
        f'<g><rect x="{x:.0f}" y="{y:.0f}" width="{w:.0f}" height="{h:.0f}" rx="{h/2:.0f}" '
        f'fill="{soft}" stroke="{fill}" stroke-width="1.5"/>'
        f'<path d="M{tail_x-6:.0f} {y+h-1:.0f} L{tail_x:.0f} {y+h+9:.0f} L{tail_x+6:.0f} {y+h-1:.0f} Z" '
        f'fill="{soft}" stroke="{fill}" stroke-width="1.5" stroke-linejoin="round"/>'
        f'<rect x="{tail_x-7:.0f}" y="{y+h-3:.0f}" width="14" height="2.5" fill="{soft}"/>'
        f'<text x="{tx:.0f}" y="{y+h/2+size*0.35:.0f}" font-family="{fam}" font-size="{size}" '
        f'fill="{INK}" text-anchor="{anchor}"{direction}>{escape(text)}</text></g>'
    ), w


def speaker_icon(x: float, y: float, color: str, scale: float = 1.0) -> str:
    s = scale
    return (
        f'<g transform="translate({x},{y}) scale({s})" fill="none" stroke="{color}" '
        f'stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">'
        f'<path d="M3 9v6h4l5 4V5L7 9H3z" fill="{color}"/>'
        f'<path d="M16 8.5a5 5 0 0 1 0 7"/><path d="M19 5.5a9 9 0 0 1 0 13"/></g>'
    )


def banner(catalog: dict) -> str:
    p = catalog["profiles"]
    W, H = 1280, 470
    picks = [  # (profile, state, lang, line index, column, row); columns: 0 left, 1 centre, 2 right
        ("master-oom", "done", "en", 1, 0, 0),
        ("dr-actually", "done", "en", 4, 2, 0),
        ("captain-saltbeard", "done", "en", 0, 0, 1),
        ("goal-machine", "done", "en", 0, 1, 1),
        ("unit-b33p", "permission", "en", 1, 2, 1),
        ("khaleh-jan", "permission", "en", 2, 0, 2),
        ("captain-sarcasm", "permission", "en", 0, 1, 2),
        ("khaleh-jan", "done", "fa", 0, 2, 2),
    ]
    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" '
        f'role="img" aria-label="Agent Chatter: voiced characters for Claude Code">',
        '<defs><radialGradient id="glow" cx="50%" cy="0%" r="75%">'
        f'<stop offset="0" stop-color="{ACCENT}" stop-opacity="0.22"/>'
        f'<stop offset="1" stop-color="{BG}" stop-opacity="0"/></radialGradient></defs>',
        f'<rect width="{W}" height="{H}" rx="18" fill="{BG}"/>',
        f'<rect width="{W}" height="{H}" rx="18" fill="url(#glow)"/>',
        speaker_icon(W / 2 - 238, 38, ACCENT, 2.0),
        f'<text x="{W/2+22}" y="80" font-family="{SANS}" font-size="52" font-weight="700" '
        f'fill="{INK}" text-anchor="middle">Agent Chatter</text>',
        f'<text x="{W/2}" y="120" font-family="{SANS}" font-size="21" fill="{MUTED}" '
        f'text-anchor="middle">Your coding agent finally says something.</text>',
    ]
    for pid, state, lang, i, col, row in picks:
        line = lines_of(p[pid], state, lang)[i]
        size, rtl = 17, lang == "fa"
        y = 158 + row * 84 + (22 if col == 1 else 0)
        tail = "right" if col == 2 else "left"
        _, w = bubble(0, y, line, state, size, rtl=rtl, tail=tail)
        x = {0: 70, 1: W / 2 - w / 2, 2: W - 70 - w}[col]
        b, _ = bubble(x, y, line, state, size, rtl=rtl, tail=tail)
        lx, anchor = (x + w - 14, "end") if tail == "right" else (x + 14, "start")
        out.append(b)
        out.append(f'<text x="{lx:.0f}" y="{y+size+20+26:.0f}" font-family="{SANS}" font-size="13" '
                   f'fill="{MUTED}" text-anchor="{anchor}">{escape(p[pid]["name"])}</text>')
    # legend
    lx, ly = W / 2 - 205, 444
    out.append(f'<circle cx="{lx}" cy="{ly-5}" r="6" fill="{DONE}"/>')
    out.append(f'<text x="{lx+14}" y="{ly}" font-family="{SANS}" font-size="15" fill="{INK}">Claude finished</text>')
    out.append(f'<circle cx="{lx+190}" cy="{ly-5}" r="6" fill="{PERM}"/>')
    out.append(f'<text x="{lx+204}" y="{ly}" font-family="{SANS}" font-size="15" fill="{INK}">'
               'Claude needs your approval</text>')
    out.append("</svg>")
    return "\n".join(out)


def cast(catalog: dict) -> str:
    p = catalog["profiles"]
    cols, cw, ch, gap, pad = 3, 404, 248, 16, 18
    order = [i for i in CAST if i in p] + [i for i in p if i not in CAST]
    rows = (len(order) + cols - 1) // cols
    W = cols * cw + (cols - 1) * gap + 2 * pad
    H = rows * ch + (rows - 1) * gap + 2 * pad
    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" '
        f'role="img" aria-label="The Agent Chatter cast: nine characters and what they say">',
        f'<rect width="{W}" height="{H}" rx="18" fill="{BG}"/>',
    ]
    for n, pid in enumerate(order):
        color, di, pi = CAST.get(pid, (ACCENT, 0, 0))  # a new character gets the accent colour
        prof = p[pid]
        x = pad + (n % cols) * (cw + gap)
        y = pad + (n // cols) * (ch + gap)
        out.append(f'<rect x="{x}" y="{y}" width="{cw}" height="{ch}" rx="14" fill="{CARD}" '
                   f'stroke="{LINE}"/>')
        out.append(f'<rect x="{x}" y="{y}" width="{cw}" height="5" rx="2.5" fill="{color}"/>')
        out.append(f'<circle cx="{x+40}" cy="{y+46}" r="24" fill="{color}" fill-opacity="0.18" '
                   f'stroke="{color}" stroke-width="2"/>')
        out.append(f'<text x="{x+40}" y="{y+53}" font-family="{SANS}" font-size="18" font-weight="700" '
                   f'fill="{color}" text-anchor="middle">{escape(initials(prof["name"]))}</text>')
        out.append(f'<text x="{x+76}" y="{y+42}" font-family="{SANS}" font-size="19" font-weight="700" '
                   f'fill="{INK}">{escape(prof["name"])}</text>')
        out.append(f'<text x="{x+76}" y="{y+63}" font-family="{MONO}" font-size="13" '
                   f'fill="{MUTED}">{escape(pid)}</text>')
        for k, line in enumerate(wrap(prof["tagline"], 14, cw - 36)[:2]):
            out.append(f'<text x="{x+18}" y="{y+98+k*19}" font-family="{SANS}" font-size="14" '
                       f'fill="{MUTED}">{escape(line)}</text>')
        for k, (state, idx) in enumerate((("done", di), ("permission", pi))):
            line = lines_of(prof, state, "en")[idx]
            size = 14 if text_width(line, 14) < cw - 70 else 12.5
            b, _ = bubble(x + 18, y + 136 + k * 48, line, state, size)
            out.append(b)
    out.append("</svg>")
    return "\n".join(out)


def terminal(catalog: dict) -> str:
    p = catalog["profiles"]
    ids = sorted(p)
    pool = ["khaleh-jan", "goal-machine", "master-oom"]
    width = max(len(i) for i in ids)
    rows: list[tuple[str, str]] = [
        ("prompt", "/chatter random khaleh-jan goal-machine master-oom"),
        ("out", f"Agent Chatter: random from {', '.join(pool)} (en)"),
        ("blank", ""),
        ("prompt", "/chatter"),
        ("out", f"Active: random from {', '.join(pool)} (en)"),
        ("blank", ""),
    ]
    for i in ids:
        mark = "*" if i in pool else " "
        rows.append(("star" if i in pool else "out",
                     f"{mark} {i.ljust(width)}  {p[i]['name']}: {p[i]['tagline']}"))
    rows += [("blank", ""), ("prompt", "/chatter preview"),
             ("out", f"Previewing random from {', '.join(pool)} (en): done, then permission")]

    lh, top, left, size = 22, 64, 24, 14
    W = 940
    H = top + len(rows) * lh + 28
    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" '
        f'role="img" aria-label="The /chatter command switching to random mode and listing the cast">',
        f'<rect width="{W}" height="{H}" rx="12" fill="#0f0f12" stroke="{LINE}"/>',
        f'<rect width="{W}" height="40" rx="12" fill="{CARD}"/>',
        f'<rect y="28" width="{W}" height="12" fill="{CARD}"/>',
        '<circle cx="24" cy="20" r="6.5" fill="#ff5f57"/><circle cx="46" cy="20" r="6.5" fill="#febc2e"/>'
        '<circle cx="68" cy="20" r="6.5" fill="#28c840"/>',
        f'<text x="{W/2}" y="25" font-family="{SANS}" font-size="13" fill="{MUTED}" '
        f'text-anchor="middle">claude</text>',
    ]
    for n, (kind, s) in enumerate(rows):
        y = top + n * lh
        if kind == "prompt":
            out.append(f'<text x="{left}" y="{y}" font-family="{MONO}" font-size="{size}" xml:space="preserve">'
                       f'<tspan fill="{ACCENT}">&gt; </tspan><tspan fill="{INK}">{escape(s)}</tspan></text>')
        elif kind == "star":
            out.append(f'<text x="{left}" y="{y}" font-family="{MONO}" font-size="{size}" '
                       f'fill="{DONE}" xml:space="preserve">{escape(s)}</text>')
        elif kind == "out":
            out.append(f'<text x="{left}" y="{y}" font-family="{MONO}" font-size="{size}" '
                       f'fill="{MUTED}" xml:space="preserve">{escape(s)}</text>')
    out.append(speaker_icon(W - 64, H - 50, DONE, 1.4))
    out.append("</svg>")
    return "\n".join(out)


def main() -> None:
    catalog = json.loads((ROOT / "sounds" / "catalog.json").read_text(encoding="utf-8"))
    OUT.mkdir(parents=True, exist_ok=True)
    for name, build in (("banner.svg", banner), ("cast.svg", cast), ("terminal.svg", terminal)):
        (OUT / name).write_text(build(catalog) + "\n", encoding="utf-8", newline="\n")
        print(f"docs/images/{name}")


if __name__ == "__main__":
    main()
