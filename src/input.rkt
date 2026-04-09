#lang racket

;; ================================================================
;; input.rkt — Keyboard event handlers
;;
;; The game uses a "held-key" model for continuous actions:
;;
;;   Key DOWN  → add the key string to world.keys (a set)
;;   Key UP    → remove the key string from world.keys
;;
;; Every tick, the update function reads world.keys to decide
;; whether thrust or rotation is active.
;;
;; Discrete one-shot actions (restart, next level) are handled
;; immediately when the key-down event fires.
;; ================================================================

(require "structs.rkt")
(require "constants.rkt")
(require "levels.rkt")    ; for make-world-for-level

(provide handle-key
         handle-release)

;; ================================================================
;; Section 1 — Held-Key Tracking
;; ================================================================

;; Add a key to the pressed set (prevents re-insertion on auto-repeat).
(define (add-key w key)
  (struct-copy world w [keys (set-add (world-keys w) key)]))

;; Remove a key from the pressed set.
(define (remove-key w key)
  (struct-copy world w [keys (set-remove (world-keys w) key)]))

;; ================================================================
;; Section 2 — Discrete State Transitions
;; ================================================================

;; Restart the current level from scratch (full state reset).
(define (restart-level w)
  (make-world-for-level (world-level w)))

;; Advance to the next level, or wrap back to Level 1 after the last.
(define (next-level w)
  (let ([next (+ (world-level w) 1)])
    (if (> next NUM-LEVELS)
        (make-world-for-level 1)
        (make-world-for-level next))))

;; ================================================================
;; Section 3 — Key-Down Handler  (on-key)
;; ================================================================

;; Called by big-bang once for every key-press event.
;;
;;   "r"          → restart current level (works in any state)
;;   "\r" / enter → advance level  (only when the player has won)
;;   anything else → add to held-keys set for continuous input
(define (handle-key w key)
  (cond
    ;; R always restarts, regardless of game status
    [(string=? key "r")
     (restart-level w)]

    ;; Enter / Return advances to next level after a win
    [(and (or (string=? key "\r") (string=? key "enter"))
          (eq? (world-status w) 'won))
     (next-level w)]

    ;; All other keys: track as held for per-tick queries
    [else
     (add-key w key)]))

;; ================================================================
;; Section 4 — Key-Release Handler  (on-release)
;; ================================================================

;; Called by big-bang once for every key-release event.
;; Simply removes the key from the held-keys set.
(define (handle-release w key)
  (remove-key w key))
