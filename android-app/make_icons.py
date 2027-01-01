"""Gera os ícones do app Crowley Tool (estilo neon verde sobre preto)."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent
DENSITIES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def find_font(size):
    for name in ("consolab.ttf", "arialbd.ttf", "segoeuib.ttf"):
        p = Path("C:/Windows/Fonts") / name
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def render(size):
    s = 4  # supersampling
    n = size * s
    img = Image.new("RGBA", (n, n), (0, 0, 0, 255))
    d = ImageDraw.Draw(img)

    pad = int(n * 0.06)
    radius = int(n * 0.20)
    # fundo com leve gradiente radial verde
    glow = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for i in range(24, 0, -1):
        a = int(34 * (i / 24) ** 2)
        m = int(n * 0.42 * (i / 24))
        gd.ellipse((n // 2 - m, n // 2 - m, n // 2 + m, n // 2 + m), fill=(0, 255, 65, a))
    img = Image.alpha_composite(img, glow)
    d = ImageDraw.Draw(img)

    # moldura neon
    for w, col in ((int(n * 0.075), (0, 120, 40, 110)), (int(n * 0.042), (0, 255, 65, 255))):
        d.rounded_rectangle((pad, pad, n - pad, n - pad), radius=radius, outline=col, width=w)

    # letra C com brilho
    font = find_font(int(n * 0.58))
    txt = "C"
    bbox = d.textbbox((0, 0), txt, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (n - tw) // 2 - bbox[0]
    ty = (n - th) // 2 - bbox[1] - int(n * 0.03)

    layer = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.text((tx, ty), txt, font=font, fill=(0, 255, 65, 255))
    blur = layer.filter(ImageFilter.GaussianBlur(int(n * 0.045)))
    img = Image.alpha_composite(img, blur)
    img = Image.alpha_composite(img, blur)
    d = ImageDraw.Draw(img)
    d.text((tx, ty), txt, font=font, fill=(0, 255, 65, 255))
    d.text((tx, ty), txt, font=font, fill=(170, 255, 195, 90))

    # underline "://"
    lw = int(n * 0.26)
    ly = int(n * 0.78)
    lx = (n - lw) // 2
    lh = max(2, int(n * 0.035))
    d.rounded_rectangle((lx, ly, lx + lw, ly + lh), radius=lh // 2, fill=(0, 255, 65, 255))

    return img.resize((size, size), Image.LANCZOS)


def main():
    for dens, size in DENSITIES.items():
        out = ROOT / "res" / f"mipmap-{dens}" / "ic_launcher.png"
        out.parent.mkdir(parents=True, exist_ok=True)
        render(size).save(out, "PNG")
        print("gerado", out.relative_to(ROOT), size)
    render(512).save(ROOT / "icon-512.png", "PNG")
    print("gerado icon-512.png")


if __name__ == "__main__":
    main()
