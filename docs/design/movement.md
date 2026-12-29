# Player movement spec

The hero's movement rules, written engine-independently: inputs,
responses, and numbers - no node names. Tune via the exported dash
params; the rest are constants in `scripts/player.gd`.

## Run

- Left/right at a fixed 70 px/s. No acceleration curve - input to
  full speed instantly, release to dead stop.
- One `facing` value flips the sprite and mirrors all combat rects.

## Jump

- Buffered press: jump queued up to 120 ms early still fires on
  touchdown (pre-landing forgiveness).
- Launch velocity 520 px/s up, gravity 1100 px/s^2 - apex ~123 px,
  ~0.95 s total airtime.
- Variable height: releasing jump while rising halves the upward
  speed. Tap = short hop, hold = full jump. Once falling, release
  does nothing.
- No coyote time - stepping off a ledge forfeits the jump. Deliberate
  gap for now, may revisit.

## Backdash / slide

- The dash is a BACKDASH: it moves opposite to facing while the
  sprite keeps facing forward - a retreat that watches the enemy.
- Variable length like the jump: held runs the full 180 ms (~31 px at
  170 px/s); releasing early clamps to a 60 ms minimum (~23 px).
- The dash is also a slide: the body shrinks to the authored crouch
  hurt rect (24 px tall vs 55 standing) and gravity is suspended -
  flat velocity for the duration.
- Low ceilings: when the dash timer ends with no standing headroom,
  the slide auto-continues in the slide direction until the tall body
  fits - the game never stands you into a ceiling.
- Air limit: more than 0.5 s off the floor breaks the crouch - stand
  and fall. Sliding off a ledge glides flat for up to that limit.
- Jump presses during a slide are eaten - no pop-jump on stand.

## Attack

- A swing roots the hero: horizontal velocity is zeroed for ~0.3 s.
  Gravity still applies, so a mid-air attack keeps falling.
- TURN-AROUND HIT (design feature): facing may still change during
  the swing - the hit rect mirrors to the new facing immediately, so
  attacking then turning strikes the enemy behind you. Emergent
  behavior, deliberately kept.
- One hit per enemy per swing; only frames carrying a `hit` rect are
  active. See `design/combat.md` and `data/characters-json.md`.

## Body-vs-world shape

- The collision body is a rect anchored at the feet that tracks the
  stance: standing uses the idle hurt rect, sliding the crouch hurt
  rect - sizes come from authored data, not hardcoded numbers.
- Growth only ever happens toward the head, so standing up can only
  collide overhead - which is why the slide's headroom check exists.

## Feel anchors

- 70 px/s run, 170 px/s backdash, 520 px/s jump, 1100 px/s^2 gravity.
- 120 ms jump buffer, 60 ms minimum dash, 500 ms airborne-crouch limit.
