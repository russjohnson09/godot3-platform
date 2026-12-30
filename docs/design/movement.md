# Player movement

How the hero moves, written engine-independently: inputs and
responses, not node names. Early design capture - the *shape* of each
mechanic is what matters here. The numbers are today's tuning and
will move as the game gets played; nothing below is a contract.

## Run

- Left/right at ~100 px/s right now (exported `run_speed` - the only cap on ground speed; nothing else clamps movement). No acceleration curve - input
  to full speed instantly, release to dead stop.
- One `facing` value flips the sprite and mirrors all combat rects.

## Sprint

- Double-tap a direction to sprint at 2x run speed; it latches on
  the second press (~300 ms window today).
- Sprint holds as long as that direction is held - releasing or
  reversing drops back to run. It keeps through jumps; only the
  direction release ends it.
- It's a flat multiplier on the same instant-speed model - no
  acceleration curve, same dead-stop release.

## Jump

- Buffered press: jump queued a moment before touchdown still fires
  on landing (pre-landing forgiveness, ~120 ms today).
- Current numbers: ~520 px/s launch, ~1100 px/s^2 gravity - a jump
  of roughly 120 px and just under a second of airtime.
- Variable height: releasing jump while rising halves the upward
  speed. Tap = short hop, hold = full jump. Once falling, release
  does nothing.
- Coyote time: jump pressed just after stepping off a ledge still
  fires (~100 ms today) - the two forgivenesses stack, so pressing
  a little early or a little late both work.
- Platform momentum: leaving a moving platform (jump or walk-off)
  keeps its velocity through the air - you follow the platform
  instead of jumping "off" it. Run input still steers on top.

## Backdash / slide

- The dash is a BACKDASH: it moves opposite to facing while the
  sprite keeps facing forward - a retreat that watches the enemy.
- Variable length like the jump: held runs the full dash (~180 ms,
  ~30 px at current speed); releasing early clamps to a short
  minimum so a tap is a quick hop-slide.
- The dash is also a slide: the body shrinks to the authored crouch
  hurt rect (24 px tall vs 55 standing) and gravity is suspended -
  flat velocity for the duration.
- Low ceilings: when the dash timer ends with no standing headroom,
  the slide auto-continues in the slide direction until the tall body
  fits - the game never stands you into a ceiling.
- Air limit: being off the floor for more than a beat (~half a
  second) breaks the crouch - stand and fall. Sliding off a ledge
  glides flat for up to that limit. The headroom check guards every
  stand-up, timeout included - no standing into a ceiling, ever.
- Jump presses during a slide are eaten - no pop-jump on stand.

## Attack

- A swing roots the hero: horizontal movement stops while it plays
  out (~0.3 s). Gravity still applies, so a mid-air attack keeps
  falling.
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

## Current numbers

All tunable - these are where the feel landed, not targets.

- Run 100 px/s, backdash 170 px/s, jump 520 px/s, gravity 1100 px/s^2.
- Jump buffer 120 ms, coyote window 100 ms, minimum dash 60 ms,
  airborne-crouch 500 ms.
