#lang racket

;; ================================================================
;; levels.rkt — Level definitions and world factory
;;
;; Each level is stored as plain data: a list of three elements —
;; starting Ship, list of Planets, and Goal — with no executable
;; logic embedded in the data itself (data/code separation).
;;
;; Level overview
;; --------------
;;   1 — Tutorial    : single planet, gentle approach
;;   2 — Binary      : two equal planets, thread the gap
;;   3 — Titan       : one massive planet, use gravity assist
;;   4 — Gauntlet    : five asteroids in a scattered field
;;   5 — Finale      : three large planets in a triangle formation
;;
;; Public API: (make-world-for-level n)
;;   Returns a fresh World struct ready for big-bang.
;; ================================================================

(require "structs.rkt")
(require "constants.rkt")

(provide make-world-for-level)

;; ================================================================
;; Helper constructors
;; ================================================================

;; Construct a Planet from raw numbers (less verbose than the struct).
(define (mk-planet px py mass radius color)
  (planet (vec2 px py) mass radius color))

;; Construct a Goal at the given pixel position.
(define (mk-goal gx gy)
  (goal (vec2 gx gy) GOAL-RADIUS))

;; Construct the starting Ship with a position, initial velocity, and
;; heading angle (degrees, 0 = up, clockwise).  Fuel starts full.
(define (mk-ship sx sy vx vy angle-deg)
  (ship (vec2 sx sy) (vec2 vx vy) angle-deg MAX-FUEL #t))

;; ================================================================
;; Star field generation
;; ================================================================

;; Generate n stars at random positions across the scene.
;; Each call produces a different layout because Racket's random
;; state advances, giving each level a unique starfield.
(define (generate-stars n)
  (for/list ([_ (in-range n)])
    (star (vec2 (random WIDTH) (random HEIGHT))
          ;; brightness in [0.3, 1.0] — avoids invisible dim stars
          (+ 0.3 (* 0.7 (random))))))

;; ================================================================
;; Level data  (list starting-ship  planets  goal)
;; ================================================================

;; --- Level 1: Tutorial ---
;; One medium planet sits at the centre of the screen.
;; The ship drifts rightward from the left edge and must reach the
;; right side.  Gravity is gentle enough to learn the controls.
(define LEVEL-1
  (list (mk-ship 90 300 2.5 0 90)                      ; heading: right
        (list (mk-planet 400 300 2200 55 "tomato"))
        (mk-goal 710 300)))

;; --- Level 2: Binary System ---
;; Two equal-mass planets flank a central corridor.
;; Their combined gravity pulls the ship sideways; the player must
;; thrust to keep it centred as it falls through the gap.
(define LEVEL-2
  (list (mk-ship 400 60 0 2.5 180)                     ; heading: down
        (list (mk-planet 255 300 2500 52 "steelblue")
              (mk-planet 545 300 2500 52 "orchid"))
        (mk-goal 400 540)))

;; --- Level 3: Titan ---
;; A single enormous planet dominates the field.
;; The ship enters from the upper-left heading right; the goal is at
;; the lower-left.  The player must exploit the gravitational
;; slingshot effect to swing around without crashing.
(define LEVEL-3
  (list (mk-ship 65 85 3.5 0 90)                       ; heading: right
        (list (mk-planet 420 290 9000 85 "darkorange"))
        (mk-goal 80 520)))

;; --- Level 4: Gauntlet ---
;; Five asteroids are scattered from left to right.
;; Each exerts moderate gravity; the player must weave a path
;; through from the left edge to the right.
(define LEVEL-4
  (list (mk-ship 75 300 3.5 0 90)                      ; heading: right
        (list (mk-planet 230 158 1600 38 "peru")
              (mk-planet 345 422 1600 38 "peru")
              (mk-planet 460 158 1600 38 "peru")
              (mk-planet 575 422 1600 38 "peru")
              (mk-planet 312 292 1200 30 "sienna"))
        (mk-goal 720 300)))

;; --- Level 5: Finale ---
;; Three large planets form a triangle.
;; The ship descends from the top; the goal is at the bottom centre.
;; Gravity from all three planets creates a complex, shifting field
;; that the player must read carefully to navigate through.
(define LEVEL-5
  (list (mk-ship 400 45 0 2.0 180)                     ; heading: down
        (list (mk-planet 278 215 4500 68 "mediumpurple")
              (mk-planet 522 215 4500 68 "mediumpurple")
              (mk-planet 400 420 4500 68 "gold"))
        (mk-goal 400 565)))

;; ================================================================
;; Level registry
;; ================================================================

;; All levels in order; list-ref uses (n − 1) for 1-based access.
(define ALL-LEVELS
  (list LEVEL-1 LEVEL-2 LEVEL-3 LEVEL-4 LEVEL-5))

;; ================================================================
;; Public API
;; ================================================================

;; Build a complete, ready-to-run World for the given level number.
;; Resets ship position, clears particles and held keys, and
;; generates a fresh starfield.
(define (make-world-for-level n)
  (let* ([data        (list-ref ALL-LEVELS (- n 1))]
         [start-ship  (first  data)]
         [planets     (second data)]
         [level-goal  (third  data)]
         [stars       (generate-stars NUM-STARS)])
    (world start-ship
           planets
           level-goal
           '()       ; no particles yet
           (set)     ; no keys held
           stars
           n
           'playing
           0)))
