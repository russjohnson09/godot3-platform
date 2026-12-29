# Arcade mechanics reference

Distilled from *The Pac-Man Dossier* (Jamey Pittman —
pacman.holenet.info) and a second reconstruction carrying raw dumps
of the arcade's own rule tables — see Sources at the end for which
table came from where. Numbers here are the authority for
`rust/pacman-sim`.

## Timebase & positions

- Board runs at **~60.61 fps**, not 60.
- 100% speed = **75.7576 px/s = 1.25 px/frame = 320/256 px** — actor
  speeds are integer multiples of 1/256 px per frame: the arcade uses
  **8.8 fixed-point** accumulators, emitting whole-pixel moves.
  (320×80%=256 → L1 pac = exactly 1 px/frame.)
- An actor's **tile** = the tile containing its *center point*; the
  sprite overlapping neighbors is irrelevant. A center on a tile's top
  edge still counts as inside that tile.
- Distances for targeting are measured **in tiles** (Euclidean).

## Pac-Man movement & cornering

- Wish direction is queued; reversal is instant.
- At a turn, pac can commit early: a **pre-turn** starts up to
  **3 px before** the tile center when approaching from the left/top
  (moving right/down), **4 px** when approaching from right/bottom.
  **Post-turns** are allowed the same distance *past* the center
  (4px/3px respectively).
- During a pre/post-turn pac moves **diagonally**: 1 px in the new
  direction for every 1 px in the old, until he crosses the new lane's
  centerline — then he moves purely in the new direction. This is why
  cornering is ~2× faster through the cut — speedrunners depend on it.
- Eating a dot **stops pac for 1 frame**; an energizer stops him for
  **3 frames**. (This is what produces the "~71% dots speed" column —
  it's derived, not a separate speed.)
- Pac is **immune** to the tunnel slowdown zones.

## Ghost movement & decisions

- **One-tile lookahead**: when a ghost's center *enters* a new tile, it
  immediately examines the *next* tile along its direction and commits
  to an exit. At the decision tile it discards: wall exits, its reverse
  direction. Among remaining exits it picks the one whose *test tile*
  (one tile beyond in that direction) is closest to the target.
- **Tie-break order: up > left > down > right** (up most preferred).
- **No voluntary reversal** — the only reversals are system-forced on
  mode change: chase→scatter, chase→fright, scatter→chase,
  scatter→fright. NOT on fright end.
- **Reversals are queued, not instant**: the ghost obeys the reversal
  signal when it next *enters a new tile* — ghosts don't flip
  simultaneously.
- **Frightened movement**: routine 0x2A23 — counter `n` (RAM 0x4DC9)
  advances `n = (n*5+1) & 0x1FFF` and returns `ROM[n] & 3` as the
  first-try direction (table at 0x32FF: up/right/down/left); if it's
  a wall or the reverse direction, the code rotates **clockwise** until
  a legal exit is found. One call per frightened ghost per tile entry;
  `n` is cleared (0x4D00–0x4DFF wipe) on each death and level change,
  so fright paths are deterministic for pattern play — our sim
  replays the extracted stream verbatim (`fright_seq`).
- **Red zones** (no-up tiles at (12,14), (15,14), (12,26), (15,26)):
  upward exits discarded in chase AND scatter — but **ignored entirely
  while frightened**.
- **Tunnel zones** (row 14, cols 0–5 and 23–27): ghost speed cut ~half
  while inside; eyes unaffected; pac immune. (Cols 6–22 measured full
  speed on hardware — the zones are only the outer margins.)
- **Collision**: pac dies/eats a ghost iff pac's center tile == ghost's
  center tile. No proximity check — this is what produces the famous
  **pass-through bug** (simultaneous tile swap = no shared tile).

## Ghost house

- Blinky starts outside above the door; Pinky center, Inky left, Clyde
  right inside. Only the door on top is passable, and only via the
  scripted enter/exit sequence. Eyes return targeting the tile just
  above the door, then descend.
- **Personal dot counters**: each house ghost has a counter reset at
  level start; **only one is active at a time**, in preference order
  Pinky > Inky > Clyde. The active counter increments on each dot pac
  eats; reaching the ghost's limit releases it and activates the next
  waiting ghost's counter. Counters are deactivated but **not reset**
  on release.
  - Limits (Pinky/Inky/Clyde): L1 = 0/30/60, L2 = 0/0/50, L3+ = 0/0/0.
  - Note: Clyde's 60 counts from *his activation* (after Inky exits),
    not from level start — so ~90 dots total on L1.
- **Global dot counter** (after a lost life): personal counters are
  disabled (kept, not reset); the global counter restarts at 0 and
  releases: Pinky at **7**, Inky at **17**, Clyde at **32** — checked
  with *equality* against ghosts actually inside at that moment. The
  counter deactivates **only if Clyde is inside** when it hits 32;
  then personal counters resume (including Clyde's old value). If
  Clyde is already out, the counter keeps counting forever and ghosts
  that missed their windows can only leave via the idle timer — this
  is the "keep them trapped" exploit.
- **Idle timer**: resets whenever pac eats a dot. If it reaches its
  limit (**4 s**, dropping to **3 s** at L5+), the most-preferred ghost
  inside is force-released and the timer resets.
- **Exit direction**: ghosts veer **left** out of the house; if a mode
  change occurred while the ghost was inside, it veers **right**.
- Mode changes while a ghost is inside don't make it reverse (it's not
  on the map); the flag is what flips the exit direction.

## Frightened mode & ghost regeneration

- Fright is tracked **per ghost**, not globally: an energizer sets the
  flag on every *bodied* ghost (active, in the house, or leaving).
- The flag applies **after** the frame's kill check: a live ghost
  sharing the energizer tile on the eat frame still kills pac — the
  fright then shows during his death animation (verified on
  hardware). Our sim defers `enter_fright` via `pending_fright`.
- Eating a ghost leaves only its **eyes**, which speed home
  (2 px/frame), slide down into the pen, and the ghost **regenerates in
  its normal, lethal state** — it can re-emerge and kill pac even while
  the fright timer still runs. Eating the same ghost twice on a single
  energizer is therefore impossible.
- A ghost already disembodied (eyes) when a *second* energizer is eaten
  is unaffected by it — it still regenerates lethal. A regenerated
  ghost caught *bodied* by a later energizer is frightened normally and
  can be eaten again for the chain.
- The fright timer expiring clears the flag on everyone still alive.
- Each ghost eat freezes **all actors ~55 frames** while the score
  sprite displays (measured on hardware via MAME; restarts if another
  ghost is eaten during the pause). The mode/fright timers pause too,
  so every eat extends the wall-clock fright window: L1 fright is
  360 active frames ≈ 6s, but measured 415–418 wall frames with one
  eat.

## The safe spot ("hiding place")

An emergent exploit, not a coded rule — reproduced in our sim:

- **Location**: the upward alley at **col 15, rows 21–23** (right of
  pac's spawn; mirror at col 12 is *not* safe). Enter from below,
  climb to the dead-end cap at **(15,20)** and stay **facing Up**.
- **Why it works**: the no-up tile at **(15,23)** blocks pursuit into
  the alley; facing up shifts **Pinky's** target 4 up **and** 4 left
  (the overflow bug) inside the ghost-house wall so he orbits;
  **Inky's** pivot is displaced to the far side; **Clyde** retreats
  under 8 tiles; **Blinky's** greedy chase loop circles the bottom
  without entering.
- **Conditions**: ghosts must not "see" him enter (none following in).
- **Caveats**: breaks on level 2 (enter traveling left instead), and
  after the **4th scatter** ends (~84 s) permanent-chase Blinky can
  enter via the alley's top corridor from the right.
- **Our sim**: `safe_spot_below_house_survives` verifies 75 s of
  survival across multiple scatter/chase waves. Minor divergence: it
  held past the 4th-scatter window (9000 f) — Blinky's chase loop in
  our sim never routes down the row-20 corridor.
- Sources: [Pac-Man Dossier — Areas To
  Exploit](https://pacman.holenet.info/#CH2_Areas_To_Exploit),
  [StrategyWiki — Pac-Man/Tips](https://strategywiki.org/wiki/Pac-Man/Tips),
  [VGFacts](https://www.vgfacts.com/game/pacman/trivia-15419/),
  [ERIPEDIA pattern notes](https://erictb.wordpress.com/2013/04/15/classic-pacman-arcade-patterns/).

## Speed table (percentages of 75.7576 px/s)

| Level | Pac | Ghost | Tunnel | Elroy1 dots/spd | Elroy2 dots/spd | Fright pac | Fright ghost | Fright s | Flashes |
|---|---|---|---|---|---|---|---|---|---|
| 1   | 80  | 75 | 40 | 20/80  | 10/85  | 90  | 50 | 6 | 5 |
| 2   | 90  | 85 | 45 | 30/90  | 15/95  | 95  | 55 | 5 | 5 |
| 3   | 90  | 85 | 45 | 40/90  | 20/95  | 95  | 55 | 4 | 5 |
| 4   | 90  | 85 | 45 | 40/90  | 20/95  | 95  | 55 | 3 | 5 |
| 5   | 100 | 95 | 50 | 40/100 | 20/105 | 100 | 60 | 2 | 5 |
| 6   | 100 | 95 | 50 | 50/100 | 25/105 | 100 | 60 | 5 | 5 |
| 7   | 100 | 95 | 50 | 50/100 | 25/105 | 100 | 60 | 2 | 5 |
| 8   | 100 | 95 | 50 | 50/100 | 25/105 | 100 | 60 | 2 | 5 |
| 9   | 100 | 95 | 50 | 60/100 | 30/105 | 100 | 60 | 1 | 3 |
| 10  | 100 | 95 | 50 | 60/100 | 30/105 | 100 | 60 | 5 | 5 |
| 11  | 100 | 95 | 50 | 60/100 | 30/105 | 100 | 60 | 2 | 5 |
| 12  | 100 | 95 | 50 | 80/100 | 40/105 | 100 | 60 | 1 | 3 |
| 13  | 100 | 95 | 50 | 80/100 | 40/105 | 100 | 60 | 1 | 3 |
| 14  | 100 | 95 | 50 | 80/100 | 40/105 | 100 | 60 | 3 | 5 |
| 15  | 100 | 95 | 50 | 100/100| 50/105 | 100 | 60 | 1 | 3 |
| 16  | 100 | 95 | 50 | 100/100| 50/105 | 100 | 60 | 1 | 3 |
| 17  | 100 | 95 | 50 | 100/100| 50/105 | —   | —  | 0 | — |
| 18  | 100 | 95 | 50 | 100/100| 50/105 | 100 | 60 | 1 | 3 |
| 19  | 100 | 95 | 50 | 120/100| 60/105 | —   | —  | 0 | — |
| 20  | 100 | 95 | 50 | 120/100| 60/105 | —   | —  | 0 | — |
| 21+ | 90  | 95 | 50 | 120/100| 60/105 | —   | —  | 0 | — |

- Elroy speeds are **absolute**, not multipliers — and "Elroy dots" is
  dots **left**, not eaten.
- When Elroy is active, Blinky **chases even during scatter** (his
  scatter target is overridden by pac's tile).
- Flashes = number of white blinks near fright end (view-side detail).
- Hard-DIP note (Table A.2): soldering the pads removes levels
  1/3/6/19/20 from play — not implementing.

## Scatter/chase schedule (seconds)

| Level | S1 | C1 | S2 | C2 | S3 | C3 | S4 | C4 |
|---|---|---|---|---|---|---|---|---|
| 1   | 7 | 20 | 7 | 20 | 5 | 20   | 5   | ∞ |
| 2–4 | 7 | 20 | 7 | 20 | 5 | 1033 | 1/60 | ∞ |
| 5+  | 5 | 20 | 5 | 20 | 5 | 1037 | 1/60 | ∞ |

- The schedule **resets to wave 1 on every life lost and every level**.
- Fright time **pauses** the schedule timer (does not reset it).

## Scatter targets (dead space, unreachable on purpose)

Blinky (25,0) top-right, Pinky (2,0) top-left, Inky (27,35)
bottom-right, Clyde (0,35) bottom-left — rows above/below the maze.
Clyde's retreat target inside 8 tiles = his scatter corner.

## Fruit & scoring

- Fruit appears under the house at **70** and **170** dots eaten;
  lifetime is **variable between 9 and 10 s** (not pattern-stable).
- Point table: cherry 100, strawberry 300, orange 500 (L3–4), apple
  700 (5–6), melon 1000 (7–8), galboss 2000 (9–10), bell 3000 (11–12),
  key 5000 (13+). (Our FRUIT_KIND table used "peach" naming — same
  values/order.)
- Ghost chain per energizer: 200/400/800/1600.
- Extra life at 10,000 (DIP default). Bottom-of-screen fruit counter
  shows the last 6 completed levels + current = 7 symbols.

## Kill screen (level 256)

The level counter is a **u8 starting at 0**; reaching level 256
increments 255→wraps to 0. The fruit-counter draw routine reads level
0 (<7 branch) and loops 256 times, smearing garbage over the right
half of the screen. That half keeps *invisible* maze logic (navigable
but wrong); 114 dots left + 9 right + key; a level needs 244 dots so
it can never end — you play until out of lives. 9 right-side dots
reset per life lost (+90 pts per extra man).

## Verified maze

28×31 tiles, 224×248 px logical space. 240 dots + 4 energizers
(junction tiles carry dots). Start: pac (14,23) facing left, two empty
tiles ahead; Blinky above door (14,11); tunnel row 14 open at edges;
door row 11 cols 13–14 solid for tile travel (scripted crossing only).
Checked cell-for-cell against an independent reconstruction.

## Still unverified (needs a second source)

- READY! display duration and whether it re-shows after a lost life —
  measured on hardware: kill -> moving again is 126 frames total
  (positions re-dealt ~10f in, ~116f frozen). Level entry deals then
  holds ~118f before actors move. Sim: DYING 90 + READY 36 post-death,
  LEVEL_READY 120 at level start/clear.
- Exact eyes speed vs normal ghost speed — eyes measured at 2 px/frame
  on hardware (sim uses 2.0).
- Whether pac's dot-eat freeze applies to the diagonal cornering move.
- Attract-mode/demo behavior — out of scope.

## Sources

1. **The Pac-Man Dossier** — Jamey Pittman,
   <https://pacman.holenet.info/>. The canonical disassembly-derived
   writeup. Source for: timebase/fixed-point model, cornering
   mechanics, tile-occupancy collision, target tiles and the
   up-direction overflow bug, scatter/chase/fright schedule, house
   counter semantics (single-active, global counter, idle timer,
   exit-right flag), Elroy thresholds, fruit triggers, extra life.
2. **stephenlclarke/pacman** —
   <https://github.com/stephenlclarke/pacman>. Independent
   reconstruction whose `docs/` tree carries raw dumps of the
   arcade's own tables (`arcade-rules.txt`, `maze-logic.txt`,
   `pacman_metadata.json`). Source for: the `MOVE_GROUPS` 32-bit
   move-pattern table used verbatim in `sim.rs`, `difficulty_entries`
   (fright seconds/flashes, Elroy dot thresholds, personal dot
   limits, idle-release ticks, fruit TTL), the phase-change frame
   timeline, `ghost_deny_up` tile coordinates, portal pair, and spawn
   pixels. Maze layout diffed cell-for-cell against its node-graph
   encoding (`maze-logic.txt`).
3. **Pac-Man Dossier Table A.1** cross-check: per-level speeds,
   fright times, and Elroy data compared against the
   `difficulty_entries` dump — the two agreed on every field
   (L14 → 3 s fright verified against source 2's own unit test).

4. **Pac-Man Wiki — Power Pellet** —
   <https://pacman.fandom.com/wiki/Power_Pellet>. Corroborates
   per-ghost fright: ghosts already disembodied when a second
   Energizer lands are unaffected and "once they regain their body"
   return lethal — matching the Dossier's eyes-resurrect-in-the-pen
   account.

Caveats: source 2 derives from community reconstructions rather than
a byte-level ROM read, so "verified" means "two independent community
sources agree," not "checked against the ROM image." The frightened
turn-direction PRNG sequence and cornering window constants are the
only values not taken verbatim from either source.
