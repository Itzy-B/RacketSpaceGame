#lang racket

;; ================================================================
;; constants.rkt — Game-wide numerical constants
;;
;; All "magic numbers" live here so the rest of the code refers to
;; them by name and they can be tuned in one place.  No logic lives
;; in this file — only plain definitions.
;; ================================================================

(provide (all-defined-out))

;; ---- Window / Scene -----------------------------------------
(define WIDTH  800)  ; scene width  (pixels)
(define HEIGHT 600)  ; scene height (pixels)

;; ---- Physics ------------------------------------------------
;; The gravitational acceleration formula used throughout the game is:
;;
;;   a = planet-mass / distance²
;;
;; "planet-mass" therefore encodes G·M directly (the gravitational
;; parameter μ), rather than requiring a separate G constant.

(define SHIP-RADIUS    9)     ; collision radius of the spaceship (pixels)
(define THRUST-POWER   0.18)  ; velocity added per tick when thrusting
(define ROTATION-SPEED 3.5)   ; degrees of heading change per tick
(define MAX-SPEED      8.0)   ; terminal velocity cap (pixels / tick)

;; ---- Fuel ---------------------------------------------------
(define MAX-FUEL  250)  ; maximum fuel capacity
(define FUEL-BURN   1)  ; fuel consumed per tick of thrust

;; ---- Particles ----------------------------------------------
(define PARTICLE-LIFE            30)  ; ticks an exhaust particle lives
(define PARTICLES-PER-TICK        3)  ; exhaust particles emitted per tick
(define PARTICLE-EXIT-SPEED     2.0)  ; base speed of an exhaust particle
(define PARTICLE-SPREAD         0.5)  ; lateral randomness in exit direction
(define SHIP-NOZZLE-OFFSET     12.0)  ; px behind ship centre where exhaust spawns
(define EXPLOSION-PARTICLE-COUNT 28)  ; debris particles on a crash
(define EXPLOSION-LIFETIME-MULT   2)  ; explosion particles live this many times longer

;; ---- Goal ---------------------------------------------------
(define GOAL-RADIUS      22)    ; how close the ship must get to win
(define PULSE-SPEED    0.07)    ; radians per tick for the pulsing animation
(define PULSE-AMPLITUDE  6.0)   ; pixels added/removed by the pulse sine wave

;; ---- Fuel ---------------------------------------------------
(define FUEL-WARNING-THRESHOLD 0.25)  ; fuel fraction below which bar turns red

;; ---- Physics Stability --------------------------------------
(define MIN-GRAVITY-DISTANCE 5.0)  ; minimum r (px) used in a = μ/r² to prevent
                                    ; numerical blow-up when the ship is very close

;; ---- Levels / Stars -----------------------------------------
(define NUM-LEVELS 5)    ; total number of levels in the game
(define NUM-STARS  120)  ; number of background stars per scene
