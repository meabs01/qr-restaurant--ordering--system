"""Generate the Melodian launcher icon (PNG) with Pillow.

No native SVG rasterizer is available on this machine, so we draw the mark
directly: a brand-orange rounded square with a bold white "M" whose two feet
are tilted note-heads (melody + dining). Produces:

  assets/icons/app_icon.png          1024x1024  full icon (legacy/iOS)
  assets/icons/adaptive_foreground.png 1024x1024  transparent-bg mark
                                                   for Android adaptive icons
"""

from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
ORANGE = (255, 102, 0, 255)        # #FF6600
ORANGE_DEEP = (229, 78, 0, 255)    # gradient bottom
WHITE = (255, 255, 255, 255)
WHITE_SOFT = (255, 241, 230, 255)


def vertical_gradient(size, top, bottom, radius):
    """Orange rounded square with a soft top-to-bottom gradient + top highlight."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    grad = Image.new("RGBA", (size, size), top)
    g = grad.load()
    for y in range(size):
        t = y / (size - 1)
        r = int(top[0] + (bottom[0] - top[0]) * t)
        gg = int(top[1] + (bottom[1] - top[1]) * t)
        b = int(top[2] + (bottom[2] - top[2]) * t)
        for x in range(size):
            g[x, y] = (r, gg, b, 255)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [(0, 0), (size - 1, size - 1)], radius=radius, fill=255
    )
    img.paste(grad, (0, 0), mask)
    # Subtle top highlight for depth.
    hl = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(hl).ellipse(
        [(int(size * 0.18), int(-size * 0.30)), (int(size * 0.82), int(size * 0.55))],
        fill=(255, 255, 255, 55),
    )
    hl = hl.filter(ImageFilter.GaussianBlur(size // 24))
    img = Image.alpha_composite(img, hl)
    return img


def draw_mark(draw, box, color, head_color, line_w):
    """Draw the musical-note 'M' inside `box` = (x0, y0, x1, y1)."""
    x0, y0, x1, y1 = box
    w = x1 - x0
    # M polyline (bottom-left -> top-left -> centre valley -> top-right -> bottom-right).
    left = x0 + int(w * 0.04)
    right = x1 - int(w * 0.04)
    top = y0 + int((y1 - y0) * 0.02)
    bottom = y1 - int((y1 - y0) * 0.02)
    mid_x = (left + right) // 2
    valley = y0 + int((y1 - y0) * 0.62)
    points = [
        (left, bottom),      # A bottom-left
        (left, top),         # B top-left
        (mid_x, valley),     # C centre valley
        (right, top),        # D top-right
        (right, bottom),     # E bottom-right
    ]
    draw.line(points, fill=color, width=line_w, joint="curve")
    # Round the end caps so the feet look clean before we add note-heads.
    cap = line_w // 2
    for p in (points[0], points[-1]):
        draw.ellipse([p[0] - cap, p[1] - cap, p[0] + cap, p[1] + cap], fill=color)

    # Note heads: tilted ellipses at the two feet.
    rx = int(w * 0.085)
    ry = int(w * 0.057)
    draw_tilted_head(draw, (left, bottom), rx, ry, -18, head_color)
    draw_tilted_head(draw, (right, bottom), rx, ry, 18, head_color)

    # Centre accent: a small lone note between the stems.
    cx = mid_x
    cy = y0 + int((y1 - y0) * 0.50)
    ar = int(w * 0.030)
    sw = max(int(w * 0.014), 3)
    astem_top = y0 + int((y1 - y0) * 0.24)
    draw.line([(cx, cy), (cx, astem_top)], fill=color, width=sw)
    draw.ellipse([cx - ar, cy - ar, cx + ar, cy + ar], fill=head_color)
    draw.ellipse([cx - ar, cy - ar, cx + ar, cy + ar], outline=color, width=max(int(w * 0.012), 3))
    # tiny flag
    draw.line([(cx, astem_top), (cx + int(w * 0.07), astem_top + int(w * 0.03))],
              fill=color, width=sw)


def draw_tilted_head(draw, center, rx, ry, angle_deg, color):
    """Approximate a tilted ellipse head with a rotated polygon."""
    import math
    cx, cy = center
    ang = math.radians(angle_deg)
    cos, sin = math.cos(ang), math.sin(ang)
    pts = []
    n = 48
    for i in range(n):
        t = 2 * math.pi * i / n
        x = rx * math.cos(t)
        y = ry * math.sin(t)
        pts.append((cx + x * cos - y * sin, cy + x * sin + y * cos))
    draw.polygon(pts, fill=color)


def make_full_icon(path):
    img = vertical_gradient(SIZE, ORANGE, ORANGE_DEEP, radius=int(SIZE * 0.22))
    d = ImageDraw.Draw(img)
    # Mark fills ~70% of the canvas (legacy icons want the mark fairly large).
    pad = int(SIZE * 0.17)
    draw_mark(d, (pad, pad, SIZE - pad, SIZE - pad), WHITE, (38, 38, 38, 255), int(SIZE * 0.085))
    img.save(path)
    print("wrote", path)


def make_adaptive_foreground(path):
    # Transparent background; the mark sits inside the ~66% Android safe zone.
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pad = int(SIZE * 0.22)  # keep clear of the 18% safe-zone bleed on each side
    draw_mark(d, (pad, pad, SIZE - pad, SIZE - pad), WHITE, WHITE_SOFT, int(SIZE * 0.080))
    img.save(path)
    print("wrote", path)


if __name__ == "__main__":
    import os
    out_dir = os.path.join(os.path.dirname(__file__), "..", "assets", "icons")
    os.makedirs(out_dir, exist_ok=True)
    make_full_icon(os.path.join(out_dir, "app_icon.png"))
    make_adaptive_foreground(os.path.join(out_dir, "adaptive_foreground.png"))
    print("done")
