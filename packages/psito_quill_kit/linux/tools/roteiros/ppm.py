"""Lê os PPMs que o passo dump do lok_script grava (M6, M7)."""
import os


def read(path):
    with open(path, 'rb') as f:
        data = f.read()
    # Cabeçalho P6: "P6\n<w> <h>\n255\n"
    parts = data.split(b'\n', 3)
    w, h = map(int, parts[1].split())
    return w, h, parts[3]


def tiles(folder):
    for name in sorted(os.listdir(folder)):
        if name.endswith('.ppm'):
            yield name, read(os.path.join(folder, name))
