"""Assemble the PA01 button-operated design demonstrator from the shared assets."""
from pathlib import Path
import re

here = Path(__file__).resolve().parent
shared = here.parent / "src"
base = (shared / "common.lua").read_text(encoding="utf8")
colors = (shared / "palette.lua").read_text(encoding="utf8")
wide = (shared / "themes.lua").read_text(encoding="utf8")


def compact_glyph(name, encoded):
    # Re-rasterize the logo font and icon spans onto the PA01 pixel grid.
    # The logo uses a 19 px cell. Icons are 24 px wide on a tile.
    size, source = (19, 28) if len(name)==1 else (24, 40)
    pixels = [[0] * source for _ in range(source)]
    for pos in range(0, len(encoded), 4):
        x, y, w, ink = (ord(c)-40 for c in encoded[pos:pos+4])
        pixels[y][x:x+w] = [ink] * w
    result = []
    for y in range(size):
        row = []
        for x in range(size):
            values = [pixels[(y*6+v)*source//(size*6)][(x*6+u)*source//(size*6)]
                      for v in range(6) for u in range(6)]
            shade = max(range(1,4), key=lambda i:sum(1 for n in values if n and (n-1)//5==i-1))
            amount = round(sum(((v-1)%5)+1 for v in values if v)/len(values))
            row.append(amount+(shade-1)*5 if amount else 0)
        x=0
        while x<size:
            end=x+1
            while end<size and row[end]==row[x]:
                end+=1
            if row[x]:
                result.extend(chr(i+40) for i in (x,y,end-x,row[x]))
            x=end
    return f"  {name}=[==[{''.join(result)}]==],"


def between(s, start, end):
    return s[s.index(start):s.index(end, s.index(start))]


art = [compact_glyph(name, encoded) for name, encoded in re.findall(r"(\w+)=\[==\[(.+?)\]==\]",wide)
       if len(name)==1 or name in {"profiles","rates","tuning","filter","pid","osd","vtx"}]
assert len(art)==33
source = [
    "-- toolName = TNS|EssenTune Demo|TNE",
    "-- FlySky PA01 / 320x240. Interface demo with local sample values only.",
    'local letter="ACRO"',
    "local scaledLCD=false",
    "local style,focus=12,7",
    "local art, palettes,render={},{},{}",
    between(base, "local rgb,", "-- Keep the visual"),
    between(base, "local function round(", "local function cycle("),
    "art = {", *art, "}",
    colors,
    'local function homeHeader() return "CRAFT_NAME","3.8 V","98%","DISARMED","DEMO","0 / 5 saved" end',
    *((here/name).read_text(encoding="utf8") for name in ("home.lua","pid.lua","demo.lua"))
]
if __name__ == "__main__":
    out = here / "dist" / "PADEMO.lua"
    out.parent.mkdir(parents=True,exist_ok=True)
    out.write_bytes(("\n".join(source).rstrip()+"\n").encode("ascii"))
    print(out, out.stat().st_size, "bytes")
