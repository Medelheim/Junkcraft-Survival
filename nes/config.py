# JUNKYARD SURVIVAL for the NES - settings
#
# Change a value here, then run:  python3 build.py
# Everything below is plain Python. Keep the commas and brackets as they are.
# Text: the font has capitals, digits and punctuation only. Lines on the
# text pages are at most 28 letters.

WORLD_FILE = 'world.txt'

# ---------------------------------------------------------------- player
# speeds are in 1/16 pixel per frame (16 = 1 pixel per frame, 60 frames a second)

HP_MAX = 5              # hearts
SPEED = 20              # walking
SPEED_TIRED = 9         # with an empty fuel bar
SPEED_GREASY = 30       # for a while after eating chicken
HEAVY_LOAD = 6          # carrying this many things or more ...
HEAVY_SLOW = 3          # ... takes this off the speed (a little, never a limit)
GREASY_SECONDS = 8

FUEL_MAX = 64           # the fuel bar (8 blocks of 8)
FUEL_WALK = 60          # frames of walking per fuel point
FUEL_SICK = 20          # ... while sick (mould, radioactive shrimps)
FUEL_SWING = 1          # fuel per attack
CHICKEN_FUEL = 64       # a bucket of chicken fills this much
CHICKEN_START = 1       # buckets you wake up with
CHICKEN_MAX = 9
CARRY_MAX = 8           # junk each player can carry (a list, newest last)

PUNCH_DAMAGE = 1
SWING_FRAMES = 12       # how long an attack lasts
HURT_FRAMES = 60        # blinking, can't be hurt again
TOXIC_FRAMES = 50       # frames in toxic slime per lost heart
SICK_SECONDS = 6        # after slime, mould or a shrimp: fuel burns fast
DIZZY_SECONDS = 4       # after an alien hug: the d-pad is backwards
KO_SECONDS = 8          # 2 players: out of hearts, you lie out cold this long,
                        # then get up with half your hearts. Both out: you pass out

# ---------------------------------------------------------------- enemies
# hp 0 = can't be hurt. speed in 1/16 px per frame. sight in pixels.

ENEMIES = {
    'RAT':       dict(hp=1, damage=1, speed=14, sight=72),
    'GULL':      dict(hp=1, damage=1, speed=22, sight=96),   # steals junk
    'EXCAVATOR': dict(hp=6, damage=2, speed=6,  sight=120),  # drops a MOTOR
    'SHRIMP':    dict(hp=2, damage=1, speed=12, sight=64),   # makes you sick
    'ALIEN':     dict(hp=2, damage=0, speed=14, sight=80),   # makes you dizzy
    'TRAMP':     dict(hp=0, damage=0, speed=4,  sight=0),    # talks (A)
}

# ---------------------------------------------------------------- junk
#
# SHAPES: what a thing is good for. Everything asks for shapes, never for a
# named thing ("the right shape is enough": anything ROUND is a wheel).
# (name up to 5 letters, its tag letter). The tag letter shows over junk
# with the grade (O3 = a grade 3 ROUND thing), and draws the build sites.
SHAPES = [
    ('ROUND', 'O'),     # wheels, lids, club heads
    ('LONG',  'L'),     # poles, handles, shafts, steering
    ('FLAT',  'F'),     # roofs, walls, doors, shields
    ('BIND',  'B'),     # holds the other pieces together
    ('POINT', 'P'),     # spear tips
    ('SHARP', 'E'),     # blades (an Edge)
    ('SOFT',  'S'),     # bedding, seats, grips
    ('BOX',   'X'),     # car body, cabin, storage
    ('MOTOR', 'M'),     # makes a car drive, powers a weapon
    ('SHINY', '$'),     # sells well
]

# ITEMS: name (up to 11 letters), its shapes with grades 1-3 (1 makes do,
# 2 is decent, 3 is the real thing), coins at the shop (before the
# customer's mood), the letter in world.txt ('' = can't be placed, only
# made), and its picture in tools/art.py.
# Special ones (they do something when you press A on them): CHICKEN
# (to the bucket counter), PHOTO (a memory), SHOVEL (lets you dig), BIN BAG
# (open it: junk inside), DIG SPOT (dig it with the shovel), BARRICADE (a
# better weapon breaks it).
ITEMS = [
    ('TYRE',        'ROUND3',           0, 'o', 'tyre'),
    ('HUBCAP',      'ROUND2 SHINY2',    2, 'h', 'hubcap'),
    ('PRAM WHEEL',  'ROUND2',           1, 'e', 'pramwheel'),
    ('POT LID',     'ROUND1 FLAT1',     0, 'i', 'potlid'),
    ('BOTTLE CAP',  'ROUND1 SHINY1',    1, 'c', 'cap'),
    ('PIPE',        'LONG3',            1, 'p', 'pipe'),
    ('BROOM',       'LONG2 SOFT1',      0, 'b', 'broom'),
    ('BRANCH',      'LONG1',            0, 'r', 'branch'),
    ('WIRE',        'BIND3',            1, 'w', 'wire'),
    ('TAPE',        'BIND2',            1, 't', 'tape'),
    ('SHOELACE',    'BIND1',            0, 'l', 'shoelace'),
    ('SCREWDRIVER', 'POINT2',           1, 'd', 'screwdriver'),
    ('FORK',        'POINT1 SHINY1',    1, 'f', 'fork'),
    ('KEY',         'POINT1 SHINY1',    1, 'k', 'key'),
    ('SAW BLADE',   'SHARP3 ROUND1',    2, 'v', 'sawblade'),
    ('KNIFE',       'SHARP2 POINT1',    1, 'j', 'knife'),
    ('CAR DOOR',    'FLAT3',            1, 'q', 'cardoor'),
    ('PIZZA BOX',   'FLAT1 BOX1',       0, 'z', 'pizzabox'),
    ('CRATE',       'BOX2 FLAT2',       0, 'x', 'crate'),
    ('TROLLEY',     'BOX3 ROUND2',      2, 'y', 'trolley'),
    ('CUSHION',     'SOFT2',            1, 'u', 'cushion'),
    ('MOTOR',       'MOTOR3',           4, 'm', 'motor'),
    ('BLENDER',     'MOTOR1 SHARP1',    2, 'n', 'blender'),
    ('SODA CAN',    'SHINY1',           1, 'a', 'can'),
    # made on the tarp
    ('SHIELD',      'FLAT2',            3, '', 'shield'),
    ('NECKLACE',    'SHINY2 BIND1',     8, '', 'necklace'),
    ('CROWN',       'SHINY3 ROUND1',   14, '', 'crown'),
    ('DRILL',       'MOTOR2 POINT2',   18, '', 'drill'),
    # special
    ('CHICKEN',     '',                 0, 'K', 'chicken'),
    ('PHOTO',       '',                 0, '?', 'photo'),
    ('SHOVEL',      '',                 0, 'P', 'shovel'),
    ('BIN BAG',     '',                 0, 'B', 'binbag'),
    ('DIG SPOT',    '',                 0, 'D', 'digspot'),
    ('BARRICADE',   '',                 0, 'W', 'barricade'),
]

# what a bin bag or a dig spot can hold (one is picked at random; NOTHING =
# empty). Put a name twice to make it more likely.
BIN_BAG = ['TAPE', 'SHOELACE', 'CUSHION', 'POT LID', 'SODA CAN', 'BOTTLE CAP',
           'FORK', 'CHICKEN', 'KNIFE', 'PIZZA BOX', 'WIRE', 'NOTHING']
DIG_SPOT = ['KEY', 'SAW BLADE', 'HUBCAP', 'PIPE', 'SCREWDRIVER', 'BLENDER',
            'WIRE', 'TYRE', 'NOTHING', 'NOTHING']

# RECIPES: what the tarp makes, and the shapes it needs. Any junk with the
# right shapes will do; one thing fills one shape; A/B means either.
# WEAPON and BETTER WEAPON are special: you hold them (they don't take a
# slot), and they look like the junk they are made of. The LONG thing is
# the shaft, the POINT/SHARP/ROUND thing the head. Damage = (the grades of
# the shaft and the head) / 2, at least 1, at most 3; the better weapon
# hits 1 harder, and breaks barricades. BETTER WEAPON only after the first
# three quests.
RECIPES = [
    ('WEAPON',        'LONG BIND POINT/SHARP/ROUND'),
    ('BETTER WEAPON', 'LONG BIND BIND POINT/SHARP MOTOR/SOFT'),
    ('SHIELD',        'FLAT BIND'),          # gulls can't steal, 1 less damage
    ('NECKLACE',      'SHINY BIND'),         # jewellery for the shop
    ('CROWN',         'SHINY SHINY ROUND'),  # fancy jewellery
    ('DRILL',         'MOTOR POINT BIND'),   # an invention for the shop
]

# ---------------------------------------------------------------- building
# The shelter and the car are built where they stand, at the camp, a piece
# at a time: stand on a spot and press A and the best junk you carry with
# that shape goes in (a better one swaps out what is there). Each piece
# shows as itself: the tyres you use are the car's wheels.
# grid: the build site, a letter per cell (the tag letters of SHAPES).
# Capitals are the first quest; small letters open later, for the better
# version. '.' = no piece there. at = the top left cell on BUILD_SCREEN.
# The shelter's 'd' is its door: it appears when the shelter is built, and
# walking into it takes you inside (SHELTER_SCREEN in world.txt).
# The car's four corners are its wheels and its middle its body: that is
# how it looks when you drive it (A on a spot of the finished car gets in).
BUILD_SCREEN = 'THE CAMP'
SHELTER_SCREEN = 'THE SHELTER'
BUILDS = {
    'SHELTER': dict(at=(9, 1), grid=['fFf',
                                     'LBL',
                                     'bdx']),
    'CAR':     dict(at=(11, 8), grid=['OfO',
                                     'LXB',
                                     'OmO']),
}
# the better shelter and car: every piece in, and the grades add up to this
BETTER_GRADE = {'SHELTER': 14, 'CAR': 20}
# driving (walking is SPEED). The better car also drives over rubble (&).
CAR_SPEED = 30
CAR_SPEED_BETTER = 40

# throwing: B throws the newest thing you carry. It flies over the junk
# piles, hits whatever it lands on, and in a 2 player game the other
# player catches it when it flies past.
THROW_FRAMES = 24       # how long it flies (4 pixels a frame)

# ---------------------------------------------------------------- the junk shop

CHICKEN_PRICE = 4       # a bucket of chicken at the shop
# a customer pays the item's coins plus up to this many % more (their mood)
MOOD_PERCENT = 60
CUSTOMERS = [           # up to 28 letters each
    'A HAIRY PINK ALIEN',
    'A FUZZY GREEN ALIEN',
    'A JUMPY ORANGE ALIEN',
    'A SHAGGY PURPLE ALIEN',
    'TWO TINY BLUE ALIENS',
]

# ---------------------------------------------------------------- the night
# Lie down on the mattress at the camp (A) and give him a job. He works
# through the night with what you carry and the chicken you have, and does
# the best he can. On the NES the night passes when you press A; in the PC
# game this is real time.

NIGHT_START = 20        # 8 PM (24-hour clock)
NIGHT_HOURS = 11        # until 7 AM
HOURS_PER_BUCKET = 4    # each bucket of chicken is 4 hours of work
HOURS_HUNGRY = 1        # he works this long with no chicken, then naps

# ---------------------------------------------------------------- music
# Placeholder tunes until the real ones come from FamiTracker.
# A pattern is three lines: P: pulse 1 (tune), T: triangle (bass), N: noise
# (drums, letters of MUSIC_DRUMS). One token per step: a note like C4 or
# F#3, '.' = nothing new, '-' = silence. '|' is only for reading.
# Pulse 2 is kept free for the sound effects.

MUSIC_DRUMS = {         # letter: (noise pitch 0-15, volume 0-15)
    'k': (12, 10),      # kick
    's': (6, 8),        # snare
    'h': (1, 4),        # hi-hat
}

MUSIC_PATTERNS = {
    # title: a lazy, hungover shuffle in G
    'title_a': ('P: G4 . . B4 . . D5 . | E5 . D5 . B4 . . . | C5 . . A4 . . F#4 . | G4 . . . . . . . ',
                'T: G2 . . . D2 . . . | E2 . . . B1 . . . | C2 . . . D2 . . . | G1 . D2 . G2 . . . ',
                'N: k . h . s . h . | k . h . s . h . | k . h . s . h . | k . h . s . s . '),
    # the dump: a bouncy junk-band groove in D minor
    'dump_a':  ('P: D4 . F4 D4 A4 . F4 . | G4 . F4 . E4 . C4 . | D4 . F4 D4 A4 . C5 . | A4 . G4 . A4 . . . ',
                'T: D2 . D2 . A1 . A1 . | Bb1 . Bb1 . C2 . C2 . | D2 . D2 . F2 . F2 . | A1 . A1 . A1 . C2 . ',
                'N: k . h . s . h h | k . h . s . h . | k . h . s . h h | k . k . s . s . '),
    'dump_b':  ('P: F4 . . . E4 . D4 . | C4 . . . A3 . . . | Bb3 . D4 . F4 . Bb4 . | A4 . . . - . . . ',
                'T: F2 . C2 . F2 . C2 . | A1 . E2 . A1 . E2 . | Bb1 . F2 . Bb1 . F2 . | A1 . E2 . A1 . E2 . ',
                'N: k . h . s . h . | k . h . s . h . | k . h . s . h . | k . h . s s s s '),
    # night: slow and sleepy
    'night_a': ('P: E4 . . . . . . . | G4 . . . F#4 . . . | E4 . . . . . . . | B3 . . . . . . . ',
                'T: E2 . . . B1 . . . | C2 . . . D2 . . . | E2 . . . B1 . . . | E2 . . . . . . . ',
                'N: . . . . . . . . | . . . . . . . . | . . . . . . . . | . . . . . . . . '),
    # shop: a cheeky little tune
    'shop_a':  ('P: C5 . E5 . G5 . E5 . | F5 . D5 . B4 . G4 . | C5 . E5 . G5 . C6 . | B5 . G5 . C5 . . . ',
                'T: C2 . G2 . C2 . G2 . | G1 . D2 . G1 . D2 . | A1 . E2 . A1 . E2 . | G1 . G1 . C2 . . . ',
                'N: k . h h s . h . | k . h h s . h . | k . h h s . h . | k . s . k . . . '),
}

# step = frames per step; duty 0-3 (12.5 25 50 75 %); volume 1-15; decay =
# frames per volume step down (0 = none); floor = where the decay stops;
# vibrato 0-3; loop = the order entry to go back to after the last.
MUSIC_SONGS = {
    'TITLE': dict(order=['title_a'], loop=0, step=8, duty=2, volume=9, decay=3, floor=3, vibrato=1),
    'DUMP':  dict(order=['dump_a', 'dump_a', 'dump_b', ('dump_a', 5), 'dump_b'], loop=0,
                  step=7, duty=1, volume=7, decay=2, floor=2, vibrato=0),
    'NIGHT': dict(order=['night_a'], loop=0, step=12, duty=2, volume=6, decay=4, floor=2, vibrato=1),
    'SHOP':  dict(order=['shop_a'], loop=0, step=6, duty=0, volume=8, decay=2, floor=2, vibrato=0),
}

# ---------------------------------------------------------------- sound effects
# pulse 2. Each note: (Hz, frames, volume 0-15, duty 0-3, decay, slide);
# slide is a period change per frame, or 'to <Hz>'.

SFX = {
    'PICKUP': [(700, 3, 9, 2, 0, 0), (1050, 8, 9, 2, 1, 0)],
    'SWING':  [(300, 6, 8, 1, 1, -6)],
    'HIT':    [(150, 3, 12, 1, 0, 0), (90, 8, 10, 1, 1, 6)],
    'HURT':   [(220, 20, 12, 2, 2, 4)],
    'EAT':    [(180, 4, 9, 0, 0, 0), (140, 4, 9, 0, 0, 0), (180, 4, 9, 0, 0, 0), (120, 10, 9, 0, 1, 0)],
    'CRAFT':  [(523, 5, 9, 2, 0, 0), (659, 5, 9, 2, 0, 0), (784, 5, 9, 2, 0, 0), (1046, 14, 9, 2, 2, 0)],
    'STEAL':  [(1200, 20, 10, 2, 1, 'to 400')],
    'COIN':   [(1200, 3, 9, 2, 0, 0), (2400, 12, 9, 2, 2, 0)],
    'MENU':   [(400, 3, 7, 2, 1, 0)],
    'DENY':   [(90, 10, 9, 1, 1, 0)],
    'DOWN':   [(400, 48, 12, 2, 4, 3)],
    'MEMORY': [(392, 8, 8, 2, 0, 0), (494, 8, 8, 2, 0, 0), (587, 8, 8, 2, 0, 0), (784, 30, 8, 2, 3, 0)],
    'DIZZY':  [(500, 30, 9, 2, 2, 'to 900')],
    'SPLASH': [(120, 8, 8, 0, 1, 8)],
    'KILL':   [(800, 4, 10, 2, 0, 0), (200, 14, 10, 1, 1, 8)],
}

# ---------------------------------------------------------------- colours
# NES colours $00-$3F. Colour 0 of every palette is BACKDROP (the dirt);
# for the sprite palettes it is see-through anyway.
BACKDROP = 0x07
PALETTES = [
    [0x07, 0x17, 0x27, 0x38],   # BG0 dirt, junk piles, cardboard, wood
    [0x07, 0x00, 0x10, 0x30],   # BG1 metal, tyres, fridges, the status bar text
    [0x07, 0x09, 0x1A, 0x2A],   # BG2 toxic slime, mould, grass
    [0x07, 0x06, 0x16, 0x38],   # BG3 red and gold: chicken, shop, shiny things
    [0x0F, 0x0F, 0x25, 0x36],   # SP0 Junkman in his pink rabbit costume
    [0x0F, 0x0F, 0x10, 0x28],   # SP1 rats, the excavator (yellow), junk
    [0x0F, 0x0F, 0x10, 0x30],   # SP2 gulls, the tramp
    [0x0F, 0x0F, 0x24, 0x2A],   # SP3 aliens (pink fur), shrimps (glowing)
]

# ---------------------------------------------------------------- words
# Text pages: lists of lines, up to 28 letters, up to 18 lines.

TITLE_LINES = [
    '',
    '     JUNKYARD  SURVIVAL',
    '',
    '      NES PROTOTYPE 0.4',
    '',
    '',
    '',
    '          1 PLAYER',
    '          2 PLAYERS',
    '',
    '',
    '    UP/DOWN, THEN START',
]

INTRO = [
    'YOU WAKE UP ON A GARBAGE',
    'DUMP IN A PINK RABBIT',
    "COSTUME FROM LAST NIGHT'S",
    'PARTY. YOU REMEMBER NOTHING.',
    '',
    'FIND THE 5 MEMORIES OF YOUR',
    'BLACKOUT. BUILD A SHELTER, A',
    'WEAPON AND A CAR FROM JUNK.',
    '',
    'A  PICK UP / USE / HIT',
    'B  THROW THE NEWEST JUNK',
    'SELECT THE TARP: CRAFT, EAT',
    'START  QUESTS',
    'ON A BUILD SPOT A PUTS THE',
    'BEST PIECE IN.',
    '',
    'PAD 2: A FRIEND, GREY RABBIT',
]

# one page per photo scrap, in the order you find them
MEMORIES = [
    ['A MEMORY COMES BACK...',
     '',
     'A PARTY. LOUD MUSIC.',
     'EVERYONE IN COSTUMES.',
     'YOU ARE THE PINK RABBIT.',
     '',
     'SOMEONE HANDS YOU A DRINK.',
     'THEN ANOTHER ONE.',
     '',
     '(MEMORY 1 OF 5)'],
    ['A MEMORY COMES BACK...',
     '',
     'A CARD TABLE. A BIG MAN IN',
     'A BEAR COSTUME DEALS.',
     '',
     'YOU PUT THE KEYS TO THE',
     'HOUSE ON THE TABLE.',
     '"DOUBLE OR NOTHING."',
     '',
     '(MEMORY 2 OF 5)'],
    ['A MEMORY COMES BACK...',
     '',
     'THE BEAR TURNS HIS CARDS.',
     'THE ROOM GOES QUIET.',
     '',
     'HE PUTS YOUR KEYS IN HIS',
     'POCKET AND LAUGHS.',
     '',
     '(MEMORY 3 OF 5)'],
    ['A MEMORY COMES BACK...',
     '',
     'MORNING. YOUR FAMILY ON THE',
     'STEPS WITH THEIR BAGS.',
     '',
     '"WE ARE LEAVING. DON\'T',
     'FOLLOW US."',
     '',
     'YOU LOST THE HOUSE.',
     '',
     '(MEMORY 4 OF 5)'],
    ['A MEMORY COMES BACK...',
     '',
     'YOU WALK ALL DAY. YOU CLIMB',
     'INTO A SKIP TO SLEEP.',
     '',
     'A TRUCK. A CRASH. DARKNESS.',
     'THEN THE DUMP.',
     '',
     'ON THE BAGS: AN ADDRESS',
     'BY THE SEA.',
     '',
     '(MEMORY 5 OF 5)'],
]

# when all 5 memories are back
ENDING = [
    'NOW YOU REMEMBER EVERYTHING.',
    'YOU KNOW WHERE THEY WENT.',
    '',
    'YOU FILL THE JUNK CAR WITH',
    'CHICKEN AND DRIVE OUT OF THE',
    'DUMP IN A PINK RABBIT',
    'COSTUME, TOWARDS THE SEA.',
    '',
    'TO BE CONTINUED...',
    '',
    '    THANKS FOR PLAYING',
    '  THE NES PROTOTYPE OF',
    '   JUNKYARD SURVIVAL',
]

# when you lose your last heart
PASS_OUT = [
    'EVERYTHING GOES BLACK...',
    '',
    'YOU WAKE UP ON THE MATTRESS',
    'AT THE CAMP.',
    '',
    'THE GULLS TOOK ALL YOUR',
    'JUNK. AT LEAST YOU STILL',
    'HAVE THE COSTUME.',
]

# the tramp's lines (A next to him), up to 30 letters each
TRAMP_LINES = [
    'TRAMP: RIGHT SHAPE IS ENOUGH.',
    'TRAMP: ANYTHING ROUND ROLLS.',
    'TRAMP: O3 BEATS O1. GRADES!',
    'TRAMP: GULLS LOVE YOUR JUNK.',
    'TRAMP: BAGS HIDE GOOD STUFF.',
    'TRAMP: DIG WITH A SHOVEL.',
    'TRAMP: DIGGER HAS A MOTOR...',
    'TRAMP: ALIENS PAY FOR BLING.',
    'TRAMP: A ROOF HEALS YOU.',
    'TRAMP: SHELTERS KEEP JUNK.',
    'TRAMP: RUN THEM OVER. VROOM.',
    'TRAMP: RUBBLE? A BETTER CAR.',
]


# ---------------------------------------------------------------- the web page
# build.py also makes build/junkyard-web/ (a page that plays the ROM in a
# browser, from the NES web player kit in web-player/) and
# build/junkyard-web.zip (upload it to itch.io as an HTML5 game).
# Keep the id the same forever: browsers keep the control setup under it.
WEB_PAGE = {
    'id': 'junkyard-survival',
    'title': 'JUNKYARD SURVIVAL',
    'tagline': 'Junk-crafting survival on the dump \u00b7 NES prototype 0.4',
    'players': '1-2 (co-op)',
    'about': [
        'You wake up on a garbage dump in a pink rabbit costume and remember '
        'nothing. Pick up junk, lay it out on the tarp and make things from '
        'their shapes, build a shelter, a weapon and a car from whatever has '
        'the right shape, and find the 5 memories of your blackout. Walk into '
        'the shelter you built, and drive the car you put together.',
        'Two players: choose 2 PLAYERS on the title. Player 2 is the grey '
        'rabbit on the second pad (or the I J K L keys), or a friend online.',
        'A mechanics sketch for a 3D PC game. Swedish working title: '
        'Skrot-Nisse Begins.',
    ],
    'accent': '#d9447a',
    'online': True,
    'twoPlayerKeys': True,
}
