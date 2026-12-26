"""Garın ortam seslerini üretir (assets/audio/ambience/*.ogg): peron ve bekleme salonu. Gerekenler: python3, numpy, ffmpeg.
Çalıştırma (proje kökünden): python3 tools/gar_sesleri.py
Konuşmalar seçilemeyen, uzak bir mırıltıdır: perdeli vızıltı ünlü biçimlerinden (formant) süzülür, tizleri kesilir, salonda yankılanır."""
import subprocess
import wave

import numpy as np

RATE = 22050
SECONDS = 24
N = RATE * SECONDS
FREQ = np.fft.rfftfreq(N, 1 / RATE)
VOWELS = [(650, 1080), (480, 1700), (330, 2100), (460, 820), (350, 720), (420, 1300)]
rng = np.random.default_rng(1987)


def circular(buffer, at, sound):
    """Sesi döngüye dikişsiz ekler: sondan taşan kısım başa geçer."""
    index = (int(at * RATE) + np.arange(len(sound))) % N
    np.add.at(buffer, index, sound)


def shape(sound, response):
    return np.fft.irfft(np.fft.rfft(sound) * response, N)


def low_pass(cut, order=4):
    return 1 / np.sqrt(1 + (FREQ / cut) ** (2 * order))


def syllable(pitch, length, vowel, glide):
    t = np.arange(int(length * RATE)) / RATE
    phase = 2 * np.pi * pitch * np.cumsum(1 + glide * t / length) / RATE
    sound = np.zeros_like(t)
    for harmonic in range(1, 18):
        frequency = pitch * harmonic
        gain = sum(np.exp(-((frequency - center) / width) ** 2) for center, width in zip(vowel, (110, 160)))
        sound += np.sin(phase * harmonic + harmonic) * (gain + 0.05) / harmonic ** 0.4
    return sound * np.sin(np.pi * np.minimum(t / length, 1)) ** 0.7


def murmur(people):
    out = np.zeros(N)
    for _ in range(people):
        pitch = rng.uniform(88, 128) if rng.random() < 0.6 else rng.uniform(165, 215)
        level = rng.uniform(0.35, 1.0)
        at = rng.uniform(0, 5)
        while at < SECONDS:
            # Cümle: düşen perde, düzensiz heceler; ardından susma
            count = rng.integers(4, 13)
            for i in range(count):
                length = rng.uniform(0.09, 0.22)
                tone = pitch * (1.1 - 0.2 * i / count) * rng.uniform(0.95, 1.05)
                circular(out, at, syllable(tone, length, VOWELS[rng.integers(len(VOWELS))], rng.uniform(-0.08, 0.05)) * level)
                at += length * rng.uniform(0.85, 1.25)
            at += rng.uniform(1.5, 6.0)
    return out


def wind(cut):
    noise = shape(rng.standard_normal(N), low_pass(cut, 2) * (FREQ > 25))
    t = np.arange(N) / N
    swell = 0.7 + 0.2 * np.sin(2 * np.pi * 2 * t) + 0.1 * np.sin(2 * np.pi * 5 * t + 1)
    return noise / np.abs(noise).max() * swell


def steps(walkers, bright):
    out = np.zeros(N)
    for _ in range(walkers):
        at = rng.uniform(0, SECONDS)
        gap = rng.uniform(0.5, 0.62)
        level = rng.uniform(0.3, 1.0)
        for i in range(rng.integers(8, 18)):
            t = np.arange(int(0.11 * RATE)) / RATE
            fade = np.sin(np.pi * (i + 1) / 19)
            thud = np.sin(2 * np.pi * rng.uniform(75, 95) * t) * np.exp(-t * 55)
            tap = np.sin(2 * np.pi * rng.uniform(380, 520) * t) * np.exp(-t * 130) * bright
            circular(out, at + i * gap, (thud + tap) * level * fade)
    return out


def room(sound, seconds, wet):
    length = int(seconds * RATE)
    tail = np.zeros(N)
    tail[:length] = rng.standard_normal(length) * np.exp(-np.arange(length) / length * 6)
    spectrum = np.fft.rfft(tail) * low_pass(1500, 1)
    spectrum /= np.sqrt((np.abs(spectrum) ** 2).mean())
    return sound * (1 - wet) + np.fft.irfft(np.fft.rfft(sound) * spectrum, N) * wet


def level(sound, rms):
    return sound * rms / np.sqrt((sound ** 2).mean())


def save(name, sound):
    sound = np.tanh(sound)
    path = "/tmp/%s.wav" % name
    with wave.open(path, "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32000).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1",
                    "assets/audio/ambience/%s.ogg" % name], check=True)
    print(name, "rms %.3f tepe %.2f" % (np.sqrt((sound ** 2).mean()), np.abs(sound).max()))


if __name__ == "__main__":
    # Peron: rüzgâr önde, ayak sesleri ortada, konuşma uzakta
    platform = level(wind(260), 0.05) + level(room(steps(9, 0.15), 0.6, 0.2), 0.022)
    platform += level(shape(room(murmur(7), 0.9, 0.5), low_pass(850, 2)), 0.02)
    save("peron", platform)
    # Bekleme salonu: rüzgâr yok, yankılı mırıltı ve taş zeminde adımlar
    hall = level(shape(room(murmur(16), 1.9, 0.75), low_pass(1100, 2)), 0.06) + level(room(steps(8, 0.5), 1.6, 0.5), 0.03)
    hall += level(wind(110), 0.012)
    save("salon", hall)
