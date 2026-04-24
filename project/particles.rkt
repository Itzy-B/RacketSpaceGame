#lang racket

;; ================================================================
;; particles.rkt — Thruster exhaust particle system
;;
;; Particles are emitted behind the ship every tick it thrusts.
;; They drift outward, fade in colour, and are removed once their
;; lifetime reaches zero.
;;
;; The entire particle list is treated as a functional value: each
;; tick produces a brand-new list rather than mutating the old one.
;; ================================================================

(require "structs.rkt")
(require "constants.rkt")
(require "physics.rkt")   ; for vec2-add, vec2-scale, angle->direction

(provide update-particles
         make-explosion-particle)

;; ================================================================
;; Particle Creation
;; ================================================================

;; Create one exhaust particle at the ship's nozzle.
;;
;; The nozzle is located SHIP-NOZZLE-OFFSET px behind the ship
;; (opposite to the heading direction).  The exit velocity is mostly
;; backward, with a fraction of the ship's own velocity inherited so
;; the trail looks natural, plus a small random lateral spread.
(define (make-exhaust-particle s)
  (let* ([dir         (angle->direction (ship-angle s))]
         ;; Nozzle position: step behind the ship centre
         [nozzle      (vec2-add (ship-pos s) (vec2-scale dir (- SHIP-NOZZLE-OFFSET)))]
         ;; Base exit: opposite heading + partial ship velocity
         [base-vx     (+ (* (- (vec2-x dir)) PARTICLE-EXIT-SPEED)
                         (* (vec2-x (ship-vel s)) 0.3))]
         [base-vy     (+ (* (- (vec2-y dir)) PARTICLE-EXIT-SPEED)
                         (* (vec2-y (ship-vel s)) 0.3))]
         ;; Small random lateral spread for a realistic plume shape
         [spread-x    (* PARTICLE-SPREAD (- (random) 0.5))]
         [spread-y    (* PARTICLE-SPREAD (- (random) 0.5))])
    (particle nozzle
              (vec2 (+ base-vx spread-x)
                    (+ base-vy spread-y))
              PARTICLE-LIFE
              PARTICLE-LIFE)))

;; Create one explosion particle at the ship's crash position.
;; Particles fly outward in random directions with random speeds.
;; They live EXPLOSION-LIFETIME-MULT times longer than exhaust
;; particles for a dramatic, sustained burst.
(define (make-explosion-particle s)
  (let* ([angle  (* (random) 360.0)]
         [speed  (+ 1.0 (* (random) 4.0))]
         [dir    (angle->direction angle)]
         [vel    (vec2-scale dir speed)]
         [life   (* EXPLOSION-LIFETIME-MULT PARTICLE-LIFE)])
    (particle (ship-pos s) vel life life)))

;; ================================================================
;; Particle Step
;; ================================================================

;; Advance one particle by one tick: move by velocity, age by one.
(define (step-particle p)
  (struct-copy particle p
               [pos      (vec2-add (particle-pos p) (particle-vel p))]
               [lifetime (- (particle-lifetime p) 1)]))

;; #t while the particle should still be rendered.
(define (particle-alive? p)
  (> (particle-lifetime p) 0))

;; ================================================================
;; Particle List Update (called once per tick)
;; ================================================================

;; Produce the next particle list from the current one:
;;   1. Step every existing particle forward.
;;   2. Filter out particles whose lifetime has expired.
;;   3. If the thruster is firing (and fuel remains), emit fresh ones.
(define (update-particles particles s thrusting?)
  (let* ([stepped  (map step-particle particles)]
         [alive    (filter particle-alive? stepped)]
         [new-ones (if (and thrusting? (> (ship-fuel s) 0))
                       (for/list ([_ (in-range PARTICLES-PER-TICK)])
                         (make-exhaust-particle s))
                       '())])
    (append alive new-ones)))
