# Felterra: Cardboard Brigade — design

Squads of cats stack cardboard boxes to make weapons, teammates and vehicles, then use them on a
gang of rats who want the same boxes. A 3D action and strategy game for one to four players.

**If it fits, it hits.**

The prototype is built: squad fights, Gauntlet and Endless, in fixed and generated arenas, for one
player with the game's teammates. There's no online play yet, and whether it's fun is still to be
decided by playing it (see the order of work).
**Decided** sections are settled. **Proposed** sections are our starting
point, to be tested. Open questions are at the end.

## Pillars

1. **The fight comes first.** Stacking, stealing and shooting have to be fun with gray cubes.
   Maps, art and upgrades can't rescue them.
2. **What we stack is what we get.** Power comes from boxes, and boxes can be stolen.
3. **Good company.** Teammates run by the game are worth having, and enemies are worth beating.
4. **Different every time.** Maps, recipes and perks vary, so there is no campaign to run out of.
5. **Runs on modest computers.** Performance is measured before content is built on it.

## Inspiration, and its limits (decided)

The idea of squads fighting over stackable crates comes from *Team Buddies* (2000). This is a new
game, not a remake or a sequel, and we say "inspired by" at most. We use none of its names,
characters, levels, voices, art or code.

## World

**Decided**

- Every playable character is a cat, except in versus, where one side plays the rats.
- The enemies are rats.
- The art is low-poly 3D.

**Proposed**

- The rats are **one named gang**, not a species of villains. Tall Order's story turns on "rats
  are rats" being wrong, and Common Ground's raiders are one clan.
- Arenas are human places seen from the floor: a kitchen, a garage, a living room.
- Cats walk on four legs, as in Tall Order: boxes ride on the back, weapons are held in the mouth
  or tail.
- Nobody dies. A beaten cat or rat goes into a box to calm down.
- Weapons and vehicles are made from junk: a hair dryer, a roller-skate tank, a robot-vacuum mech.
- The narrator is a historian who takes it all far too seriously: "The Battle of the Kitchen
  Floor. Day one." In the prototype they name each battle and remark on it when it ends, and only
  ever say what really happened.

## Stacking (proposed, in the prototype)

Boxes fall into the arena. We carry them to our pad, stack them, and unpack the result. The shape
of the stack is the recipe:

| Stack | Result |
|---|---|
| One box | Pea shooter: a light weapon |
| Two side by side | Stapler: fast, close and wild |
| Two high | Bottle rockets: slow, with a blast |
| Three on the floor | First aid for the whole squad |
| Two columns, two high | Hair dryer: a short, wide blast of hot air that shoves everyone back |
| A layer of four | A teammate: lets one out of their box, or adds a fourth |
| A full cube of eight | A roller-skate tank |

- The pad is two boxes by two, and two high. Any stack can still grow into the cube, so there are
  no dead ends.
- Endless adds one more: two high beside one is a tape turret.
- Weapons run out of ammunition, so boxes matter all through a fight.
- Boxes snap to a grid and follow scripted throws. Real physics is for debris only, which never
  affects the match.
- Snapping is generous, because stacking happens under fire.
- Boxes can be stolen from an enemy's pad. This is the main answer to one side snowballing.

## Modes

### Squad fight (decided)

Two squads of up to four. Players take seats in a squad and the game fills the rest, so playing
alone and playing together are the same mode. Friends can also play against each other, one side
as the rats; that comes later. Both sides have identical numbers and recipes. There is no ranked
play, because the host has no lag.

**Winning (proposed, in the prototype):** the squad that loses its pad loses. Beaten fighters sit in
a box for 14 seconds, then come back with only their claws; a player moves to a teammate at once.
The first version ended when a squad had nobody left, and fights between the game's own squads
lasted about 30 seconds, too short for anyone to build a tank. With pads they last about three and
a half minutes. It's also how Endless is lost.

More than two squads in one match is possible later, not planned.

### Gauntlet (proposed, in the prototype)

Six squad fights in a row, each in a new arena, with one of three perks to pick after every win. It
gives the game its roguelite side in place of a campaign. The rats go from Easy to Hard and, from the
second fight, have perks of their own from the same deck, shown on screen: harder, but nothing we
couldn't have. Losing once ends it, and a draw is fought again.

With no player, a squad at Normal wins about nine in ten of the first two fights, and between half
and two thirds of each one after. It gets through all six about once in six tries.

### Endless

**Decided:** we defend a base against endless waves, with levels, upgrades and bosses. The mode
is cut if it costs too much performance.

**In the prototype**

- A wave is: gather and build, defend, breathe. Up to 200 rats are about at once: runners, thieves who
  carry our boxes off, and bruisers in tin armor.
- The squad shares experience. Levels are spent in the pause between waves, so nobody reads in the
  middle of a fight. Each offers three perks of eleven, such as carrying two boxes, arming a teammate
  along with yourself, or cats who mend the pad.
- A boss comes every five waves, each against a different habit: the Collector steals boxes, the
  Flattener goes for tall stacks, the Hunter goes for whoever wandered off. Each wears what gives it
  away.
- With no player, a squad lasts between 7 and 18 waves on generated maps, most often 10.

**Proposed**

- Together, every player picks a card of their own.
- Better boxes land farther from the base.
- The run ends when the pad is destroyed.
- Runs unlock recipes, never permanent power.

## Generated maps

**Decided:** maps are randomly generated.

**In the prototype**, all but lopsided Endless maps and smooth ones:

1. Place the bases and the box drops.
2. Walk at least two routes between them.
3. Raise everything the routes don't use.
4. For squad fights, mirror or rotate the layout so both sides are equal. Endless maps can be
   lopsided.
5. Reject maps with unreachable places, uneven distances or cramped bases.

A map comes from a seed. Its layout is separate from its style, so blocky and smooth maps can
share a generator. Blocky comes first.

There are three styles: a garage, a kitchen and a living room. Each is a real room that ends at
its walls: a garage door, kitchen cupboards with a cat flap in the back door, a bookcase, a sofa and a
fireplace. The near wall is cut low, as in a dollhouse. Sun comes in through a window on that side.
Each room has some twenty things to stand in it, many in several colors, dealt like cards so nothing comes up
again until everything has. Only the pieces are solid.

## Look (proposed, in the prototype)

**A painted toy set**: believable low-poly shapes, materials and light, in playful pastels. The palette
is the game's own and not Itrium's.

- **Rooms are soft and the fight is strong.** Scenery is peach, butter, mint and lilac. Strong colors
  are only for what matters: strawberry is us, blue is the rats, orange is boxes and weapons, and marks
  on the floor are dark. Butter yellow in a menu is whatever is chosen, and never a side.
- Animals have real proportions. Cats are light and warm and rats are dusty plum, darker than any
  floor. The side's color is on a kerchief over the shoulders and on headgear, since we look down on
  everyone.
- The two sides stay apart for color-blind players, in hue and in lightness.
- Everything has worn edges, soft shade baked in where parts meet, and a surface: fur, wood, metal,
  cloth, stone or paper, all from one small picture made by code.
- The sun lights only what the window lets it, and the rest of the room is lit by what bounces about.
- No fur strands, no photographs on surfaces and no light baked per room: they'd cost more than the
  baseline computer has, and look worse than a clear style if they fell short.

## Hits (proposed, in the prototype)

A hit is **shown, never felt in the paws**. Whoever is hit flashes, rocks away from the shot and loses
a visible chunk of their bar, bits of what hit them fly back off, and the player's own hits get a mark
and a tick. None of that slows, stuns or interrupts anyone: only the simulation does that, and small
shots don't. Peas and staples never shake the camera, except when it's the player who's hit. One
fighter flashes at most five times a second, flashes can be turned off, and in a wave each hit throws
off less.

## Teammates and enemies run by the game

**Decided:** difficulty options.

**Proposed**

- Teammates and enemies share one brain.
- Orders are few: follow, guard, gather, attack.
- Difficulty changes reaction time, aim, planning and teamwork. It never adds hidden health or
  boxes.
- Matches with no players run by the hundred, without graphics, to find stuck cats and recipes
  that win too often. Whether it's fun is judged by playing.
- Endless waves use a simpler, cheaper brain.

**Measured in the prototype**, squads with no players: Normal beats Easy in 45 fights of 50, and
Hard beats Normal in 71 of 100. Neither side of the arena is better: Normal and Hard against
themselves came out 149 to 151, and Normal later 303 to 273. What sets Hard apart is mostly stepping out of the way of shots and
keeping out of a hair dryer's reach. A player's teammates always play at Normal.

## Playing

**Decided:** aiming with the mouse or the right stick, with light assistance. The mouse is the default.
Two other ways are there for whoever needs them: Trackpad, with more help, and Automatic, which needs
only the keyboard.

A cat's body follows where it walks and its head follows where it aims, so nobody slides sideways.

There is no split-screen: drawing the world up to four times costs more than it gains. Playing
together is online.

**Proposed:** a high, angled camera.

## Settings

**Decided:** the game is fully configurable, including resolution, graphics quality, frame rate
and upscaling.

**Proposed**

| Group | Settings |
|---|---|
| Display | Window mode, monitor, resolution, vertical sync, frame rate limit or none |
| Performance | Render scale, upscaler, presets (Low, Medium, High, Custom), automatic choice on first start *(built: Low on integrated graphics other than Apple's, Medium otherwise)* |
| Graphics | Shadows, anti-aliasing, ambient occlusion, effects, debris, draw distance |
| Controls | Every key and button can be changed; mouse and stick sensitivity; aiming assistance |
| Sound | Separate volumes for everything, music, effects and voices *(music and effects built)* |
| Comfort | Camera shake, hit flashes and text size *(built)*, colors that stay distinct for color-blind players |

- A frame rate and frame time display can be turned on.
- No setting changes the match. The world steps at a fixed rate and the picture is smoothed
  between steps, so a higher frame rate is never an advantage in the rules.
- Changes to the display undo themselves after a few seconds unless confirmed.

### Upscaling

Upscaling draws the 3D world smaller and enlarges it, while text stays sharp.

- **FSR 2** is the main choice. It's built into Godot and isn't tied to one maker's graphics
  cards. It needs Godot's Forward+ renderer.
- **MetalFX** is offered on Macs that support it.
- **Plain scaling** is the fallback everywhere.
- Neither is free. On an Apple M5 at 3024×1964, High with FSR 2 at 67% took 10 ms a frame against 6.6
  without it, so upscaling is for slower computers and the setting says so.
- **DLSS** is not planned. Godot doesn't include it, it needs an NVIDIA RTX card, which our
  baseline computer doesn't have, and its proprietary license conflicts with the GPL our other
  Felterra games use. An optional add-on can be reconsidered later.

Upscaling only helps when the graphics card is the limit. It does nothing for a slow horde or
slow teammates, which is work for the processor.

## Technology (proposed)

| Area | Choice | Why |
|---|---|---|
| Engine | Godot 4.8, 3D | The engine our other Felterra games use |
| Language | GDScript | Quick to change while we look for the fun |
| Renderer | Forward+, with Compatibility for computers that can't run it | FSR 2 needs Forward+; both are measured on the baseline computer first |
| Structure | The simulation runs without the graphics | Tests and matches with no players |
| Online | One player's computer runs the world; others predict only their own character | Tall Order's model |
| Models | Blender, built by a script, with moving parts turned by the game | Nothing to animate by hand, and every model can be rebuilt |

The simulation takes players' inputs, not key presses, from the first day, so online play can be
added without a rewrite.

### Baseline computer (decided)

An ordinary laptop with integrated graphics, about five years old. If it limits the game too much,
we raise the baseline.

### The performance test

Before any Endless content, we run 200 simple rats, four cats and explosions at 60 frames per
second on the baseline computer, at Low. The rats are measured crowded together, which is their
most expensive moment. If it fails, in order:

1. Fewer, tougher rats with jobs: thieves, diggers, shield carriers.
2. Move the horde to Rust.
3. Cut the mode.

**Measured on 2026-12-22, on an Apple M5 and not on the baseline computer:** 200 rats crowding the
pad, four cats firing rockets, 1920×1080.

| | Time |
|---|---|
| A step of the simulation | 1.0 ms, or 6.7 ms with the processor held in its slowest mode |
| Drawing, graphics card, Low | 2.6 ms |
| Drawing, graphics card, High | 5.6 ms |
| Drawing, processor | 1.0 to 1.2 ms |

At 60 frames a second a frame has 16.7 ms. That's promising enough to have built Endless on, but the
test isn't passed until it's run on the baseline computer.

## Order of work

1. One arena: moving, stacking, stealing, shooting, two squads, and the first display settings.
   *Built.*
2. Teammates, enemies and difficulty. *Built.*
3. **Continue or stop (decided).** We and at least one friend play five matches. If nobody asks
   for a sixth, we stop here. Until online play exists, each plays with the game's teammates.
4. Generated maps. *Built early.*
5. The performance test, then Endless if it passes. *Endless is built; the test still needs the
   baseline computer.*
6. Cat and rat art. *A first set is built.*
7. Gauntlet *(built early)*, then online play, then versus.

What was built early was built to have more to judge in step 3, not instead of it.

## Not now

A campaign, split-screen, ranked play, public matchmaking, and online play in the prototype.

## Open questions

- Who are the rats, and what do they want the boxes for?
- **The name is decided.** Checked on 2026-12-22: no game called "Cardboard Brigade" on Steam,
  itch.io, Google Play or Apple's App Store, and no exact match in the United States trademark
  register. The phrase is already used for homelessness awareness events in the United States,
  where volunteers carry facts on cardboard signs. Similar names, and registers in Indonesia, the
  European Union and elsewhere, are unchecked.
