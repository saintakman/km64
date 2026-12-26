"""Oyunun ekran görüntüsünü noktalı baskılı gazete fotoğrafına çevirir (saydam zemin, koyu mürekkep) ve kâğıt lekesini üretir.
Çalıştırma: python3 tools/gazete_fotografi.py goruntu.png assets/newspaper/korvan.png [--kagit assets/newspaper/kagit.png]"""
import argparse

import numpy as np
from PIL import Image, ImageFilter, ImageOps

WIDTH = 900
CELL = 4  # nokta aralığı, piksel
INK = (31, 27, 23)


def halftone(source: str, target: str) -> None:
    image = Image.open(source).convert("L")
    height = WIDTH * image.height // image.width
    tone = np.asarray(ImageOps.autocontrast(image.resize((WIDTH, height)), cutoff=2)) / 255.0
    y, x = np.mgrid[0:height, 0:WIDTH] * (np.pi / CELL * 0.7071)
    screen = (np.cos(x + y) + np.cos(x - y)) / 4 + 0.5
    out = np.zeros((height, WIDTH, 4), np.uint8)
    out[..., :3] = INK
    out[..., 3] = np.clip((screen - tone) * 6 + 0.5, 0, 1) * 235
    Image.fromarray(out).save(target)


def paper(target: str) -> None:
    random = np.random.default_rng(3)
    grain = Image.fromarray(random.integers(0, 255, (360, 640), np.uint8)).filter(ImageFilter.GaussianBlur(0.7))
    stain = Image.fromarray(random.integers(0, 255, (12, 21), np.uint8)).resize((640, 360), Image.BICUBIC)
    mix = (np.asarray(grain) / 510.0) + (np.asarray(stain) / 510.0)
    out = np.zeros((360, 640, 4), np.uint8)
    out[..., :3] = (70, 48, 20)
    out[..., 3] = np.clip((mix - 0.45) * 60, 0, 16)
    Image.fromarray(out).save(target)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source")
    parser.add_argument("target")
    parser.add_argument("--kagit")
    options = parser.parse_args()
    halftone(options.source, options.target)
    if options.kagit:
        paper(options.kagit)
