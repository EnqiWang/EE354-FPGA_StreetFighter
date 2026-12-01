"""Extract the supplied Chun-Li sheet into a 4-bit indexed FPGA sprite ROM.

Usage: python tools/build_sprites.py [path/to/Chun-Li.png]
Requires Pillow. Frame rectangles are specific to the supplied 496x688 sheet.
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
# name, crop rectangle (right/bottom exclusive), body center in sheet coordinates
FRAMES = [
    ("idle 1", (8, 24, 46, 88), 29),
    ("idle 2", (56, 24, 94, 88), 77),
    ("idle 3", (104, 24, 142, 88), 125),
    ("idle 4", (152, 24, 190, 88), 167),
    ("walk 1", (200, 24, 238, 88), 215),
    ("walk 2", (248, 24, 282, 88), 263),
    ("walk 3", (288, 24, 326, 88), 307),
    ("walk 4", (336, 24, 376, 88), 355),
    ("windup", (8, 96, 58, 160), 34),
    ("punch", (64, 96, 128, 160), 94),
    ("recover", (136, 96, 178, 160), 157),
    ("hurt", (264, 416, 304, 480), 282),
    ("defeat", (232, 496, 300, 544), 263),
    ("victory", (40, 552, 94, 648), 68),
    ("high kick", (56, 176, 120, 240), 87),
    ("flying kick", (8, 256, 56, 320), 34),
]


def main():
    sheet_path = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets" / "chun_li_sheet.png"
    sheet = Image.open(sheet_path).convert("RGB")
    if sheet.size != (496, 688):
        raise ValueError("Expected the original 496x688 sprite sheet")
    background = sheet.getpixel((0, 0))
    frames = []
    for name, box, anchor in FRAMES:
        crop = sheet.crop(box).convert("RGBA")
        crop.putdata([(*p[:3], 0 if p[:3] == background else 255)
                      for p in crop.getdata()])
        # The sheet faces left. Normalize to face right, with a fixed body
        # anchor at x=32 and feet on row 96. Preserve native pixel size.
        crop = crop.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        body_x = box[2] - 1 - anchor
        offset_x = 32 - body_x
        bounds = crop.getbbox()
        assert bounds and 0 <= offset_x + bounds[0] and offset_x + bounds[2] <= 64, name
        frame = Image.new("RGBA", (64, 96))
        frame.paste(crop, (offset_x, 96 - crop.height))
        frames.append(frame)
    colors = sorted({p[:3] for f in frames for p in f.getdata() if p[3]})
    assert len(colors) <= 15, "4-bit ROM reserves index zero for transparency"
    indices = {c: i + 1 for i, c in enumerate(colors)}
    assets = ROOT / "assets"
    assets.mkdir(exist_ok=True)
    # 16 slots, 128 rows, 64 columns; powers of two avoid address multipliers.
    data = [0] * (16 * 128 * 64)
    for i, f in enumerate(frames):
        for y in range(96):
            for x in range(64):
                p = f.getpixel((x, y))
                data[i * 8192 + y * 64 + x] = indices[p[:3]] if p[3] else 0
    (assets / "chun_li.mem").write_text("\n".join(f"{v:x}" for v in data) + "\n")
    palette = [0] + [(r >> 4) * 256 + (g >> 4) * 16 + (b >> 4)
                     for r, g, b in colors]
    palette += [0] * (16 - len(palette))
    (assets / "chun_li_palette.mem").write_text(
        "\n".join(f"{v:03x}" for v in palette) + "\n")
    preview = Image.new("RGB", (8 * 144, 2 * 220), "#223344")
    draw = ImageDraw.Draw(preview)
    for i, ((name, _, _), frame) in enumerate(zip(FRAMES, frames)):
        x, y = (i % 8) * 144, (i // 8) * 220
        preview.paste(frame.resize((128, 192), Image.Resampling.NEAREST),
                      (x, y), frame.resize((128, 192), Image.Resampling.NEAREST))
        draw.text((x + 4, y + 198), f"{i}: {name}", fill="white")
    preview.save(assets / "animation_preview.png")
    print(f"Built {len(frames)} frames, {len(colors)} opaque colors")


if __name__ == "__main__":
    main()
