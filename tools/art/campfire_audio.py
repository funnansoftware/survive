"""Bake an original mono fire loop with NumPy and FFmpeg (libvorbis)."""
import subprocess

import numpy as np

from gather_audio import tone
from rain_audio import AUDIO, RATE, burst, level, noise, rng


def campfire():
    # The fire and the 12-second rain bed drift past each other.
    n = 23 * RATE
    draft = np.clip(1 + .21 * noise(n, .23, 1.4) + .09 * noise(n, 3, 12), .5, 1.6)
    fire = draft * (.8 * noise(n, 78, 275) + .31 * noise(n, 250, 670))
    fire += draft**2 * .07 * noise(n, 1550, 6400)

    def add(at, sound):
        # Wrap the decay around the seam, including the very short transients.
        fire[(at + np.arange(len(sound))) % n] += sound

    # Glowing embers fizz beneath the much more intermittent wood cracks.
    for _ in range(1700):
        at = rng.integers(n)
        gain = draft[at] * rng.uniform(.16, 1.25)
        add(at, gain * burst(1800, 7900, rng.uniform(.001, .006), .00018))

    for _ in range(110):
        at = rng.integers(n)
        strength = 1 + 11 * rng.random() ** 3
        # A resin pocket pops, the log resonates, then tiny sparks scatter.
        hz = rng.uniform(470, 1180)
        add(at, strength * burst(hz, 5400, rng.uniform(.002, .007), .00012))
        add(at, strength * .67 * tone(hz, .007, .00018, .54))
        add(at, strength * .35 * burst(140, 520, .017, .001))
        for _ in range(rng.integers(2, 10)):
            delay = rng.exponential(.053)
            gain = strength * rng.uniform(.12, .53) * np.exp(-delay * 6)
            add(at + round(RATE * delay), gain * burst(980, 7200, .003, .00014))

    # Keep the bed below the rain, softening only the loudest snaps.
    return .42 * np.tanh(level(fire, .029) / .42)


if __name__ == "__main__":
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1",
         "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", "5", str(AUDIO / "campfire.ogg")],
        input=campfire().astype("<f4").tobytes(), check=True)
