"""Encode the RTL frames from ocean_preview_tb.v into a small looping GIF."""
from pathlib import Path
import argparse
from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[1]
SIM = ROOT / ".tools" / "graphics-check"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--crossover", action="store_true", help="Encode the jump-over-CPU demonstration")
    args = parser.parse_args()
    prefix = "crossover" if args.crossover else "ocean"
    frames = [Image.open(SIM / f"{prefix}_{i:02d}.ppm").convert("RGB") for i in range(16)]
    assert all(frame.size == (160, 92) for frame in frames)
    assert all(ImageChops.difference(a, b).getbbox() for a, b in zip(frames, frames[1:]))
    # Verify both the sky and the ocean changed in the actual rendered frames.
    for box in [(0, 0, 160, 40), (0, 40, 160, 76), (0, 74, 160, 82)]:
        assert ImageChops.difference(frames[0].crop(box), frames[-1].crop(box)).getbbox()
    enlarged = [frame.resize((640, 368), Image.Resampling.NEAREST) for frame in frames]
    output = ROOT / "assets" / f"{prefix}_motion.gif"
    enlarged[0].save(output, save_all=True, append_images=enlarged[1:],
                     duration=50 if args.crossover else 134, loop=0, disposal=2)
    with Image.open(output) as result:
        assert result.n_frames == 16
    enlarged[0].save(SIM / f"{prefix}_first.png")
    enlarged[-1].save(SIM / f"{prefix}_last.png")
    print(f"PASS: {prefix} GIF has 16 distinct RTL frames with cloud, water and surf motion")


if __name__ == "__main__":
    main()
