#!/usr/bin/env python3
"""Generate the CalculaTop 1024×1024 app icon PNG."""

from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
ICON_RADIUS = 230   # rounded-square corner radius

# ── Button grid geometry ──────────────────────────────────────────────────
N = 4                            # 4 × 4 grid
BTN = 150                        # button size (square)
GAP = 18                         # gap between buttons
STEP = BTN + GAP
GRID = N * BTN + (N - 1) * GAP  # = 654
ORIGIN = (SIZE - GRID) // 2     # = 185  (same for x and y)
BTN_R = 30                       # button corner radius

# ── Colours ────────────────────────────────────────────────────────────────
def h(s):
    s = s.lstrip('#')
    return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))

BG_TOP   = h('0E1022');  BG_BOT  = h('060810')
NUM_TOP  = h('1E2036');  NUM_BOT = h('141626')
FN_TOP   = h('2E2448');  FN_BOT  = h('201C3C')
OP_TOP   = h('142248');  OP_BOT  = h('0C1838')
EQ_TOP   = h('FF6B2E');  EQ_BOT  = h('C84000')

# row, col → (top_color, bot_color)
COLORS = [
    [(FN_TOP,  FN_BOT),  (FN_TOP,  FN_BOT),  (FN_TOP,  FN_BOT),  (OP_TOP, OP_BOT)],
    [(NUM_TOP, NUM_BOT), (NUM_TOP, NUM_BOT), (NUM_TOP, NUM_BOT), (OP_TOP, OP_BOT)],
    [(NUM_TOP, NUM_BOT), (NUM_TOP, NUM_BOT), (NUM_TOP, NUM_BOT), (OP_TOP, OP_BOT)],
    [(NUM_TOP, NUM_BOT), (NUM_TOP, NUM_BOT), (NUM_TOP, NUM_BOT), (EQ_TOP, EQ_BOT)],
]

# ── Helpers ────────────────────────────────────────────────────────────────
def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))

def gradient_image(w, h, top, bot):
    """Vertical gradient PIL Image."""
    img = Image.new('RGB', (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=lerp(top, bot, y / max(h - 1, 1)))
    return img

def round_mask(w, h, r):
    m = Image.new('L', (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle([(0, 0), (w - 1, h - 1)], radius=r, fill=255)
    return m

# ── Build icon ─────────────────────────────────────────────────────────────
canvas = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))

# 1. Background gradient, clipped to rounded square
bg_img = gradient_image(SIZE, SIZE, BG_TOP, BG_BOT).convert('RGBA')
bg_img.putalpha(round_mask(SIZE, SIZE, ICON_RADIUS))
canvas.alpha_composite(bg_img)

# 2. Subtle top-centre ellipse glow (ambient light feel)
glow = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse([(SIZE//2 - 350, -120), (SIZE//2 + 350, 280)],
                              fill=(50, 60, 160, 18))
canvas.alpha_composite(glow)

# 3. Draw each button
for row in range(N):
    for col in range(N):
        bx = ORIGIN + col * STEP
        by = ORIGIN + row * STEP
        is_eq = (row == N - 1 and col == N - 1)
        c1, c2 = COLORS[row][col]

        # ── orange glow behind = ─────────────────────────────────────
        if is_eq:
            for expand in [80, 56, 36, 20]:
                alpha = int(55 * (80 - expand) / 80)
                glow_layer = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
                ImageDraw.Draw(glow_layer).rounded_rectangle(
                    [(bx - expand, by - expand),
                     (bx + BTN + expand, by + BTN + expand)],
                    radius=BTN_R + expand // 2,
                    fill=(0xFF, 0x60, 0x20, alpha)
                )
                canvas.alpha_composite(
                    glow_layer.filter(ImageFilter.GaussianBlur(expand // 2 + 6))
                )

        # ── drop shadow ──────────────────────────────────────────────
        sh = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
        ImageDraw.Draw(sh).rounded_rectangle(
            [(bx + 2, by + 6), (bx + BTN + 2, by + BTN + 6)],
            radius=BTN_R, fill=(0, 0, 0, 110)
        )
        canvas.alpha_composite(sh.filter(ImageFilter.GaussianBlur(9)))

        # ── gradient body ────────────────────────────────────────────
        body = gradient_image(BTN, BTN, c1, c2).convert('RGBA')
        body.putalpha(round_mask(BTN, BTN, BTN_R))
        canvas.alpha_composite(body, (bx, by))

        # ── top-edge highlight ───────────────────────────────────────
        hi = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
        alpha_hi = 55 if is_eq else 22
        ImageDraw.Draw(hi).line(
            [(bx + BTN_R, by + 1), (bx + BTN - BTN_R, by + 1)],
            fill=(255, 255, 255, alpha_hi), width=2
        )
        canvas.alpha_composite(hi)

        # ── subtle border ─────────────────────────────────────────────
        bd = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
        alpha_bd = 30 if is_eq else 14
        ImageDraw.Draw(bd).rounded_rectangle(
            [(bx, by), (bx + BTN - 1, by + BTN - 1)],
            radius=BTN_R, outline=(255, 255, 255, alpha_bd), width=1
        )
        canvas.alpha_composite(bd)

# 4. Clip the entire canvas back to the rounded-square shape
# (ensures no stray pixels from the glow escape the icon boundary)
clip_mask = round_mask(SIZE, SIZE, ICON_RADIUS)
r, g, b, a = canvas.split()
a = Image.fromarray(
    __import__('numpy').minimum(
        __import__('numpy').array(a),
        __import__('numpy').array(clip_mask)
    )
)
canvas = Image.merge('RGBA', (r, g, b, a))

out = 'assets/icon/icon.png'
canvas.save(out, 'PNG')
print(f'Saved {out}  ({SIZE}×{SIZE} px)')
