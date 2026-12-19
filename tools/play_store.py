"""Google Play graphics for Cheese Guard.

    godot --path . --resolution 1920x1080 -- --autotest --lang=en ; cp renders/game/*.png renders/store_en/
    godot --path . --resolution 1920x1080 -- --autotest --lang=ru ; cp renders/game/*.png renders/store_ru/
    python tools/play_store.py
Output: store/play/ — icon_512.png, feature_en/ru.png (1024x500), en_1..8.png / ru_1..8.png (1920x1080).
"""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ROOT, "store", "play")
FONT = os.path.join(ROOT, "assets", "fonts", "Rubik.ttf")
ORDER = ["04_cheese_closeup", "05_slam", "08_king", "06_cards", "03_eating", "01_menu", "09_game_over", "12_achievements"]


def font(size, var="Bold"):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_name(var)
    except Exception:
        pass
    return f


def to_1080p(im):
    """The window may be clipped by the taskbar (1920x1055): crop to 16:9 and scale back to 1920x1080."""
    im = im.convert("RGB")
    w, h = im.size
    if (w, h) != (1920, 1080):
        nw = round(h * 16 / 9)
        x = (w - nw) // 2
        im = im.crop((x, 0, x + nw, h)).resize((1920, 1080), Image.LANCZOS)
    return im


def banner(lang):
    src = to_1080p(Image.open(os.path.join(ROOT, "renders", "store_en", "04_cheese_closeup.png")))
    # 1024x500 = 2.048:1 -> take a 1850x903 band clear of the HUD pills in the corners
    img = src.crop((70, 110, 1920, 110 + 903)).resize((1024, 500), Image.LANCZOS)
    shade = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(shade)
    for x in range(1024):
        d.line([(x, 0), (x, 500)], fill=int(225 * max(0.0, 1 - x / 600) ** 1.3))
    img = Image.composite(Image.new("RGB", img.size, (60, 24, 10)), img, shade)
    d = ImageDraw.Draw(img)
    if lang == "ru":
        title, sub = ["СЫРНАЯ", "ОБОРОНА"], ["Хватай тапок —", "мыши лезут к сыру!"]
    else:
        title, sub = ["CHEESE", "GUARD"], ["Grab the slipper:", "the mice want the cheese!"]
    f1, f2 = font(86, "Black"), font(34, "Bold")
    x = 50
    y = 92
    for line in title:
        d.text((x, y), line, font=f1, fill=(255, 205, 60), stroke_width=5, stroke_fill=(70, 30, 8))
        y += 96
    d.rectangle((x + 4, y + 14, x + 120, y + 20), fill=(214, 60, 46))
    y += 40
    for line in sub:
        d.text((x + 4, y), line, font=f2, fill=(255, 246, 228), stroke_width=2, stroke_fill=(50, 20, 6))
        y += 44
    img.save(os.path.join(OUT, "feature_%s.png" % lang))


def screenshots(lang):
    for i, name in enumerate(ORDER, 1):
        src = os.path.join(ROOT, "renders", "store_" + lang, name + ".png")
        if not os.path.exists(src):
            print("missing", src)
            continue
        to_1080p(Image.open(src)).save(os.path.join(OUT, "%s_%d.png" % (lang, i)))


def icon():
    im = Image.open(os.path.join(ROOT, "assets", "ui", "icon.png")).convert("RGBA").resize((512, 512), Image.LANCZOS)
    im.save(os.path.join(OUT, "icon_512.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    icon()
    for lang in ("en", "ru"):
        banner(lang)
        screenshots(lang)
    print(sorted(os.listdir(OUT)))
