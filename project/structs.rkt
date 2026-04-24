#lang racket

;; ================================================================
;; structs.rkt — Immutable data structures for the game
;;
;; Every piece of game state is represented as an immutable struct.
;; Updating a value is done with struct-copy, which returns a fresh
;; struct with the changed fields — the original is never mutated.
;;
;; This purely-functional approach means:
;;   • The update function is a plain function World → World.
;;   • There are no hidden side-effects to reason about.
;;   • Any World snapshot can be saved, replayed, or inspected.
;; ================================================================

(provide (all-defined-out))

;; ---------------------------------------------------------------
;; Vec2 — a 2-dimensional vector used for positions and velocities
;; ---------------------------------------------------------------
(struct vec2 (x y) #:transparent)

;; ---------------------------------------------------------------
;; Star — a static background decoration point
;;   pos        : vec2 — pixel position on screen
;;   brightness : real — 0.0 to 1.0 (controls size and colour)
;; ---------------------------------------------------------------
(struct star (pos brightness) #:transparent)

;; ---------------------------------------------------------------
;; Particle — a short-lived exhaust effect
;;   pos          : vec2    — current pixel position
;;   vel          : vec2    — current velocity (pixels/tick)
;;   lifetime     : integer — ticks remaining before removal
;;   max-lifetime : integer — original lifetime (for colour lerp)
;; ---------------------------------------------------------------
(struct particle (pos vel lifetime max-lifetime) #:transparent)

;; ---------------------------------------------------------------
;; Planet — a gravitational body and collision obstacle
;;   pos    : vec2    — centre position (pixels)
;;   mass   : real    — gravitational parameter μ = G·M;
;;                      used directly in a = μ / r²
;;   radius : integer — visual and collision radius (pixels)
;;   color  : string  — colour name passed to 2htdp/image
;; ---------------------------------------------------------------
(struct planet (pos mass radius color) #:transparent)

;; ---------------------------------------------------------------
;; Goal — the target the player must reach to complete a level
;;   pos    : vec2    — centre position (pixels)
;;   radius : integer — distance at which the player wins
;; ---------------------------------------------------------------
(struct goal (pos radius) #:transparent)

;; ---------------------------------------------------------------
;; Ship — the player-controlled spacecraft
;;   pos    : vec2    — centre position (pixels)
;;   vel    : vec2    — velocity (pixels / tick)
;;   angle  : real    — heading in degrees (0 = up, clockwise)
;;   fuel   : integer — remaining fuel
;;   alive? : boolean — #f once the ship has crashed
;; ---------------------------------------------------------------
(struct ship (pos vel angle fuel alive?) #:transparent)

;; ---------------------------------------------------------------
;; World — the complete, self-contained game state at one instant
;;
;; big-bang stores exactly one World value.  Each tick, on-tick
;; returns a new World; no field is ever mutated in place.
;;
;;   ship      : Ship              — player's spacecraft
;;   planets   : (listof Planet)   — gravitational bodies
;;   goal      : Goal              — target destination
;;   particles : (listof Particle) — active exhaust particles
;;   keys      : (setof string)    — currently held keyboard keys
;;   stars     : (listof Star)     — static background stars
;;   level     : integer           — current level number (1-based)
;;   status    : symbol            — 'playing | 'won | 'dead
;;   tick      : integer           — frame counter (used for animation)
;; ---------------------------------------------------------------
(struct world (ship planets goal particles keys stars level status tick)
  #:transparent)
