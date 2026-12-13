"""Render the original 32-bar Pink Step instrumental. Only required to edit the music."""
from pathlib import Path
import numpy as np
import subprocess
from scipy.signal import butter, sosfilt

SR = 44100
BEAT = 60 / 124
STEP = BEAT / 4
N = round(32 * 16 * STEP * SR)
mix = np.zeros((N, 2), dtype=float)
rng = np.random.default_rng(404)


def place(note, at, pan=0, amp=1):
    start = round(at * STEP * SR)
    ix = np.arange(len(note)) + start
    mix[ix % N] += note[:, None] * np.sqrt([1-pan, 1+pan]) * amp


def times(t):
    return np.arange(round(t * SR)) / SR


def drum():
    t = times(0.39)
    kick = np.sin(np.pi * 2 * (47*t + 3.7*(1-np.exp(-51*t))))
    kick = np.tanh(kick*2.6)*np.exp(-10*t)
    noise = rng.normal(size=len(t))
    clap = sosfilt(butter(3, (800, 9700), btype='bandpass', fs=SR, output='sos'), noise)
    snare = np.sin(2*np.pi*(173*t+0.6*(1-np.exp(-83*t))))*np.exp(-26*t)
    for delay in [0, .011, .025]:
        snare += clap * np.where(t >= delay, np.exp(-(t-delay)*22), 0)*.59
    air = sosfilt(butter(3, 8300, btype='highpass', fs=SR, output='sos'), noise)
    return kick+noise*np.exp(-135*t)*.11, snare, air


def voice(midi, length, kind):
    t = times(length * STEP)
    f = 440 * 2 ** ((midi-69)/12)
    p = t*f*np.pi*2
    fade = np.clip(t*320, 0, 1)*np.clip((t[-1]-t)*54, 0, 1)
    if kind == 'sub':
        v = np.sin(p)*.76 + np.sin(2*p)*.32
        v += np.exp(-14*t)*(.41*np.sin(3*p)+.29*np.sin(5*p))
        return np.tanh(v*1.85)*fade*np.exp(-1.5*t)
    if kind == 'keys':
        v = np.sin(p+.22*np.sin(2*p))+.37*np.sin(p*2.007)
        return fade*v*np.exp(-7*t)
    if kind == 'string':
        return fade*np.clip(t*3,0,1)*(.55*np.sin(p*.997)+.52*np.sin(p*1.004)+.21*np.sin(p*2))
    v = np.sin(p + 1.34*np.sin(p*2.006)*np.exp(-18*t)) + .66*np.sin(.998*p)
    return (v+.15*np.sin(3*p))*fade*np.exp(-4.3*t)


kick, clap, air = drum()
for bar in range(32):
    start = bar*16
    root = [33, 33, 29, 31, 33, 36, 29, 28][bar % 8]
    chord = [0, 3 if root==33 else 4, 7, 10 if root==28 else 12]
    for n in range(16):
        t = start+n
        if n % 4==0 and not (bar in [7, 23] and n>=12):
            place(kick, t, amp=.73)
        if n in [4,12] or (bar % 8==7 and n in [14,15]):
            place(clap, t, amp=.36)
            place(clap, t+.22, .46, .09)
        if n%4==2 or (bar%8>1 and n%2==1):
            decay = 21 if n%4==2 else 67
            place(air*np.exp(-times(.39)*decay), t, (-1)**n*.24, .135 if n%2==0 else .066)
        if n in [0,2,3,6,7,8,10,12,14,15]:
            jump = 12 if n in [3,10,15] else 7 if n==7 else 0
            place(voice(root+jump, 1.63 if n in [0,8,12] else .94, "sub"), t, amp=.20 if n%4==0 else .37)
        if n in [2,6,10,14] or (bar%8 in [3,7] and n in [9,11,13,15]):
            key = root+24+chord[[0,2,1,3,1,2,1,3][(n//2+bar)%8]]
            arp = voice(key, 2.42, 'keys')
            place(arp,t,.32,.10)
            place(arp,t+3,-.38,.055)
    for j, interval in enumerate(chord[:3]):
        place(voice(root+12+interval, 15.8, 'string'),start, j*.64-.64, .081)
    if bar%8>=2 and bar not in (16, 17, 18, 19):
        motif = [
            [(0,76,2),(3,72,3),(7,71,1),(8,69,4),(14,67,2)],
            [(2,67,2),(5,69,2),(8,71,5)],
            [(0,76,2),(3,79,3),(7,76,1),(8,72,6)],
            [(2,71,2),(6,67,2),(10,69,4)],
            [(0,69,3),(4,72,2),(7,76,6)],
            [(0,71,2),(3,68,2),(6,64,5),(14,68,1)]][bar%8-2]
        for off, pitch, duration in motif:
            melody = voice(pitch-12 if bar<8 else pitch,duration,'lead')
            for count, pan, gain in [(0,-.06,.124),(3,.58,.042),(6,-.48,.022)]:
                place(melody, start+off+count, pan, gain)

out = np.tanh(mix*1.44)*.9
target = Path(__file__).resolve().parents[1] / 'assets/pink_step/side_a.ogg'
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2",
                "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", "5", str(target)],
               input=out.astype("<f4").tobytes(), check=True)
print(f"{N/SR:.3f} s at {SR} Hz, peak {np.max(np.abs(out)):.3f}, RMS {np.std(out):.3f}")
