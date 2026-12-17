"""Rebuild deterministic mono combat samples with Python 3 and NumPy."""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parents[1] / "assets" / "sfx"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(1284)


def render(name, duration):
    y = np.zeros(round(duration * RATE))

    def layer(start, amp, decay, hz, end=None, bandwidth=None):
        i = round(start * RATE)
        t = np.arange(len(y) - i) / RATE
        if bandwidth:
            f = np.fft.rfftfreq(len(t), 1 / RATE)
            band = np.exp(-0.5 * ((f - hz) / bandwidth) ** 2)
            signal = np.fft.irfft(np.fft.rfft(rng.normal(size=len(t))) * band, n=len(t))
            signal /= signal.std()
        else:
            tail = end or hz
            tau = decay * 0.35
            phase = tail * t + (hz - tail) * tau * (1 - np.exp(-t / tau))
            signal = np.sin(2 * np.pi * phase)
        y[i:] += amp * signal * np.exp(-t / decay) * np.minimum(1, t * 4600)

    def metal(at, gain, pitch):
        layer(at, gain, .005, 3900, bandwidth=2100)
        for ratio in [1, 1.57, 2.67]:
            layer(at, gain * .46, .028, pitch * ratio)

    if name in ("shotgun", "pistol", "smg"):
        heavy = name == "shotgun"
        layer(0, 1.4, .012, 2600, bandwidth=2100)
        layer(.002, 1.3, .103 if heavy else .046, 172 if heavy else 315, 49 if heavy else 94)
        layer(.004, .63, .055 if heavy else .023, 390, bandwidth=225)
        metal(.038, .45, 1360 if name == "pistol" else 1910)
        dry = y.copy()
        for delay, gain in [(.041, .23), (.075, .14), (.125, .08)]:
            n = int(delay * RATE)
            y[n:] += dry[:-n] * gain * (1 if heavy else .42)
        if heavy:
            layer(.012, .68, .14, 88, 46)
            metal(.29, .59, 910)
            layer(.30, .2, .04, 1300, bandwidth=680)
            metal(.395, .75, 710)
    elif name == "glass_break":
        layer(0, .9, .044, 4700, bandwidth=2600)
        for _ in range(75):
            start = rng.uniform(.002, .54) ** 1.45
            layer(start, .24 * (1 - start), rng.uniform(.012, .085), rng.uniform(1300, 10300))
    elif name in ("empty", "cock", "casing"):
        pitch = {"empty": 2130, "cock": 1040, "casing": 2980}[name]
        metal(0, 1, pitch)
        metal(.016 if name == "empty" else .055, .38 if name != "cock" else 1.2, pitch * .82)
        if name == "casing":
            metal(.096, .22, pitch)
    elif name == "door_kick":
        layer(0, 1, .099, 174, 64)
        layer(0, .9, .043, 440, bandwidth=300)
        metal(.026, .69, 870)
        layer(.082, .41, .05, 214, 93)
    elif name == "melee_swing":
        for i in range(9):
            layer(.012 * i, np.sin(i * np.pi / 9), .024, 1400 - i * 120, bandwidth=350)
    else:
        hard = name != "melee_hit"
        layer(0, 1.35, .096 if hard else .055, 188, 47 if hard else 73)
        layer(.003, .88, .019, 670, bandwidth=410)
        for _ in range(22 if hard else 10):
            layer(rng.uniform(.006, .088 if hard else .052), .44, .005,
                  rng.uniform(990, 3950), bandwidth=820)
        if name == "player_death":
            layer(.047, .75, .19, 132, 32)
    y = np.tanh(y * 1.15)
    y[-441:] *= np.linspace(1, 0, 441)
    with wave.open(str(OUT / (name + ".wav")), "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", ""))
        stream.writeframes((y * 29300 / np.max(np.abs(y))).astype("<i2").tobytes())


if __name__ == "__main__":
    for key, length in dict(shotgun=.68, pistol=.32, smg=.21, melee_hit=.24,
                            execute=.39, glass_break=.76, door_kick=.48, cock=.17,
                            empty=.11, casing=.2, player_death=.72, melee_swing=.2).items():
        render(key, length)
