"""La TEXTURA del hilo (7-oct, 16.ª; Esteban: "no se siente como hilo"): un tramo de hilo de coser de algodón
rojo, de dos hebras torcidas, que se repite a lo largo (el juego la estira como cinta sobre la curva del hilo).
Lo que la hace hilo y no cuerda: las hebras en diagonal (la torsión), el brillo de cada vuelta del lado de la
lámpara, el surco oscuro entre hebras y el borde deshilachado (alfa que se va, con fibras sueltas).

Uso:  python herramientas/pintar_hilo.py   → art/objetos/hilo_textura.png (64×16; el largo es la "u")
"""
import os

import numpy as np
from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, K = 64, 16, 4
xs, ys = np.meshgrid(np.arange(W * K) / K, np.arange(H * K) / K)
v = (ys / H) * 2 - 1                     # -1 arriba (lado de la lámpara) .. 1 abajo
fase = (xs / W * 4.0 + (v + 1) * 0.5) * 2 * np.pi   # 4 vueltas por tramo, en diagonal
hebra = 0.5 + 0.5 * np.cos(fase)          # 1 = el lomo de una hebra, 0 = el surco entre hebras
redondo = np.sqrt(np.clip(1 - v ** 2, 0, 1))          # el hilo es cilíndrico
luz = 0.55 + 0.45 * np.clip(-v * 0.8 + 0.4, 0, 1)      # más luz arriba
base = np.array([0.66, 0.11, 0.08])
claro = np.array([0.92, 0.30, 0.24])
col = base[None, None, :] * (0.55 + 0.45 * hebra[..., None]) * (0.6 + 0.4 * redondo[..., None]) * luz[..., None]
brillo = (hebra > 0.82) & (v < 0.1)
col += (claro - base)[None, None, :] * (brillo * (hebra - 0.82) / 0.18 * 0.9)[..., None]
alfa = np.clip((1 - np.abs(v)) / 0.25, 0, 1) ** 0.8    # el borde: se va de a poco (pelusa)
rng = np.random.default_rng(7)
for _ in range(10):                       # fibras sueltas que asoman del borde
    x0 = rng.uniform(0, W * K)
    lado = rng.choice([-1, 1])
    largo = rng.uniform(1.5, 3.0) * K
    for t in np.linspace(0, 1, 40):
        x = int(x0 + t * largo) % (W * K)
        y = int((H * K) / 2 + lado * (H * K / 2 - 1 - t * 0.6 * K))
        if 0 <= y < H * K:
            alfa[y, x] = max(alfa[y, x], 0.5)
            col[y, x] = base * 1.15
img = np.dstack([np.clip(col, 0, 1), alfa])
im = Image.fromarray((img * 255).astype(np.uint8), "RGBA").resize((W, H), Image.LANCZOS)
im.save(os.path.join(RAIZ, "art", "objetos", "hilo_textura.png"))
print("hilo_textura.png", im.size)
