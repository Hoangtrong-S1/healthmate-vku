"""Sinh App Launcher Icon & Splash logo cho HealthMate VKU (Android).

Chạy từ thư mục gốc dự án:  python tool/generate_app_icons.py
Yêu cầu: Pillow (pip install pillow).

Thiết kế: trái tim trắng có đường nhịp tim (ECG) trên nền gradient teal
thương hiệu (#0D9488 -> #14B8A6), khớp màu AppColors.primary trong app.
"""

import math
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")

TEAL_DARK = (13, 148, 136)  # #0D9488  AppColors.primary
TEAL_LIGHT = (20, 184, 166)  # #14B8A6
TEAL_NIGHT = (45, 212, 191)  # #2DD4BF  AppColors.primaryDark
WHITE = (255, 255, 255, 255)

SS = 4  # supersampling để khử răng cưa

DENSITIES = {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}


def heart_points(cx, cy, size, steps=360):
    """Đường cong trái tim tham số, [size] ~ chiều rộng."""
    pts = []
    scale = size / 34.0
    for i in range(steps):
        t = 2 * math.pi * i / steps
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((cx + x * scale, cy - y * scale - size * 0.04))
    return pts


def draw_logo(draw, cx, cy, size, heart_color, pulse_color):
    draw.polygon(heart_points(cx, cy, size), fill=heart_color)
    w = size
    pulse = [
        (cx - 0.62 * w, cy + 0.02 * w),
        (cx - 0.22 * w, cy + 0.02 * w),
        (cx - 0.12 * w, cy - 0.16 * w),
        (cx + 0.00 * w, cy + 0.22 * w),
        (cx + 0.10 * w, cy - 0.06 * w),
        (cx + 0.16 * w, cy + 0.02 * w),
        (cx + 0.62 * w, cy + 0.02 * w),
    ]
    stroke = max(2, int(w * 0.075))
    draw.line(pulse, fill=pulse_color, width=stroke, joint="curve")
    r = stroke / 2
    for x, y in (pulse[0], pulse[-1]):
        draw.ellipse((x - r, y - r, x + r, y + r), fill=pulse_color)


def gradient(size):
    img = Image.new("RGBA", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px[x, y] = tuple(
                int(TEAL_LIGHT[i] * (1 - t) + TEAL_DARK[i] * t) for i in range(3)
            ) + (255,)
    return img


def rounded_mask(size, radius):
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius, fill=255)
    return mask


def legacy_icon(px):
    """Icon 48dp kiểu bo góc cho Android < 8.0."""
    big = px * SS
    pad = int(big * 0.06)
    inner = big - 2 * pad
    canvas = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    bg = gradient(inner)
    canvas.paste(bg, (pad, pad), rounded_mask(inner, int(inner * 0.22)))
    d = ImageDraw.Draw(canvas)
    draw_logo(d, big / 2, big / 2, inner * 0.62, WHITE, TEAL_DARK + (255,))
    return canvas.resize((px, px), Image.LANCZOS)


def adaptive_foreground(px, logo_color=WHITE, pulse_color=TEAL_DARK + (255,)):
    """Foreground 108dp; logo nằm gọn trong vùng an toàn 66dp."""
    big = px * SS
    canvas = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    draw_logo(d, big / 2, big / 2, big * 0.44, logo_color, pulse_color)
    return canvas.resize((px, px), Image.LANCZOS)


def splash_logo(px, color):
    big = px * SS
    canvas = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    # Đường nhịp tim trong suốt -> lộ màu nền splash.
    draw_logo(d, big / 2, big / 2, big * 0.78, color, (0, 0, 0, 0))
    return canvas.resize((px, px), Image.LANCZOS)


def save(img, *parts):
    path = os.path.join(RES, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    print("wrote", os.path.relpath(path, ROOT))


def main():
    if not os.path.isdir(RES):
        sys.exit("Không tìm thấy thư mục android res: " + RES)
    for name, k in DENSITIES.items():
        save(legacy_icon(int(48 * k)), f"mipmap-{name}", "ic_launcher.png")
        save(adaptive_foreground(int(108 * k)), f"mipmap-{name}", "ic_launcher_foreground.png")
        save(
            adaptive_foreground(int(108 * k), WHITE, (0, 0, 0, 0)),
            f"mipmap-{name}",
            "ic_launcher_monochrome.png",
        )
        save(splash_logo(int(120 * k), WHITE + ()), f"drawable-{name}", "splash_logo.png")
        save(
            splash_logo(int(120 * k), TEAL_NIGHT + (255,)),
            f"drawable-night-{name}",
            "splash_logo.png",
        )
    # Ảnh 512px để dùng cho báo cáo / slide / Google Play.
    preview = legacy_icon(512)
    out = os.path.join(ROOT, "docs", "assets", "app_icon_512.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    preview.save(out, optimize=True)
    print("wrote", os.path.relpath(out, ROOT))


if __name__ == "__main__":
    main()
