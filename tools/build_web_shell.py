"""Builds tools/web_loading.html (Godot's custom web shell) from
web_loading.src.html: embeds the PublicPixel font and the ram-horn crest."""
import base64, pathlib
root = pathlib.Path(__file__).resolve().parent
HORN = [".XXX.....XXX.", "X...X...X...X", "X.X.X...X.X.X", "X..XX...XX..X", ".X..XX.XX..X.",
        "..X..XXX..X..", "......X......", ".....XXX.....", "....X.X.X...."]
cells = [(x, y) for y, row in enumerate(HORN) for x, ch in enumerate(row) if ch == "X"]
ink = "".join(f'<rect x="{x+dx}" y="{y+dy}" width="1" height="1"/>' for x, y in cells for dx, dy in ((-1,0),(1,0),(0,-1),(0,1)))
gold = "".join(f'<rect x="{x}" y="{y}" width="1" height="1"/>' for x, y in cells)
svg = (f'<svg class="horn" viewBox="-1 -1 15 11" shape-rendering="crispEdges" aria-hidden="true">'
       f'<g fill="#1a1210">{ink}</g><g fill="#f2c25b">{gold}</g></svg>')
font = base64.b64encode((root.parent / "art/fonts/PublicPixel.ttf").read_bytes()).decode()
src = (root / "web_loading.src.html").read_text(encoding="utf-8")
(root / "web_loading.html").write_text(src.replace("__FONT__", font).replace("__HORN__", svg), encoding="utf-8", newline="\n")
print("ok")
