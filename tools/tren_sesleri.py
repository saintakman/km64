"""Trenin ve yolun seslerini üretir (assets/audio/train/*.ogg): adım, tahta gıcırtısı, ray, rüzgâr, kapı ardı mırıltısı, hoparlör anonsu.
Gerekenler: python3, numpy, ffmpeg. Çalıştırma (proje kökünden): python3 tools/tren_sesleri.py, ardından godot --headless --import.
Düz gürültü kullanılmaz: her ses, vurulan ya da sürtünen cismin kendi titreşim perdelerinden kurulur."""
import os
import subprocess
import wave

import numpy as np

import gar_sesleri as gar

RATE = 44100
OUT = "assets/audio/train/"
rng = np.random.default_rng(761)


def modes(seconds, tones):
    """Vurulan cisim: (perde, sönme süresi, güç) listesi."""
    t = np.arange(int(seconds * RATE)) / RATE
    out = np.zeros_like(t)
    for pitch, decay, gain in tones:
        out += np.sin(2 * np.pi * pitch * t + rng.uniform(0, 6.28)) * np.exp(-t / decay) * gain
    return out * np.minimum(t * 900, 1)


def add(buffer, at, sound, gain=1.0):
    start = int(at * RATE)
    size = min(len(sound), len(buffer) - start)
    if size > 0:
        buffer[start:start + size] += sound[:size] * gain


def save(name, sound, peak=0.7, quality=4, rate=RATE):
    sound = sound / np.max(np.abs(sound)) * peak
    os.makedirs(OUT, exist_ok=True)
    temp = "/tmp/%s.wav" % name
    with wave.open(temp, "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(rate)
        f.writeframes((sound * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", temp, "-c:a", "libvorbis", "-q:a", str(quality), OUT + name + ".ogg"], check=True)
    os.remove(temp)


def step_wood(pitch):
    """Tahta döşemede bot: önce topuk, sonra taban; altında boş döşemenin tok sesi."""
    out = np.zeros(int(0.42 * RATE))
    for at, force in ((0.012, 1.0), (0.085, 0.45)):
        add(out, at, modes(0.3, [(pitch, 0.055, 1.0), (pitch * 2.32, 0.03, 0.42), (pitch * 4.1, 0.014, 0.2), (pitch * 7.3, 0.006, 0.1)]), force)
    return out


def step_snow():
    """Karda adım: ezilen yüzlerce tanecik, her biri kısa bir tıkırtı; altında yumuşak bir çöküş."""
    out = np.zeros(int(0.45 * RATE))
    for _ in range(230):
        x = rng.beta(1.6, 2.6)
        pitch = rng.uniform(620, 2300) * (1.15 - 0.4 * x)
        add(out, 0.02 + x * 0.3, modes(0.03, [(pitch, rng.uniform(0.0015, 0.005), 1.0)]), rng.uniform(0.05, 0.3) * np.sin(np.pi * min(x * 1.3 + 0.1, 1)))
    add(out, 0.02, modes(0.3, [(74, 0.06, 1.0), (128, 0.04, 0.4)]), 0.8)
    return out


def creak(low, seconds):
    """Kuru tahta gıcırtısı: takılıp bırakan sürtünme, tahtanın kendi perdelerinde çınlar."""
    out = np.zeros(int((seconds + 0.4) * RATE))
    at = 0.03
    while at < seconds:
        x = at / seconds
        add(out, at, modes(0.07, [(low * 5.1, 0.012, 0.6), (low * 7.9, 0.008, 0.4), (low * 11.7, 0.004, 0.22)]), np.sin(np.pi * x) ** 0.7 * rng.uniform(0.6, 1.0))
        at += 1 / (low * (0.62 + 0.55 * np.sin(np.pi * x * 0.9)) * rng.uniform(0.94, 1.06))
    return out


def rail():
    """Ray ek yeri: iki dingilli bojinin art arda vuruşu, ta-tam."""
    out = np.zeros(int(0.9 * RATE))
    for at, force in ((0.0, 1.0), (0.105, 0.82)):
        add(out, at, modes(0.6, [(61, 0.09, 1.0), (97, 0.07, 0.7), (233, 0.03, 0.26), (618, 0.02, 0.12), (1127, 0.012, 0.05)]), force)
    return out


def loop(count, make):
    """Taşan sonu başa ekleyerek dikişsiz döngü kurar."""
    size = int(count * RATE)
    long = make(size + RATE * 4)
    out = long[:size].copy()
    fade = np.linspace(0, 1, RATE * 4)
    out[:RATE * 4] = out[:RATE * 4] * np.sqrt(fade) + long[size:] * np.sqrt(1 - fade)
    return out


def wind(size):
    """Rüzgâr: pencere aralığında uğuldayan, perdesi yavaşça gezinen dört ses."""
    t = np.arange(size) / RATE
    out = np.zeros(size)
    knots = np.arange(0, size / RATE + 2, 1.6)
    for low, wide, gain in ((92, 18, 1.0), (168, 42, 0.6), (287, 80, 0.34), (463, 120, 0.13)):
        wander = np.interp(t, knots, np.convolve(rng.uniform(-1, 1, len(knots) + 2), [0.25, 0.5, 0.25], "valid"))
        swell = np.interp(t, knots, rng.uniform(0.15, 1.0, len(knots)))
        for voice in range(5):
            jitter = np.interp(t, np.arange(0, size / RATE + 1, 0.11), rng.normal(0, 1, int((size / RATE + 1) / 0.11) + 1)[: len(np.arange(0, size / RATE + 1, 0.11))])
            phase = 2 * np.pi * np.cumsum(low * (1 + 0.013 * (voice - 2)) + wide * wander + jitter * low * 0.035) / RATE
            out += np.sin(phase + voice) * swell ** 1.6 * gain / 5
    return out


def announcement():
    """Hoparlörden tek ses: sözleri seçilmez, orta perdelere sıkışmış, boş peronda yankılanır."""
    rate = gar.RATE
    out = np.zeros(int(6.5 * rate))
    at = 0.05
    for count in (7, 5, 9):
        for i in range(count):
            length = rng.uniform(0.11, 0.2)
            sound = gar.syllable(196 * (1.12 - 0.22 * i / count), length, gar.VOWELS[rng.integers(len(gar.VOWELS))], -0.04)
            start = int(at * rate)
            for echo, gain in ((0, 1.0), (0.19, 0.4), (0.41, 0.22), (0.66, 0.1)):
                j = start + int(echo * rate)
                size = min(len(sound), len(out) - j)
                if size > 0:
                    out[j:j + size] += sound[:size] * gain
            at += length * 1.12
        at += 0.42
    freq = np.fft.rfftfreq(len(out), 1 / rate)
    band = 1 / np.sqrt(1 + (freq / 2100) ** 6) * (1 - np.exp(-(freq / 420) ** 4))
    return np.tanh(np.fft.irfft(np.fft.rfft(out) * band, len(out)) * 1.6)


if __name__ == "__main__":
    for i, pitch in enumerate((104, 112, 97, 118)):
        save("adim_tahta%d" % (i + 1), step_wood(pitch))
    for i in range(4):
        save("adim_kar%d" % (i + 1), step_snow())
    for i, (low, seconds) in enumerate(((46, 0.9), (62, 0.55), (38, 1.3))):
        save("gicirti%d" % (i + 1), creak(low, seconds))
    save("ray", rail())
    save("ruzgar", loop(26, wind), 0.6, 2)
    talk = gar.shape(gar.murmur(2), gar.low_pass(620, 3))
    save("kapi_ardi", talk, 0.6, 2, gar.RATE)
    save("anons", announcement(), 0.6, 3, gar.RATE)
