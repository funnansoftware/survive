"""Run python3 tools/art/wolf_audio.py to bake the two wolf cues with NumPy."""
import wave

import numpy as np

from gather_audio import tone
from rain_audio import AUDIO, RATE, burst, level, noise


def add(track, delay, sound):
    start = round(delay * RATE)
    target = track[start:start + len(sound)]
    target += sound[:len(target)]


def howl():
    t = np.arange(round(1.76 * RATE)) / RATE
    # A low intake, a quick upward scoop, then a long wavering descent.
    pitch = np.interp(t, [0, .11, .23, .34, .52, .85, 1.03, 1.24, 1.46],
                      [186, 255, 441, 493, 475, 467, 425, 392, 257])
    pitch += 5 * noise(len(t), 2, 7) + 1.6 * noise(len(t), 8, 28)
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    # The mouth narrows as the call rises. Keep a little air in the high notes.
    throat = np.clip((510 - pitch) / 245, 0, 1)
    voice = np.sin(phase) + (.18 + .49 * throat) * np.sin(2 * phase)
    voice += (.06 + .25 * throat) * np.sin(3 * phase - .7)
    voice *= 1 + .055 * noise(len(t), 4, 15)
    voice += (.04 + .19 * throat) * noise(len(t), 375, 1660)
    voice *= np.interp(t, [0, .11, .2, .33, .62, 1.13, 1.32, 1.46],
                       [0, .23, .86, 1, .74, .67, .25, 0])
    # Soft reflections arrive from the trees at different distances.
    result = voice.copy()
    for delay, gain in [(.049, .10), (.106, .13), (.173, .07), (.281, .036)]:
        add(result, delay, gain * voice)
    return result


def bite():
    t = np.arange(round(.36 * RATE)) / RATE
    # Uneven vocal pulses break into a rough snarl as the jaws open.
    pitch = np.interp(t, [0, .059, .137, .228], [81, 103, 156, 72])
    phase = 2 * np.pi * np.cumsum(pitch + 12 * noise(len(t), 15, 95)) / RATE
    pulses = np.maximum(0, np.sin(phase)) ** 9 * (1 + .58 * np.cos(.5 * phase))
    throat = pulses + .24 * noise(len(t), 160, 3300)
    frequencies = np.fft.rfftfreq(len(t), 1 / RATE)
    gain = sum(weight / (1 + ((frequencies - center) / width) ** 2)
               for center, width, weight in [(370, 123, 1), (970, 189, .73), (2170, 380, .32)])
    snarl = np.fft.irfft(np.fft.rfft(throat) * gain, n=len(t))
    snarl *= np.interp(t, [0, .024, .115, .188, .224, .292], [0, .43, 1, .84, .12, 0])
    result = level(snarl, .28)
    add(result, .064, .38 * burst(1770, 4710, .049, .068))
    # Snap just before the game resolves the lunge at 230 ms.
    add(result, .218, .74 * burst(720, 4960, .008, .0003))
    add(result, .221, tone(323, .018, .0004, .38))
    add(result, .227, .48 * burst(240, 1240, .017))
    return result


if __name__ == "__main__":
    for name, sound, gain in [("howl", howl(), .043), ("bite", bite(), .054)]:
        sound[-480:] *= np.linspace(1, 0, 480)
        samples = level(sound, gain)
        samples /= max(1, np.max(np.abs(samples)) / .48)
        with wave.open(str(AUDIO / f"{name}.wav"), "wb") as output:
            output.setparams((1, 2, RATE, 0, "NONE", ""))
            output.writeframes((samples * 32767).astype("<i2").tobytes())
