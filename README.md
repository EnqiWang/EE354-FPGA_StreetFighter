# Street Fighter sprite animation

Both fighters now use the supplied Chun-Li artwork. The player faces right;
the opponent faces left and has pink clothing. Sprites have transparent
backgrounds and use 2x nearest-neighbor scaling with feet aligned to the ground.

The seaside arena has a bright blue sky, pixel clouds and sun, layered turquoise
ocean with whitecaps, a foamy shoreline, warm sand, and contact shadows.
Clouds drift at two speeds, soft blue ripples slide continuously in opposing
directions, and a continuous foam edge rises and falls with a gentle tide. See the
[animated ocean preview](assets/ocean_motion.gif).
Framed health bars drain toward the center, with low-health colors. The HUD
labels each fighter and the stage; start and result cards use tall serif arcade
capitals, gold-to-amber shading, and a blue offset shadow inspired by the
supplied reference. Taking a hit briefly flashes the fighter. Scenery and text use Verilog
shapes, so they do not require additional image memories.

Animated RTL previews: [moving ocean](assets/ocean_motion.gif) and
[jumping over the CPU](assets/crossover_motion.gif).

## Background animation

The scenery advances once per VGA frame, during vertical blanking. Near clouds
move one pixel every four frames (about 15 pixels/second); the second cloud
layer moves every eight frames. Each layer wraps at screen width. Water
highlights stay on fixed rows and slide horizontally at half a pixel per
frame. Their lengths and brightness stay constant through the animation loop;
there is no vertical strip cycling or visibility blinking. The continuous
foam edge eases in and out by three pixels over roughly four seconds.
The fighting surface stays at row 400.

Motion continues on the title and result screens and across Down restarts.
SW0 resets the scenery along with the rest of the design. Three small counters
drive the motion; no new framebuffers, image memories, multipliers or dividers
are needed. `tools/background_tb.v` checks real pixel changes for both cloud
layers, water and foam, frame-based timing, wrapping, HUD/blanking stability,
and animation across game states. `tools/ocean_preview_tb.v` renders a short
sequence directly from the Verilog for the animated preview.
The background regression also scans every animation phase, including wrap,
to verify that both ripple layers keep the same strip length and translate by
exactly one pixel every two frames.
Run `tools/make_ocean_preview.py` after that simulation to encode the GIF.
The short looping preview samples the stage at quarter resolution; the FPGA
still renders the full 640x480 VGA picture.

## Load into Vivado

In your existing project, run this in the Tcl Console (adjust the path):

```tcl
source {C:/Users/Enqi Wang/Documents/GitHub/ee354-street-fighter/add_sources.tcl}
```

This selects the Nexys A7-100T / Nexys 4 DDR FPGA (`xc7a100tcsg324-1`), adds all
four Verilog files, both memory files, and `fighter.xdc`, and sets `top` as the
top module. Re-run synthesis,
implementation, and Generate Bitstream, then program the board. The `.mem`
files are required during synthesis and simulation; their contents become part
of the bitstream. The ROM uses 524,288 bits before implementation optimization,
with two synchronous read ports sharing the artwork.

For manual setup, add `arena_video.v` and `fighter_sprites.v` as Design Sources and add
`assets/chun_li.mem` and `assets/chun_li_palette.mem` as Memory Initialization
Files. Both must be available by their base filenames in the simulator's
working directory when using a simulator outside Vivado.

When moving to a remote lab computer, copy the entire folder, including
`arena_video.v` and `assets/`. Run the script from that computer's copy. It
checks required files and replaces project references to older imported copies.
Run `reset_run synth_1`, regenerate the bitstream, then program the new `.bit`.
Adding memory files without rebuilding cannot repair an already-built bitstream.

## Faster implementation

Cancel an older running build, then source `build_fast.tcl` from the extracted
project folder. This loads the current sources, resets synthesis, clears stale
incremental checkpoints, and launches bitstream generation using
`Flow_RuntimeOptimized`. The 100 MHz timing constraint remains in place.
After routing, the implementation run folder contains
`street_fighter_timing.rpt`, `street_fighter_utilization.rpt`, and
`street_fighter_routing.rpt`. Check that setup and hold timing pass before
using the bitstream. If the faster strategy fails timing, return the
implementation strategy to `Vivado Implementation Defaults` and rerun it.

Text labels are baked into constant bitmaps during elaboration. The pixel path
uses bit selection, with no division, remainder, variable character-string
shift, or runtime glyph decoder. The sprite ROM retains synchronous reads and
the block-memory inference attribute. Actual Vivado routing time depends on
the remote machine and implementation results.

## Graphics validation

`tools/arena_preview_tb.v` loads the actual ROM files and checks title, combat,
and victory scenes, sprite visibility, depleted/remaining health, hit feedback,
and video blanking. Run it with Icarus Verilog from `assets/`, using
`street_fighter_core.v`, `fighter_sprites.v`, and `arena_video.v` as sources.
Set parameter `arena_preview_tb.CHECK_ONLY=1` for a quick sampled check; the
default scans every visible pixel and writes PPM frames into
`.tools/graphics-check/` (create that directory first). The testbench is only
for simulation; do not add it to Vivado Design Sources.

The full top level compiles as Verilog-2005. These are simulation checks;
Vivado implementation timing and the rebuilt bitstream still need verification
on the board.

The earlier bitmap-text optimization reduced the previous seaside renderer
from 1,190 to 719 LUT2-LUT6 cells in a local Yosys check. The current serif font
retains that division-free bitmap approach, with larger glyphs and shadows.
These estimates do not measure Vivado routing time. Vivado's own utilization
and timing reports remain authoritative.
The arcade-font/jump/attack design passed local Xilinx-7-series synthesis with
15 RAMB36E1 blocks and no DSP blocks. This is a resource check, not a Vivado
timing result.

## Fixing the clock placement failure

If Project Summary shows **Virtex-7 / xc7vx485tffg1157-1**, the project is
targeting the wrong device for this board. The resulting clock placement error
can appear as `IO Clock Placer failed` / `Place 30-99` with a CCIO/BUFG rule
failure. The supplied E3 clock assignment is for the Nexys board's Artix-7.

Close any open synthesized or implemented design, then run:

```tcl
source {C:/Users/Enqi Wang/Documents/GitHub/ee354-street-fighter/add_sources.tcl}
reset_run synth_1
```

Click **Generate Bitstream** and allow Vivado to rerun synthesis and
implementation. Confirm Project Summary now shows **Artix-7 /
xc7a100tcsg324-1**. Do not bypass this device mismatch with
`CLOCK_DEDICATED_ROUTE FALSE`.

The incremental checkpoint and parallel synthesis warnings shown in the
screenshots are not the reported placement failure. If many sprite RGB outputs
are still optimized away after rebuilding, inspect the synthesis log for
`readmemh` or missing-file messages and confirm that both `.mem` files appear
under Design Sources. Also confirm that Vivado is using the updated core file
that instantiates `fighter_sprites`, rather than an old imported copy.

Board references: [Digilent board definition](https://github.com/Digilent/vivado-boards/blob/master/new/board_files/nexys-a7-100t/D.0/1.3/board.xml)
and [Digilent master constraints](https://github.com/Digilent/digilent-xdc/blob/master/Nexys-A7-100T-Master.xdc).

## Controls and animation

| Control / event | Behavior |
| --- | --- |
| BTND (down) | Start / immediately restart a match |
| BTNL / BTNR | Walk left / right |
| BTNU (up) | Jump, once per fresh press |
| BTNC (middle), once on the ground | Punch |
| BTNC twice quickly on the ground | Punch followed by a high kick |
| BTNC while jumping | Flying kick, once per jump |
| SW0 | Reset |
| Standing still | Cycle idle poses |
| Taking damage | Brief hurt pose (attacks take visual priority) |
| Match ends | Winner raises arms; loser lies down |

Idle poses advance every 8 video frames and walking poses every 4. Jump height
follows a fixed gravity arc with a 153-pixel apex; landing is clamped to the sand.
Above 32 pixels the player evades the opponent's low punches. Left/Right works
while an air attack is active. Down restarts from play or the result screen,
restoring health, positions, attack timers, jump state and queued combo input.
The horizontal movement speed and CPU punch behavior are retained. The sprite
art is larger than the original collision boxes; transparent pixels do not
affect combat. VGA sync and background drawing are delayed one 100 MHz clock
cycle to match the synchronous sprite memory.

`tools/controls_tb.v` tests the physical button mapping through synchronization,
debounce, and pending-event capture, plus movement, jump/landing, evasion,
punching, knockout and Down restart. Its short debounce parameter is for
simulation only; hardware defaults to 500,000 clocks (5 ms).

High jumps can pass over the CPU. Both sprites turn toward each other after
changing sides, attacks use absolute distance, and the CPU follows in either
direction. Grounded bodies still block walking through each other, and both
stage edges remain solid. The jump is tall enough to clear the CPU's head;
aerial attacks connect while within its height, rather than striking from
above the screen. See the [jump-over demonstration](assets/crossover_motion.gif).
`tools/crossover_tb.v` checks crossing in both directions, facing, mirrored
artwork, landing, collision, CPU pursuit, attacks from either side and edges.

## Punch, combo and flying kick

| Move | Input | Damage | Horizontal range | Duration |
| --- | --- | --- | --- | --- |
| Punch | Tap Center on the ground | 10 | 80 pixels | 20 frames |
| High kick | Tap Center again within 12 frames of the first tap | 15, after the punch | 104 pixels | 24 frames |
| Flying kick | Tap Center in the air, or with Up | 18 | 104 pixels | Up to 18 frames |

The double-tap window is about 0.2 seconds. The second tap queues the kick;
it chains after the punch's impact, rather than canceling its damage. Each
move has a single impact check and must recover before another ground attack.
The combo deals 25 damage when both hits connect. Holding Center does not
repeat attacks. One flying kick is allowed per jump; landing cancels it, and
the next jump allows another. Normal punches connect below 48 pixels, high
kicks below 32 pixels, and flying kicks above the sand up to 84 pixels high.
Flying kicks strike earlier in their animation so they can connect on the
rising arc; attacks far above the CPU's head miss naturally.
Health subtraction saturates at zero for all three damage values.

`tools/attacks_tb.v` checks damage, the combo input window and queued sequence,
misses, air steering, the aerial-attack limit, landing cancellation, knockout
and clearing attack state on restart. The new poses fill ROM slots 14 and 15;
the ROM is still 131,072 four-bit entries, and the original fourteen poses and
palette entries are unchanged.

## Artwork

The sprite builder can regenerate `assets/animation_preview.png` for all 16
extracted poses. Only Chun-Li was provided, so both fighters share her poses.
To regenerate the checked-in ROMs:

```powershell
python -m pip install Pillow
python tools/build_sprites.py
```

The original sheet is 496x688. Frame rectangles and body anchors are defined in
`tools/build_sprites.py`. Index 0 is transparent; indices 1–11 preserve opaque
artwork, including black outlines. Each ROM slot is 64x128 pixels; the first
96 rows hold the bottom-aligned pose. Frame IDs 0–3 are idle, 4–7 walking,
8–10 punch, 11 hurt, 12 defeat, 13 victory, 14 high kick, and 15 flying kick.

Source: *Street Fighter II* (Master System), Chun-Li sheet supplied by the user;
sheet credits: Vachrandy and The Spriters Resource. Original character and art
belong to their respective owners.
