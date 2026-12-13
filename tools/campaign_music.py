"""Render five level tracks, an opening theme and the closing city ambience as seamless loops.

Run from the project root with Python 3, NumPy, SciPy and FFmpeg, then import
the assets with Godot. Each soundtrack is 32 bars in four-four time.
"""
from pathlib import Path
import subprocess
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
TAU = np.pi * 2
TARGET = Path(__file__).resolve().parents[1] / 'assets' / 'pink_step'
# Name, tempo, bass progression, kick grid, bass accents and melody.
SCORES = [
    ('after_hours', 132, [31,31,27,29,31,34,32,29], [0,4,8,12],
     [2,3,6,7,8,10,11,14,15], [74,72,70,67,65,67,72,69,70,74,77,74,72,67,65,69]),
    ('carbon', 118, [28,28,36,33,28,31,30,35], [0,3,8,10],
     [0,3,6,8,10,14], [71,76,79,78,74,71,69,67,64,67,71,72,74,72,71,66]),
    ('gilded', 108, [29,32,36,34,29,32,37,36], [0,6,8,14],
     [0,4,7,10,12], [72,68,65,67,68,72,73,72,70,68,65,60,65,68,67,64]),
    ('take_07', 144, [26,29,26,27,26,32,29,33], [0,3,6,10,12],
     [0,2,3,6,7,8,10,12,13,15], [69,65,64,62,60,62,65,64,69,72,69,65,64,60,62,61]),
    ('crown', 126, [33,29,26,28,33,36,29,28], [0,4,7,8,12],
     [0,3,6,8,10,11,14], [76,72,71,69,67,69,72,71,76,79,76,72,71,67,69,68])
]


def write(name, samples):
    raw = np.tanh(samples * 1.36) * .88
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR),
                    '-ac', '2', '-i', 'pipe:0', '-c:a', 'libvorbis', '-q:a', '5',
                    str(TARGET / (name + '.ogg'))], input=raw.astype('<f4').tobytes(), check=True)
    print(name, 'seconds', round(len(samples)/SR, 4), 'peak', round(abs(raw).max(), 3),
          'RMS', round(np.std(raw), 3), flush=True)


def time(seconds):
    return np.arange(round(SR*seconds))/SR


def render(index, name, tempo, roots, kicks, lows, melody):
    step = 15/tempo
    size = round(512*step*SR)
    mix = np.zeros((size, 2))
    rng = np.random.default_rng(740 + index)

    def put(tick, note, gain=1, pan=0):
        ix = (round(tick*step*SR) + np.arange(len(note))) % size
        mix[ix] += note[:, None]*gain*np.sqrt([1-pan, 1+pan])

    def tone(pitch, steps, voice):
        t = time(steps*step)
        phase = t*TAU*440*2**((pitch-69)/12)
        gate = np.minimum(1, np.minimum(t*335, (t[-1]-t)*49))
        if voice == 'bass':
            env = np.exp(-t*11)
            v = np.sin(phase) + (.34+.21*env)*np.sin(2*phase+.18*np.sin(4*phase))
            v += .26*env*np.sin(phase*5) + .19*np.sin(phase*3.005)
            return np.tanh(v*1.98)*gate*np.exp(-t*1.4)
        if voice == 'pad':
            return (np.sin(phase*.996)+np.sin(phase*1.003)+.39*np.sin(phase*1.5))*gate*np.minimum(t*3,1)*np.minimum((t[-1]-t)*5,1)
        if voice == 'pluck':
            return gate*np.exp(-9*t)*np.sin(phase+1.8*np.exp(-17*t)*np.sin(3*phase))
        if voice == 'lead':
            if index == 2:  # Bell and felt-piano attack over brushed drums.
                v = np.sin(phase+.34*np.sin(phase*2.021))+.45*np.sin(2.003*phase)+.22*np.sin(3.994*phase)
                return v*gate*np.exp(-3.5*t)
            mod = [2.02, 2.99, 1., 4.03, 1.003][index]
            bend = 1.34*np.sin(mod*phase)*np.exp(-12*t)
            v = np.sin(phase+bend)+.47*np.sin(1.003*phase)+.24*np.sin(1.997*phase)
            return v*gate*np.exp(-2.6*t)
        raise ValueError(voice)

    t = time(.45)
    grit = rng.normal(size=len(t))
    kick = np.tanh(2.81*np.sin(TAU*((49-index)*t+3.86*(1-np.exp(-55*t)))))*np.exp(-11*t)
    kick += .126*grit*np.exp(-144*t)
    hiss = sosfilt(butter(3, 8150, 'highpass', fs=SR, output='sos'), grit)
    clap = sosfilt(butter(3, (920,7600), 'bandpass', fs=SR, output='sos'), grit)
    snare = np.sin(TAU*(187*t+.45*(1-np.exp(-63*t))))*np.exp(-24*t)
    snare += clap*(.69*np.exp(-18*t)+.54*np.exp(-np.abs(t-.026)*93))
    for bar in range(32):
        at = bar*16
        root = roots[bar%8]
        third = 3 if bar%8 in [0,1,4,6] else 4
        chord = [0,third,7,12]
        drop = 15 <= bar < 18
        for tick in range(16):
            beat = at + tick
            if not drop and (tick in kicks or (bar%8==7 and tick==14)):
                put(beat, kick, .76)
            if tick in [4,12] or (bar%4==3 and tick==15):
                put(beat, snare, .22 if drop or index==2 else .39)
                put(beat+.29, snare, .08, -.26)
            if not drop and (tick%4==2 or (tick%2 and (bar%8>2 or index==3))):
                rate = 19 if tick%4==2 else 73
                put(beat+.043*(tick%2), hiss*np.exp(-rate*t), .115 if rate==19 else .062, .37*(-1)**tick)
            if not drop and tick in lows:
                length = 1.91 if tick+1 not in lows else .927
                jump = 12 if tick in [3,7,12,15] else 7 if tick==10 and bar%2 else 0
                put(beat, tone(root+jump, length, 'bass'), .303 if tick in kicks else .37)
            if tick in ([2,5,8,11,14] if index==2 else [0,3,6,10,14]):
                pitch = root+24+chord[(tick+bar)%4]
                pluck = tone(pitch, 2.56, 'pluck')
                put(beat, pluck, .101, -.4)
                put(beat+3, pluck, .052, .52)
        for i, note in enumerate(chord[:3]):
            put(at, tone(root+note+12, 16.72, 'pad'), .079 if drop else .058, i*.58-.58)
        if bar%8>=2 or drop or bar>=24:
            offsets = [[0,3,7,10],[2,5,9,13],[0,4,6,12],[0,2,7,11],[0,3,7,8]][index]
            for i, tick in enumerate(offsets):
                if (bar%4==2 or bar%8==1) and i%2:
                    continue
                pitch = melody[(bar%4)*4+i] - (12 if bar<8 else 0)
                lead = tone(pitch, 4.72 if i==3 else 2.9, 'lead')
                put(at+tick, lead, .147, .08)
                put(at+tick+3, lead, .051, -.56)
                put(at+tick+6, lead, .033, .63)
    write(name, mix)


def lobby():
    """Eight-bar piano figure and a darker second pass, including the memory cue."""
    bpm = 80
    beat = 60 / bpm
    length = round(beat * 64 * SR)
    mix = np.zeros((length, 2))
    rng = np.random.default_rng(900)
    chords = [(40, 55, 59, 62), (36, 52, 55, 59), (43, 54, 59, 62), (38, 54, 57, 60),
              (40, 55, 59, 62), (36, 55, 59, 64), (33, 55, 60, 64), (35, 54, 57, 63)]
    tune = [64, 71, 76, 75, 71, 67, 64, 62, 67, 71, 74, 76, 74, 71, 69, 66,
            64, 71, 76, 75, 71, 67, 64, 71, 72, 76, 79, 78, 75, 71, 66, 63]

    def place(at, signal, gain, pan=0):
        ix = (round(at * beat * SR) + np.arange(len(signal))) % length
        mix[ix] += signal[:, None] * gain * np.sqrt([1 - pan, 1 + pan])

    def key(note, sec, sustained=False):
        t = time(sec)
        hz = 440 * 2 ** ((note - 69) / 12)
        phase = TAU * hz * t + np.sin(t * TAU * 2.5) * .014
        if sustained:
            w = np.sin(phase) + .49 * np.sin(phase * 1.005) + .24 * np.sin(phase * 1.996)
            return w * np.sin(np.pi * t / sec) ** 1.3
        w = np.sin(phase) + np.exp(-4 * t) * (.26 * np.sin(2.004 * phase) +
                                                .21 * np.sin(3.013 * phase))
        return w * np.minimum(t * 210, 1.) * np.exp(-3.25 * t) * np.minimum((sec-t)*8, 1.)

    for bar in range(16):
        notes = chords[bar % 8]
        at = bar * 4
        for i, n in enumerate(notes):
            place(at - .72, key(n - 12 if i == 0 else n, 4.44, True),
                  .157 if not i else .062, (i - 1.5) * .41)
        for j, wait in enumerate((0, .75, 1.5, 2.75)):
            if j == 3 and bar % 4 == 3:
                continue
            note = key(tune[(4*bar+j) % len(tune)], 2.4)
            place(at + wait, note, .16, -.14)
            for tap in range(1, 4):
                place(at + wait + .75 * tap, note, .145 * .37**tap, .57 * (-1)**(tap+1))
        if bar >= 8:
            for j in range(8):
                t = time(.10)
                place(at + j * .5, rng.normal(size=len(t)) * np.exp(-49*t),
                      .017 if j % 2 else .008, .36)
            for j in (0, 1.75, 2.5):
                t = time(.51)
                place(at + j, np.sin(TAU * (48*t - 2.1*np.exp(-27*t))) * np.exp(-11*t),
                      .29 if not j else .18, 0)
            place(at + 1, key(notes[0] + 12, .6), .118, -.2)
            place(at + 3.5, key(notes[1], .6), .092, .3)
    write('lobby', mix)


def city():
    rng = np.random.default_rng(706)
    t = time(12)
    noise = rng.normal(size=len(t))
    street = sosfilt(butter(2, (140,1150), 'bandpass', fs=SR, output='sos'), noise)
    mix = np.column_stack([street, np.roll(street, 133)])*.16
    for speed, pan, gain, offset in [(1/4, .42, .086, 0), (1/3, -.61, .055, 1.4)]:
        phase = TAU*(624*t+127*(1.-np.cos(TAU*speed*t+offset))/(TAU*speed))
        sound = (np.sin(phase)+.46*np.sin(2*phase))*(.67+.26*np.sin(t*TAU/12+offset))
        mix += gain*sound[:, None]*np.sqrt([1-pan, 1+pan])
    for stamp in [1.3,1.76,2.22,2.76,4.16,4.61,5.12,5.56,7.04,7.43,7.86,8.23,8.69]:
        k = round(stamp*SR)
        s = time(.28)
        step = (.37*np.sin(TAU*92*s)+.22*rng.normal(size=len(s)))*np.exp(-26*s)
        mix[k:k+len(s)] += step[:, None]*(.38+stamp/12)
    write('sirens', mix)


if __name__ == '__main__':
    for i, score in enumerate(SCORES):
        render(i, *score)
    city()
    lobby()
