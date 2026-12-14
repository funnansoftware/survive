"""Regenerate the original field sounds with NumPy and FFmpeg (libvorbis)."""

from pathlib import Path
import subprocess
import wave

import numpy as np

AUDIO = Path(__file__).resolve().parents[2] / "audio"
RATE = 24000
rng = np.random.default_rng(1956)


def noise(length, low, high):
    # Shape a periodic signal directly in the frequency domain so its ends meet.
    freq = np.fft.rfftfreq(length, 1 / RATE)
    gain = 1 / np.sqrt((1 + (low / np.maximum(freq, 1)) ** 4) * (1 + (freq / high) ** 6))
    gain[0] = 0
    signal = np.fft.irfft(np.fft.rfft(rng.normal(size=length)) * gain, n=length)
    return signal / np.std(signal)


def burst(low, high, decay, attack=0.001):
    t = np.arange(round(6 * decay * RATE)) / RATE
    env = np.exp(-t / decay) * (1 - np.exp(-t / attack))
    return noise(len(t), low, high) * env


def bubble(hz):
    # A subsurface bubble rises in pitch as it collapses.
    t = np.arange(round(0.048 * RATE)) / RATE
    phase = 2 * np.pi * hz * (t + 12 * t * t)
    return np.sin(phase) * np.exp(-t * 155) * (1 - np.exp(-t * 2100))


def level(signal, rms):
    return signal * (rms / np.sqrt(np.mean(signal**2)))


def rain():
    n = RATE * 12
    phase = 2 * np.pi * np.arange(n) / n
    breeze = 1 + 0.09 * np.sin(phase) + 0.05 * np.sin(phase * 3)
    # Shared low frequencies for distant rain, wider panning for nearby leaves.
    distant = 0.4 * noise(n, 95, 540)
    channels = [distant + 0.33 * noise(n, 250, 1700) + 0.15 * noise(n, 1200, 5400)
                for _ in range(2)]
    # Tiny splatters on foliage and more widely spaced drops in standing water.
    for count, gain, low, high in [(6200, 0.5, 1100, 5600), (580, 0.95, 400, 2400),
                                    (62, 1.2, 280, 880)]:
        for _ in range(count):
            tone = rng.uniform(0.72, 1.22)
            hit = burst(low * tone, high * tone, rng.uniform(0.004, 0.016))
            if count == 62:
                plip = bubble(rng.uniform(610, 1520))
                hit[:min(len(plip), len(hit))] += 1.5 * plip[:len(hit)]
            hit *= gain * rng.uniform(0.35, 1)
            pan = rng.uniform(0.15, 0.85)
            start = rng.integers(n)
            indices = (start + np.arange(len(hit))) % n
            channels[0][indices] += hit * np.sqrt(pan)
            channels[1][indices] += hit * np.sqrt(1 - pan)
    stereo = np.stack(channels, axis=1) * breeze[:, None]
    return level(stereo, 0.038)


def footstep(wet):
    step = np.zeros(round(RATE * (0.36 if wet else 0.26)))

    def add(delay, signal):
        start = round(RATE * delay)
        step[start:start + len(signal)] += signal[:len(step) - start]

    # Boot landing heel first, then settling on the toe.
    add(0, burst(66, 180, 0.025, 0.003))
    add(rng.uniform(0.015, 0.029), 0.44 * burst(115, 370, 0.028, 0.005))
    if wet:
        add(0.004, 0.50 * burst(440, 3900, 0.046, 0.006))
        add(0.026, 0.48 * burst(220, 1050, 0.045, 0.012))
        for _ in range(64):
            delay = rng.uniform(0.012, 0.26)
            hz = rng.uniform(360, 2600)
            gain = 0.4 * rng.uniform(0.4, 1) * np.exp(-delay * 7)
            add(delay, gain * bubble(hz))
            add(delay, gain * 0.75 * burst(hz, hz * 2.1, 0.007))
    else:
        add(0.006, 0.27 * burst(270, 1260, 0.031, 0.006))
        add(0.048, 0.08 * burst(960, 3300, 0.025, 0.009))
        for _ in range(15):
            add(rng.uniform(0.025, 0.12), 0.15 * burst(420, 2540, 0.004))
    step[-480:] *= np.linspace(1, 0, 480)
    return level(step, 0.060 if wet else 0.055)


def main():
    AUDIO.mkdir(exist_ok=True)
    stereo = rain()
    assert abs(stereo).max() < 1
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2",
         "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", "5", str(AUDIO / "rain.ogg")],
        input=stereo.astype("<f4").tobytes(), check=True)
    for kind in ["mud", "splash"]:
        for i in range(1, 4):
            samples = footstep(kind == "splash")
            assert abs(samples).max() < 1
            with wave.open(str(AUDIO / f"{kind}{i}.wav"), "wb") as output:
                output.setparams((1, 2, RATE, 0, "NONE", ""))
                output.writeframes((samples * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    main()
