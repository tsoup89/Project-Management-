#!/usr/bin/env python3
"""Author the three ASCII level maps for The Adventures of Linny Jenkins.

The game parses levels/levelN.txt at runtime (see scripts/level_base.gd for
the legend). Hand-editing 200-column rows is error-prone, so the layouts are
described here as placement calls and written out aligned. Re-run after
changing a layout:  python3 tools/generate_levels.py
"""

import os

ROWS = 25
GROUND = 21  # default ground surface row: '#' fills GROUND..ROWS-1

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


class Level:
    def __init__(self, width):
        self.w = width
        self.grid = [[" "] * width for _ in range(ROWS)]

    def put(self, col, row, ch):
        assert 0 <= col < self.w and 0 <= row < ROWS, (col, row, ch)
        self.grid[row][col] = ch

    def ground(self, c0, c1, top=GROUND):
        """Solid ground from `top` down to the bottom of the map."""
        for c in range(c0, c1 + 1):
            for r in range(top, ROWS):
                self.put(c, r, "#")

    def carve(self, c0, c1):
        """Cut a pit: remove all ground in the column range."""
        for c in range(c0, c1 + 1):
            for r in range(ROWS):
                if self.grid[r][c] == "#":
                    self.grid[r][c] = " "

    def platform(self, c0, c1, row):
        for c in range(c0, c1 + 1):
            self.put(c, row, "-")

    def blocks(self, c0, c1, r0, r1, ch):
        for c in range(c0, c1 + 1):
            for r in range(r0, r1 + 1):
                self.put(c, r, ch)

    def column(self, col, r0, r1, ch):
        self.blocks(col, col, r0, r1, ch)

    def write(self, name, legend):
        lines = [f"; {line}" for line in legend] + [
            "".join(row).rstrip() for row in self.grid
        ]
        path = os.path.join(ROOT, "levels", name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write("\n".join(lines) + "\n")
        flat = "".join("".join(row) for row in self.grid)
        assert "P" in flat, f"{name}: no player spawn"
        print(f"wrote levels/{name}  ({self.w}x{ROWS})")


def level1():
    """The day it all changed…. — NYC bars at night. Gentle introduction."""
    lv = Level(120)
    lv.ground(0, 119)
    lv.column(0, 17, 20, "X")            # start wall
    lv.put(3, 20, "P")

    # Street: first drunk bro, first ? box, neon decor.
    lv.put(5, 19, "a")
    lv.put(8, 20, "d")
    lv.put(12, 17, "?")                  # giraffe box, easy bonk
    lv.put(15, 19, "e")
    lv.carve(19, 20)                     # first baby pit

    # Bar one: counter to hop on, drunk patrons, a spilled drink.
    lv.put(23, 19, "a")
    lv.platform(25, 28, 18)
    lv.put(26, 20, "d")
    lv.put(30, 20, "d")
    lv.put(33, 20, "^")                  # spilled drink
    # Step up onto a stoop guarded by the bouncer.
    lv.ground(36, 44, 19)
    lv.put(40, 18, "b")
    lv.carve(45, 47)
    lv.put(46, 16, "e")

    # Bar two: HANGRY box, then a smashable barstool stack (also jumpable).
    lv.put(51, 17, "!")
    lv.blocks(54, 55, 19, 20, "B")
    lv.put(58, 20, "d")
    lv.put(60, 20, "^")
    lv.put(62, 20, "d")
    lv.put(65, 17, "?")

    # Up to the rooftops.
    lv.platform(68, 70, 18)
    lv.platform(72, 74, 15)
    lv.platform(76, 78, 12)
    lv.ground(80, 92, 15)                # tall building roof
    lv.put(85, 14, "d")
    lv.put(88, 11, "?")
    lv.put(82, 14, "a")
    lv.carve(93, 95)
    lv.ground(96, 104, 17)               # lower roof
    lv.put(100, 16, "^")
    lv.put(102, 16, "d")
    lv.carve(105, 107)

    # Final street: the flagpole, the ham, and Tom.
    lv.put(110, 19, "a")
    lv.put(113, 20, "F")
    lv.put(116, 20, "T")
    lv.column(119, 16, 20, "X")          # end wall
    return lv


def level2():
    """Surviving COVID-19 — apocalyptic NYC, boss: UES OLD LADY."""
    lv = Level(142)
    lv.ground(0, 141)
    lv.column(0, 17, 20, "X")
    lv.put(3, 20, "P")

    # Deserted avenue: caution tape, rats in pairs.
    lv.put(6, 20, "e")
    lv.put(10, 20, "r")
    lv.put(11, 20, "r")
    lv.put(12, 17, "?")
    lv.put(15, 20, "e")
    lv.carve(18, 20)
    lv.put(24, 20, "r")
    lv.put(25, 20, "r")
    lv.put(28, 19, "a")

    # Pharmacy: HANGRY box, then a climbable (and smashable) TP pyramid.
    lv.put(35, 17, "!")
    lv.put(38, 20, "B")
    lv.blocks(39, 39, 19, 20, "B")
    lv.blocks(40, 40, 18, 20, "B")
    lv.blocks(41, 41, 19, 20, "B")
    lv.put(42, 20, "B")
    lv.put(45, 20, "h")
    lv.put(49, 20, "h")

    # Gap crossing with floating virus blobs.
    lv.carve(52, 57)
    lv.platform(54, 56, 18)
    lv.put(55, 15, "v")

    # Scaffolding ascent.
    lv.ground(60, 75, 17)
    lv.platform(62, 64, 14)
    lv.platform(67, 69, 11)
    lv.put(66, 12, "v")
    lv.put(71, 16, "r")
    lv.put(72, 13, "L")                  # lizard box on the high route

    # Quarantine wall: hop the platforms, or wall-climb it as the lizard.
    lv.platform(74, 75, 15)
    lv.platform(76, 77, 13)
    lv.column(78, 14, 16, "X")
    lv.put(78, 13, "e")

    # Back down to street level.
    lv.put(82, 20, "r")
    lv.carve(86, 88)
    lv.put(87, 15, "v")
    lv.put(92, 20, "h")
    lv.put(97, 20, "r")
    lv.put(98, 20, "r")
    lv.put(102, 16, "v")
    lv.put(105, 17, "?")
    lv.put(108, 20, "e")

    # Boss arena: the UES OLD LADY guards the only way out.
    lv.put(112, 19, "a")
    lv.put(122, 20, "U")
    lv.column(129, 15, 20, "G")          # gate opens when she falls
    lv.put(135, 20, "F")
    lv.column(141, 14, 20, "X")
    return lv


def level3():
    """The King and (new) Queen of Queens — rooftops, the bridge, the park."""
    lv = Level(220)

    # Astoria rooftops (no ground between buildings — real pits).
    lv.ground(0, 14, 17)
    lv.column(0, 13, 16, "X")
    lv.put(3, 16, "P")
    lv.put(8, 16, "a")
    lv.ground(18, 30, 15)
    lv.put(21, 12, "?")
    lv.put(24, 11, "g")                  # pigeon on the antenna
    lv.put(27, 14, "a")
    lv.ground(34, 44, 18)
    lv.put(38, 14, "g")
    lv.put(41, 17, "e")
    lv.ground(48, 60, 16)
    lv.put(50, 13, "?")                  # (the level's one ! comes later, pre-proposal)
    lv.put(54, 12, "g")
    lv.blocks(56, 58, 13, 15, "B")       # rooftop water tower, very smashable

    # Down the ramp onto the Queensboro Bridge.
    lv.ground(61, 66, 19)
    lv.ground(67, 78, 19)
    lv.put(70, 15, "e")
    lv.put(75, 18, "g")
    lv.ground(81, 92, 19)
    lv.put(84, 15, "e")
    lv.put(90, 18, "x")                  # taxi gauntlet begins
    lv.platform(93, 95, 16)              # girder hop over the gap
    lv.ground(96, 108, 19)
    lv.put(100, 18, "C")                 # checkpoint, mid-bridge
    lv.put(103, 15, "e")
    lv.put(106, 18, "x")
    lv.ground(112, 130, 19)
    lv.put(114, 16, "L")                 # lizard box before the girder wall
    lv.platform(115, 116, 15)
    lv.platform(117, 118, 13)
    lv.column(119, 14, 18, "X")          # climb it or scale it as the lizard
    lv.put(119, 13, "e")
    lv.put(124, 18, "x")
    lv.put(127, 18, "g")

    # Off the bridge, into Central Park.
    lv.ground(131, 219, 21)
    lv.put(135, 20, "a")
    lv.put(140, 20, "j")
    lv.put(144, 17, "?")
    lv.put(148, 20, "e")
    lv.put(150, 20, "^")                 # park hazards
    lv.carve(155, 157)
    lv.put(160, 20, "j")
    lv.put(165, 15, "g")
    lv.put(168, 20, "^")
    lv.blocks(172, 173, 19, 20, "B")     # park benches (sorry, Parks Dept.)
    lv.put(175, 20, "j")
    lv.carve(180, 182)
    lv.platform(180, 182, 18)
    lv.put(186, 20, "j")
    lv.put(190, 20, "a")
    lv.put(193, 20, "j")
    lv.put(196, 17, "!")                 # one last rampage before the big moment
    lv.put(200, 20, "e")

    # The clearing: flagpole, ham, and Tom on one knee.
    lv.put(209, 20, "F")
    lv.put(214, 20, "T")
    lv.column(219, 15, 20, "X")
    return lv


LEGEND = [
    "Map legend — see scripts/level_base.gd:",
    "#/X solid   - platform   B breakable   ^ hazard   a/e decor",
    "? giraffe box   L lizard box   ! HANGRY box",
    "P spawn   F flagpole   T Tom   C checkpoint   G boss gate",
    "d drunk bro  b bouncer  v virus  h hoarder  r rat  g pigeon  j jogger  x taxi  U boss",
    "Generated by tools/generate_levels.py — edit that, not this.",
]

if __name__ == "__main__":
    level1().write("level1.txt", LEGEND)
    level2().write("level2.txt", LEGEND)
    level3().write("level3.txt", LEGEND)
