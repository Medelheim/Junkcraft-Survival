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
GREASY_SECONDS = 8

FUEL_MAX = 64           # the fuel bar (8 blocks of 8)
FUEL_WALK = 60          # frames of walking per fuel point
FUEL_SICK = 20          # ... while sick (mould, radioactive shrimps)
FUEL_SWING = 1          # fuel per attack
CHICKEN_FUEL = 64       # a bucket of chicken fills this much
CHICKEN_START = 1       # buckets you wake up with
CHICKEN_MAX = 9
CARRY_MAX = 8           # junk you can carry (no grid, no sorting: a list)

PUNCH_DAMAGE = 1
SPEAR_DAMAGE = 2        # with a SPEAR in the junk you carry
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
# SHAPES: what a thing is good for. Crafting only asks for shapes, never for
# a named thing ("the right shape is enough"). At most 8 shapes.
SHAPES = ['LONG', 'BIND', 'POINT', 'FLAT', 'ROUND', 'SHINY', 'MOTOR', 'BOX']

# ITEMS: name (up to 11 letters), its shapes, coins at the shop (before the
# customer's mood), the letter in world.txt ('' = can't be placed, only
# made), and its picture in tools/art.py.
# CHICKEN and PHOTO are special: chicken goes to the bucket counter, a photo
# scrap brings back a memory.
ITEMS = [
    ('BROOM',       'LONG',             0, 'b', 'broom'),
    ('BRANCH',      'LONG',             0, 'r', 'branch'),
    ('PIPE',        'LONG',             1, 'p', 'pipe'),
    ('TAPE',        'BIND',             1, 't', 'tape'),
    ('WIRE',        'BIND',             1, 'w', 'wire'),
    ('SHOELACE',    'BIND',             0, 'l', 'shoelace'),
    ('SCREWDRIVER', 'POINT',            1, 'd', 'screwdriver'),
    ('KEY',         'POINT SHINY',      1, 'k', 'key'),
    ('FORK',        'POINT SHINY',      1, 'f', 'fork'),
    ('PIZZA BOX',   'FLAT BOX',         0, 'z', 'pizzabox'),
    ('HUBCAP',      'ROUND SHINY',      2, 'h', 'hubcap'),
    ('TYRE',        'ROUND',            0, 'o', 'tyre'),
    ('PRAM WHEEL',  'ROUND',            1, 'e', 'pramwheel'),
    ('BOTTLE CAP',  'ROUND SHINY',      1, 'c', 'cap'),
    ('SODA CAN',    'SHINY',            1, 'a', 'can'),
    ('CRATE',       'BOX FLAT',         0, 'x', 'crate'),
    ('TROLLEY',     'BOX ROUND',        2, 'y', 'trolley'),
    ('MOTOR',       'MOTOR',            4, 'm', 'motor'),
    ('BLENDER',     'MOTOR POINT',      2, 'n', 'blender'),
    # made on the tarp
    ('SPEAR',       'LONG POINT',       3, '', ''),
    ('SHIELD',      'FLAT',             3, '', ''),
    ('NECKLACE',    'SHINY BIND',       8, '', ''),
    ('CROWN',       'SHINY ROUND',     14, '', ''),
    ('DRILL',       'MOTOR POINT',     18, '', ''),
    # special
    ('CHICKEN',     '',                 0, 'K', 'chicken'),
    ('PHOTO',       '',                 0, '?', 'photo'),
]

# RECIPES: what the tarp makes, and the shapes it needs. Any junk with the
# right shapes will do; one thing fills one shape. When more than one recipe
# fits what is on the tarp, Left/Right choose.
RECIPES = [
    ('SPEAR',    'LONG BIND POINT'),     # hits harder and further
    ('SHIELD',   'FLAT BIND'),           # gulls can't steal, 1 less damage
    ('NECKLACE', 'SHINY BIND'),          # jewellery for the shop
    ('CROWN',    'SHINY SHINY ROUND'),   # fancy jewellery
    ('DRILL',    'MOTOR POINT BIND'),    # an invention for the shop
]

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

# the car: each part takes one hour and one thing with the right shape
CAR_PARTS = [
    ('BODY',     'BOX'),
    ('MOTOR',    'MOTOR'),
    ('WHEEL 1',  'ROUND'),
    ('WHEEL 2',  'ROUND'),
    ('WHEEL 3',  'ROUND'),
    ('WHEEL 4',  'ROUND'),
    ('STEERING', 'LONG'),
]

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
    [0x0F, 0x0F, 0x10, 0x28],   # SP1 rats, the excavator (yellow), the spear
    [0x0F, 0x0F, 0x10, 0x30],   # SP2 gulls, the tramp
    [0x0F, 0x0F, 0x24, 0x2A],   # SP3 aliens (pink fur), shrimps (glowing)
]

# ---------------------------------------------------------------- words
# Text pages: lists of lines, up to 28 letters, up to 18 lines.

TITLE_LINES = [
    '',
    '     JUNKYARD  SURVIVAL',
    '',
    '      NES PROTOTYPE 0.2',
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
    'DUMP. YOUR HEAD IS POUNDING.',
    '',
    'YOU ARE STILL WEARING A PINK',
    'RABBIT COSTUME FROM LAST',
    "NIGHT'S PARTY.",
    '',
    'YOU REMEMBER NOTHING.',
    '',
    'THE DUMP IS YOUR HOME NOW.',
    'EVERYTHING HERE IS BUILDING',
    'MATERIAL.',
    '',
    'A PICK UP / HIT / TALK',
    'B ROLL OUT THE TARP (CRAFT)',
    'SELECT EAT CHICKEN',
    'START PAUSE',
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
     '(MEMORY 1 OF 3)'],
    ['A MEMORY COMES BACK...',
     '',
     'A CARD TABLE. A BIG MAN IN',
     'A BEAR COSTUME DEALS.',
     '',
     'YOU PUT THE KEYS TO THE',
     'HOUSE ON THE TABLE.',
     '"DOUBLE OR NOTHING."',
     '',
     '(MEMORY 2 OF 3)'],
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
     '(MEMORY 3 OF 3)'],
]

# when the car works and all memories are back
ENDING = [
    'THE JUNK CAR COUGHS, SPITS',
    'AND STARTS.',
    '',
    'YOU KNOW WHAT HAPPENED NOW.',
    'YOU KNOW WHERE THEY WENT.',
    '',
    'YOU DRIVE OUT OF THE DUMP',
    'IN A PINK RABBIT COSTUME,',
    'WITH A BUCKET OF CHICKEN',
    'ON THE PASSENGER SEAT.',
    '',
    'TO BE CONTINUED...',
    '',
    '    THANKS FOR PLAYING',
    '  THE NES PROTOTYPE OF',
    '   JUNKYARD SURVIVAL',
]

# the car is ready but memories are missing
CAR_NOT_YET = 'IT WORKS. BUT WHERE TO GO?'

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
    'TRAMP: LONG+BIND+POINT=SPEAR.',
    'TRAMP: GULLS LOVE YOUR JUNK.',
    'TRAMP: SHIELDS STOP GULLS.',
    'TRAMP: DIGGER HAS A MOTOR...',
    'TRAMP: ALIENS PAY FOR BLING.',
    'TRAMP: SLEEP, HE BUILDS ON.',
    'TRAMP: A CAR NEEDS 4 WHEELS.',
]


# ---------------------------------------------------------------- the web page
# build.py also makes build/junkyard-web/ (a page that plays the ROM in a
# browser, from the NES web player kit in web-player/) and
# build/junkyard-web.zip (upload it to itch.io as an HTML5 game).
# Keep the id the same forever: browsers keep the control setup under it.
WEB_PAGE = {
    'id': 'junkyard-survival',
    'title': 'JUNKYARD SURVIVAL',
    'tagline': 'Junk-crafting survival on the dump \u00b7 NES prototype 0.2',
    'players': '1-2 (co-op)',
    'about': [
        'You wake up on a garbage dump in a pink rabbit costume and remember '
        'nothing. Pick up junk, lay it out on the tarp and make things from '
        'their shapes, sell them to the alien customers in the junk shop, '
        'and build a car one part a night.',
        'Two players: choose 2 PLAYERS on the title. Player 2 is the grey '
        'rabbit on the second pad (or the I J K L keys), or a friend online.',
        'A mechanics sketch for a 3D PC game. Swedish working title: '
        'Skrot-Nisse Begins.',
    ],
    'accent': '#d9447a',
    'online': True,
    'twoPlayerKeys': True,
}
