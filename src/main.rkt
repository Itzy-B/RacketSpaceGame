#lang racket

;; ================================================================
;; main.rkt — Entry point: initialise and launch the game loop
;;
;; 2htdp/universe's big-bang drives the entire game.  It is a
;; purely-functional game loop:
;;
;;   initial-world  — the starting World value  (Level 1)
;;   on-tick        — called 60 times/second; returns next World
;;   on-key         — called on key-press; returns updated World
;;   on-release     — called on key-release; returns updated World
;;   to-draw        — called after on-tick; returns a scene image
;;
;; There is no global mutable state; big-bang owns the single
;; World value and threads it through every handler.
;;
;; Running the game:
;;   racket src/main.rkt
;; ================================================================

(require 2htdp/universe)
(require "structs.rkt")
(require "constants.rkt")
(require "physics.rkt")
(require "particles.rkt")
(require "levels.rkt")
(require "render.rkt")
(require "input.rkt")

;; ================================================================
;; Game Update  (one tick = 1/60 second)
;; ================================================================

;; Query whether a key is currently held in the pressed set.
(define (key-held? w k)
  (set-member? (world-keys w) k))

;; Determine the new game status after the ship has moved.
;; Returns a symbol: 'playing, 'dead, or 'won.
(define (check-status new-ship planets g)
  (cond
    [(ship-hit-planet?   new-ship planets) 'dead]
    [(ship-out-of-bounds? new-ship)        'dead]
    [(ship-reached-goal?  new-ship g)      'won]
    [else                                  'playing]))

;; Compute the World for the next tick.
;;
;; When status is 'playing:
;;   • Read held keys to determine thrust / rotation intent.
;;   • Step ship physics forward by one tick.
;;   • Update exhaust particles.
;;   • If the ship just crashed, emit an explosion burst.
;;   • Determine new status via collision/goal checks.
;;
;; When status is 'won or 'dead:
;;   • Only advance the tick counter so animations keep running.
;;   • The held-keys set is still live so R / Enter work.
(define (update-world w)
  (let ([new-tick (add1 (world-tick w))])
    (if (eq? (world-status w) 'playing)

        ;; ---- Active physics update ----------------------------
        (let* ([s          (world-ship w)]
               [planets    (world-planets w)]
               [thrusting? (or (key-held? w "up") (key-held? w " "))]
               [left?      (key-held? w "left")]
               [right?     (key-held? w "right")]

               ;; Step ship forward by one tick
               [new-ship   (update-ship s planets thrusting? left? right?)]

               ;; Update exhaust trail
               [new-parts  (update-particles (world-particles w)
                                             s thrusting?)]

               ;; Determine the new game status
               [new-status (check-status new-ship planets (world-goal w))]

               ;; If the ship just crashed, burst EXPLOSION-PARTICLE-COUNT particles
               [exploding? (eq? new-status 'dead)]
               [explosion  (if exploding?
                               (for/list ([_ (in-range EXPLOSION-PARTICLE-COUNT)])
                                 (make-explosion-particle new-ship))
                               '())]
               [final-parts (append new-parts explosion)])

          (struct-copy world w
                       [ship      new-ship]
                       [particles final-parts]
                       [status    new-status]
                       [tick      new-tick]))

        ;; ---- Non-active: advance tick for animations only -----
        (struct-copy world w [tick new-tick]))))

;; ================================================================
;; Entry Point
;; ================================================================

(module+ main
  (big-bang (make-world-for-level 1)
            [on-tick   update-world (/ 1.0 60)]
            [on-key    handle-key]
            [on-release handle-release]
            [to-draw   render-world]
            [name      "Gravity Navigator"]))
