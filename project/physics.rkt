#lang racket

;; ================================================================
;; physics.rkt — Vector math, gravity, thrust, and collision
;;
;; All functions are pure: given the same inputs they return the
;; same outputs with no side-effects.  The physics model is:
;;
;;   Newtonian gravity   a = μ / r²   (directed toward planet)
;;   Euler integration   v' = v + a,  p' = p + v'
;;
;; The coordinate system has (0, 0) at the top-left corner with
;; x increasing rightward and y increasing downward (standard
;; screen coordinates used by 2htdp/image and 2htdp/universe).
;; ================================================================

(require "structs.rkt")
(require "constants.rkt")

(provide (all-defined-out))

;; ================================================================
;; Section 1 — 2D Vector Math
;; ================================================================

;; Add two Vec2 values component-wise.
(define (vec2-add v1 v2)
  (vec2 (+ (vec2-x v1) (vec2-x v2))
        (+ (vec2-y v1) (vec2-y v2))))

;; Subtract v2 from v1 component-wise.
(define (vec2-sub v1 v2)
  (vec2 (- (vec2-x v1) (vec2-x v2))
        (- (vec2-y v1) (vec2-y v2))))

;; Scale every component of v by scalar s.
(define (vec2-scale v s)
  (vec2 (* (vec2-x v) s)
        (* (vec2-y v) s)))

;; Euclidean magnitude (length) of a Vec2.
(define (vec2-length v)
  (sqrt (+ (sqr (vec2-x v))
           (sqr (vec2-y v)))))

;; Euclidean distance between two positions.
(define (vec2-dist p1 p2)
  (vec2-length (vec2-sub p2 p1)))

;; Return a unit-length Vec2 in the same direction as v.
;; Returns the zero vector when v is essentially zero (avoids ÷0).
;; The threshold 1e-9 is chosen to be safely below any physically
;; meaningful distance in the simulation (minimum clamped distance
;; is MIN-GRAVITY-DISTANCE = 5 px), while still handling exact zeros.
(define (vec2-normalize v)
  (let ([len (vec2-length v)])
    (if (< len 1e-9)
        (vec2 0.0 0.0)
        (vec2-scale v (/ 1.0 len)))))

;; Clamp the magnitude of v to at most max-len.
;; Direction is preserved; the zero vector is returned as-is.
(define (vec2-clamp-length v max-len)
  (if (> (vec2-length v) max-len)
      (vec2-scale (vec2-normalize v) max-len)
      v))

;; ================================================================
;; Section 2 — Angle Utilities
;; ================================================================

;; Convert degrees to radians.
(define (deg->rad deg)
  (* deg (/ pi 180.0)))

;; Return the unit direction vector for a heading angle in degrees.
;;
;; Convention (matches 2htdp/image's screen coordinate system):
;;   0°   → pointing up    (negative y)
;;   90°  → pointing right (positive x)
;;   180° → pointing down  (positive y)
;;   270° → pointing left  (negative x)
;;
;; Formula: direction = (sin θ, −cos θ) for clockwise angles.
(define (angle->direction deg)
  (let ([rad (deg->rad deg)])
    (vec2 (sin rad)         ; x: sin grows rightward for CW angles
          (- (cos rad)))))  ; y: negated because screen-y is downward

;; ================================================================
;; Section 3 — Gravity
;; ================================================================

;; Gravitational acceleration the ship receives from one planet.
;;
;; Physics:  a = μ / r²   where μ = planet-mass (encodes G·M)
;;           directed toward the planet's centre.
;;
;; Distance is clamped to MIN-GRAVITY-DISTANCE to prevent the
;; simulation from blowing up when the ship is very close.
(define (gravity-from-one-planet ship-pos p)
  (let* ([toward  (vec2-sub (planet-pos p) ship-pos)]
         [dist    (max (vec2-length toward) MIN-GRAVITY-DISTANCE)]
         [accel   (/ (planet-mass p) (* dist dist))]
         [dir     (vec2-normalize toward)])
    (vec2-scale dir accel)))

;; Total gravitational acceleration from every planet.
;; Uses foldl to accumulate contributions as a purely functional sum.
(define (total-gravity ship-pos planets)
  (foldl (λ (p acc) (vec2-add acc (gravity-from-one-planet ship-pos p)))
         (vec2 0.0 0.0)
         planets))

;; ================================================================
;; Section 4 — Thrust
;; ================================================================

;; Thrust acceleration for one tick (zero when idle or out of fuel).
(define (thrust-accel s thrusting?)
  (if (and thrusting? (> (ship-fuel s) 0))
      (vec2-scale (angle->direction (ship-angle s)) THRUST-POWER)
      (vec2 0.0 0.0)))

;; ================================================================
;; Section 5 — Ship Update (one physics tick)
;; ================================================================

;; Advance the ship by one tick, applying gravity + optional thrust,
;; rotating according to left/right inputs, and consuming fuel.
;;
;; Steps:
;;   1. Compute net acceleration = gravity + thrust.
;;   2. Add acceleration to velocity; clamp to MAX-SPEED.
;;   3. Add velocity to position (Euler integration).
;;   4. Apply rotation.
;;   5. Decrement fuel if thrusting.
(define (update-ship s planets thrusting? rotate-left? rotate-right?)
  (let* ([grav     (total-gravity (ship-pos s) planets)]
         [thr      (thrust-accel s thrusting?)]
         [accel    (vec2-add grav thr)]
         [new-vel  (vec2-clamp-length (vec2-add (ship-vel s) accel) MAX-SPEED)]
         [new-pos  (vec2-add (ship-pos s) new-vel)]
         ;; Rotation: right arrow adds degrees, left arrow subtracts.
         [d-angle  (- (if rotate-right? ROTATION-SPEED 0.0)
                      (if rotate-left?  ROTATION-SPEED 0.0))]
         [new-ang  (+ (ship-angle s) d-angle)]
         ;; Fuel is spent only when the thruster actually fires.
         [fuel-out (if (and thrusting? (> (ship-fuel s) 0)) FUEL-BURN 0)]
         [new-fuel (max 0 (- (ship-fuel s) fuel-out))])
    (struct-copy ship s
                 [pos   new-pos]
                 [vel   new-vel]
                 [angle new-ang]
                 [fuel  new-fuel])))

;; ================================================================
;; Section 6 — Collision Detection
;; ================================================================

;; #t if two circles (each defined by a centre and radius) overlap.
(define (circles-overlap? c1 r1 c2 r2)
  (< (vec2-dist c1 c2) (+ r1 r2)))

;; #t if the ship has collided with any planet (crash condition).
(define (ship-hit-planet? s planets)
  (ormap (λ (p)
           (circles-overlap? (ship-pos s) SHIP-RADIUS
                             (planet-pos p) (planet-radius p)))
         planets))

;; #t if the ship has drifted off the visible screen area.
(define (ship-out-of-bounds? s)
  (let ([x (vec2-x (ship-pos s))]
        [y (vec2-y (ship-pos s))])
    (or (< x (- SHIP-RADIUS))
        (> x (+ WIDTH  SHIP-RADIUS))
        (< y (- SHIP-RADIUS))
        (> y (+ HEIGHT SHIP-RADIUS)))))

;; #t if the ship has reached the goal zone (win condition).
(define (ship-reached-goal? s g)
  (< (vec2-dist (ship-pos s) (goal-pos g))
     (+ SHIP-RADIUS (goal-radius g))))
