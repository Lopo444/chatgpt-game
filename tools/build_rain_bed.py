"""Build MERIDIAN's diffuse outdoor rain loop (offline; needs numpy, soundfile)."""
from pathlib import Path

import numpy as np
import soundfile as sf

RATE = 32000
SECONDS = 18
COUNT = RATE * SECONDS
RNG = np.random.default_rng(689704)
FREQUENCY = np.fft.rfftfreq(COUNT, 1 / RATE)


def noise(rolloff, low_cut):
    """Periodic noise without distinct close impacts or a splice in the bed."""
    spectrum = np.fft.rfft(RNG.normal(size=COUNT))
    high_pass = FREQUENCY / np.sqrt(FREQUENCY**2 + low_cut**2)
    low_pass = 1 / np.sqrt(1 + (FREQUENCY / rolloff) ** 4)
    bed = np.fft.irfft(spectrum * high_pass * low_pass, COUNT)
    return bed / np.sqrt(np.mean(bed**2))


def build():
    phase = np.arange(COUNT) * (2 * np.pi / COUNT)
    wash = noise(1250, 170)
    rustle = noise(650, 235)
    sweep = 0.42 + 0.11 * np.sin(phase * 3 + .63) + .065 * np.sin(phase * 7)
    left = 0.75 * wash + 0.34 * noise(1800, 290) + sweep * rustle
    right = 0.75 * wash + 0.34 * noise(1800, 290) + np.roll(sweep, 7400) * np.roll(rustle, 11)
    bed = np.tanh(np.stack((left, right), axis=1) * .41)
    bed *= 10 ** (-22 / 20) / np.sqrt(np.mean(bed**2))
    out = Path(__file__).resolve().parents[1] / "assets/audio/sfx/sfx_rain_bed_v01.ogg"
    temp = out.with_suffix(".ogg.tmp")
    with sf.SoundFile(temp, "w", RATE, 2, format="OGG", subtype="VORBIS") as stream:
        for start in range(0, COUNT, 4096):
            stream.write(bed[start:start + 4096])
    if sf.info(temp).frames != COUNT:
        raise RuntimeError("Incomplete rain loop")
    temp.replace(out)


if __name__ == "__main__":
    build()
