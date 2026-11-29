# Game Design Document: Junkyard Survival (Working Title)

*English translation of the Swedish original, "Game Design Document - Skrot-Nisse Begins", extended with the design decisions made while building the NES mechanics prototype (versions 0.1-0.4, November 2026). In the original the main character is called Skrot-Nisse ("Junk-Nisse"), or just Nisse; in this translation he is called Junkman.*

*Changes since the translation: the design rule (section 3), sections 4.3-4.12, the table in section 5 and sections 6-7 are new; 4.1, 4.10, 4.11 got prototype notes; section 8 (open questions) is updated.*

## 1. Overview & Concept (High Concept)

- **Title:** Junkyard Survival *(working title; earlier "Junkman Begins"; Swedish original: Skrot-Nisse Begins)*
- **Genre:** Fast-paced Survival / Crafting / IRL-Idle / Co-op
- **Perspective:** Third person
- **Tone & Style:** Tragicomic, absurd and grimy everyday realism mixed with fever-dream sci-fi. The direct opposite of slow, menu-heavy survival games.

### Core Idea (The Hook)

Instead of chopping wood, wandering through identical forests, sorting 40 chests or hunting down exact recipes for a simple spear, you wake up hungover at a garbage dump where *everything* is already building material. As long as things have **the right shape or property** you can throw together anything, either yourself on the fly on an unrolled tarp, or by leaving your character with a pile of junk and three buckets of chicken overnight, in real (IRL) time.

## 2. Story & Premise

- **Starting point:** You wake up at a garbage dump, badly hungover after last night's party and still wearing a fancy-dress costume.
- **Background:** Through memory gaps that unlock one by one, you realise what happened: you gambled away the house and your family has left you. The dump is now your new home.
- **Motivation:** Survive everyday life at the dump, build weapons, jewellery and crazy inventions, run a junk shop together with your friends, and unravel what really happened the night before.
- **Main objective:** Find all **5 memories** of the blackout. Each is a photo scrap hidden somewhere at the dump (one is dropped by the mutated excavator when it is beaten, one lies behind barricades in the aliens' den, one at THE FAR END that only the better car reaches). Photos are found once, for good.
- **The memories (as written for the prototype):** (1) a costume party, you are the pink rabbit, drinks; (2) a card table, a big man in a bear costume deals, you bet the keys to the house, "double or nothing"; (3) the bear wins and pockets your keys; (4) the morning after, your family leaves with their bags: you lost the house; (5) a truck, darkness, the dump, and an address by the sea on the bags. The ending: you fill the junk car with chicken and drive out of the dump towards the sea. To be continued.

## 3. Design Pillars (Fixing the Genre's Boring Problems)

The game is built to remove the five most common frustrations of the survival genre:

1. **No wood chopping:** You never stand there hitting trees or rocks. The dump is crawling with ready-made junk to pick up straight away.
2. **No getting lost:** The focus is on a clear overview in third person and landmarks around the dump, rather than wandering off and getting lost.
3. **No inventory sorting:** No tedious grid puzzle and no micromanagement of hundreds of small slots.
4. **Shape-based Crafting (the MacGyver principle):** You never have to hunt for a specific raw material (e.g. *"a beaver to make a leather belt to make a drive belt"*). Things only need to have **the right shape or function**.
5. **No starvation clock:** Food (such as buckets of chicken) works as fuel, stamina and buffs, rather than an annoying timer that kills you every ten minutes.

### The Design Rule

Every mechanic must pass one test: **"Is this decision going to make it more fun for the player, or is it going to feel tedious?"** In practice:

- Never "find the 4th wheel". Anything with the right shape works: anything round can be a wheel, and the car is built from whatever scraps you found.
- Generous rules and plenty of junk. Weight is at most a small slowdown, never a limit.
- But the inventory **is** limited. Unlimited carrying makes the list hard to search, and choices lose meaning because you can grab everything and hope for the best. It is a balance (8 slots per player in the prototype).
- What you build must **visibly be made of its parts**: you see the tyres on your car and the pipe and knife in your weapon.

## 4. Core Mechanics

### 4.1 The Portable Workspace (Blanket / Tarp)

- Junkman always carries a **blanket, tarp, piece of cardboard or some other flat surface** that he can roll out or lay down anywhere on the ground.
- This surface is your mobile crafting station, where you lay out junk and put your gadgets together directly in the game world.
- *Prototype:* SELECT rolls out the tarp. It lists what you carry with its tags; you put things on or off the tarp, it shows what they would make (left/right when more than one recipe fits), and START makes it. You can also eat chicken while on the tarp. In co-op the tarp shows the junk of the player who opened it.

### 4.2 Shape-based Crafting ("The Right Shape Is Enough")

Items are defined by their **shape and property** rather than their exact name:

- **Example: Spear.** Needs \[Long shaft\] + \[Joint/Binding\] + \[Point\].
  - *Combination A:* Broom handle + Tape + Screwdriver = **Spear**
  - *Combination B:* Branch + Wire + Key = **Spear**
- The same principle applies to everything from weapons and armour to machines and vehicles.

### 4.3 Junk Tags: Shapes and Grades

Every piece of junk has **one or two shapes**, each with a **grade from 1 to 3** (how well it does that job). They show as short tags over the junk in front of you, so you can judge it at a glance: **O3** = very round, **L2** = fairly long.

| Tag | Shape | Used for | Examples (grade) |
|---|---|---|---|
| O | Round | wheels, heads, crowns | tyre (3), hubcap (2), pram wheel (2), pot lid (1), bottle cap (1) |
| L | Long | shafts, frames, poles | pipe (3), broom (2), branch (1) |
| F | Flat | walls, roofs, shields, car body | car door (3), crate (2), pot lid (1), pizza box (1) |
| B | Bind | joints, lashing | wire (3), tape (2), shoelace (1) |
| P | Point | spear tips, drills | screwdriver (2), fork (1), key (1), knife (1) |
| E | Sharp edge | blades | saw blade (3), knife (2), blender (1) |
| S | Soft | bedding, padding | cushion (2), broom (1) |
| X | Box | car body, storage | trolley (3), crate (2), pizza box (1) |
| M | Motor | engines, inventions | motor (3), blender (1) |
| $ | Shiny | jewellery (sells) | hubcap (2), bottle cap, fork, key, soda can (1) |

Better grades make better things: a tyre (O3) makes a better wheel than a pot lid (O1), but both work.

### 4.4 Recipes (prototype)

| Makes | Needs | Notes |
|---|---|---|
| Weapon | Long + Bind + Point/Sharp/Round | held, not carried; drawn from its parts |
| Better weapon | Long + Bind + Bind + Point/Sharp + Motor/Soft | opens after the first three quests; breaks barricades |
| Shield | Flat + Bind | gulls can't steal from you; 1 less damage |
| Necklace | Shiny + Bind | jewellery, sells well |
| Crown | Shiny + Shiny + Round | fancy jewellery |
| Drill | Motor + Point + Bind | an invention, sells best |

- **The weapon is visibly its parts:** the Long thing is the shaft and the Point/Sharp/Round thing the head. You carry it beside you, and when you swing, the shaft and head reach out in front of you. Damage = (shaft grade + head grade) / 2, from 1 to 3; the better weapon adds 1. Making a new weapon gives you back the parts of the old one.

### 4.5 Quests

The quests give the dump a clear direction next to the memories:

1. **Build a shelter.** 2. **Make a weapon.** 3. **Build a car.**

When all three are done, the better versions open: **a better shelter, a better weapon, a better car.** A quests page shows the memories found and which quests are done.

### 4.6 Building Where It Stands (Shelter and Car)

- Big things are not made on the tarp: they are built **where they stand, at the camp, one piece at a time**. Each piece has a spot that asks for a shape (for example, the car's four corners ask for Round).
- Stand on a spot and use it: the **best** junk you carry with that shape goes in. A better piece later **swaps out** the one that is there and gives it back to you, so you can keep improving.
- **Every piece shows where it went.** The car's wheels are the tyres or pot lids you put in; the shelter's walls are the car doors and crates you found. (In the NES prototype stationary builds are drawn as background tiles; the tags over a spot show the shape it wants and the grade in it.)
- The first quest needs the main spots filled; the better version opens more spots and needs every spot filled with grades that add up to a target.

### 4.7 The Shelter You Can Go Into

- When the shelter is built it gets a **door**, and you can walk into it: inside is its own small room with your mattress.
- **Junk left inside stays**, night after night; the garbage truck doesn't take it. It is your stash, which eases the limited inventory without making it unlimited.
- The **better shelter** is roomier.
- The shelter also decides how you wake up: without one, only half your health comes back; with one, all of it; with the better one, also a full tank and a "greasy" boost.

### 4.8 The Car You Can Drive

- When the car is finished you can **get in and drive it** around the dump. It looks like what you built it from: your wheels on its corners, your box as its body.
- It is faster than walking, hazards and enemies can't hurt you inside it, and you can **run pests over**.
- Get out anywhere and it stays parked there; get back in next to it. Park it back on its spots at the camp to work on it and put in better pieces.
- In co-op, your friend rides along.
- The **better car** is faster and drives over rubble, which leads to a part of the dump you can't walk to (THE FAR END, with the last memory).

### 4.9 Hidden Junk, Throwing and Carrying

- **Hidden junk:** bin bags can be opened, and dirt mounds can be dug with a shovel (found at the dump). What comes out is random and can be nothing. Barricades can only be broken with the better weapon.
- **Throwing:** you can throw the newest thing you carry. It knocks enemies, gets junk out of the way, and in co-op your friend **catches** it when it flies past them. It lands on free ground.
- **Inventory:** a short plain list per player (8 in the prototype), no grid, no sorting. Carrying a lot slows you down a little (never a limit).
- **The garbage truck** brings all the ordinary junk back every night.

### 4.10 The Junk Shop & Co-op

- **Multiplayer / Friends:** You can play together with your friends at the dump. *Prototype:* 2-player co-op on one screen or online in the web player. Each player has their own health, fuel, junk and weapon; chicken, coins, builds, quests and memories are shared. A player who runs out of health lies out cold for a while and gets up; if both are out at once, they pass out together and wake at the camp without their junk.
- **Production & Sales:** Besides weapons and survival gear, you can build **jewellery** and **inventions** out of junk and sell them in your **junk shop**. *Prototype:* the day's customer is an alien in a random mood that pays each thing's value plus a mood bonus; buckets of chicken are bought there.

### 4.11 IRL-Idle ("Build a Car by Tomorrow")

- The game keeps going in real time (IRL idle) when you switch it off.
- You can give your character a task and leave him with materials and food, for example: *"Here are three buckets of chicken and a pile of rubbish. Build a car."*
- When you log in the next evening (e.g. 12 hours later), he has **done the best he could** with what he was given to work with.
- *Prototype:* lie down on the mattress and give a job (make jewellery, or just sleep). Each bucket of chicken is 4 hours of work, then 1 hungry hour, then he naps. In the morning you read his log. The night passes at once on the NES; real time is for the PC game.

### 4.12 Food as Fuel

- Chicken fills a fuel bar that runs down as you walk and fight. Empty, you are slow and hit weakly ("tired"), but you don't die. A bucket fills it and makes you fast for a while ("greasy"), and cures sickness.

## 5. World, Enemies & Hazards

The dump is a dangerous and bizarre place, full of everyday pests, environmental threats and pure madness:

- **Animals & Vermin:** Aggressive seagulls and rats.
- **Heavy threats:** Mutated excavators.
- **Environment & Diseases:** Radioactive shrimps, mould and assorted diseases.
- **Strange characters:** Shady tramps, and drug-taking aliens: **flea-like, hairy, colourful creatures** that live in the garbage.

As tried in the prototype:

| Who / what | Behaviour |
|---|---|
| Rat | runs at you when you are close, bites, backs off |
| Seagull | swoops at you and steals a random piece of junk (not if you carry a shield) |
| Mutated excavator | big, slow and tough; drops a motor (and a memory photo) when beaten |
| Radioactive shrimp | lives in toxic slime, bites, makes you sick |
| Alien | hops at you and hugs you: you get dizzy (controls reversed for a few seconds); also the junk shop's customers |
| Tramp | wanders the camp and gives tips; can't be hurt |
| Toxic slime | hurts and makes you sick |
| Mould | makes you sick (fuel burns faster) |

The prototype dump: JUNK HILLS, THE CAMP (shop, mattress, build sites), GULL CLIFFS, TOXIC POND, DIGGER PIT, ALIEN DEN, THE FAR END (by better car only) and the inside of THE SHELTER.

## 6. Look & Feel

- The main character wakes up in a **pink rabbit costume** from the party (player 2: a grey rabbit).
- Everything you build is made of recognisable junk; nothing turns into a clean generic icon.

## 7. The NES Mechanics Prototype

The NES version (branch `NES`, folder `nes/`) is a quick test bed for the mechanics, not the final game; the full game is planned as a 3D PC game. It is playable online at https://medelheim.github.io/Junkcraft-Survival/.

- 0.1: the first sketch (tarp crafting, shop, night job, three memories).
- 0.2: 2-player co-op, the web page.
- 0.3: shape tags and grades, quests, building at the camp, weapons from their parts, hidden junk, throwing, 5 memories.
- 0.4: the shelter you walk into (with a stash), the car you drive.

## 8. Open Questions to Decide Later

- ~~The exact rules for how building on the tarp works in the interface.~~ Tried in the prototype (4.1, 4.4); needs a 3D version.
- How the IRL idle works out the result of "the best he could" (e.g. the vehicle's properties, funny mistakes and a logbook). The prototype has a simple log; the car-building night job was removed when the car moved to the build site.
- The economy of the junk shop, and how customers and the aliens value jewellery and inventions.
- ~~The progression of the memory gaps~~ (5 photo scraps, section 2). Still open: the role of the fancy-dress costume beyond the look, and what happens after the ending (the address by the sea).
- How the better shelter, car and weapon grow further (more tiers, more rooms, more vehicles?).
- How far inventory limits and weight should go in the PC game (keep the design rule).
