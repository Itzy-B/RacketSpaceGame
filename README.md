# Gravity Navigator

A space-navigation game written in [Racket](https://racket-lang.org/) using
`2htdp/universe` and `2htdp/image`.  Guide your spacecraft through
gravitational fields to reach the goal beacon on each of five levels.

---

## Visual Style

* **Deep-space background** - black canvas with transparent nebula colour
  blobs and 120 scattered stars.
* **Glowing planets** - each planet has a soft atmospheric halo
  (layered transparent circles) around its solid coloured body.
* **Pulsing goal beacon** - three concentric green rings that breathe in and
  out every second.
* **Exhaust trail** - yellow-to-red fading particles emitted from the nozzle
  each tick you thrust.
* **Explosion burst** - 28 particles burst outward on a crash.
* **HUD** - fuel bar (turns red below 25 %), speed readout, and level counter.

---

## Controls

| Key | Action |
|-----|--------|
| `UP` or `SPACE` | Fire thruster |
| `LEFT` / `RIGHT` | Rotate ship |
| `R` | Restart current level |
| `ENTER` | Next level (after winning) |

---

## How to Play

Reach the **green pulsing ring** without crashing into a planet or flying
off the edge of the screen.  You start each level with a full fuel tank
(250 units).  Fuel is consumed only when thrusting - gravity is free.

---

## Levels

| # | Name | Description |
|---|------|-------------|
| 1 | Tutorial | One medium planet - learn the controls |
| 2 | Binary System | Two equal planets flank a central corridor |
| 3 | Titan | One massive planet - use the gravitational slingshot |
| 4 | Gauntlet | Five scattered asteroids to weave through |
| 5 | Finale | Three large planets in a triangle formation |

---

## Running the Game

```bash
racket src/main.rkt
```

Requires **Racket 8.x** with the `2htdp` teaching packages (included in
the standard distribution).

---

## Project Structure

```
src/
├── main.rkt        Entry point - big-bang game loop
├── constants.rkt   All numeric constants (screen size, physics, etc.)
├── structs.rkt     Immutable data structures (World, Ship, Planet, …)
├── physics.rkt     Vector math, Newtonian gravity, thrust, collision
├── particles.rkt   Exhaust particle system (emit, age, expire)
├── levels.rkt      Five level definitions + world factory
├── render.rkt      Full rendering pipeline (background → HUD → overlays)
└── input.rkt       Keyboard event handlers (held-key model)
```

---

## Functional Programming Design

The game is built on **purely-functional state**:

* **Immutable structs** - every piece of state is a `struct` value.
  Updates use `struct-copy` to produce a new value; nothing is ever
  mutated in place.

* **`World → World` update** - `on-tick` is a plain pure function.
  The same world produces the same next-world every time.

* **Higher-order list operations** - gravity accumulation uses `foldl`,
  particle management uses `map` + `filter`, level setup uses `for/list`.

* **Physics as pure math** - all gravity, thrust, and collision functions
  are referentially transparent: given the same inputs, they return the
  same result with no side-effects.

* **Data/code separation** - level layouts are plain data values
  (no logic), consumed by a single `make-world-for-level` factory
  function that wires them into a ready-to-run `World`.
