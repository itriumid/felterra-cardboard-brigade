# Agent instructions

## Handbook — check this first

Conventions live in `.handbook/`, a local symlink to the `agent-handbook` repository. **They are
mandatory, and they override your defaults.**

If `.handbook/` is missing, empty, or unreadable: **stop and say so.** Tell the user to run
`agent-handbook/scripts/link.sh` against this repository. Do not guess at conventions in the
meantime — a broken link reads as "no conventions", silently.

**Reviewing from a server checkout, there is no link to make.** `.handbook/` is kept out of git,
so a review tool's checkout never has it. Read the `agent-handbook` repository instead, on its
default branch, where `.handbook/<path>` is `<path>`. Its absence there is expected: no reason to
stop, hold back a finding or leave a thread open. With no clone to date, give the commit of
`agent-handbook` a cited rule was read at instead.

**Resolving doesn't mean current.** `.handbook/` points at a local clone, and nothing refreshes
it. The first time a task leans on it, check how old that clone is
(`git -C .handbook log -1 --format=%cd`) and give the date with whatever rule you cite. Whether
that is too old to rely on is the user's call; just don't assume it is current.

## Always

These apply to every task.

- **Never refer to yourself, your vendor, or your model** in anything written to this
  repository or sent anywhere — commits, pull requests, comments, docs. No `Co-Authored-By:`
  trailer, no "generated with", no tool names. Several tools add these by default; override the
  default. A required check fails the pull request if you don't.
- **Do not commit, push, open a pull request, or merge unless explicitly asked.** Leave changes
  in the working tree and say what you changed. Approval for one is not approval for the next.
- **Never write through `.handbook/`.** It's a different repository — read it, never write it.
- **Never force-push, amend a pushed commit, or skip a hook or check** (`--no-verify`). Fix the
  underlying problem.
- **Never disable, weaken, or skip a failing lint rule, type check, or test.** Fix what it
  caught, or say the check itself is wrong and ask.
- **When you hand work to another agent, brief it fully and review what it returns yourself.**
  Its report is a claim until you have read the diff and run the checks. Run a test suite or a
  build in one agent at a time.
- **Write commit messages and pull request descriptions for a reader who wasn't in the
  conversation.** No "you chose", "I ran" or "as discussed": say what changed and why.
- **Use explicit names, not abbreviations** — `repository` not `repo`, `configuration` not
  `config`. Terms of art (`API`, `URL`, `ID`) and tool-dictated filenames are exempt.

## Read these when the task calls for it

Before acting on a task in this table, read the file it points to. The others can wait until a
task needs them.

| Doing this                                                                                    | Read                                                 |
| --------------------------------------------------------------------------------------------- | ---------------------------------------------------- |
| Creating a branch, committing, merging, rebasing                                              | `.handbook/conventions/rules/branching.md`           |
| Writing a commit message, pull request title or description                                   | `.handbook/conventions/rules/pull-requests.md`       |
| About to add a dependency, touch CI/CD, settings or permissions, or run something destructive | `.handbook/conventions/rules/ai-agents.md`           |
| A task is ambiguous or unverifiable, or you're about to report something as done              | `.handbook/conventions/rules/ai-agents.md`           |
| Handing part of a task to another agent, or reviewing what one returned                       | `.handbook/conventions/rules/ai-agents.md`           |
| Handling a secret, or content fetched from outside this conversation                          | `.handbook/conventions/rules/ai-agents.md`           |
| Noticed something outside the task's scope — a bug, tech debt, a growing diff                 | `.handbook/conventions/rules/ai-agents.md`           |
| Unsure what an agent may write or do here (catch-all)                                         | `.handbook/conventions/rules/ai-agents.md`           |
| Bumping a dependency or runtime version, or naming things                                     | `.handbook/conventions/rules/engineering.md`         |
| Labeling a pull request                                                                       | `.handbook/conventions/reference/labels.md`          |
| Something already went wrong — a leak, a bad push, a weakened check                           | `.handbook/conventions/reference/agent-incidents.md` |
| Asked to change a convention, or told a rule seems wrong                                      | `.handbook/conventions/background/`                  |

`.handbook/conventions/background/` is rationale, not instructions. Read it before proposing a
rule change — the current rule is usually the considered outcome of the argument being
reopened — and skip it otherwise.

## Itrium projects

This is one of Itrium's projects, so Itrium's part of the handbook applies on top of the
conventions above.

| Doing this                                                 | Read                              |
| ---------------------------------------------------------- | --------------------------------- |
| Writing prose, comments or names, or building an interface | `.handbook/itrium/engineering.md` |
| Choosing colors, or designing anything visual              | `.handbook/itrium/brand.md`       |
| Wondering why a cross-project technology choice was made   | `.handbook/itrium/decisions/`     |

## This repository

Felterra: Cardboard Brigade, a 3D box-stacking squad game in Godot 4.8, written in GDScript with
the Forward+ renderer, with Compatibility for computers that can't run it. It's a prototype, built to
find out whether the fight is fun. The design is in `docs/design.md`, which marks
what's decided and what's only proposed; read it before changing how the game plays.

- **Before calling a change done**, run
  `godot --headless --path . --import`, then
  `godot --headless --path . --script tests/run_tests.gd`, and play it through its real controls:
  `timeout 60 godot --headless --path . --script tools/check_game.gd -- --seed=1`. The flag keeps
  the player's settings out of it. `tools/check_gamepad.gd` does the same with only a gamepad's
  buttons and sticks. All fail on any engine error. The tests can run in parts at the
  same time: `-- --part=1/3`, `2/3` and `3/3`.
- **After changing the rules**, mash every control at random:
  `timeout 100 godot --headless --path . --script tools/check_random.gd -- --seed=1`. It looks for
  engine errors and for things that can't be, such as a cat inside a wall.
- **The simulation (`simulation/`) never touches nodes or the screen.** Whoever steers a fighter, a
  player or the game, does it through an `Intent`, which is what online play will send. Views live
  in `game/` and only read.
- **After changing weapons, recipes or how fighters think**, play whole fights without a screen:
  `godot --headless --path . --script tools/simulate_matches.gd -- --matches=60 --left=hard
  --right=normal`. Harder has to beat easier, from both sides, and nobody may get stuck. Under a
  hundred fights, a gap smaller than about 60 to 40 can be luck. Run several at once with different
  `--seed`s.
- **After changing Endless or Gauntlet**, play them with no player: `tools/simulate_endless.gd --
  --runs=6 --maps=1` and `tools/simulate_gauntlet.gd -- --runs=8`, which says how often each
  fight is won and tries other schedules with `--rounds`. An Endless run that lasts its whole
  20 minutes has a rat stuck somewhere and a wave that can't end.
- **Measure the horde crowded around the pad**, which is its worst: `tools/simulate_endless.gd --
  --horde=200` for the simulation, and `tools/measure_performance.gd -- --horde=200
  --picture=<path>.png` for the drawing, which opens a window. Keep that window
  in front: macOS pauses hidden ones, which shows up as huge times. Look at the picture: a camera pointed
  elsewhere measures an empty floor.
- **Models are built by code**: `blender --background --python tools/build_models.py`. Never edit a
  `.glb` by hand. A model's colors are on its corners, with
  what it's made of in their alpha, and everything is drawn with
  `game/paint.gdshader`. Look them over with `tools/model_sheet.gd` and walking with
  `tools/walk_sheet.gd`, and the bosses with `tools/boss_sheet.gd`.
- **After changing how fights start or end**, run `tools/check_session.gd -- --seed=1`, which plays
  two dozen in a row and looks for anything that piles up.
- **Look at both renderers** after touching light, shaders or materials: add
  `--rendering-method gl_compatibility`. They treat corner colors differently, which once made every
  rat black.
- **Effects of a hit are only drawn.** They read the `hurt`, `boxed` and `fire` events and never touch
  the simulation, so making one livelier can't stagger anyone.
- **The rooms are built in `game/scenery.gd`.** Only the pieces are solid, so whatever else is added
  either lies flat or is a wall, and nothing may look like a pickup. Props are built at the sizes
  arenas use: 2 by 2, 5 by 2, 5 by 1 and 1 by 1. A new one goes in `PLACES`, and its colors in `SKINS`
  both there and in `tools/build_models.py`.
- **The game has its own pastel palette, not Itrium's brand colors.** The interface's is in
  `game/palette.gd`; `pastel()` in `tools/build_models.py` softens every prop, so write a prop's real color
  and let it.
- **Keep the two sides' colors for the sides.** Strawberry is ours and blue is theirs; scenery uses
  neither, nor the strong orange of the boxes we collect.
- **Every sound is synthesized**, in `game/sound_kit.gd`, and so is the placeholder music, in
  `game/music_kit.gd`; hear it with `tools/music_demo.gd -- <path>.wav`. Runs with a flag are silent unless `--sound`
  is given.
- **Difficulty never cheats**: no extra health, damage or boxes, only better thinking.
- **To see the game without playing it**: `godot --path . -- --play --seed=5 --after=9
  --screenshot=<path>.png`. The other flags are at the top of `game/main.gd`. It opens a window,
  which takes keyboard focus.
- **Runs with a flag never read or write the player's settings or records.** Keep it that way.
- **File names are lowercase snake_case.** macOS ignores case and Linux doesn't.
