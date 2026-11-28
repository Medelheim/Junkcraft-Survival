JUNKYARD SURVIVAL - NES prototype 0.2
=====================================

A first sketch of Junkyard Survival (the Swedish working title is
"Skrot-Nisse Begins"; see docs/GDD-Junkman-Survival-EN.md) on the NES,
for trying out the game mechanics. The full game is planned as a 3D PC
game; this ROM is top-down and real-time.
NROM-256 (mapper 0): 32 KB PRG, 8 KB CHR.


BUILDING
--------
You only need Python 3. In this folder, run:

    python3 build.py

That writes junkyard.nes and prints how much of the 32 KB PRG is used.
It also makes the web page (see THE WEB PAGE below).
No assembler or other tools to install: tools/asm6502.py is the same small
6502 assembler as in G-HOST, and build.py runs everything.


THINGS YOU CAN CHANGE WITHOUT TOUCHING ASSEMBLY
-----------------------------------------------
config.py    hearts, walking speeds, fuel use, chicken, how much junk you
             can carry, damage, how long sick and dizzy last; the enemies
             (hp, damage, speed, how far they see); the SHAPES, the junk
             (ITEMS: name, shapes, coins, letter in world.txt, picture);
             the RECIPES of the tarp; the shop (chicken price, the
             customers' mood, their names); the night (hours, hours per
             bucket of chicken, the CAR_PARTS); colours; all the texts
             (title, intro, the three memories, passing out, the ending,
             the tramp's tips); the sound effects and placeholder music;
             KO_SECONDS (2 players); WEB_PAGE (the texts on the web page).
world.txt    the six screens of the dump, drawn with letters (the key is at
             the top of the file): walls, slime, mould, the shop, the
             mattress, where junk lies and where the others start.
tools/art.py all graphics as pixel-art text: ground, walls and junk (16x16
             metatiles), sprites, the font. Digits 0-3 are palette colours.

Change a file, run python3 build.py, load junkyard.nes in your emulator.


CONTROLS
--------
On the title, Up/Down picks 1 PLAYER or 2 PLAYERS, START begins.

D-pad    walk (real time)
A        pick up the junk under you or in front of you, trade at the shop
         counter, lie down on the mattress, talk to the tramp; otherwise
         hit (a punch, or a spear jab if you carry a SPEAR)
B        roll out the tarp: crafting
SELECT   eat a bucket of chicken
START    pause (shows memories found and car parts built)
Menus    (either pad) Up/Down choose, A select, B back. On the tarp: A puts a thing on
         or off the tarp, Left/Right pick another recipe when more than
         one fits, START makes it.


TWO PLAYERS (co-op)
-------------------
Player 1 is the pink rabbit on pad 1, player 2 the grey rabbit on pad 2,
on the same screen. Each has their own hearts, fuel, sickness and swing;
the junk, the chicken, the coins, the car and the memories are shared
(either can eat the team's chicken with SELECT). START (pause) and B (the
tarp) work from either pad, and the menus answer to both. Walking off the
edge takes both of you to the next screen. Each enemy goes for the nearer
player. With no hearts left you lie OUT COLD for KO_SECONDS, then get up
with half your hearts; if both are out cold at once, you pass out together
and wake at the camp without the junk. The status bar shows one row per
player: hearts, fuel, status, and $ coins (row 1) or J junk C chicken
(row 2). In 1 player mode either pad plays.


HOW IT PLAYS (the GDD ideas being tested)
-----------------------------------------
- No chopping wood: the dump is full of junk lying around. A picks it up.
  You carry up to 8 things in a plain list (no grid, no sorting).
  The garbage truck brings all the junk back every night.
- Shape-based crafting ("the right shape is enough"): every piece of junk
  has shapes (LONG, BIND, POINT, FLAT, ROUND, SHINY, MOTOR, BOX). Recipes
  only ask for shapes:
      SPEAR    LONG+BIND+POINT     broom+tape+screwdriver, branch+wire+key...
      SHIELD   FLAT+BIND           gulls can't steal, 1 less damage
      NECKLACE SHINY+BIND          sells well
      CROWN    SHINY+SHINY+ROUND   sells better
      DRILL    MOTOR+POINT+BIND    an invention, sells best
  The tarp lists what you carry with its shapes and shows what the things
  you put on it would make. A SPEAR or SHIELD works just by carrying it.
- No starvation clock: chicken is fuel. The fuel bar runs down as you
  walk; empty, you are slow and hit weakly ("TIRED"), but you don't die.
  A bucket fills the bar and makes you fast for a while ("GREASY").
- The junk shop (camp): today's customer is an alien in some mood; it pays
  each thing's coins plus up to MOOD_PERCENT % more. Buy chicken there.
- IRL idle, sketched: lie down on the mattress (camp) and give Junkman a
  job: BUILD THE CAR, MAKE JEWELLERY or JUST SLEEP. He works through the
  night with the junk you carry and the chicken you have (4 hours of work
  a bucket, 1 hungry hour, then he naps) and does the best he can. In the
  morning you read his log. The car is built one part an hour (body,
  motor, 4 wheels, steering, by shape) and the parts stay at the camp from
  night to night. On the NES the night passes at once; real time is for
  the PC game.
- Memories: three photo scraps (toxic pond, digger pit, alien den) each
  bring back a memory of the night before.
- The goal of the prototype: build a working car and get all three
  memories back. Then the ending.
- Losing all hearts: you pass out and wake at the camp without your junk.

The world (3 x 2 screens; walk off an edge to the next):

    JUNK HILLS   THE CAMP     GULL CLIFFS
    TOXIC POND   DIGGER PIT   ALIEN DEN

The others:
    RAT        runs at you when you are close, bites, backs off
    GULL       comes for you and steals a random piece of junk (not if
               you carry a SHIELD), then flies off with it
    EXCAVATOR  mutated digger, 32x32, slow and tough (6 hits); drops its
               MOTOR when beaten (the motor for the car)
    SHRIMP     radioactive, lives in the slime, bites, makes you sick
    ALIEN      a hairy, colourful flea; hops at you, hugs you: you get
               dizzy (the d-pad is backwards for a few seconds)
    TRAMP      wanders the camp; A next to him for a tip
Toxic slime hurts and makes you sick (fuel burns faster); mould makes you
sick. Eating chicken cures it.


THE WEB PAGE
------------
web-player/ is the NES web player kit (jsnes in an HTML5 page, keyboard,
gamepads, touch, and 2 players online with no server). build.py puts the
ROM in it with the texts from WEB_PAGE in config.py:
  build/junkyard-web/      the page; host the folder anywhere static, or test
                           it with: cd build/junkyard-web && python3 -m http.server
  build/junkyard-web.zip   upload to itch.io as an HTML5 game
Keys: arrows/WASD, X = A, Z = B, Enter = Start, Shift = Select. Player 2 on
the same keyboard: I J K L, . = A, , = B, O = Start, U = Select.
"2 players online": the host is player 1, the friend player 2. Leave the
.js files in web-player/ alone (see web-player/README.md).


MUSIC
-----
Sound effects use pulse 2 only (SFX in config.py). The music player is the
one from G-HOST: pulse 1 tune, triangle bass, noise drums. The songs
(TITLE, DUMP, NIGHT, SHOP) are placeholders in config.py (MUSIC_PATTERNS,
MUSIC_SONGS) until the real music comes from FamiTracker.
To look at or play them in FamiTracker, run
  python3 tools/ft_export.py famitracker/junkyard-music.txt
and open that text file there (one track per song). This is one way only
so far: a FamiTracker text export is not read back into the game yet.


NOT IN THE PROTOTYPE YET
------------------------
- Dropping in or out of 2 players during a game (pick it on the title)
- Real-time (IRL) idle: the night passes when you lie down
- A drawn car at the camp; driving it
- Junk the gulls steal can't be found again
- Saving (nothing is kept when the power is off)
- The real music (FamiTracker import)


FILES
-----
build.py           one-command build
config.py          settings and texts (see above)
world.txt          the screens of the dump
src/main.s         iNES header, start-up, NMI and its write buffer, input,
                   text pages, the main loop
src/world.s        loading and drawing screens, cells, collision
src/player.s       walking, edges, fuel, chicken, hearts, slime, A
src/actors.s       the others' behaviour, hitting and touching, sprites
src/hud.s          the status bar and messages
src/tarp.s         crafting
src/shop.s         the junk shop
src/night.s        the mattress, the night's work and its log
src/story.s        title, intro, memories, passing out, pause, ending
src/sound.s        sound effects and music player
tools/asm6502.py   the assembler
tools/art.py       graphics as text
tools/gfx.py       turns art.py into the CHR ROM
tools/world.py     turns world.txt into screen data
tools/sfx.py       sound effects data
tools/music.py     music data
tools/ft_export.py writes the music as a FamiTracker text file
web-player/        the NES web player kit (the web page)
build/             files made by build.py (safe to delete)
