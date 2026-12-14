#!/usr/bin/env python3
# =====================================================================
#  generar_imagenes.py  -  Ilustraciones originales de los capítulos 2 y 3
#  Dibuja con código (Pillow + numpy) las 4 imágenes de imagenes/.
#  Son obras originales del proyecto: no usan fotos ni material de terceros.
#  Uso:  python3 herramientas_arte/generar_imagenes.py
# =====================================================================
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 1280, 720
SALIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "imagenes")


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a)))


def degradado(arriba, abajo, y0=0, y1=H):
    ys = np.linspace(0.0, 1.0, H)[:, None, None]
    ys = np.clip((ys * H - y0) / max(1, (y1 - y0)), 0, 1)
    a = np.array(arriba, dtype=np.float32)[None, None, :]
    b = np.array(abajo, dtype=np.float32)[None, None, :]
    arr = (a + (b - a) * ys) * np.ones((H, W, 1), dtype=np.float32)
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8), "RGB").convert("RGBA")


def cresta(base, amp, rugosidad, semilla, pasos=8):
    # Línea de montaña por desplazamiento del punto medio
    rnd = random.Random(semilla)
    n = 2 ** pasos
    alt = [0.0] * (n + 1)
    alt[0] = rnd.uniform(-amp, amp)
    alt[n] = rnd.uniform(-amp, amp)
    paso = n
    esc = amp
    while paso > 1:
        mitad = paso // 2
        for i in range(mitad, n, paso):
            alt[i] = (alt[i - mitad] + alt[i + mitad]) / 2 + rnd.uniform(-esc, esc)
        esc *= rugosidad
        paso = mitad
    xs = np.linspace(0, W, n + 1)
    return [(float(x), base + a) for x, a in zip(xs, alt)]


def capa_montana(img, base, amp, rug, semilla, color, niebla_color, mezcla):
    d = ImageDraw.Draw(img)
    pts = cresta(base, amp, rug, semilla)
    col = tuple(int(c) for c in lerp(color, niebla_color, mezcla)) + (255,)
    d.polygon(pts + [(W, H), (0, H)], fill=col)
    # lado en sombra: franjas diagonales oscuras para dar volumen
    sombra = tuple(int(c * 0.82) for c in col[:3]) + (90,)
    capa = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ds = ImageDraw.Draw(capa)
    for i in range(0, len(pts) - 2, 3):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        if y1 > y0:
            ds.polygon([(x0, y0), (x1, y1), (x1 + 30, H), (x0 + 30, H)], fill=sombra)
    mascara = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mascara).polygon(pts + [(W, H), (0, H)], fill=255)
    capa.putalpha(Image.fromarray(np.minimum(np.array(capa.split()[3]), np.array(mascara))))
    img.alpha_composite(capa)
    return pts


def niebla(img, y, alto, alfa, desenfoque=40, color=(235, 240, 245), cantidad=7, semilla=1):
    rnd = random.Random(semilla)
    capa = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(capa)
    for _ in range(cantidad):
        cx = rnd.uniform(-100, W + 100)
        rx = rnd.uniform(200, 460)
        ry = alto * rnd.uniform(0.5, 1.0)
        d.ellipse([cx - rx, y - ry, cx + rx, y + ry], fill=color + (int(255 * alfa),))
    capa = capa.filter(ImageFilter.GaussianBlur(desenfoque))
    img.alpha_composite(capa)


def resplandor(img, cx, cy, radio, color, fuerza=1.0):
    ys, xs = np.mgrid[0:H, 0:W]
    d = np.sqrt((xs - cx) ** 2 + (ys - cy) ** 2) / radio
    a = np.clip(1.0 - d, 0, 1) ** 2 * fuerza
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    arr[..., 0], arr[..., 1], arr[..., 2] = color
    arr[..., 3] = (a * 255).astype(np.uint8)
    img.alpha_composite(Image.fromarray(arr, "RGBA"))


def vineta(img, fuerza=0.65):
    ys, xs = np.mgrid[0:H, 0:W]
    d = np.sqrt(((xs - W / 2) / (W / 2)) ** 2 + ((ys - H / 2) / (H / 2)) ** 2)
    a = np.clip((d - 0.55) / 0.9, 0, 1) * fuerza
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    arr[..., 3] = (a * 255).astype(np.uint8)
    img.alpha_composite(Image.fromarray(arr, "RGBA"))


def grano(img, fuerza=7, semilla=5):
    rnd = np.random.RandomState(semilla)
    ruido = rnd.normal(0, fuerza, (H, W, 1)).astype(np.float32)
    arr = np.array(img.convert("RGB"), dtype=np.float32) + ruido
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8), "RGB")


def estrellas(img, cantidad, ymax, semilla=3):
    rnd = random.Random(semilla)
    d = ImageDraw.Draw(img)
    for _ in range(cantidad):
        x, y = rnd.uniform(0, W), rnd.uniform(0, ymax)
        r = rnd.choice([1, 1, 1, 2])
        a = rnd.randint(120, 255)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 250, 230, a))


def chakana(img, cx, cy, tam, color, brillo=True):
    # Cruz escalonada andina (chakana)
    u = tam / 4.0
    pts = [(-1, -3), (1, -3), (1, -2), (2, -2), (2, -1), (3, -1), (3, 1), (2, 1), (2, 2), (1, 2), (1, 3),
           (-1, 3), (-1, 2), (-2, 2), (-2, 1), (-3, 1), (-3, -1), (-2, -1), (-2, -2), (-1, -2)]
    poli = [(cx + x * u, cy + y * u) for x, y in pts]
    if brillo:
        resplandor(img, cx, cy, tam * 2.6, color, 0.55)
    d = ImageDraw.Draw(img)
    d.polygon(poli, fill=color + (235,))
    interior = [(cx + x * u * 0.55, cy + y * u * 0.55) for x, y in pts]
    d.polygon(interior, outline=(60, 35, 10, 200), width=3)
    d.ellipse([cx - u * 0.55, cy - u * 0.55, cx + u * 0.55, cy + u * 0.55], fill=(60, 35, 10, 255))
    d.ellipse([cx - u * 0.28, cy - u * 0.28, cx + u * 0.28, cy + u * 0.28], fill=color + (255,))


def frailejon(d, x, y, esc, color):
    # Planta de páramo: tallo con roseta de hojas
    d.rectangle([x - 4 * esc, y - 46 * esc, x + 4 * esc, y], fill=color)
    for i in range(11):
        ang = math.radians(-170 + i * 16)
        d.line([x, y - 46 * esc, x + math.cos(ang) * 40 * esc, y - 46 * esc + math.sin(ang) * 28 * esc], fill=color, width=max(2, int(4 * esc)))


def condor(d, x, y, esc, color=(20, 25, 30, 255)):
    pts_izq = [(x, y), (x - 30 * esc, y - 10 * esc), (x - 62 * esc, y - 2 * esc), (x - 44 * esc, y + 4 * esc), (x - 20 * esc, y + 2 * esc)]
    pts_der = [(x, y), (x + 30 * esc, y - 10 * esc), (x + 62 * esc, y - 2 * esc), (x + 44 * esc, y + 4 * esc), (x + 20 * esc, y + 2 * esc)]
    d.polygon(pts_izq, fill=color)
    d.polygon(pts_der, fill=color)
    d.ellipse([x - 5 * esc, y - 4 * esc, x + 5 * esc, y + 6 * esc], fill=color)


# ---------------------------------------------------------------------
#  1. Panorámica de los Llanganates (capítulo 2, escena 2)
# ---------------------------------------------------------------------
def panoramica():
    img = degradado((70, 105, 128), (226, 224, 204), 0, 400)
    resplandor(img, 780, 330, 420, (255, 236, 190), 0.55)
    nb = (214, 222, 228)
    capa_montana(img, 300, 70, 0.55, 11, (150, 168, 188), nb, 0.30)
    niebla(img, 330, 40, 0.30, 30, semilla=2)
    capa_montana(img, 350, 90, 0.55, 12, (104, 128, 150), nb, 0.30)
    niebla(img, 385, 45, 0.34, 34, semilla=3)
    capa_montana(img, 410, 80, 0.55, 13, (70, 98, 112), nb, 0.22)
    niebla(img, 440, 50, 0.40, 36, semilla=4)
    # Laguna helada (con reflejo de las montañas)
    laguna = Image.new("L", (W, H), 0)
    ImageDraw.Draw(laguna).polygon([(150, 520), (330, 478), (640, 466), (980, 480), (1130, 524), (900, 560), (420, 562)], fill=255)
    reflejo = img.crop((0, 300, W, 466)).transpose(Image.FLIP_TOP_BOTTOM).resize((W, 166)).filter(ImageFilter.GaussianBlur(3))
    agua = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    agua.paste(degradado((88, 140, 150), (40, 88, 104), 466, 562).crop((0, 440, W, 606)), (0, 440))
    agua.alpha_composite(Image.new("RGBA", (W, H), (0, 0, 0, 0)))
    ref_full = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ref_full.paste(reflejo.convert("RGBA"), (0, 466))
    ref_full.putalpha(Image.eval(laguna, lambda v: int(v * 0.55)))
    laguna = laguna.filter(ImageFilter.GaussianBlur(2))
    agua.putalpha(laguna)
    img.alpha_composite(agua)
    img.alpha_composite(ref_full)
    niebla(img, 500, 40, 0.40, 28, semilla=5)
    # Barrancos: paredes oscuras de roca en los costados, con vetas recortadas a su forma
    def acantilado(puntos, semilla):
        rnd = random.Random(semilla)
        borde = []
        for (x0, y0), (x1, y1) in zip(puntos, puntos[1:]):
            for k in range(8):
                t = k / 8.0
                borde.append((x0 + (x1 - x0) * t + rnd.uniform(-7, 7), y0 + (y1 - y0) * t + rnd.uniform(-7, 7)))
        borde.append(puntos[-1])
        mascara = Image.new("L", (W, H), 0)
        ImageDraw.Draw(mascara).polygon(borde, fill=255)
        roca = Image.new("RGBA", (W, H), (26, 32, 36, 255))
        dr = ImageDraw.Draw(roca)
        for k in range(-20, 60):
            x0 = k * 22
            dr.line([(x0, 0), (x0 + 120, H)], fill=(52, 60, 64, 255), width=3)
            dr.line([(x0 + 9, 0), (x0 + 129, H)], fill=(16, 20, 24, 255), width=2)
        roca.putalpha(mascara)
        img.alpha_composite(roca)
    acantilado([(0, 180), (110, 250), (230, 360), (340, 450), (420, 540), (330, 630), (150, 700), (0, 720)], 21)
    acantilado([(W, 150), (1160, 240), (1060, 350), (980, 440), (930, 530), (1010, 620), (1140, 700), (W, 720)], 22)
    d = ImageDraw.Draw(img)
    # Páramo en primer plano
    d.polygon([(0, 640), (300, 600), (700, 620), (1000, 596), (W, 630), (W, H), (0, H)], fill=(46, 56, 36, 255))
    rnd = random.Random(8)
    for _ in range(14):
        frailejon(d, rnd.uniform(380, 900), rnd.uniform(625, 700), rnd.uniform(0.7, 1.25), (22, 30, 20, 255))
    condor(d, 860, 150, 1.0)
    condor(d, 1010, 210, 0.7)
    niebla(img, 600, 50, 0.30, 36, semilla=6)
    vineta(img, 0.5)
    return grano(img)


# ---------------------------------------------------------------------
#  2. Portadas
# ---------------------------------------------------------------------
def portada_cap2():
    img = degradado((12, 24, 36), (70, 104, 112), 0, 520)
    estrellas(img, 140, 330, 4)
    resplandor(img, 640, 230, 380, (255, 214, 120), 0.45)
    chakana(img, 640, 220, 150, (244, 200, 90))
    nb = (110, 140, 150)
    capa_montana(img, 440, 80, 0.55, 31, (52, 80, 96), nb, 0.40)
    niebla(img, 470, 40, 0.30, 34, semilla=7)
    capa_montana(img, 520, 70, 0.55, 32, (30, 52, 62), nb, 0.25)
    niebla(img, 560, 40, 0.34, 34, semilla=8)
    capa_montana(img, 610, 55, 0.55, 33, (14, 28, 34), nb, 0.10)
    niebla(img, 680, 40, 0.30, 36, semilla=9)
    vineta(img, 0.7)
    return grano(img)


def portada_cap3():
    img = degradado((24, 18, 52), (232, 120, 70), 0, 540)
    estrellas(img, 90, 260, 6)
    resplandor(img, 640, 560, 520, (255, 150, 60), 0.55)
    chakana(img, 640, 200, 140, (244, 200, 90))
    nb = (200, 110, 90)
    capa_montana(img, 470, 70, 0.55, 41, (84, 52, 88), nb, 0.30)
    capa_montana(img, 560, 60, 0.55, 42, (44, 30, 56), nb, 0.18)
    d = ImageDraw.Draw(img)
    # Campamento lejano: fogata y siluetas
    d.polygon([(0, 640), (W, 624), (W, H), (0, H)], fill=(20, 14, 20, 255))
    for x, esc in ((470, 0.55), (560, 0.62), (720, 0.6), (810, 0.55), (640, 0.7)):
        d.rectangle([x - 6 * esc * 2, 600 - 60 * esc, x + 6 * esc * 2, 640], fill=(12, 8, 12, 255))
        d.ellipse([x - 7 * esc * 1.6, 600 - 86 * esc, x + 7 * esc * 1.6, 600 - 60 * esc], fill=(12, 8, 12, 255))
    resplandor(img, 640, 628, 150, (255, 190, 90), 0.9)
    vineta(img, 0.7)
    return grano(img)


# ---------------------------------------------------------------------
#  3. Rumiñahui y sus guerreros junto a la fogata (capítulo 3, escena 2)
# ---------------------------------------------------------------------
def figura(d, x, base, esc, quien):
    s = esc
    piel = (150, 100, 66, 255)
    oscuro = (22, 14, 12, 255)
    def R(x0, y0, x1, y1, c):
        d.rectangle([x + x0 * s, base + y0 * s, x + x1 * s, base + y1 * s], fill=c)
    def C(cx, cy, r, c):
        d.ellipse([x + (cx - r) * s, base + (cy - r) * s, x + (cx + r) * s, base + (cy + r) * s], fill=c)
    def P(pts, c):
        d.polygon([(x + px * s, base + py * s) for px, py in pts], fill=c)
    def L(x0, y0, x1, y1, c, w):
        d.line([(x + x0 * s, base + y0 * s), (x + x1 * s, base + y1 * s)], fill=c, width=max(1, int(w * s)))
    R(-11, -38, -2, 0, piel); R(2, -38, 11, 0, piel)          # piernas
    R(-12, -6, -1, 0, oscuro); R(1, -6, 12, 0, oscuro)         # sandalias
    if quien == "rumi":
        ropa = (130, 44, 150, 255); oro = (244, 200, 60, 255)
        R(-17, -88, 17, -36, ropa); R(-17, -44, 17, -36, oro)
        C(0, -99, 13, piel); C(0, -104, 15, oscuro)
        R(-15, -111, 15, -105, oro)
        P([(-5, -111), (0, -140), (6, -111)], (210, 40, 40, 255))
        P([(-12, -111), (-24, -134), (-6, -111)], (210, 40, 40, 255))
        P([(12, -111), (24, -134), (6, -111)], (210, 40, 40, 255))
        L(30, -10, 30, -136, (110, 74, 38, 255), 4); P([(26, -136), (34, -136), (30, -156)], oro)
        C(-26, -62, 15, oro); C(-26, -62, 9, ropa)
        R(17, -86, 26, -56, piel)
    elif quien == "waman":
        ropa = (190, 46, 38, 255); oro = (244, 200, 60, 255)
        R(-17, -88, 17, -36, ropa); R(-17, -44, 17, -36, oro)
        C(0, -99, 13, piel); C(0, -104, 15, oscuro)
        R(-14, -110, 14, -105, (220, 60, 50, 255))
        P([(-9, -112), (-2, -128), (5, -112)], (220, 60, 50, 255))
        L(32, -8, 32, -128, (110, 74, 38, 255), 4); P([(28, -128), (36, -128), (32, -148)], (210, 214, 222, 255))
        C(-28, -62, 18, (110, 74, 38, 255)); C(-28, -62, 14, ropa); C(-28, -62, 5, oro)
        R(-30, -77, -26, -47, oro); R(-43, -64, -13, -60, oro)
        R(17, -86, 26, -56, piel)
    elif quien == "puma":
        ropa = (24, 130, 108, 255); oro = (244, 200, 60, 255)
        R(-17, -88, 17, -36, (60, 90, 70, 255))
        P([(-22, -90), (22, -90), (27, -48), (-27, -48)], ropa)
        R(-27, -62, 27, -57, oro); R(-27, -53, 27, -50, (200, 50, 50, 255))
        C(0, -99, 13, piel); C(0, -104, 15, oscuro)
        for k, col in enumerate([(220, 60, 60, 255), (60, 200, 170, 255), (244, 200, 60, 255)]):
            P([(-8 + k * 8, -112), (-12 + k * 8, -134), (-4 + k * 8, -112)], col)
        L(32, -4, 32, -134, (110, 74, 38, 255), 4)
        C(32, -140, 9, (80, 235, 205, 255)); C(32, -140, 4, (235, 255, 250, 255))
        R(17, -86, 26, -56, piel)
    else:  # kuntur
        cuero = (112, 70, 36, 255)
        R(-17, -88, 17, -36, (170, 110, 40, 255))
        R(-17, -88, 17, -50, cuero)
        L(-16, -88, 16, -50, (40, 24, 12, 255), 5)
        C(0, -99, 13, piel); C(0, -104, 15, oscuro)
        R(-23, -112, 23, -106, cuero); R(-13, -128, 13, -112, cuero); R(-13, -118, 13, -114, (40, 24, 12, 255))
        R(-12, -90, 12, -85, (200, 60, 50, 255))
        L(30, -62, 52, -92, (200, 170, 110, 255), 2); C(54, -95, 6, (140, 140, 150, 255))
        R(17, -86, 26, -56, piel)


def fogata_escena():
    img = degradado((16, 18, 44), (96, 52, 70), 0, 420)
    estrellas(img, 160, 300, 9)
    nb = (80, 50, 80)
    capa_montana(img, 330, 70, 0.55, 51, (34, 36, 70), nb, 0.30)
    capa_montana(img, 400, 55, 0.55, 52, (22, 24, 48), nb, 0.18)
    d = ImageDraw.Draw(img)
    d.polygon([(0, 436), (W, 420), (W, H), (0, H)], fill=(34, 24, 26, 255))
    # Tiendas al fondo
    for tx, esc in ((140, 1.0), (1130, 1.1)):
        d.polygon([(tx - 90 * esc, 420), (tx + 90 * esc, 420), (tx, 300)], fill=(58, 38, 40, 255))
        d.polygon([(tx - 24 * esc, 420), (tx + 24 * esc, 420), (tx, 354)], fill=(20, 12, 14, 255))
    resplandor(img, 640, 400, 560, (255, 140, 50), 0.75)
    d = ImageDraw.Draw(img)
    # Figuras alrededor del fuego (de izquierda a derecha)
    figura(d, 360, 400, 1.18, "waman")
    figura(d, 500, 424, 1.30, "rumi")
    figura(d, 800, 424, 1.20, "puma")
    figura(d, 930, 402, 1.15, "kuntur")
    resplandor(img, 640, 420, 330, (255, 160, 70), 0.55)
    d = ImageDraw.Draw(img)
    # Fogata
    d.line([(588, 438), (692, 420)], fill=(70, 42, 20, 255), width=14)
    d.line([(692, 438), (588, 420)], fill=(54, 32, 16, 255), width=14)
    for k, (ax, ay, col) in enumerate([(0, 100, (255, 120, 30, 255)), (-26, 70, (255, 150, 40, 255)), (26, 76, (255, 150, 40, 255)), (0, 60, (255, 215, 110, 255))]):
        d.polygon([(640 + ax - 34 + k * 3, 428), (640 + ax + 34 - k * 3, 428), (640 + ax, 428 - ay)], fill=col)
    for i in range(26):
        rnd = random.Random(i)
        x = 640 + rnd.uniform(-60, 60); y = 330 - rnd.uniform(0, 160)
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(255, 190, 90, rnd.randint(120, 255)))
    resplandor(img, 640, 400, 220, (255, 200, 120), 0.6)
    vineta(img, 0.6)
    return grano(img)


if __name__ == "__main__":
    os.makedirs(SALIDA, exist_ok=True)
    for nombre, f in (("panoramica_llanganates.png", panoramica), ("portada_capitulo2.png", portada_cap2),
                      ("portada_capitulo3.png", portada_cap3), ("fogata_juramento.png", fogata_escena)):
        f().save(os.path.join(SALIDA, nombre), optimize=True)
        print("OK", nombre)
