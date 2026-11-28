#!/usr/bin/env python3
"""Writes the music (MUSIC_* in config.py) as a FamiTracker text export,
one track per song: pulse 1 = tune, triangle = bass, noise = drums.
Pulse 2 and the DPCM channel stay empty (pulse 2 is for sound effects).

usage: ft_export.py <out.txt>    (run from the project folder)
In FamiTracker: File > Import text... (or open the .txt via Open).
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import config  # noqa: E402
import music   # noqa: E402

NAMES = ['C-', 'C#', 'D-', 'D#', 'E-', 'F-', 'F#', 'G-', 'G#', 'A-', 'A#', 'B-']
EMPTY = '... .. . ...'


def note(m):
    return '%s%d' % (NAMES[m % 12], m // 12 - 1)


def chunks(name, s):
    """The song as a list of steps: (tune, bass, drum) tokens, plus the step
    each order entry starts at."""
    steps, starts = [], []
    for e in s['order']:
        p, tr = (e, 0) if isinstance(e, str) else e
        starts.append(len(steps))
        lines = {}
        for line in config.MUSIC_PATTERNS[p]:
            head, _, body = line.partition(':')
            lines[head.strip()] = [t for t in body.split() if t != '|']
        for i in range(len(lines['P'])):
            steps.append((lines['P'][i], lines['T'][i], lines['N'][i], tr))
    return steps, starts


def main(out_path):
    out = ['# FamiTracker text export 0.4.2', '',
           '# Song information', 'TITLE           "JUNKYARD SURVIVAL placeholder music"',
           'AUTHOR          ""', 'COPYRIGHT       ""', '',
           '# Song comment', 'COMMENT         "Pulse 1 tune, triangle bass, noise drums. Pulse 2 is kept free for sound effects."',
           '', '# Global settings', 'MACHINE         0', 'FRAMERATE       0',
           'EXPANSION       0', 'VIBRATO         1', 'SPLIT           32', '']
    songs = list(config.MUSIC_SONGS.items())
    out.append('# Macros')
    for i, (name, s) in enumerate(songs):
        # tune volume: starts at 'volume', drops 1 every 'decay' frames to 'floor'
        vol, v, frames = [], s['volume'], 0
        while True:
            vol.append(v)
            frames += 1
            if s['decay'] == 0 or v <= s['floor'] or len(vol) >= 60:
                break
            if frames % s['decay'] == 0:
                v -= 1
        # scale 0-15 steps: the instrument is used at volume F
        out.append('MACRO 0 %d %d -1 0 : %s' % (i, len(vol) - 1, ' '.join(str(x) for x in vol)))
        out.append('MACRO 4 %d -1 -1 0 : %d' % (i, s['duty']))
    out.append('MACRO 0 %d 14 -1 0 : %s' % (len(songs), ' '.join(str(15 - k) for k in range(16))))
    out += ['', '# Instruments']
    for i, (name, s) in enumerate(songs):
        out.append('INST2A03 %3d %3d -1 -1 -1 %3d "%s tune"' % (i, i, i, name.title()))
    out.append('INST2A03 %3d %3d -1 -1 -1  -1 "Drum"' % (len(songs), len(songs)))
    out.append('INST2A03 %3d  -1 -1 -1 -1  -1 "Triangle bass"' % (len(songs) + 1))
    out += ['', '# Tracks', '']
    tri_i, drum_i = len(songs) + 1, len(songs)
    for ti, (name, s) in enumerate(songs):
        steps, starts = chunks(name, s)
        lens = {len([x for x in config.MUSIC_PATTERNS[p if isinstance(p, str) else p[0]][0].partition(':')[2].split() if x != '|'])
                for p in s['order']}
        R = 12 if all(n % 12 == 0 and n % 16 for n in lens) else 16
        if len(steps) % R or any(x % R for x in starts):
            sys.exit('ft_export: %s: patterns must be multiples of %d steps' % (name, R))
        n = len(steps) // R
        out.append('TRACK %3d %3d 150 "%s"' % (R, s['step'], name.title()))
        out.append('COLUMNS : 0 0 0 0 0')
        for k in range(n):
            out.append('ORDER %02X : %s' % (k, ' '.join(['%02X' % k] * 5)))
        out.append('')
        loop = starts[s['loop']] // R
        for k in range(n):
            out.append('PATTERN %02X' % k)
            for r in range(R):
                p, t, d, tr = steps[k * R + r]
                if p == '.':
                    c0 = EMPTY
                elif p == '-':
                    c0 = '--- .. . ...'
                else:
                    c0 = '%s %02X F ...' % (note(music.midi(p) + tr), ti)
                if t == '.':
                    c2 = EMPTY
                elif t == '-':
                    c2 = '--- .. . ...'
                else:
                    c2 = '%s %02X . ...' % (note(music.midi(t) + tr), tri_i)
                if d == '.':
                    c3 = EMPTY
                else:
                    pitch, v = config.MUSIC_DRUMS[d]
                    c3 = '%X-# %02X %X ...' % (15 - pitch, drum_i, v)
                c1 = EMPTY
                if k == n - 1 and r == R - 1:
                    c1 = '... .. . B%02X' % loop     # loop the song
                out.append('ROW %02X : %s : %s : %s : %s : %s' % (r, c0, c1, c2, c3, EMPTY))
            out.append('')
    open(out_path, 'w').write('\n'.join(out) + '\n')


if __name__ == '__main__':
    main(sys.argv[1])
