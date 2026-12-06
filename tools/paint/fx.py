"""Comic effect sprites for Roger's deaths: assets/sprites/fx.png (128x100).
Layout (x, y, w, h): splat (0,0,64,44); words ROW (0,44,40,14) BIFF (40,44,40,14) ZZZT (80,44,40,14);
clouds (0,58,40,32) (40,58,40,32) (80,58,40,32); dead Roger flat (0,90,30,10 .. see below); boots (32,90,14,8); stars (48,90,8,8) (56,90,8,8) (64,90,8,8)."""
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

YEL, RED, DRED, WHITE, OUT = (255, 232, 60), (206, 40, 40), (120, 16, 24), (250, 250, 250), (34, 22, 26)
FONT = "/usr/share/fonts/truetype/freefont/FreeSansBoldOblique.ttf"


def crisp_text(text, size, fill, edge, pad=2):
    f = ImageFont.truetype(FONT, size)
    m = Image.new("L", (size * len(text) + 8, size + 8), 0)
    ImageDraw.Draw(m).text((4, 0), text, font=f, fill=255)
    m = m.point(lambda v: 255 if v > 110 else 0)
    bb = m.getbbox()
    m = m.crop(bb)
    base = Image.new("L", (m.width + 2 * pad, m.height + 2 * pad), 0)
    base.paste(m, (pad, pad))
    edge_m = base.filter(ImageFilter.MaxFilter(3))
    out = Image.new("RGBA", base.size, (0, 0, 0, 0))
    out.paste(Image.new("RGBA", base.size, edge + (255,)), mask=edge_m)
    out.paste(Image.new("RGBA", base.size, fill + (255,)), mask=base)
    return out


def blob(w, h, seed, col, edge, spikes=0):
    rnd = random.Random(seed)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = w / 2, h / 2
    if spikes:
        pts = []
        for i in range(spikes * 2):
            a = i * np.pi / spikes
            r = (0.5 if i % 2 == 0 else 0.28) * (1 + rnd.uniform(-0.18, 0.18))
            pts.append((cx + np.cos(a) * w * r, cy + np.sin(a) * h * r))
        d.polygon(pts, fill=col, outline=edge)
    else:
        for _ in range(7):
            r = rnd.uniform(0.16, 0.26) * w
            x, y = cx + rnd.uniform(-0.28, 0.28) * w, cy + rnd.uniform(-0.25, 0.25) * h
            d.ellipse([x - r, y - r * 0.85, x + r, y + r * 0.85], fill=col, outline=edge)
        for _ in range(7):
            r = rnd.uniform(0.16, 0.26) * w
            x, y = cx + rnd.uniform(-0.28, 0.28) * w, cy + rnd.uniform(-0.25, 0.25) * h
            d.ellipse([x - r + 1, y - r * 0.85 + 1, x + r - 1, y + r * 0.85 - 1], fill=col)
        for _ in range(5):                                                   # scribble marks inside the cloud
            x, y = cx + rnd.uniform(-0.3, 0.3) * w, cy + rnd.uniform(-0.25, 0.25) * h
            d.arc([x - 4, y - 3, x + 4, y + 3], rnd.randint(0, 180), rnd.randint(200, 340), fill=(150, 154, 170))
    return img


def star(col):
    img = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for p in ((3, 0, 4, 7), (0, 3, 7, 4), (1, 1, 6, 6), (1, 6, 6, 1)):
        d.line([p[0], p[1], p[2], p[3]], fill=col)
    img.putpixel((3, 3), WHITE + (255,)); img.putpixel((4, 4), WHITE + (255,))
    return img


def build(path):
    sheet = Image.new("RGBA", (128, 100), (0, 0, 0, 0))
    sp = blob(64, 44, 5, RED, DRED, spikes=11)
    txt = crisp_text("SPLAT!", 17, YEL, DRED).rotate(12, expand=True, resample=Image.NEAREST)
    sp.alpha_composite(txt, ((64 - txt.width) // 2, (44 - txt.height) // 2))
    sheet.alpha_composite(sp, (0, 0))
    for i, w in enumerate(("ROW", "BIFF", "ZZZT")):
        t = crisp_text(w + "!", 11, YEL if w != "BIFF" else (255, 150, 150), DRED if w != "BIFF" else (110, 20, 60)).resize((40, 14), Image.NEAREST)
        sheet.alpha_composite(t, (i * 40, 44))
    for i in range(3):
        sheet.alpha_composite(blob(40, 32, 20 + i, WHITE, (90, 94, 110)), (i * 40, 58))
    sheet.alpha_composite(star((255, 220, 60)), (48, 90))
    sheet.alpha_composite(star((255, 90, 200)), (56, 90))
    sheet.alpha_composite(star((90, 230, 255)), (64, 90))
    boots = Image.new("RGBA", (14, 8), (0, 0, 0, 0))
    d = ImageDraw.Draw(boots)
    for x in (0, 8):
        d.rectangle([x, 0, x + 4, 4], fill=(22, 22, 30)); d.rectangle([x, 4, x + 5, 6], fill=(34, 34, 46)); d.point((x + 5, 5), fill=(22, 22, 30))
    sheet.alpha_composite(boots, (32, 90))
    sheet.save(path)
    return sheet


if __name__ == "__main__":
    sh = build("../../assets/sprites/fx.png")
    bg = Image.new("RGBA", sh.size, (60, 70, 90, 255)); bg.alpha_composite(sh)
    bg.resize((sh.width * 5, sh.height * 5), Image.NEAREST).save("/tmp/claude-0/s/884357399981/scratchpad/fx_preview.png")
