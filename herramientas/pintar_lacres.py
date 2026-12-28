"""Uso: python pintar_lacres.py   (desde cualquier carpeta)
Hace los sellos de cera de las cartas (art/objetos/lacres/*.png), 256×256, con el centro del disco en el centro de la imagen
(así el juego los puede girar):
  · general.png: el sello de todas las cartas (el del buzón que pintó Esteban, recortado y centrado).
  · uno por emblema: la misma cera en blanco (herramientas/_arte_lacres/sello_en_blanco.png) con el emblema estampado en relieve.
El juego elige el que dice el campo `sello:` del sobre de la carta (datos/cartas/*.txt); sin ese campo, el general."""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FUENTES = os.path.join(RAIZ, 'herramientas', '_arte_lacres')
SALIDA = os.path.join(RAIZ, 'art', 'objetos', 'lacres')
CX, CY, R = 712, 566, 285          # el disco interior del sello, en el lienzo de las fuentes (1393×1129)
MITAD = 470                        # lo que se recorta alrededor del centro del disco
TAM = 256
FUENTE_LETRAS = 'C:/Windows/Fonts/timesbd.ttf'


def recortar(img: Image.Image) -> Image.Image:
    return img.crop((CX - MITAD, CY - MITAD, CX + MITAD, CY + MITAD))


def relieve(base: Image.Image, mascara: Image.Image) -> Image.Image:
    """Estampa la máscara en relieve: la luz viene de arriba a la izquierda (como en el resto del juego)."""
    m = np.array(mascara).astype(np.float32) / 255.0
    alto = ndimage.gaussian_filter(m, 7.0) * 1.0
    gy, gx = np.gradient(alto)
    sombreado = (gx + gy) * 0.7 * 46.0                # + lo que mira a la lámpara, − lo que le da la espalda
    caida = np.clip(np.roll(np.roll(ndimage.gaussian_filter(m, 5.0), 9, 0), 9, 1) - m, 0, 1)   # la sombra que cae abajo a la derecha
    arr = np.array(base).astype(np.float32)
    for ch, luz in enumerate((232.0, 132.0, 124.0)):
        v = arr[:, :, ch]
        v = v * (1.0 - 0.42 * caida)
        pos = np.clip(sombreado, 0, 1)
        neg = np.clip(-sombreado, 0, 1)
        v = v * (1.0 - 0.60 * neg) + luz * 0.40 * pos
        v = v * (1.0 + 0.07 * m)                      # la meseta apenas más clara
        arr[:, :, ch] = v
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8))


# ---- los emblemas (máscaras en el lienzo de 940×940 del recorte; el centro es el centro del disco) ----
N = 2 * MITAD


def lienzo() -> Image.Image:
    return Image.new('L', (N, N), 0)


def letra(txt: str) -> Image.Image:
    m = lienzo()
    d = ImageDraw.Draw(m)
    f = ImageFont.truetype(FUENTE_LETRAS, 400)
    bb = d.textbbox((0, 0), txt, font=f)
    d.text((MITAD - (bb[0] + bb[2]) / 2, MITAD - (bb[1] + bb[3]) / 2 - 8), txt, font=f, fill=255)
    return m


def birrete() -> Image.Image:
    m = lienzo(); d = ImageDraw.Draw(m)
    c = MITAD
    d.polygon([(c, c - 135), (c + 215, c - 20), (c, c + 95), (c - 215, c - 20)], fill=255)          # el tablero
    d.polygon([(c - 120, c + 20), (c - 120, c + 125), (c, c + 175), (c + 120, c + 125), (c + 120, c + 20), (c, c + 80)], fill=255)   # el casquete
    d.line([(c + 190, c - 5), (c + 190, c + 130)], fill=255, width=26)                               # la borla
    d.ellipse((c + 162, c + 118, c + 218, c + 175), fill=255)
    return m


def escudo() -> Image.Image:
    m = lienzo(); d = ImageDraw.Draw(m)
    c = MITAD
    pts = [(c - 150, c - 170), (c + 150, c - 170), (c + 150, c + 10), (c + 95, c + 105), (c, c + 185), (c - 95, c + 105), (c - 150, c + 10)]
    d.polygon(pts, fill=255)
    d.polygon([(c - 105, c - 125), (c + 105, c - 125), (c + 105, c), (c + 62, c + 75), (c, c + 128), (c - 62, c + 75), (c - 105, c)], fill=0)   # el hueco
    d.rectangle((c - 16, c - 112, c + 16, c + 95), fill=255)                                        # la cruz
    d.rectangle((c - 80, c - 52, c + 80, c - 20), fill=255)
    return m


def rayo() -> Image.Image:
    m = lienzo(); d = ImageDraw.Draw(m)
    c = MITAD
    d.polygon([(c + 40, c - 190), (c - 120, c + 25), (c - 15, c + 25), (c - 70, c + 190), (c + 135, c - 50), (c + 20, c - 50), (c + 95, c - 190)], fill=255)
    return m


EMBLEMAS = {
    'birrete': birrete, 'escudo': escudo, 'rayo': rayo,
    'm': lambda: letra('M'), 'o': lambda: letra('O'), 'j': lambda: letra('J'), 'p': lambda: letra('P'), 'e': lambda: letra('E'),
}


def main() -> None:
    os.makedirs(SALIDA, exist_ok=True)
    general = Image.open(os.path.join(FUENTES, 'sello_general.png')).convert('RGBA')
    blanco = Image.open(os.path.join(FUENTES, 'sello_en_blanco.png')).convert('RGBA')
    recortar(general).resize((TAM, TAM), Image.LANCZOS).save(os.path.join(SALIDA, 'general.png'))
    base = recortar(blanco)
    for nombre, hacer in EMBLEMAS.items():
        sello = relieve(base, hacer())
        sello.resize((TAM, TAM), Image.LANCZOS).save(os.path.join(SALIDA, nombre + '.png'))
    print('lacres en', SALIDA, ':', ['general'] + list(EMBLEMAS))


main()
