JUNKYARD SURVIVAL - NES prototype 0.4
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
             the RECIPES of the tarp; what is hidden in BIN_BAG and
             DIG_SPOT; the BUILDS (where the shelter and the car stand at
             the camp, which shape each spot takes, the shelter's door)
             and BETTER_GRADE; CAR_SPEED and CAR_SPEED_BETTER;
             THROW_FRAMES; HEAVY_LOAD and HEAVY_SLOW; the shop (chicken
             price, the customers' mood, their names); the night (hours,
             hours per bucket of chicken); colours; all the texts (title,
             intro, the five memories, passing out, the ending, the
             tramp's tips); the sound effects and placeholder music;
             KO_SECONDS (2 players); WEB_PAGE (the texts on the web page).
world.txt    the eight screens of the dump, drawn with letters (the key is
             at the top of the file): walls, slime, mould, the shop, the
             mattress, the shelter's inside and door, loose junk, rubble,
             where junk, bin bags, dig spots,
             barricades and photos lie and where the others start.
tools/art.py all graphics as pixel-art text: ground, walls and junk (16x16
             metatiles), sprites, the font. Digits 0-3 are palette colours.

Change a file, run python3 build.py, load junkyard.nes in your emulator.


CONTROLS
--------
On the title, Up/Down picks 1 PLAYER or 2 PLAYERS, START begins.

D-pad    walk (real time)
A        pick up the junk under you or in front of you, open a bin bag,
         dig a dirt mound (with the shovel), put junk in a build spot,
         get in the finished car, trade at the shop counter, lie down on
         the mattress, talk to the tramp; otherwise hit (a punch, or
         your weapon). In the car: A gets out.
B        throw the newest thing you carry the way you face
SELECT   roll out the tarp: crafting (SELECT there eats chicken)
START    the quests page (memories found, quests done)
Menus    Up/Down choose, A select, B back. On the tarp: A puts a thing on
         or off the tarp, Left/Right pick another recipe when more than
         one fits, START makes it.


TWO PLAYERS (co-op)
-------------------
Player 1 is the pink rabbit on pad 1, player 2 the grey rabbit on pad 2,
on the same screen. Each has their own hearts, fuel, sickness, swing,
weapon and 8 slots of junk; the chicken, the coins, the builds, the quests
and the memories are shared. Throw junk to your friend: they catch it when
it flies past them (if they have room). The tarp and the quests page open
from either pad; the tarp shows the junk of the player who opened it.
Walking off the edge takes both of you to the next screen. Each enemy goes
for the nearer player. With no hearts left you lie OUT COLD for
KO_SECONDS, then get up with half your hearts; if both are out cold at
once, you pass out together and wake at the camp without your junk. The
status bar shows one row per player: hearts, fuel, status, J junk, and
$ coins (row 1) or C chicken (row 2). In 1 player mode either pad plays.


HOW IT PLAYS (the ideas being tested)
-------------------------------------
Design rule: every mechanic must be more fun than tedious. No "find the
4th wheel": anything with the right shape will do.

- The goal: find the 5 memories of your blackout (photo scraps; one is
  dropped by the excavator). Then the ending.
- Quests (START shows them): build a SHELTER, make a WEAPON, build a CAR.
  When all three are done, the better ones open: a BETTER SHELTER, a
  BETTER WEAPON, a BETTER CAR.
- Junk tags: every piece of junk has one or two shapes, each with a grade
  1-3, shown as tags over the junk in front of you: O3 = very round,
  L2 = fairly long. The shapes: O round, L long, F flat, B bind, P point,
  E sharp edge, S soft, X box, M motor, $ shiny.
- Limited hands: you carry 8 things per player. Carrying 6 or more slows
  you down a little (never a limit). B throws the newest thing: to your
  friend, at an enemy (it knocks them), or just out of the way.
- Hidden junk: A opens a bin bag; with the shovel, A digs a dirt mound.
  What comes out is random (BIN_BAG, DIG_SPOT in config.py), and can be
  nothing.
- The tarp (crafting) asks for shapes, not things:
      WEAPON         LONG+BIND+POINT/SHARP/ROUND
      BETTER WEAPON  LONG+BIND+BIND+POINT/SHARP+MOTOR/SOFT (after 3 quests)
      SHIELD         FLAT+BIND           gulls can't steal, 1 less damage
      NECKLACE       SHINY+BIND          sells well
      CROWN          SHINY+SHINY+ROUND   sells better
      DRILL          MOTOR+POINT+BIND    an invention, sells best
  A weapon is held, not carried, and you see what it is made of: the
  LONG thing is the shaft, the POINT/SHARP/ROUND thing the head, drawn
  from their own sprites beside you and out in front when you swing.
  Better parts hit harder: damage = (shaft grade + head grade) / 2, 1-3;
  the better weapon adds 1 and breaks the barricades (W).
- Building at the camp: the shelter and the car stand at the camp, a
  spot per piece (the dotted squares). Stand on a spot and press A: the
  best junk you carry with that shape goes in, and a better one swaps out
  what is there. Every piece shows where it went, so the car's wheels are
  the tyres (or pot lids) you found. The tags over a spot show the shape
  it takes and the grade in it ("-" = empty). Filling the first spots
  finishes the quest; after the first three quests more spots appear,
  and a full build with grades adding up to BETTER_GRADE is the better
  one.
- The shelter decides the morning: without one, half your hearts come
  back; with one, all of them; the better shelter also fills the tank and
  makes you GREASY.
- The finished shelter gets a door: walk into it and you are inside (THE
  SHELTER). It has a mattress, and junk you leave in it (throw it on the
  floor) stays there, night after night: the garbage truck doesn't take
  it. The better shelter is bigger (the loose junk wall = is gone). Walk
  into the door inside to go out.
- The finished car drives: A on one of its spots gets you in. You are the
  car then, drawn from its parts (the wheels in the corners of its build
  grid, the body in the middle), with your rabbit in it; in 2 players the
  other rides along. It is faster than walking (CAR_SPEED), slime and
  enemies can't hurt you in it, and it knocks the others over. A gets
  out: next to its spots at the camp it goes back on them (so you can put
  better pieces in), anywhere else it stays parked; A next to it gets you
  in again. Only the better car drives over rubble (&), the way from the
  ALIEN DEN to THE FAR END (CAR_SPEED_BETTER).
- No starvation clock: chicken is fuel. The fuel bar runs down as you
  walk; empty, you are slow and hit weakly ("TIRED"), but you don't die.
  A bucket fills the bar and makes you fast for a while ("GREASY").
- The junk shop (camp): today's customer is an alien in some mood; it pays
  each thing's coins plus up to MOOD_PERCENT % more. Buy chicken there.
- IRL idle, sketched: lie down on the mattress (camp) and give Junkman a
  job: MAKE JEWELLERY or JUST SLEEP. He works through the night with the
  junk you carry and the chicken you have (4 hours of work a bucket, 1
  hungry hour, then he naps). In the morning you read his log and the
  garbage truck has brought all the junk back (not the photos). On the
  NES the night passes at once; real time is for the PC game.
- Losing all hearts: you pass out and wake at the camp without your junk
  (you keep your weapon).

The world (walk off an edge to the next; THE FAR END only by car):

    JUNK HILLS   THE CAMP     GULL CLIFFS
    TOXIC POND   DIGGER PIT   ALIEN DEN  & THE FAR END
    (THE SHELTER: through its door at the camp)

The others:
    RAT        runs at you when you are close, bites, backs off
    GULL       comes for you and steals a random piece of junk (not if
               you carry a SHIELD), then flies off with it
    EXCAVATOR  mutated digger, 32x32, slow and tough; drops a MOTOR and a
               photo when beaten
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
- Junk the gulls steal can't be found again; junk you throw or drop
  stays only until you leave the screen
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
src/build.s        the build spots at the camp, the quests
src/car.s          driving the car, parking, the shelter's door
src/player.s       walking, edges, fuel, chicken, hearts, slime, A,
                   bags and digging, throwing
src/actors.s       the others' behaviour, flying junk, hitting and
                   touching, sprites (the weapon from its parts, the tags)
src/hud.s          the status bar and messages
src/tarp.s         crafting
src/shop.s         the junk shop
src/night.s        the mattress, the night's work and its log
src/story.s        title, intro, memories, passing out, quests page,
                   ending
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
