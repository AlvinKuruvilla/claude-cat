"""Writes art/tap.wav, the cat's paw tapping twice on the glass.

Generated instead of recorded, so the repo needs no licence for a third-party recording.
Run python3 art/make_tap.py after changing it.
"""

import math
import struct
import wave
from pathlib import Path

RATE = 44_100  # samples per second, the CD standard
LENGTH = 0.55  # seconds of audio, arbitrary; it has to run past the second tap's fade
# When each tap lands, in seconds, and how loud it is. The second is softer, like a paw bouncing back.
# The delay and loudness values are arbitrary.
TAPS = [(0.0, 1.0), (0.17, 0.8)]
# Frequency in Hz, loudness, and seconds to fade to about a third. The values are arbitrary starting
# points. The frequencies are not multiples of each other, because multiples sound like a musical
# note. Longer fades sound like a ringing wine glass instead of a tapped window.
PARTIALS = [(1180.0, 0.9, 0.030), (2730.0, 0.6, 0.022), (4410.0, 0.35, 0.014), (6890.0, 0.18, 0.008)]
# The soft thud of the paw under the ring of the glass, in the same units. Also arbitrary.
THUD = (210.0, 0.8, 0.018)
ATTACK = 0.0008  # seconds to rise from silence, arbitrary; starting at full loudness would click
PEAK = 0.7  # of full scale, arbitrary; above 1 the samples no longer fit in 16 bits


def tap(t: float) -> float:
    """One tap, t seconds after it lands."""
    if t < 0:
        return 0.0
    ring = sum(loud * math.exp(-t / fade) * math.sin(2 * math.pi * hz * t) for hz, loud, fade in [*PARTIALS, THUD])
    return min(1.0, t / ATTACK) * ring


def main() -> None:
    samples = [sum(loud * tap(i / RATE - start) for start, loud in TAPS) for i in range(int(RATE * LENGTH))]
    scale = PEAK * 32767 / max(abs(s) for s in samples)
    with wave.open(str(Path(__file__).with_name("tap.wav")), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b"".join(struct.pack("<h", round(s * scale)) for s in samples))


if __name__ == "__main__":
    main()
