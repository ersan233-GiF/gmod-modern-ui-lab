"""
make_anim.py — 将 frames/ 中的 PNG 帧合成为 APNG (无损) 或 GIF
用法: python make_anim.py [apng|gif]
"""
import os, sys
from PIL import Image

FRAMES_DIR = os.path.join(os.path.dirname(__file__), "frames")
FMT = sys.argv[1] if len(sys.argv) > 1 else "apng"

if FMT == "apng":
    OUTPUT = os.path.join(os.path.dirname(__file__), "animation.png")
else:
    OUTPUT = os.path.join(os.path.dirname(__file__), "animation.gif")

DURATION = 4  # 每帧 ~4ms ≈ 240fps

files = sorted([
    f for f in os.listdir(FRAMES_DIR)
    if f.startswith("f") and f.endswith(".png")
])

if not files:
    print("ERROR: No frames found in", FRAMES_DIR)
    sys.exit(1)

print(f"Loading {len(files)} frames...")
images = []
for f in files:
    path = os.path.join(FRAMES_DIR, f)
    img = Image.open(path)
    if FMT == "gif":
        img = img.quantize(colors=256, method=Image.Quantize.MEDIANCUT)
    # APNG: 保持 RGBA 无损
    images.append(img)

print(f"Saving {FMT.upper()} ({len(images)} frames, {DURATION}ms each)...")
images[0].save(
    OUTPUT,
    format="PNG" if FMT == "apng" else "GIF",
    save_all=True,
    append_images=images[1:],
    duration=DURATION,
    loop=0,
    optimize=True
)

size_kb = os.path.getsize(OUTPUT) / 1024
print(f"Done: {OUTPUT} ({size_kb:.0f} KB)")
