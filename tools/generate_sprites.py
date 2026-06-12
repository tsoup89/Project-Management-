#!/usr/bin/env python3
"""Placeholder pixel-art asset generator for "The Adventures of Linny Jenkins".

Pure Python stdlib (zlib + struct PNG writer). Deterministic / idempotent:
running twice produces byte-identical output.

Usage:
    python3 tools/generate_sprites.py              # generate all assets
    python3 tools/generate_sprites.py --previews   # also write scaled previews to /tmp
"""

import os
import struct
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPRITES = os.path.join(ROOT, "assets", "sprites")

# ---------------------------------------------------------------------------
# Palette (TIC-80 / SWEETIE-16 derived, plus one skin + one brown)
# ---------------------------------------------------------------------------

def hx(s):
    return (int(s[1:3], 16), int(s[3:5], 16), int(s[5:7], 16), 255)

OUTLINE = hx("#1a1c2c")
PURPLE  = hx("#5d275d")
RED     = hx("#b13e53")
ORANGE  = hx("#ef7d57")
YELLOW  = hx("#ffcd75")
GREEN   = hx("#38b764")
TEAL    = hx("#257179")
NAVY    = hx("#29366f")
BLUE    = hx("#3b5dc9")
SKY     = hx("#41a6f6")
CYAN    = hx("#73eff7")
WHITE   = hx("#f4f4f4")
GRAY    = hx("#94b0c2")
SLATE   = hx("#566c86")
DSLATE  = hx("#333c57")
SKIN    = hx("#f0c297")
BROWN   = hx("#7a5742")
CLEAR   = (0, 0, 0, 0)

# global stencil character map
C = {
    "o": OUTLINE, "s": DSLATE, "k": SKIN, "K": ORANGE, "t": TEAL,
    "T": CYAN, "n": NAVY, "b": BLUE, "B": SKY, "r": RED, "p": PURPLE,
    "y": YELLOW, "g": GREEN, "w": WHITE, "G": GRAY, "S": SLATE,
    "N": BROWN,
}

# ---------------------------------------------------------------------------
# PNG writer + Canvas
# ---------------------------------------------------------------------------

def write_png(path, w, h, rows):
    """rows: list of h rows, each a list of w (r,g,b,a) tuples."""
    assert len(rows) == h, "%s: row count %d != %d" % (path, len(rows), h)
    raw = bytearray()
    for row in rows:
        assert len(row) == w, "%s: row width %d != %d" % (path, len(row), w)
        raw.append(0)  # filter type 0
        for (r, g, b, a) in row:
            raw += bytes((r, g, b, a))

    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data +
                struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), 9)
    blob = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) +
            chunk(b"IDAT", idat) + chunk(b"IEND", b""))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(blob)


class Canvas:
    def __init__(self, w, h, fill=None):
        self.w, self.h = w, h
        f = CLEAR if fill is None else fill
        self.px = [[f for _ in range(w)] for _ in range(h)]

    def set(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y][x] = c

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[y][x]
        return CLEAR

    def rect(self, x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.set(xx, yy, c)

    def hline(self, x, y, w, c):
        self.rect(x, y, w, 1, c)

    def vline(self, x, y, h, c):
        self.rect(x, y, 1, h, c)

    def blit(self, other, dx, dy):
        for y in range(other.h):
            for x in range(other.w):
                c = other.px[y][x]
                if c[3] > 0:
                    self.set(dx + x, dy + y, c)

    def scaled(self, f):
        out = Canvas(self.w * f, self.h * f)
        for y in range(self.h):
            for x in range(self.w):
                c = self.px[y][x]
                if c[3] > 0:
                    out.rect(x * f, y * f, f, f, c)
        return out


def stencil(rows, w, h, pal=None):
    """ASCII stencil -> Canvas. '.' transparent; rows right-padded to w."""
    pal = pal or C
    cv = Canvas(w, h)
    assert len(rows) <= h, "stencil too tall: %d > %d" % (len(rows), h)
    for y, row in enumerate(rows):
        assert len(row) <= w, "stencil row %d too wide (%d > %d): %r" % (
            y, len(row), w, row)
        for x, ch in enumerate(row):
            if ch != ".":
                assert ch in pal, "unknown char %r in row %d" % (ch, y)
                cv.set(x, y, pal[ch])
    return cv


def sheet(frames, fw, fh):
    """Lay frames out in a horizontal strip of fixed frame width."""
    cv = Canvas(fw * len(frames), fh)
    for i, fr in enumerate(frames):
        assert fr.w == fw and fr.h == fh, "frame %d is %dx%d, want %dx%d" % (
            i, fr.w, fr.h, fw, fh)
        cv.blit(fr, i * fw, 0)
    return cv


MANIFEST = []


def save(relpath, cv, exp_w, exp_h, fw, fh, frame_names):
    assert cv.w == exp_w and cv.h == exp_h, "%s: %dx%d != expected %dx%d" % (
        relpath, cv.w, cv.h, exp_w, exp_h)
    assert exp_w == fw * len(frame_names) and exp_h == fh
    path = os.path.join(ROOT, relpath)
    write_png(path, cv.w, cv.h, cv.px)
    MANIFEST.append((relpath, cv.w, cv.h, fw, fh, frame_names))
    return cv


def rep(base, start, new_rows):
    """Copy of stencil rows with rows replaced starting at index `start`."""
    out = list(base)
    for i, row in enumerate(new_rows):
        out[start + i] = row
    return out


def remap(rows, table):
    return ["".join(table.get(ch, ch) for ch in row) for row in rows]


def lcg(seed):
    s = seed & 0x7FFFFFFF
    while True:
        s = (s * 1103515245 + 12345) & 0x7FFFFFFF
        yield s

# ===========================================================================
# LINNY  (16x24, frames: idle run1 run2 jump slide hurt)
# Skinny pale girl, long near-black hair past shoulders, teal shirt,
# dark navy pants. Faces RIGHT.
# ===========================================================================

LINNY_IDLE = [
    "................",
    "....ooooooo.....",
    "...ooossooooo...",
    "...oooooooooo...",
    "..ooooookkkkko..",
    "..oosooookokok..",
    "..ooooookkkkko..",
    "..oooooo.kkko...",
    "..ooooo..kk.....",
    "..ooooo.ttttt...",
    "..oooo.ttttttk..",
    "..oooo.ttttttk..",
    "..oooo.tttttt...",
    "...ooo..ttttt...",
    "...ooo..nnnnn...",
    "....oo..nnnnn...",
    "........nn.nn...",
    "........nn.nn...",
    "........nn.nn...",
    "........nn.nn...",
    "........nn.nn...",
    "........oo.oo...",
    "........oo.ooo..",
    "................",
]

LINNY_RUN1 = rep(LINNY_IDLE, 16, [
    ".......nn..nnn..",
    "......nn....nn..",
    "......nn....nn..",
    ".....nn.....nn..",
    ".....oo.....oo..",
    ".....oo.....ooo.",
    "................",
    "................",
])

LINNY_RUN2 = rep(LINNY_IDLE, 16, [
    ".......nnnnn....",
    ".......nn.nn....",
    "........nn.nn...",
    "........nn..nn..",
    "........oo..oo..",
    ".......oo...ooo.",
    "................",
    "................",
])

LINNY_JUMP = rep(LINNY_IDLE, 9, [
    "..ooooo.ttttt...",
    "..oooo.ttttttk..",
    "..oooo.tttttkk..",
    "..oooo.tttttt...",
    "...ooo..ttttt...",
    "...ooo.nnnnnn...",
    "....oonn..nnn...",
    "......nn..nn....",
    "......oo..oo....",
    ".....ooo..ooo...",
    "................",
    "................",
    "................",
    "................",
    "................",
])

# slide: hugging a pole (gray pole at right), arms up gripping it
LINNY_SLIDE = [
    "............oG..",
    "...........koG..",
    "....ooooo..koG..",
    "...ooossoo.koG..",
    "...oooooookkoG..",
    "..ooooookkkkoG..",
    "..oosooookokoG..",
    "..ooooookkkkoG..",
    "..oooooo.kkooG..",
    "..ooooo..kk.oG..",
    "..ooooo.ttttoG..",
    "..oooo.tttttoG..",
    "..oooo.tttttoG..",
    "..oooo.tttttoG..",
    "...ooo..ttttoG..",
    "...ooo..nnnnoG..",
    "....oo..nnnnoG..",
    "........nnnnoG..",
    "........nn.noG..",
    "........nn.noG..",
    "........nn.noG..",
    "........nn.noG..",
    "........oo.ooG..",
    "........oo.ooG..",
]

# hurt: X eyes (red), open mouth, knocked-back pose, hair tossed forward
LINNY_HURT = rep(rep(LINNY_IDLE, 4, [
    "..ooooookkkkko..",
    "..oosoookrkrk...",
    "..ooooookkokko..",
    "..oooooo.kkko...",
]), 16, [
    ".......nn..nn...",
    "......nn....nn..",
    "......nn....nn..",
    ".....nn......nn.",
    ".....oo......oo.",
    "....ooo.....ooo.",
    "................",
    "................",
])

# ===========================================================================
# LINNY GIRAFFE (16x40, frames: idle run1 run2 jump)
# Yellow body + long neck, orange patches, ossicones, Linny's dark hair.
# ===========================================================================

GIRAFFE_IDLE = [
    "......o..o......",
    "......o..o......",
    "....oooooooo....",
    "...ooosoyyyyo...",
    "...ooooyyoyoyo..",
    "...oooyyyyyyyo..",
    "...oooyyKyyyo...",
    "...oooo.yyo.....",
    "...oooo.yyo.....",
    "...ooo.oyyo.....",
    "...ooo.oyyo.....",
    "...ooo.oyKyo....",
    "....oo.oyyyo....",
    "....oo.oyyyo....",
    ".......oyKyo....",
    ".......oyyyo....",
    ".......oyyyo....",
    ".......oyKyo....",
    ".......oyyyo....",
    ".......oyyyo....",
    ".......oyyyo....",
    ".......oKyyo....",
    ".......oyyyo....",
    ".......oyyyo....",
    "......oyyyyo....",
    "...oooyyyyyyo...",
    "..oyyyyyKyyyyo..",
    "..oyyKyyyyKyyo..",
    "..oyyyyyyyyyyo..",
    "..oyyyKyyyyKyo..",
    "..oyyyyyyKyyyo..",
    "...oyyyyyyyyo...",
    "....oyy..yyo....",
    "....oyy..yyo....",
    "....oyy..yyo....",
    "....oyy..yyo....",
    "....oyy..yyo....",
    "....oyy..yyo....",
    "....ooo..ooo....",
    "................",
]

GIRAFFE_RUN1 = rep(GIRAFFE_IDLE, 32, [
    "...oyy....yyo...",
    "...oyy....yyo...",
    "..oyy......yyo..",
    "..oyy......yyo..",
    ".oyy........yyo.",
    ".ooo........ooo.",
    "................",
    "................",
])

GIRAFFE_RUN2 = rep(GIRAFFE_IDLE, 32, [
    "....oyy..yyo....",
    ".....oyyyyo.....",
    ".....oyyyyo.....",
    ".....oyy.yyo....",
    "....oyy...yyo...",
    "....ooo...ooo...",
    "................",
    "................",
])

GIRAFFE_JUMP = rep(GIRAFFE_IDLE, 32, [
    "....oyy..yyo....",
    "...oyy....yyo...",
    "...oyy....yyo...",
    "...ooo....ooo...",
    "................",
    "................",
    "................",
    "................",
])

# ===========================================================================
# LINNY LIZARD (24x16, frames: idle run1 run2 jump climb1 climb2)
# Green lizard, low + long, tail left, dark hair tuft, faces RIGHT.
# ===========================================================================

LIZARD_IDLE = [
    "........................",
    "................oo.oo...",
    "...............ooooo....",
    "...............oooooo...",
    "..............ogggggggo.",
    "..............ogogggogo.",
    "oo............oggggggggo",
    ".oo......ooooooggggggoo.",
    "..oo...ooggggggggggggo..",
    "...oooogggggggggggggo...",
    "....ooggggggggggggggo...",
    "......oggggggggggggo....",
    ".......og.ogggog.go.....",
    ".......oo..oo..oo.......",
    ".......oo..oo...oo......",
    "........................",
]

LIZARD_RUN1 = rep(LIZARD_IDLE, 12, [
    ".......og.ogggog.go.....",
    "......oo...oo....oo.....",
    ".....oo....oo.....oo....",
    "........................",
])

LIZARD_RUN2 = rep(LIZARD_IDLE, 12, [
    ".......og.ogggog.go.....",
    "........oo.oo..oo.......",
    ".........oo.oo.oo.......",
    "........................",
])

LIZARD_JUMP = rep(LIZARD_IDLE, 12, [
    ".......oggogggoggo......",
    ".......oo..oo..oo.......",
    "........................",
    "........................",
])

LIZARD_CLIMB1 = rep(LIZARD_IDLE, 11, [
    "....ooggggggggggggoo....",
    "..ooo.og.ogggog.g.ooo...",
    ".oo.....................",
    "........................",
    "........................",
])

LIZARD_CLIMB2 = rep(LIZARD_IDLE, 11, [
    "..ooooggggggggggggo.....",
    "oo....og.ogggog.g.oo....",
    "...................oo...",
    "....................oo..",
    "........................",
])

# ===========================================================================
# LINNY HANGRY (16x24, frames: idle run1 run2 jump)
# Red-tinted clothes, hair flying UP, V-brow, clenched white teeth.
# ===========================================================================

HANGRY_HEAD = [
    "..o..o..o.......",
    "..oo.oo.oo......",
    "..ooooooooo.....",
    "..oooooooooo....",
    "..ooooookkkkko..",
    "..oooooookokok..",
    "..ooooookkkkko..",
    "..oooooowwwwo...",
    "..ooooo..kk.....",
]


def hangrify(rows):
    body = remap(rows[9:], {"t": "r", "n": "p"})
    return HANGRY_HEAD + body


HANGRY_IDLE = hangrify(LINNY_IDLE)
HANGRY_RUN1 = hangrify(LINNY_RUN1)
HANGRY_RUN2 = hangrify(LINNY_RUN2)
HANGRY_JUMP = rep(HANGRY_IDLE, 16, [
    "......pp..ppp...",
    "......pp..pp....",
    "......oo..oo....",
    ".....ooo..ooo...",
    "................",
    "................",
    "................",
    "................",
])

# ===========================================================================
# TOM (16x24, frames: idle run1 run2 jump kneel wave)
# Short brown hair, blue shirt. Faces RIGHT.
# ===========================================================================

TOM_IDLE = [
    "................",
    ".....oooooo.....",
    "....oNNNNNNo....",
    "....oNNNNNNNo...",
    "....oNkkkkkko...",
    "....okkokoko....",
    "....okkkkkko....",
    ".....okkkko.....",
    "......okko......",
    "....obbbbbb.....",
    "...kbbbbbbbk....",
    "...kbbbbbbbk....",
    "....bbbbbbb.....",
    "....obbbbbo.....",
    "....onnnnno.....",
    "....onnnnno.....",
    ".....nn.nn......",
    ".....nn.nn......",
    ".....nn.nn......",
    ".....nn.nn......",
    ".....nn.nn......",
    ".....oo.oo......",
    ".....oo.ooo.....",
    "................",
]

TOM_RUN1 = rep(TOM_IDLE, 16, [
    "....nn...nnn....",
    "...nn.....nn....",
    "...nn.....nn....",
    "..nn......nn....",
    "..oo......oo....",
    "..oo......ooo...",
    "................",
    "................",
])

TOM_RUN2 = rep(TOM_IDLE, 16, [
    "....nnnnn.......",
    "....nn.nn.......",
    ".....nn.nn......",
    ".....nn..nn.....",
    ".....oo..oo.....",
    "....oo...ooo....",
    "................",
    "................",
])

TOM_JUMP = rep(TOM_IDLE, 9, [
    "...kbbbbbb......",
    "..kbbbbbbbk.....",
    "..obbbbbbbk.....",
    "....bbbbbbb.....",
    "....obbbbbo.....",
    "....nnnnnnn.....",
    "...onn..nnn.....",
    "....nn..nn......",
    "....oo..oo......",
    "...ooo..ooo.....",
    "................",
    "................",
    "................",
    "................",
    "................",
]
)

# kneel: down on one knee, arm extended right holding tiny ring + sparkle
TOM_KNEEL = [
    "................",
    "................",
    "................",
    "................",
    "................",
    ".....oooooo.....",
    "....oNNNNNNo....",
    "....oNNNNNNNo...",
    "....oNkkkkkko...",
    "....okkokoko....",
    "....okkkkkko....",
    ".....okkkko..T..",
    "......okko..oyo.",
    "....obbbbbkk.o..",
    "...kbbbbbbb.....",
    "...obbbbbbb.....",
    "....bbbbbbb.....",
    "....obbbbbo.....",
    "....onnnnnnnn...",
    "....onn....nn...",
    "....nn.....nn...",
    "....nn.....oo...",
    "..oonnoo........",
    "................",
]

TOM_WAVE = rep(TOM_IDLE, 0, [
    "...........kk...",
    ".....ooooookk...",
    "....oNNNNNNkk...",
    "....oNNNNNNbo...",
    "....oNkkkkkbo...",
    "....okkokokbo...",
    "....okkkkkkb....",
    ".....okkkkob....",
    "......okkobb....",
    "....obbbbbb.....",
    "...kbbbbbbb.....",
    "...kbbbbbbb.....",
])

# ===========================================================================
# ENEMY: DRUNK BRO (16x24, 2 wobble-walk frames)
# Backwards red cap, red solo cup, wobbly. Faces RIGHT.
# ===========================================================================

DRUNKBRO_1 = [
    "................",
    "....oooooo......",
    "...orrrrrro.....",
    "..orrrrrrrro....",
    "...ookkkkkko....",
    "...okkokoko.....",
    "...okkkkkko.....",
    "....okkkko......",
    ".....okko..ww...",
    "....owwwwo.rr...",
    "...kwwwwwwkrr...",
    "...kwwwwwwkoo...",
    "....wwwwww......",
    "....owwwwo......",
    "....oSSSSo......",
    "....oSSSSo......",
    "....SS.SS.......",
    "....SS..SS......",
    "...SS...SS......",
    "...SS....SS.....",
    "...oo....SS.....",
    "..ooo....oo.....",
    ".........ooo....",
    "................",
]

DRUNKBRO_2 = [
    "................",
    ".....oooooo.....",
    "....orrrrrro....",
    "...orrrrrrrro...",
    "....ookkkkkko...",
    "....okkokoko....",
    "....okkkkkko....",
    ".....okkkko.....",
    "......okko..ww..",
    ".....owwwwo.rr..",
    "....kwwwwwwkrr..",
    "....kwwwwwwkoo..",
    ".....wwwwww.....",
    "....owwwwo......",
    "....oSSSSo......",
    "...oSSSSo.......",
    "....SS.SS.......",
    "...SS...SS......",
    "...SS...SS......",
    "..SS....SS......",
    "..SS....oo......",
    "..oo....ooo.....",
    ".ooo............",
    "................",
]

# ===========================================================================
# ENEMY: BOUNCER (16x32, frames: stand charge mad)
# Big wide guy in black suit + sunglasses. Faces RIGHT.
# ===========================================================================

BOUNCER_STAND = [
    "................",
    ".....ooooo......",
    "....ooooooo.....",
    "....okkkkko.....",
    "....ooooooGo....",
    "....okkkkko.....",
    "....okkkkko.....",
    ".....okkko......",
    "...oosssssoo....",
    "..oossssssssoo..",
    ".oossssssssssoo.",
    ".ossossssssosso.",
    ".ossossssssosso.",
    ".ossossssssosso.",
    ".ossossssssosso.",
    ".ossossssssosso.",
    ".oskossssssokso.",
    ".oooossssssoooo.",
    "....ossssss.....",
    "....ossssss.....",
    "....ossssso.....",
    "....ossssso.....",
    "....oss.sso.....",
    "....oss.sso.....",
    "....oss.sso.....",
    "....oss.sso.....",
    "....oss.sso.....",
    "....oss.sso.....",
    "....oss.sso.....",
    "...ooo..ooo.....",
    "...oooo.oooo....",
    "................",
]

BOUNCER_CHARGE = [
    "................",
    "................",
    "......ooooo.....",
    ".....ooooooo....",
    ".....okkkkko....",
    ".....ooooooGo...",
    ".....okkkkko....",
    "......okkko.....",
    "...oossssssoo...",
    "..oosssssssskko.",
    ".oossssssssoo...",
    ".ossossssssskko.",
    ".ossossssssoo...",
    ".ossosssssso....",
    ".ossosssssso....",
    ".oooossssssoo...",
    "....osssssss....",
    "....ossssss.....",
    "....ossssss.....",
    "....ossssso.....",
    "....ossssso.....",
    "....oss.ssoo....",
    "...oss...sso....",
    "...oss....sso...",
    "..oss.....sso...",
    "..oss......sso..",
    ".oss.......sso..",
    ".oss........oo..",
    ".oo.........ooo.",
    ".ooo............",
    "................",
    "................",
]

BOUNCER_MAD = rep(BOUNCER_STAND, 3, [
    "....okkkkko.....",
    "....okorkoro....",
    "....okkkkko.....",
    "....okwwwko.....",
])

# ===========================================================================
# HAZARD: SPILL (16x8) glossy purple puddle
# ===========================================================================

SPILL = [
    "................",
    "................",
    "................",
    "....ooooooo.....",
    "..oopppppppoo...",
    ".opppTTppppppo..",
    "opppppppppTppppo",
    ".oooooooooooooo.",
]

# ===========================================================================
# ENEMY: VIRUS (16x16, 2 frames) round green blob w/ spikes, angry eyes
# ===========================================================================

VIRUS_1 = [
    ".......oo.......",
    "...o...og...o...",
    "...oo..og..oo...",
    "....ooooooo.....",
    "...ogggggggo....",
    "..oggogggoggo...",
    "oooggoggggogooo.",
    ".goggggggggggog.",
    ".goggwgggwgggog.",
    "oooggogggogooo..",
    "..ogggwwwgggo...",
    "...ogggggggo....",
    "....ooooooo.....",
    "...oo..og..oo...",
    "...o...og...o...",
    ".......oo.......",
]

VIRUS_2 = [
    "................",
    ".......oo.......",
    "..oo...og...oo..",
    "...oooooooooo...",
    "...ogggggggo....",
    "..oggogggoggo...",
    ".ooggoggggogoo..",
    "ogoggggggggggog.",
    "ogoggwgggwgggog.",
    ".ooggogggogoo...",
    "..ogggwwwgggo...",
    "...ogggggggo....",
    "...oooooooooo...",
    "..oo...og...oo..",
    ".......oo.......",
    "................",
]

# ===========================================================================
# ENEMY: TP HOARDER (24x24, 2 walk frames)
# Person pushing a gray wireframe cart stacked with white TP rolls. Right.
# ===========================================================================

TP_HOARDER_1 = [
    "............wwwo.wwwo...",
    "...oooo.....wowo.wowo...",
    "..oNNNNo....wwwo.wwwo...",
    "..oNkkkko...oooo.oooo...",
    "..okkokko..wwwo.wwwo....",
    "..okkkkko..wowo.wowo....",
    "...okkko...wwwo.wwwo....",
    "....oko....oooo.oooo....",
    "...obbbb..wwwo.wwwo.....",
    "..obbbbbb.wowo.wowo.....",
    "..obbbbbkkwwwo.wwwo.....",
    "..obbbbb..Gooo.oooG.....",
    "..obbbbb..G.......G.....",
    "...obbbo..G.......G.....",
    "...onnno..GGGGGGGGG.....",
    "...onnno..G.......G.....",
    "....nnn...G.......G.....",
    "....nnn...GGGGGGGGG.....",
    "...nn.nn...G.....G......",
    "...nn..nn..G.....G......",
    "..nn...nn..oo...oo......",
    "..oo....oo.oGo..oGo.....",
    "..oo....oo..oo...oo.....",
    "........................",
]

TP_HOARDER_2 = rep(TP_HOARDER_1, 18, [
    "....nnnn...G.....G......",
    "....nnnn...G.....G......",
    "....nn.nn..oo...oo......",
    "...nn..oo..oGo..oGo.....",
    "...oo.......oo...oo.....",
    "........................",
])

# ===========================================================================
# ENEMY: RAT (12x8, 2 frames) gray rat, pink tail/ears, faces RIGHT
# ===========================================================================

RAT_1 = [
    "............",
    "K......oo...",
    ".K....oKKo..",
    ".K..ooGGGoo.",
    "..ooGGGGoGGo",
    ".oGGGGGGGGoo",
    "..oGGGGGGo..",
    "...oo..oo...",
]

RAT_2 = rep(RAT_1, 6, [
    "..oGGGGGGo..",
    "..oo....oo..",
])

# ===========================================================================
# ENEMY: PIGEON (16x12, frames: perch fly1 fly2) gray, teal neck pixel
# ===========================================================================

PIGEON_PERCH = [
    "................",
    "..........oo....",
    ".........oGGo...",
    ".........oGoGoK.",
    "....ooooooGGo...",
    "oo.oGGGGGtGGo...",
    ".ooGGGSSGGGGo...",
    "..oGGGGSSGGo....",
    "...oGGGGGGo.....",
    "....ooooo.......",
    "......K..K......",
    ".....KK..KK.....",
]

PIGEON_FLY1 = [
    "................",
    "....oo.....oo...",
    "...oGGo...oGGo..",
    "...oGGGo.oGoGoK.",
    "....oGGGooGGo...",
    "oo.oGGGGGtGGo...",
    ".ooGGGSSGGGGo...",
    "..oGGGGSSGGo....",
    "...oGGGGGGo.....",
    "....ooooo.......",
    "................",
    "................",
]

PIGEON_FLY2 = [
    "................",
    "..........oo....",
    ".........oGGo...",
    ".........oGoGoK.",
    "....ooooooGGo...",
    "oo.oGGGGGtGGo...",
    ".ooGGGSSGGGGo...",
    "..oGGGGSSGGo....",
    "..oGGGGGGGo.....",
    "..oGGoooo.......",
    "...oGGo.........",
    "....oo..........",
]

# ===========================================================================
# ENEMY: TAXI (32x16, 2 frames, wheel animation) yellow NYC cab, faces RIGHT
# ===========================================================================

TAXI_1 = [
    "................................",
    "..............ooooo............",
    "..............owwwo............",
    "..........oooooooooooo.........",
    ".........oyyyyyyyyyyyyo........",
    "........oyoBBBoyyoBBBoyo.......",
    ".......oyyoBBBoyyoBBBoyyo......",
    "..oooooyyyooooooooooooyyyoooo..",
    ".oyyyyyyyyyyyyyyyyyyyyyyyyyyyo.",
    ".oyowowowowoyyyyyowowowowoyoyw.",
    ".oyyyyyyyyyyyyyyyyyyyyyyyyyyyo.",
    ".ooooooooooooooooooooooooooooo.",
    "....ooo................ooo.....",
    "...ooooo..............ooooo....",
    "...ooGoo..............ooGoo....",
    "....ooo................ooo.....",
]

TAXI_2 = rep(TAXI_1, 12, [
    "....ooo................ooo.....",
    "...ooooo..............ooooo....",
    "...oGooo..............oGooo....",
    "....ooo................ooo.....",
])

# ===========================================================================
# ENEMY: JOGGER (16x24, 2 run frames) headband, white tank, mid-stride
# ===========================================================================

JOGGER_1 = [
    "................",
    ".....oooooo.....",
    "....oNNNNNNo....",
    "....orrrrrro....",
    "....oNkkkkko....",
    "....okkokoko....",
    "....okkkkkko....",
    ".....okkkko.....",
    "......okko......",
    ".....owwwwo.....",
    "....kwwwwwwk....",
    "....kwwwwwwkk...",
    ".....wwwwww.....",
    ".....owwwwo.....",
    ".....onnnno.....",
    ".....onnnno.....",
    "....nn...nnn....",
    "...nn.....nn....",
    "...nn.....nn....",
    "..nn......nn....",
    "..oo......oo....",
    "..oo......ooo...",
    "................",
    "................",
]

JOGGER_2 = rep(JOGGER_1, 16, [
    ".....nnnnn......",
    ".....nn.nn......",
    "......nn.nn.....",
    "......nn..nn....",
    "......oo..oo....",
    ".....oo...ooo...",
    "................",
    "................",
])

# ===========================================================================
# BOSS: UES LADY (24x32, frames: idle walk1 walk2 telegraph swing stunned)
# Gray bun, pearls, purple cardigan, gray walker held IN FRONT. Faces RIGHT.
# ===========================================================================

BOSS_IDLE = [
    "........................",
    ".......oooo.............",
    "......owwGwo............",
    ".......oooo.............",
    "......owwwwwo...........",
    ".....owwwwwwwo..........",
    ".....owwkkkkko..........",
    ".....owkkokoko..........",
    ".....owkkkkkko..........",
    ".....owwkkooko..........",
    "......ow.kkko...........",
    ".......owkko............",
    "......opwpwpo...........",
    ".....oppppppoooooooo....",
    "....opppppppkkGGGGGGo...",
    "....oppopppppo..G..G....",
    "....oppoppppppo.G..G....",
    "....oppopppppppoG..G....",
    "....opppppppppkkG..G....",
    "....oppppppppo..G..G....",
    "....oppppppppo..G..G....",
    "....oppppppppo.oG..Go...",
    "....oppppppppo.oG..Go...",
    "....opppppppppo.G..G....",
    ".....opppppppo..G..G....",
    ".....opppppppo..G..G....",
    "......oss.sso...G..G....",
    "......oss.sso...G..G....",
    "......oss.sso..oo..oo...",
    "......oss.sso..oo..oo...",
    ".....ooo..ooo...........",
    "........................",
]

BOSS_WALK1 = rep(BOSS_IDLE, 25, [
    ".....opppppppo..G..G....",
    "......oss..sso..G..G....",
    "......oss..sso..G..G....",
    ".....oss....ss.oo..oo...",
    ".....oss....ss.oo..oo...",
    "....ooo......ooo........",
    "........................",
])

BOSS_WALK2 = rep(BOSS_IDLE, 25, [
    ".....opppppppo..G..G....",
    "......osssso....G..G....",
    "......osssso....G..G....",
    "......ss..ss...oo..oo...",
    "......ss...ss..oo..oo...",
    ".....ooo...ooo..........",
    "........................",
])

BOSS_TELEGRAPH = [
    "....oGGGGGGGGGGGGo......",
    "....oG....GG....Go......",
    "....oG....GG....Go......",
    "....kk....GG....kk......",
    ".....k.oooo.....k.......",
    ".....kowwGwo....k.......",
    ".....okoooo.....k.......",
    ".....owwwwwo....k.......",
    "....owwwwwwwo...k.......",
    "....owwkkkkko..ok.......",
    "....owkkrkrko..o........",
    "....owkkkkkko..o........",
    "....owwkoooko..o........",
    ".....ow.kkko..o.........",
    "......owkko..o..........",
    ".....opwpwpoo...........",
    "....opppppppo...........",
    "...opppppppppo..........",
    "...opppppppppo..........",
    "...oppopppppppo.........",
    "...oppoppppppppo........",
    "...oppopppppppo.........",
    "...opppppppppo..........",
    "...opppppppppo..........",
    "...opppppppppo..........",
    "....opppppppo...........",
    "....opppppppo...........",
    ".....oss.sso............",
    ".....oss.sso............",
    ".....oss.sso............",
    "....ooo..ooo............",
    "........................",
]

BOSS_SWING = [
    "........................",
    ".......oooo.............",
    "......owwGwo............",
    ".......oooo.............",
    "......owwwwwo...........",
    ".....owwwwwwwo..........",
    ".....owwkkkkko..........",
    ".....owkkrkrko..........",
    ".....owkkkkkko..........",
    ".....owwkwwwko..........",
    "......ow.kkko...........",
    ".......owkko............",
    "......opwpwpo...........",
    ".....opppppppo..........",
    "....opppppppppkkkk......",
    "....oppoppppppoGGGGGGGo.",
    "....oppopppppppo.G...G..",
    "....oppoppppppkkkG...G..",
    "....opppppppppoGGGGGGGo.",
    "....oppppppppo...G...G..",
    "....oppppppppo...G...G..",
    "....oppppppppo...G...G..",
    "....oppppppppo..oo...oo.",
    "....opppppppppo.oo...oo.",
    ".....opppppppo..........",
    ".....opppppppo..........",
    "......oss.sso...........",
    "......oss.sso...........",
    "......oss.sso...........",
    "......oss.sso...........",
    ".....ooo..ooo...........",
    "........................",
]

BOSS_STUNNED = [
    "......T....T............",
    "....T...oooo...T........",
    ".......owwGwo...........",
    ".....T..oooo..T.........",
    "......owwwwwwo..........",
    ".....owwwwwwwwo.........",
    ".....owwkkkkkko.........",
    ".....owkToksTko.........",
    ".....owkkkkkkko.........",
    ".....owwkkookko.........",
    "......ow.kkkko..........",
    ".......owkkoo...........",
    "......opwpwpo...........",
    ".....oppppppo...........",
    "....oppppppppo..........",
    "....opppppppppo.........",
    "....oppoppppppo..GGGG...",
    "....oppoppppppo..G..G...",
    "....oppoppppppo..G..G...",
    "....opppppppppo..G..G...",
    "....oppppppppo...G..G...",
    "....oppppppppo...G..G...",
    "....oppppppppo...G..G...",
    "....oppppppppo...G..G...",
    "....oppppppppo...G..G...",
    ".....opppppppo...G..G...",
    ".....oss..sso....G..G...",
    ".....oss..sso....G..G...",
    ".....oss..sso...oo..oo..",
    ".....oss..sso...oo..oo..",
    "....ooo....ooo..........",
    "........................",
]

# ===========================================================================
# PROJECTILE: SANITIZER (8x10) bottle, cyan gel, white pump
# ===========================================================================

SANITIZER = [
    "..oooo..",
    "..owwoo.",
    "...oo...",
    ".oooooo.",
    ".oTTTTo.",
    ".oTwTTo.",
    ".owwwwo.",
    ".oTTTTo.",
    ".oTTTTo.",
    ".oooooo.",
]

# ===========================================================================
# POWERUP BOX (16x16, frames: q1 q2 used)
# ===========================================================================

POWERUP_Q1 = [
    "oooooooooooooooo",
    "owyyyyyyyyyyyyoo",
    "oyoyyyyyyyyyyoyo",
    "oyyyyyooooyyyyyo",
    "oyyyyooyyooyyyyo",
    "oyyyyooyyooyyyyo",
    "oyyyyyyyooyyyyyo",
    "oyyyyyyooyyyyyyo",
    "oyyyyyyooyyyyyyo",
    "oyyyyyyyyyyyyyyo",
    "oyyyyyyooyyyyyyo",
    "oyyyyyyooyyyyyyo",
    "oyyyyyyyyyyyyyyo",
    "oyoyyyyyyyyyyoyo",
    "ooyyyyyyyyyyyyso",
    "oooooooooooooooo",
]

POWERUP_Q2 = remap(POWERUP_Q1, {"y": "w", "w": "y"})

POWERUP_USED = [
    "oooooooooooooooo",
    "oGSSSSSSSSSSSSoo",
    "oSoSSSSSSSSSSoSo",
    "oSSSSSSSSSSSSSSo",
    "oSSSSSSSSSSSSSSo",
    "oSSSSSSSSSSSSSSo",
    "oSSSSSSSSSSSSSSo",
    "oSSSSSSSSSSSSSSo",
    "oSSSSSSSSSSSSSSo",
    "oSSSSSSSSSSSSSSo",
    "oSSSSSSSSSSSSSSo",
    "oSSSSSSSSSSSSSSo",
    "oSSSSSSSSSSSSSSo",
    "oSoSSSSSSSSSSoSo",
    "ooSSSSSSSSSSSSso",
    "oooooooooooooooo",
]

# ===========================================================================
# PICKUPS (16x16 each)
# ===========================================================================

PICKUP_GIRAFFE = [
    ".....o....o.....",
    ".....o....o.....",
    "...ooooooooo....",
    "..ooosoyyyyyo...",
    "..oooyyyoyoyo...",
    "..ooyyyyyyyyyo..",
    "..ooyyKyyyyyyo..",
    "..oooyyyyKyyo...",
    "..oooyyyyyyo....",
    "..ooooyyyyo.....",
    "...oo.oyyo......",
    "...oo.oyKyo.....",
    "....o.oyyyo.....",
    "......oyyo......",
    "......oooo......",
    "................",
]

PICKUP_LIZARD = [
    "................",
    "..........oo....",
    ".....ooo.ooo....",
    "....ogggoggggo..",
    "...ogggggoggggo.",
    "..ogggooogoggo..",
    "..oggo...ogggo..",
    "..oggo.oo.ooo...",
    "..oggo.ogo......",
    "..ogggo.ogo.....",
    "...ogggggo......",
    "....ooooo.......",
    "....oo..oo......",
    "................",
    "................",
    "................",
]

PICKUP_HANGRY = [
    "..o.........o...",
    "...o..ooo..o....",
    "....oorrroo.....",
    "...orrrrrrro....",
    "..orrrrrrrrro...",
    "..orrprrrrrro...",
    "..orrrrrrrrro...",
    "..orrrrrwrrro...",
    "...orrrrrrro....",
    "....orrrrro.....",
    ".....ooroo......",
    "..o...oro...o...",
    "...o.owwwo.o....",
    ".....ow.wo......",
    "......o.o.......",
    "................",
]

# ===========================================================================
# FLAGPOLE (8x112), HAM (16x12), HEART (8x8)
# ===========================================================================

def make_flagpole():
    cv = Canvas(8, 112)
    # ball top
    cv.rect(2, 0, 4, 1, OUTLINE)
    cv.rect(1, 1, 6, 4, OUTLINE)
    cv.rect(2, 1, 4, 4, GRAY)
    cv.set(3, 2, WHITE)
    cv.rect(2, 5, 4, 1, OUTLINE)
    # pole
    for y in range(6, 110):
        cv.set(2, y, OUTLINE)
        cv.set(3, y, GRAY)
        cv.set(4, y, SLATE)
        cv.set(5, y, OUTLINE)
    # base
    cv.rect(1, 110, 6, 2, OUTLINE)
    cv.rect(2, 110, 4, 1, SLATE)
    return cv


HAM = [
    "................",
    ".....oooooo.....",
    "...ooKKKKKKoo...",
    "..oKKwKyyKKKKo..",
    ".owwoKKKKyyKKKo.",
    "owooKKKKKKKKyKKo",
    "owooKKyyKKKKKKKo",
    ".owwoKKKyyKKKKo.",
    "..oKKKKKKKyyKo..",
    "...ooKKKKKKoo...",
    ".....oooooo.....",
    "................",
]

HEART = [
    ".oo..oo.",
    "orwworro",
    "orwrrrro",
    "orrrrrro",
    ".orrrro.",
    "..orro..",
    "...oo...",
    "........",
]

# ===========================================================================
# TILESETS (128x16 = eight 16x16 tiles)
# order: ground-top, ground-fill, one-way, breakable, decor-a, decor-b,
#        hazard, solid
# ===========================================================================

def brick_tile(cv, fill, mortar, hi, top=None, accent=None):
    """16x16 brick pattern; optional distinct top edge."""
    cv.rect(0, 0, 16, 16, fill)
    for row in range(4):
        y = row * 4
        cv.hline(0, y + 3, 16, mortar)
        off = 0 if row % 2 == 0 else 4
        for bx in range(off, 16, 8):
            cv.vline(bx, y, 3, mortar)
        # one highlight pixel per brick row
        cv.set((off + 5) % 16, y, hi)
    if top is not None:
        cv.hline(0, 0, 16, OUTLINE)
        cv.hline(0, 1, 16, top)
        if accent is not None:
            for x in range(1, 16, 5):
                cv.set(x, 1, accent)
        cv.hline(0, 2, 16, mortar)


def oneway_tile(surface, hi):
    cv = Canvas(16, 16)
    cv.hline(0, 2, 16, OUTLINE)
    cv.hline(0, 3, 16, surface)
    cv.hline(0, 4, 16, surface)
    cv.hline(0, 5, 16, OUTLINE)
    for x in (2, 7, 12):
        cv.set(x, 3, hi)
    # little support nubs
    for x in (2, 12):
        cv.rect(x, 6, 2, 2, OUTLINE)
    return cv


def crate_tile():
    cv = Canvas(16, 16)
    cv.rect(0, 0, 16, 16, BROWN)
    cv.rect(0, 0, 16, 1, OUTLINE)
    cv.rect(0, 15, 16, 1, OUTLINE)
    cv.rect(0, 0, 1, 16, OUTLINE)
    cv.rect(15, 0, 1, 16, OUTLINE)
    # plank seams
    cv.hline(1, 5, 14, OUTLINE)
    cv.hline(1, 10, 14, OUTLINE)
    # X brace
    for i in range(14):
        cv.set(1 + i, 1 + i, OUTLINE)
        cv.set(14 - i, 1 + i, OUTLINE)
    # highlights
    cv.set(2, 2, ORANGE)
    cv.set(13, 12, ORANGE)
    return cv


def tp_stack_tile():
    """COVID 'breakable': stack of TP rolls."""
    cv = Canvas(16, 16)
    for ry, off in ((1, 1), (6, 3), (11, 1)):
        for rx in range(off, 13, 5):
            cv.rect(rx, ry, 5, 4, WHITE)
            cv.rect(rx, ry, 5, 1, OUTLINE)
            cv.rect(rx, ry + 3, 5, 1, OUTLINE)
            cv.set(rx, ry + 1, OUTLINE)
            cv.set(rx, ry + 2, OUTLINE)
            cv.set(rx + 4, ry + 1, OUTLINE)
            cv.set(rx + 4, ry + 2, OUTLINE)
            cv.set(rx + 2, ry + 1, GRAY)  # roll hole
    cv.hline(0, 15, 16, OUTLINE)
    return cv


def spikes_tile(base, spike, tip):
    cv = Canvas(16, 16)
    cv.rect(0, 12, 16, 4, base)
    cv.hline(0, 12, 16, OUTLINE)
    for sx in (0, 8):
        # sharp triangle spike, 8 wide, 8 tall
        for i in range(4):
            w = 2 * (i + 1)
            x0 = sx + 4 - (i + 1)
            cv.rect(x0, 4 + i * 2, w, 2, spike)
            cv.set(x0, 4 + i * 2, OUTLINE)
            cv.set(x0, 5 + i * 2, OUTLINE)
            cv.set(x0 + w - 1, 4 + i * 2, OUTLINE)
            cv.set(x0 + w - 1, 5 + i * 2, OUTLINE)
        cv.rect(sx + 3, 4, 2, 2, tip)
    return cv


def solid_tile(fill, hi):
    cv = Canvas(16, 16)
    cv.rect(0, 0, 16, 16, fill)
    cv.rect(0, 0, 16, 1, OUTLINE)
    cv.rect(0, 15, 16, 1, OUTLINE)
    cv.rect(0, 0, 1, 16, OUTLINE)
    cv.rect(15, 0, 1, 16, OUTLINE)
    cv.hline(1, 1, 14, hi)
    cv.vline(1, 1, 14, hi)
    cv.rect(4, 4, 8, 8, OUTLINE)
    cv.rect(5, 5, 6, 6, fill)
    cv.set(5, 5, hi)
    return cv


def concrete_tile(cv, top=None):
    cv.rect(0, 0, 16, 16, SLATE)
    rnd = lcg(99)
    for y in range(16):
        for x in range(16):
            if next(rnd) % 9 == 0:
                cv.set(x, y, GRAY)
            elif next(rnd) % 13 == 0:
                cv.set(x, y, DSLATE)
    cv.hline(0, 7, 16, DSLATE)
    cv.vline(7, 8, 8, DSLATE)
    if top:
        cv.hline(0, 0, 16, OUTLINE)
        for x in range(16):
            cv.set(x, 1, YELLOW if (x // 2) % 2 == 0 else OUTLINE)
        cv.hline(0, 2, 16, DSLATE)


def neon_sign_tile():
    cv = Canvas(16, 16)
    cv.rect(2, 2, 12, 10, OUTLINE)
    cv.rect(3, 3, 10, 8, DSLATE)
    cv.rect(4, 4, 8, 2, RED)
    cv.set(5, 4, ORANGE)
    cv.rect(4, 7, 8, 2, CYAN)
    cv.set(10, 7, WHITE)
    cv.vline(7, 12, 4, OUTLINE)
    return cv


def stool_tile():
    cv = Canvas(16, 16)
    cv.rect(3, 3, 10, 3, OUTLINE)
    cv.rect(4, 3, 8, 2, RED)
    cv.set(5, 3, ORANGE)
    cv.vline(4, 6, 9, OUTLINE)
    cv.vline(11, 6, 9, OUTLINE)
    cv.hline(4, 10, 8, GRAY)
    cv.hline(3, 15, 3, OUTLINE)
    cv.hline(10, 15, 3, OUTLINE)
    return cv


def caution_tape_tile():
    cv = Canvas(16, 16)
    cv.rect(0, 5, 16, 5, YELLOW)
    cv.hline(0, 5, 16, OUTLINE)
    cv.hline(0, 9, 16, OUTLINE)
    for x in range(16):
        y = 6 + ((x + 1) % 3)
        cv.set(x, y, OUTLINE)
        cv.set(x, 6 + (x % 3), OUTLINE)
    return cv


def mask_poster_tile():
    cv = Canvas(16, 16)
    cv.rect(2, 1, 12, 14, OUTLINE)
    cv.rect(3, 2, 10, 12, WHITE)
    # face
    cv.rect(5, 4, 6, 3, SKIN)
    cv.set(6, 5, OUTLINE)
    cv.set(9, 5, OUTLINE)
    # mask
    cv.rect(5, 7, 6, 3, CYAN)
    cv.hline(4, 7, 1, OUTLINE)
    cv.hline(11, 7, 1, OUTLINE)
    cv.hline(4, 11, 8, GRAY)
    cv.hline(5, 12, 6, GRAY)
    return cv


def girder_tile():
    cv = Canvas(16, 16)
    cv.rect(0, 1, 16, 2, DSLATE)
    cv.rect(0, 13, 16, 2, DSLATE)
    cv.hline(0, 1, 16, OUTLINE)
    cv.hline(0, 14, 16, OUTLINE)
    for i in range(11):
        cv.set(2 + i, 3 + i, SLATE)
        cv.set(13 - i, 3 + i, SLATE)
    cv.vline(0, 3, 10, SLATE)
    cv.vline(15, 3, 10, SLATE)
    for i in (4, 9):
        cv.set(i, 2, GRAY)
        cv.set(i + 2, 13, GRAY)
    return cv


def bush_tile():
    cv = Canvas(16, 16)
    rows = [
        "......oooo......",
        "...ooogggggoo...",
        "..oggggggggggoo.",
        ".oggtggggggtggo.",
        ".oggggtggggggggo",
        "ogggggggtggggggo",
        "oggtgggggggtgggo",
        ".ogggggtggggggo.",
        "..ooogggggooo...",
        ".....oNNo.......",
        ".....oNNo.......",
        "....ooooooo.....",
    ]
    st = stencil(rows, 16, 16)
    cv.blit(st, 0, 4)
    return cv


def biohazard_tile():
    cv = Canvas(16, 16)
    cv.rect(0, 12, 16, 4, SLATE)
    cv.hline(0, 12, 16, OUTLINE)
    for sx in range(0, 16, 4):
        cv.set(sx + 1, 5, GREEN)
        cv.set(sx + 2, 5, GREEN)
        cv.rect(sx + 1, 6, 2, 2, GRAY)
        cv.rect(sx, 8, 4, 4, GRAY)
        cv.set(sx, 8, OUTLINE)
        cv.set(sx + 3, 8, OUTLINE)
    # drips
    cv.set(2, 13, GREEN)
    cv.set(9, 14, GREEN)
    return cv


def make_tileset_bar():
    tiles = []
    t = Canvas(16, 16); brick_tile(t, NAVY, OUTLINE, BLUE, top=PURPLE, accent=RED); tiles.append(t)
    t = Canvas(16, 16); brick_tile(t, NAVY, OUTLINE, BLUE); tiles.append(t)
    tiles.append(oneway_tile(PURPLE, RED))
    tiles.append(crate_tile())
    tiles.append(neon_sign_tile())
    tiles.append(stool_tile())
    tiles.append(spikes_tile(DSLATE, GRAY, RED))
    tiles.append(solid_tile(NAVY, BLUE))
    return sheet(tiles, 16, 16)


def make_tileset_covid():
    tiles = []
    t = Canvas(16, 16); concrete_tile(t, top=True); tiles.append(t)
    t = Canvas(16, 16); concrete_tile(t); tiles.append(t)
    tiles.append(oneway_tile(GRAY, YELLOW))
    tiles.append(tp_stack_tile())
    tiles.append(caution_tape_tile())
    tiles.append(mask_poster_tile())
    tiles.append(biohazard_tile())
    tiles.append(solid_tile(SLATE, GRAY))
    return sheet(tiles, 16, 16)


def make_tileset_queens():
    tiles = []
    t = Canvas(16, 16); brick_tile(t, ORANGE, RED, YELLOW, top=GREEN, accent=TEAL); tiles.append(t)
    t = Canvas(16, 16); brick_tile(t, ORANGE, RED, YELLOW); tiles.append(t)
    tiles.append(oneway_tile(BROWN, YELLOW))
    tiles.append(crate_tile())
    tiles.append(girder_tile())
    tiles.append(bush_tile())
    tiles.append(spikes_tile(BROWN, GRAY, RED))
    tiles.append(solid_tile(RED, ORANGE))
    return sheet(tiles, 16, 16)

# ===========================================================================
# BACKGROUNDS (640x400)
# ===========================================================================

def skyline_buildings(seed):
    """Deterministic list of (x, w, h)."""
    rnd = lcg(seed)
    out = []
    x = -8
    while x < 640:
        w = 32 + (next(rnd) % 5) * 12
        h = 90 + (next(rnd) % 8) * 24
        out.append((x, w, h))
        x += w - 6
    return out


def make_bg_bar():
    cv = Canvas(640, 400, OUTLINE)
    # stars
    for i in range(70):
        sx = (i * 89 + 17) % 640
        sy = (i * 61 + 5) % 170
        cv.set(sx, sy, WHITE)
    rnd = lcg(2024)
    for (bx, bw, bh) in skyline_buildings(7):
        top = 400 - bh
        cv.rect(bx, top, bw, bh, NAVY)
        cv.hline(bx, top, bw, DSLATE)
        # sparse lit windows
        for wy in range(top + 6, 396, 10):
            for wx in range(bx + 4, bx + bw - 4, 8):
                if next(rnd) % 7 == 0:
                    cv.rect(wx, wy, 3, 4, YELLOW)
                elif next(rnd) % 11 == 0:
                    cv.rect(wx, wy, 3, 4, DSLATE)
    # neon signs
    for (nx, ny, nw, nh) in ((120, 230, 30, 14), (330, 190, 22, 26), (520, 260, 36, 12)):
        cv.rect(nx, ny, nw, nh, RED)
        cv.rect(nx + 2, ny + 2, nw - 4, nh - 4, OUTLINE)
        cv.rect(nx + 4, ny + 4, nw - 8, nh - 8, RED)
        cv.set(nx + 5, ny + 5, ORANGE)
    # street
    cv.rect(0, 396, 640, 4, DSLATE)
    return cv


def make_bg_covid():
    cv = Canvas(640, 400, OUTLINE)
    # pale sky-glow band at horizon
    cv.rect(0, 180, 640, 30, DSLATE)
    cv.rect(0, 210, 640, 26, SLATE)
    cv.rect(0, 236, 640, 14, CYAN)
    rnd = lcg(4242)
    for i, (bx, bw, bh) in enumerate(skyline_buildings(13)):
        top = 400 - bh
        col = DSLATE if i % 2 == 0 else SLATE
        cv.rect(bx, top, bw, bh, col)
        cv.hline(bx, top, bw, OUTLINE)
        # almost no lit windows
        for wy in range(top + 8, 380, 14):
            for wx in range(bx + 5, bx + bw - 5, 10):
                if next(rnd) % 29 == 0:
                    cv.rect(wx, wy, 3, 4, YELLOW)
                elif next(rnd) % 5 == 0:
                    cv.rect(wx, wy, 3, 4, OUTLINE)
    # caution-yellow stripe at street level
    cv.rect(0, 388, 640, 12, DSLATE)
    for x in range(640):
        y = 390 + ((x // 4) % 4)
        cv.set(x, y, YELLOW)
        cv.set(x, y + 1, YELLOW)
    return cv


def make_bg_queens():
    cv = Canvas(640, 400)
    # sunset bands
    cv.rect(0, 0, 640, 130, PURPLE)
    cv.rect(0, 130, 640, 80, RED)
    cv.rect(0, 210, 640, 70, ORANGE)
    cv.rect(0, 280, 640, 120, YELLOW)
    # dithered band seams
    for x in range(0, 640, 2):
        cv.set(x, 129, RED)
        cv.set(x + 1, 131, PURPLE)
        cv.set(x, 209, ORANGE)
        cv.set(x + 1, 211, RED)
        cv.set(x, 279, YELLOW)
        cv.set(x + 1, 281, ORANGE)
    # sun
    for yy in range(18):
        for xx in range(36):
            if (xx - 18) ** 2 + (yy - 9) ** 2 * 4 <= 18 ** 2:
                cv.set(462 + xx, 262 + yy, WHITE)
    # Queensboro bridge truss silhouette
    deck_y = 300
    chord_y = 240
    cv.rect(0, deck_y, 640, 8, OUTLINE)
    cv.rect(0, chord_y, 640, 4, OUTLINE)
    for px in range(0, 656, 40):
        cv.rect(px, chord_y, 4, deck_y - chord_y, OUTLINE)  # posts
        for i in range(deck_y - chord_y - 4):
            t = (i * 40) // (deck_y - chord_y - 4)
            cv.rect(px + t, chord_y + 3 + i, 2, 1, OUTLINE)        # X girders
            cv.rect(px + 38 - t, chord_y + 3 + i, 2, 1, OUTLINE)
    # towers
    for tx in (140, 460):
        cv.rect(tx, 180, 10, deck_y - 180, OUTLINE)
        cv.rect(tx + 30, 180, 10, deck_y - 180, OUTLINE)
        cv.rect(tx - 4, 176, 48, 8, OUTLINE)
        cv.rect(tx + 2, 168, 6, 8, OUTLINE)
        cv.rect(tx + 32, 168, 6, 8, OUTLINE)
    # tree-line silhouette at bottom
    for x in range(640):
        k = x // 14
        bump = (k * 37 % 5) * 3 + ((x % 14) in (0, 13) and 4 or 0)
        cv.rect(x, 352 + bump, 1, 400 - (352 + bump), OUTLINE)
    cv.rect(0, 372, 640, 28, OUTLINE)
    return cv

# ===========================================================================
# ICON (128x128): Linny's face at 8x on teal rounded square
# ===========================================================================

ICON_FACE = [
    "................",
    "...ooooooooo....",
    "..ooosssooooo...",
    ".ooosoooooooo...",
    ".oooooooooooooo.",
    ".ooooookkkkkkko.",
    ".oooooookkkkkko.",
    ".ooooookkokkoko.",
    ".oooooookkkkkko.",
    ".ooooookkkkkkko.",
    ".oooooookkkkko..",
    ".oooooookokkko..",
    ".ooooooookkko...",
    ".oooooooooooo...",
    ".ooooo..ooooo...",
    "................",
]


def make_icon():
    cv = Canvas(128, 128, TEAL)
    # rounded corners (radius 14) + outline ring
    r = 14
    for (cx, cy, qx, qy) in ((r, r, -1, -1), (127 - r, r, 1, -1),
                             (r, 127 - r, -1, 1), (127 - r, 127 - r, 1, 1)):
        for yy in range(r + 1):
            for xx in range(r + 1):
                x = cx + qx * xx
                y = cy + qy * yy
                d2 = xx * xx + yy * yy
                if d2 > r * r:
                    cv.set(x, y, CLEAR)
                elif d2 > (r - 2) * (r - 2):
                    cv.set(x, y, OUTLINE)
    for x in range(r, 128 - r):
        cv.set(x, 0, OUTLINE); cv.set(x, 1, OUTLINE)
        cv.set(x, 126, OUTLINE); cv.set(x, 127, OUTLINE)
    for y in range(r, 128 - r):
        cv.set(0, y, OUTLINE); cv.set(1, y, OUTLINE)
        cv.set(126, y, OUTLINE); cv.set(127, y, OUTLINE)
    face = stencil(ICON_FACE, 16, 16).scaled(8)
    cv.blit(face, 0, 0)
    return cv

# ===========================================================================
# Build everything
# ===========================================================================

def S(rows, w, h):
    return stencil(rows, w, h)


def build_all():
    save("assets/sprites/linny.png",
         sheet([S(f, 16, 24) for f in (LINNY_IDLE, LINNY_RUN1, LINNY_RUN2,
                                       LINNY_JUMP, LINNY_SLIDE, LINNY_HURT)], 16, 24),
         96, 24, 16, 24, ["idle", "run1", "run2", "jump", "slide", "hurt"])

    save("assets/sprites/linny_giraffe.png",
         sheet([S(f, 16, 40) for f in (GIRAFFE_IDLE, GIRAFFE_RUN1,
                                       GIRAFFE_RUN2, GIRAFFE_JUMP)], 16, 40),
         64, 40, 16, 40, ["idle", "run1", "run2", "jump"])

    save("assets/sprites/linny_lizard.png",
         sheet([S(f, 24, 16) for f in (LIZARD_IDLE, LIZARD_RUN1, LIZARD_RUN2,
                                       LIZARD_JUMP, LIZARD_CLIMB1, LIZARD_CLIMB2)], 24, 16),
         144, 16, 24, 16, ["idle", "run1", "run2", "jump", "climb1", "climb2"])

    save("assets/sprites/linny_hangry.png",
         sheet([S(f, 16, 24) for f in (HANGRY_IDLE, HANGRY_RUN1,
                                       HANGRY_RUN2, HANGRY_JUMP)], 16, 24),
         64, 24, 16, 24, ["idle", "run1", "run2", "jump"])

    save("assets/sprites/tom.png",
         sheet([S(f, 16, 24) for f in (TOM_IDLE, TOM_RUN1, TOM_RUN2,
                                       TOM_JUMP, TOM_KNEEL, TOM_WAVE)], 16, 24),
         96, 24, 16, 24, ["idle", "run1", "run2", "jump", "kneel", "wave"])

    save("assets/sprites/enemy_drunkbro.png",
         sheet([S(f, 16, 24) for f in (DRUNKBRO_1, DRUNKBRO_2)], 16, 24),
         32, 24, 16, 24, ["walk1", "walk2"])

    save("assets/sprites/enemy_bouncer.png",
         sheet([S(f, 16, 32) for f in (BOUNCER_STAND, BOUNCER_CHARGE,
                                       BOUNCER_MAD)], 16, 32),
         48, 32, 16, 32, ["stand", "charge", "mad"])

    save("assets/sprites/hazard_spill.png",
         sheet([S(SPILL, 16, 8)], 16, 8),
         16, 8, 16, 8, ["spill"])

    save("assets/sprites/enemy_virus.png",
         sheet([S(f, 16, 16) for f in (VIRUS_1, VIRUS_2)], 16, 16),
         32, 16, 16, 16, ["float1", "float2"])

    save("assets/sprites/enemy_tp_hoarder.png",
         sheet([S(f, 24, 24) for f in (TP_HOARDER_1, TP_HOARDER_2)], 24, 24),
         48, 24, 24, 24, ["walk1", "walk2"])

    save("assets/sprites/enemy_rat.png",
         sheet([S(f, 12, 8) for f in (RAT_1, RAT_2)], 12, 8),
         24, 8, 12, 8, ["scurry1", "scurry2"])

    save("assets/sprites/enemy_pigeon.png",
         sheet([S(f, 16, 12) for f in (PIGEON_PERCH, PIGEON_FLY1,
                                       PIGEON_FLY2)], 16, 12),
         48, 12, 16, 12, ["perch", "fly1", "fly2"])

    save("assets/sprites/enemy_taxi.png",
         sheet([S(f, 32, 16) for f in (TAXI_1, TAXI_2)], 32, 16),
         64, 16, 32, 16, ["drive1", "drive2"])

    save("assets/sprites/enemy_jogger.png",
         sheet([S(f, 16, 24) for f in (JOGGER_1, JOGGER_2)], 16, 24),
         32, 24, 16, 24, ["run1", "run2"])

    save("assets/sprites/boss_ues_lady.png",
         sheet([S(f, 24, 32) for f in (BOSS_IDLE, BOSS_WALK1, BOSS_WALK2,
                                       BOSS_TELEGRAPH, BOSS_SWING,
                                       BOSS_STUNNED)], 24, 32),
         144, 32, 24, 32, ["idle", "walk1", "walk2", "telegraph", "swing", "stunned"])

    save("assets/sprites/proj_sanitizer.png",
         sheet([S(SANITIZER, 8, 10)], 8, 10),
         8, 10, 8, 10, ["bottle"])

    save("assets/sprites/powerup_box.png",
         sheet([S(f, 16, 16) for f in (POWERUP_Q1, POWERUP_Q2,
                                       POWERUP_USED)], 16, 16),
         48, 16, 16, 16, ["q1", "q2", "used"])

    save("assets/sprites/pickup_giraffe.png",
         sheet([S(PICKUP_GIRAFFE, 16, 16)], 16, 16),
         16, 16, 16, 16, ["icon"])

    save("assets/sprites/pickup_lizard.png",
         sheet([S(PICKUP_LIZARD, 16, 16)], 16, 16),
         16, 16, 16, 16, ["icon"])

    save("assets/sprites/pickup_hangry.png",
         sheet([S(PICKUP_HANGRY, 16, 16)], 16, 16),
         16, 16, 16, 16, ["icon"])

    save("assets/sprites/flagpole.png", make_flagpole(),
         8, 112, 8, 112, ["pole"])

    save("assets/sprites/ham.png",
         sheet([S(HAM, 16, 12)], 16, 12),
         16, 12, 16, 12, ["ham"])

    save("assets/sprites/heart.png",
         sheet([S(HEART, 8, 8)], 8, 8),
         8, 8, 8, 8, ["heart"])

    save("assets/sprites/tileset_bar.png", make_tileset_bar(),
         128, 16, 16, 16,
         ["ground-top", "ground-fill", "one-way", "breakable",
          "decor-a", "decor-b", "hazard", "solid"])

    save("assets/sprites/tileset_covid.png", make_tileset_covid(),
         128, 16, 16, 16,
         ["ground-top", "ground-fill", "one-way", "breakable",
          "decor-a", "decor-b", "hazard", "solid"])

    save("assets/sprites/tileset_queens.png", make_tileset_queens(),
         128, 16, 16, 16,
         ["ground-top", "ground-fill", "one-way", "breakable",
          "decor-a", "decor-b", "hazard", "solid"])

    save("assets/sprites/bg_bar.png", make_bg_bar(),
         640, 400, 640, 400, ["bg"])
    save("assets/sprites/bg_covid.png", make_bg_covid(),
         640, 400, 640, 400, ["bg"])
    save("assets/sprites/bg_queens.png", make_bg_queens(),
         640, 400, 640, 400, ["bg"])

    save("icon.png", make_icon(), 128, 128, 128, 128, ["icon"])


def write_previews():
    """8x nearest-neighbor previews of key sprites to /tmp (not part of build)."""
    jobs = [
        ("/tmp/preview_linny.png", S(LINNY_IDLE, 16, 24), 8),
        ("/tmp/preview_linny_sheet.png",
         sheet([S(f, 16, 24) for f in (LINNY_IDLE, LINNY_RUN1, LINNY_RUN2,
                                       LINNY_JUMP, LINNY_SLIDE, LINNY_HURT)], 16, 24), 6),
        ("/tmp/preview_boss.png",
         sheet([S(f, 24, 32) for f in (BOSS_IDLE, BOSS_WALK1, BOSS_WALK2,
                                       BOSS_TELEGRAPH, BOSS_SWING,
                                       BOSS_STUNNED)], 24, 32), 5),
        ("/tmp/preview_tileset_bar.png", make_tileset_bar(), 6),
        ("/tmp/preview_ham.png", S(HAM, 16, 12), 8),
        ("/tmp/preview_giraffe.png", S(GIRAFFE_IDLE, 16, 40), 8),
        ("/tmp/preview_lizard.png", S(LIZARD_IDLE, 24, 16), 8),
        ("/tmp/preview_misc.png", _misc_strip(), 6),
        ("/tmp/preview_tilesets.png", _tileset_stack(), 6),
        ("/tmp/preview_icon.png", make_icon(), 2),
    ]
    for path, cv, f in jobs:
        sc = cv.scaled(f)
        # checker backdrop so transparency reads
        bg = Canvas(sc.w, sc.h)
        for y in range(sc.h):
            for x in range(sc.w):
                bg.px[y][x] = (40, 40, 48, 255) if ((x // 8 + y // 8) % 2) else (58, 58, 70, 255)
        bg.blit(sc, 0, 0)
        write_png(path, bg.w, bg.h, bg.px)
        print("preview %-36s %dx%d" % (path, bg.w, bg.h))
    write_png("/tmp/preview_bg_bar.png", *(lambda c: (c.w, c.h, c.px))(make_bg_bar()))
    write_png("/tmp/preview_bg_covid.png", *(lambda c: (c.w, c.h, c.px))(make_bg_covid()))
    write_png("/tmp/preview_bg_queens.png", *(lambda c: (c.w, c.h, c.px))(make_bg_queens()))
    print("preview /tmp/preview_bg_{bar,covid,queens}.png 640x400")


def _misc_strip():
    cv = Canvas(200, 40)
    items = [
        (S(TOM_IDLE, 16, 24), 0, 8), (S(TOM_KNEEL, 16, 24), 18, 8),
        (S(DRUNKBRO_1, 16, 24), 36, 8), (S(BOUNCER_STAND, 16, 32), 54, 0),
        (S(VIRUS_1, 16, 16), 72, 16), (S(TP_HOARDER_1, 24, 24), 90, 8),
        (S(RAT_1, 12, 8), 116, 24), (S(PIGEON_PERCH, 16, 12), 130, 20),
        (S(TAXI_1, 32, 16), 148, 16), (S(HEART, 8, 8), 182, 24),
        (S(SANITIZER, 8, 10), 182, 8), (S(JOGGER_1, 16, 24), 116, 8),
    ]
    for st, x, y in items:
        cv.blit(st, x, y)
    return cv


def _tileset_stack():
    cv = Canvas(128, 56)
    cv.blit(make_tileset_bar(), 0, 0)
    cv.blit(make_tileset_covid(), 0, 20)
    cv.blit(make_tileset_queens(), 0, 40)
    return cv


def main():
    build_all()
    print("Wrote %d files:" % len(MANIFEST))
    for (rel, w, h, fw, fh, names) in MANIFEST:
        print("  %-40s %4dx%-4d  frame %dx%d  x%d  [%s]" % (
            rel, w, h, fw, fh, len(names), ", ".join(names)))
    if "--previews" in sys.argv[1:]:
        write_previews()


if __name__ == "__main__":
    main()
