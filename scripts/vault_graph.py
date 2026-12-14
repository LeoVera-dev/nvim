#!/usr/bin/env python3
"""Render a simple Obsidian-style link graph of a Markdown vault to a PNG.

Usage: vault_graph.py [start-path] [output.png]

The vault root is found by walking up from the start path looking for
`index.md` or a `.obsidian` directory. Links are parsed from standard
Markdown links `[text](path.md)` and wikilinks `[[note]]`.
"""

from __future__ import annotations

import math
import os
import re
import subprocess
import sys
from pathlib import Path

try:
    from PIL import Image, ImageDraw, ImageFont
except ImportError:
    print("error: Pillow is required (e.g. python3-pillow)", file=sys.stderr)
    raise SystemExit(1)

MD_LINK = re.compile(r"\[[^\]]*\]\(([^)]+)\)")
WIKI_LINK = re.compile(r"\[\[([^\]]+)\]\]")
H1 = re.compile(r"^#\s+(.+?)\s*$", re.MULTILINE)
FENCE = re.compile(r"```.*?```", re.DOTALL)
INLINE_CODE = re.compile(r"`[^`\n]*`")
EXTERNAL = re.compile(r"^(?:[a-z]+://|mailto:|#)", re.IGNORECASE)

BG = (20, 20, 21)        # #141415
FG = (205, 205, 205)     # #cdcdcd
MUTED = (96, 96, 121)    # #606079
EDGE = (37, 37, 48)      # #252530
PALETTE = [
    (110, 148, 178),     # #6e94b2 blue
    (174, 174, 209),     # #aeaed1 cyan
    (187, 157, 189),     # #bb9dbd magenta
    (180, 212, 207),     # #b4d4cf aqua
    (127, 165, 99),      # #7fa563 green
    (243, 190, 124),     # #f3be7c yellow
    (232, 181, 137),     # #e8b589 amber
    (196, 130, 130),     # #c48282 peach
    (195, 195, 213),     # #c3c3d5 lilac
    (144, 160, 181),     # #90a0b5 lavender
]


def find_root(start: str | None) -> Path:
    path = Path(start or os.getcwd()).expanduser().resolve()
    if path.is_file():
        path = path.parent
    candidates = [path, *path.parents]
    cwd = Path.cwd().resolve()
    candidates += [cwd, *cwd.parents]
    for directory in candidates:
        if (directory / "index.md").exists() or (directory / ".obsidian").exists():
            return directory
    return path


def title_for(path: Path, text: str) -> str:
    match = H1.search(text)
    if match:
        return match.group(1).strip()
    return path.stem.replace("-", " ").replace("_", " ").title()


def load_notes(root: Path):
    notes = {}
    for path in sorted(root.rglob("*.md")):
        rel = path.relative_to(root)
        if any(part.startswith(".") for part in rel.parts):
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            text = path.read_text(encoding="utf-8", errors="replace")
        resolved = path.resolve()
        notes[resolved] = {
            "rel": rel,
            "text": text,
            "title": title_for(path, text),
        }
    return notes


def resolve_target(target: str, src: Path, notes, by_stem):
    cleaned = target.strip().strip("<>").split("#", 1)[0].strip()
    if not cleaned or EXTERNAL.match(cleaned):
        return None
    cleaned = cleaned.replace("\\", "/")

    candidate = (src.parent / cleaned).resolve()
    if candidate in notes:
        return candidate
    if candidate.suffix.lower() != ".md":
        alt = candidate.with_suffix(".md")
        if alt in notes:
            return alt

    matches = by_stem.get(Path(cleaned).stem)
    if matches:
        if len(matches) == 1:
            return matches[0]
        for match in matches:
            if match.parent == src.parent:
                return match
        return matches[0]
    return None


def build_graph(root: Path):
    notes = load_notes(root)
    by_stem = {}
    for path in notes:
        by_stem.setdefault(path.stem, []).append(path)

    edges = set()
    for src, info in notes.items():
        body = INLINE_CODE.sub("", FENCE.sub("", info["text"]))
        targets = list(MD_LINK.findall(body))
        targets += [wiki.split("|", 1)[0] for wiki in WIKI_LINK.findall(body)]
        for target in targets:
            dst = resolve_target(target, src, notes, by_stem)
            if dst and dst != src:
                edges.add((src, dst))
    return notes, edges


def layout(nodes, edges, width, height):
    count = len(nodes)
    cx, cy = width / 2, height / 2
    pos = {}
    for i, node in enumerate(nodes):
        angle = 2 * math.pi * i / max(count, 1)
        radius = min(width, height) * 0.34
        pos[node] = [cx + radius * math.cos(angle), cy + radius * math.sin(angle)]
    if count <= 1:
        return pos

    k = math.sqrt(width * height / max(count, 1)) * 0.85
    iterations = 320 if count <= 120 else 160
    for iteration in range(iterations):
        disp = {node: [0.0, 0.0] for node in nodes}

        for i, a in enumerate(nodes):
            ax, ay = pos[a]
            for b in nodes[i + 1:]:
                bx, by = pos[b]
                dx, dy = ax - bx, ay - by
                dist2 = dx * dx + dy * dy
                if dist2 < 0.01:
                    dx, dy = 0.1, 0.1
                    dist2 = 0.02
                dist = math.sqrt(dist2)
                force = k * k / dist
                ux, uy = dx / dist, dy / dist
                disp[a][0] += ux * force
                disp[a][1] += uy * force
                disp[b][0] -= ux * force
                disp[b][1] -= uy * force

        for a, b in edges:
            ax, ay = pos[a]
            bx, by = pos[b]
            dx, dy = ax - bx, ay - by
            dist = max(math.hypot(dx, dy), 0.01)
            force = dist * dist / k
            ux, uy = dx / dist, dy / dist
            disp[a][0] -= ux * force
            disp[a][1] -= uy * force
            disp[b][0] += ux * force
            disp[b][1] += uy * force

        for node in nodes:
            disp[node][0] += (cx - pos[node][0]) * 0.03
            disp[node][1] += (cy - pos[node][1]) * 0.03

        temperature = max(0.4, (1 - iteration / iterations) * 18)
        for node in nodes:
            dx, dy = disp[node]
            dist = math.hypot(dx, dy)
            if dist > 0:
                step = min(dist, temperature)
                pos[node][0] = max(90, min(width - 90, pos[node][0] + dx / dist * step))
                pos[node][1] = max(70, min(height - 70, pos[node][1] + dy / dist * step))
    return pos


def load_font(size, bold=False):
    weights = ["Bold", "Regular"] if bold else ["Regular", "Bold"]
    for weight in weights:
        path = Path.home() / ".local/share/fonts/JetBrainsMono" / f"JetBrainsMonoNerdFont-{weight}.ttf"
        if path.exists():
            return ImageFont.truetype(str(path), size)
    try:
        font_path = subprocess.check_output(
            ["fc-match", "-f", "%{file}", "sans"], text=True
        ).strip()
        if font_path:
            return ImageFont.truetype(font_path, size)
    except Exception:
        pass
    return ImageFont.load_default()


# JetBrainsMono has no emoji glyphs, so fall back to a monochrome emoji font.
EMOJI_FONT_CANDIDATES = [
    Path("/usr/share/fonts/google-noto-emoji-fonts/NotoEmoji-Regular.ttf"),
    Path("/usr/share/fonts/gdouros-symbola/Symbola.ttf"),
]

# Characters that take no space of their own.
ZERO_WIDTH = {0x200D, 0x20E3, 0xFE0E, 0xFE0F}


def is_emoji(ch: str) -> bool:
    cp = ord(ch)
    return 0x1F000 <= cp <= 0x1FAFF or 0x2600 <= cp <= 0x27BF or 0x2B00 <= cp <= 0x2BFF


def load_emoji_font(size: int):
    for path in EMOJI_FONT_CANDIDATES:
        if path.exists():
            try:
                return ImageFont.truetype(str(path), size)
            except Exception:
                continue
    return None


def text_runs(text: str, emoji_font):
    if emoji_font is None:
        return [("text", text)]
    runs = []
    for ch in text:
        if ord(ch) in ZERO_WIDTH:
            continue
        kind = "emoji" if is_emoji(ch) else "text"
        if runs and runs[-1][0] == kind:
            runs[-1][1].append(ch)
        else:
            runs.append([kind, [ch]])
    return [(kind, "".join(chars)) for kind, chars in runs]


def font_for(kind, text_font, emoji_font):
    return emoji_font if kind == "emoji" and emoji_font is not None else text_font


def measure_rich(text, text_font, emoji_font):
    width = 0.0
    height = 0
    for kind, run in text_runs(text, emoji_font):
        font = font_for(kind, text_font, emoji_font)
        width += font.getlength(run)
        ascent, descent = font.getmetrics()
        height = max(height, ascent + descent)
    return width, height


def draw_rich(draw, x, top, text, text_font, emoji_font, text_fill, emoji_fill):
    runs = text_runs(text, emoji_font)
    if not runs:
        return
    ascent_max = max(font_for(kind, text_font, emoji_font).getmetrics()[0] for kind, _ in runs)
    baseline = top + ascent_max
    cursor = x
    for kind, run in runs:
        font = font_for(kind, text_font, emoji_font)
        fill = emoji_fill if kind == "emoji" else text_fill
        try:
            draw.text((cursor, baseline), run, font=font, fill=fill, anchor="ls")
        except (TypeError, ValueError):
            draw.text((cursor, top), run, font=font, fill=fill)
        cursor += font.getlength(run)


def main():
    start = sys.argv[1] if len(sys.argv) > 1 else os.getcwd()
    output = Path(sys.argv[2]).expanduser() if len(sys.argv) > 2 else Path("vault-graph.png")
    root = find_root(start)
    notes, edges = build_graph(root)

    if not notes:
        print(f"No Markdown notes found under {root}", file=sys.stderr)
        return 1

    count = len(notes)
    width = int(min(2400, max(1400, 220 * math.sqrt(count))))
    height = int(min(1700, max(900, 170 * math.sqrt(count))))
    nodes = list(notes)
    pos = layout(nodes, edges, width, height)

    adjacency = {node: set() for node in nodes}
    for a, b in edges:
        adjacency[a].add(b)
        adjacency[b].add(a)
    degree = {node: len(adjacency[node]) for node in nodes}

    folders = {}
    for node in nodes:
        rel = notes[node]["rel"]
        key = rel.parts[0] if len(rel.parts) > 1 else "(root)"
        folders.setdefault(key, len(folders) % len(PALETTE))

    image = Image.new("RGB", (width, height), BG)
    draw = ImageDraw.Draw(image)
    font_label = load_font(15)
    font_title = load_font(26, bold=True)
    font_small = load_font(13)
    emoji_label = load_emoji_font(15)
    emoji_title = load_emoji_font(26)

    index = root / "index.md"
    if index.exists():
        vault_title = title_for(index, index.read_text(encoding="utf-8", errors="replace"))
    else:
        vault_title = root.name

    draw_rich(draw, 36, 24, vault_title, font_title, emoji_title, FG, PALETTE[0])
    draw.text((38, 60), f"{count} notes · {len(edges)} links · {root}", font=font_small, fill=MUTED)

    drawn = set()
    for a, b in edges:
        key = tuple(sorted((str(a), str(b))))
        if key in drawn:
            continue
        drawn.add(key)
        x1, y1 = pos[a]
        x2, y2 = pos[b]
        draw.line((x1, y1, x2, y2), fill=EDGE, width=2)

    for node in nodes:
        x, y = pos[node]
        radius = 9 + min(13, 3.2 * math.sqrt(degree[node]))
        rel = notes[node]["rel"]
        folder = rel.parts[0] if len(rel.parts) > 1 else "(root)"
        draw.ellipse(
            (x - radius, y - radius, x + radius, y + radius),
            fill=PALETTE[folders.get(folder, 0)],
            outline=BG,
            width=2,
        )

    for node in nodes:
        x, y = pos[node]
        title = notes[node]["title"]
        if len(title) > 30:
            title = title[:27] + "..."
        rel = notes[node]["rel"]
        folder = rel.parts[0] if len(rel.parts) > 1 else "(root)"
        tw, th = measure_rich(title, font_label, emoji_label)
        lx, top = x + 14, y - th / 2
        draw.rounded_rectangle((lx - 3, top - 2, lx + tw + 3, top + th + 3), radius=3, fill=BG)
        draw_rich(
            draw,
            lx,
            top,
            title,
            font_label,
            emoji_label,
            FG,
            PALETTE[folders.get(folder, 0)],
        )

    legend = sorted(folders.items())[:12]
    legend_y = height - 34 - (len(legend) - 1) * 18
    for folder, palette_index in legend:
        draw.rounded_rectangle(
            (38, legend_y, 48, legend_y + 10),
            radius=2,
            fill=PALETTE[palette_index],
        )
        draw.text((54, legend_y - 3), folder, font=font_small, fill=MUTED)
        legend_y += 18

    output = output.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output)
    print(f"Rendered {count} notes and {len(edges)} links -> {output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
