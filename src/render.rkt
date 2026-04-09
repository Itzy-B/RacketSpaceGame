#lang racket

;; ================================================================
;; render.rkt — All rendering / drawing logic
;;
;; The public entry point is (render-world w), which builds the
;; complete scene from the current World value.
;;
;; Rendering pipeline (each pass adds a layer on top):
;;
;;   1. Background     — black canvas + nebula blobs
;;   2. Stars          — scattered brightness points
;;   3. Goal           — pulsing green ring
;;   4. Planets        — coloured spheres with glow halos
;;   5. Particles      — exhaust trail / explosion debris
;;   6. Ship           — white dart shape, rotated to heading
;;   7. HUD            — fuel bar, level, speed
;;   8. Control hints  — shown only on Level 1
;;   9. Status overlay — "CRASHED!" or "LEVEL COMPLETE!" panels
;;
;; Every rendering function follows the convention:
;;   (draw-X ... background-image) → new-image
;; making the pipeline easy to compose with let*.
;; ================================================================

;; Exclude 2htdp/image's `star` shape function because the name
;; conflicts with our own `star` struct from structs.rkt.
;; (2htdp/image's `star` draws a decorative n-pointed star shape;
;; our `star` struct stores a background star's position and brightness.)
;; We render background stars as circles, so the shape function isn't used.
(require (except-in 2htdp/image star))
(require "structs.rkt")
(require "constants.rkt")
(require "physics.rkt")   ; vec2-*, angle->direction, vec2-length

(provide render-world)

;; ================================================================
;; Section 1 — Colour Helpers
;; ================================================================

;; Clamp a real number to the byte range [0, 255].
(define (clamp-byte n)
  (max 0 (min 255 (inexact->exact (round n)))))

;; Build a make-color RGBA value from four raw numbers.
;; All components are automatically clamped to [0, 255].
(define (rgba r g b a)
  (make-color (clamp-byte r)
              (clamp-byte g)
              (clamp-byte b)
              (clamp-byte a)))

;; ================================================================
;; Section 2 — Background: deep space with nebulae and stars
;; ================================================================

;; Draw one star onto bg.
;; Brighter stars are drawn 2 px wide; dim ones are 1 px.
(define (draw-star s bg)
  (let* ([b   (star-brightness s)]
         [sz  (if (> b 0.72) 2 1)]
         [val (clamp-byte (* b 255))]
         [col (rgba val val (min 255 (+ val 40)) 210)])
    (place-image (circle sz "solid" col)
                 (vec2-x (star-pos s))
                 (vec2-y (star-pos s))
                 bg)))

;; Render the full background: black canvas + nebula colour clouds
;; + all stars.  Stars are folded over the background image one by
;; one, so no mutable accumulator is needed.
(define (render-background stars)
  (let* ([canvas (rectangle WIDTH HEIGHT "solid" "black")]
         ;; Soft nebula blobs — large, very transparent coloured circles
         ;; placed at fixed positions to give the scene visual depth
         [neb1   (circle 200 "solid" (rgba  20  0  70 22))]
         [neb2   (circle 240 "solid" (rgba   0 18  65 18))]
         [neb3   (circle 160 "solid" (rgba  65  8   8 20))]
         [neb4   (circle 130 "solid" (rgba   0 40  50 15))]
         [bg1    (place-image neb1 175 145 canvas)]
         [bg2    (place-image neb2 640 455 bg1)]
         [bg3    (place-image neb3 595 115 bg2)]
         [bg4    (place-image neb4 420 500 bg3)])
    (foldl draw-star bg4 stars)))

;; ================================================================
;; Section 3 — Goal: pulsing green beacon
;; ================================================================

;; Draw the goal as three concentric rings that pulse in and out.
;; The outermost ring is very transparent, creating a soft glow.
(define (render-goal g tick bg)
  (let* ([pulse  (+ (goal-radius g) (* PULSE-AMPLITUDE (sin (* PULSE-SPEED tick))))]
         [r      (inexact->exact (round pulse))]
         ;; Three rings of decreasing opacity for a halo effect
         [ring1  (circle r        "outline" (rgba   0 255 100 210))]
         [ring2  (circle (+ r  5) "outline" (rgba   0 255 100  85))]
         [ring3  (circle (+ r 13) "outline" (rgba   0 255 100  30))]
         [dot    (circle 4 "solid" (rgba 0 255 100 220))]
         [gfx    (overlay dot ring1 ring2 ring3)])
    (place-image gfx
                 (vec2-x (goal-pos g))
                 (vec2-y (goal-pos g))
                 bg)))

;; ================================================================
;; Section 4 — Planets: coloured spheres with glow halos
;; ================================================================

;; Draw one planet onto bg.
;; Three layers create the illusion of a glowing atmosphere:
;;   outer halo  — very large, very transparent
;;   inner glow  — moderately larger, semi-transparent
;;   solid body  — the planet's actual colour
;;   edge ring   — thin bright outline for definition
(define (draw-planet p bg)
  (let* ([r    (planet-radius p)]
         [col  (planet-color p)]
         [halo (circle (+ r 18) "solid" (rgba 210 210 255 14))]
         [glow (circle (+ r  8) "solid" (rgba 255 255 255 22))]
         [body (circle r        "solid" col)]
         [ring (circle r        "outline" (rgba 255 255 255 48))]
         ;; Compose layers back-to-front using overlay
         [gfx  (overlay ring body glow halo)])
    (place-image gfx
                 (vec2-x (planet-pos p))
                 (vec2-y (planet-pos p))
                 bg)))

;; Draw every planet in the list onto bg.
(define (render-planets planets bg)
  (foldl draw-planet bg planets))

;; ================================================================
;; Section 5 — Particles: fading exhaust / explosion debris
;; ================================================================

;; Compute a particle's colour based on how much lifetime remains.
;;   fresh  → bright yellow  (r=255, g=200, b=0)
;;   fading → deep red       (r=255, g=0,   b=0)
;;   alpha fades out as the particle ages
(define (particle-color p)
  (let* ([ratio (/ (particle-lifetime p) (particle-max-lifetime p))]
         [g     (* 200 ratio)]
         [a     (* 230 ratio)])
    (rgba 255 g 0 a)))

;; Draw one particle as a tiny coloured dot.
;; Fresh particles are 2 px; aging ones shrink to 1 px.
(define (draw-particle p bg)
  (let* ([col (particle-color p)]
         [sz  (if (> (/ (particle-lifetime p)
                        (particle-max-lifetime p))
                     0.5)
                  2 1)])
    (place-image (circle sz "solid" col)
                 (vec2-x (particle-pos p))
                 (vec2-y (particle-pos p))
                 bg)))

;; Draw every particle onto bg.
(define (render-particles particles bg)
  (foldl draw-particle bg particles))

;; ================================================================
;; Section 6 — Ship: dart-shaped craft rotated to heading
;; ================================================================

;; The ship is drawn as a pointed isosceles triangle.
;; 2htdp/image's triangle points upward by default (0°).
;; (rotate (- angle) ...) rotates it clockwise by angle degrees
;; to match our convention of 0 = up, increasing clockwise.
;;
;; A semi-transparent blue outline ring gives a tech/energy look.
(define (render-ship s bg)
  (let* ([ang  (ship-angle s)]
         ;; Bright white body
         [body (rotate (- ang)
                       (isosceles-triangle 22 28 "solid"
                                           (rgba 225 235 255 255)))]
         ;; Soft blue glow outline
         [glow (rotate (- ang)
                       (isosceles-triangle 26 32 "solid"
                                           (rgba  80 140 255  45)))]
         [gfx  (overlay body glow)])
    (place-image gfx
                 (vec2-x (ship-pos s))
                 (vec2-y (ship-pos s))
                 bg)))

;; ================================================================
;; Section 7 — HUD: fuel bar, speed, level
;; ================================================================

;; Draw the fuel bar and "FUEL" label in the top-left corner.
;; The bar turns red when fuel drops below 25 % as a warning.
(define (render-fuel-bar fuel bg)
  (let* ([pct       (/ fuel MAX-FUEL)]
         [bar-w     (max 1 (inexact->exact (round (* 148 pct))))]
         [bar-bg    (rectangle 148 10 "solid" (rgba 50 50 70 190))]
         [fill-col  (if (> pct FUEL-WARNING-THRESHOLD)
                        (rgba  10 200  80 220)
                        (rgba 220  40  40 220))]
         [bar-fill  (rectangle bar-w 10 "solid" fill-col)]
         [bar-img   (overlay/align "left" "middle" bar-fill bar-bg)]
         [label     (text "FUEL" 10 (rgba 180 180 210 200))])
    ;; Place label then bar in the top-left corner
    (place-image label   30 22
    (place-image bar-img 110 22
    bg))))

;; Draw the level counter (top-right) and speed readout (left).
(define (render-stats level speed bg)
  (let* ([lvl-txt (text (string-append "LEVEL " (number->string level))
                        13 "white")]
         [spd-val (inexact->exact (round speed))]
         [spd-txt (text (string-append "SPD " (number->string spd-val))
                        11 (rgba 180 180 210 200))])
    (place-image lvl-txt (- WIDTH 62) 18
    (place-image spd-txt 36 38
    bg))))

;; Compose the full HUD onto bg.
(define (render-hud w bg)
  (render-stats (world-level w)
                (vec2-length (ship-vel (world-ship w)))
                (render-fuel-bar (ship-fuel (world-ship w)) bg)))

;; ================================================================
;; Section 8 — Control Hints (Level 1 only)
;; ================================================================

;; Small keybinding reminder shown in the bottom-right on Level 1.
(define (render-hint w bg)
  (if (= (world-level w) 1)
      (let* ([c    (rgba 155 155 180 175)]
             [ln1  (text "UP / SPACE : Thrust" 11 c)]
             [ln2  (text "LEFT / RIGHT : Rotate" 11 c)]
             [ln3  (text "R : Restart level" 11 c)])
        (place-image ln1 (- WIDTH 108) (- HEIGHT 62)
        (place-image ln2 (- WIDTH 112) (- HEIGHT 45)
        (place-image ln3 (- WIDTH 96)  (- HEIGHT 28)
        bg))))
      bg))

;; ================================================================
;; Section 9 — Status Overlay: win / crash panels
;; ================================================================

;; Draw a semi-transparent panel with title and subtitle text.
(define (render-status-overlay w bg)
  (case (world-status w)

    ;; ---- Crash screen ------------------------------------------
    ['dead
     (let* ([panel (rectangle 380 130 "solid" (rgba 12 0 0 210))]
            [title (text "CRASHED!"         44 (rgba 255 55  55 240))]
            [sub   (text "Press R to retry" 18 (rgba 210 155 155 200))]
            [cx    (/ WIDTH  2)]
            [cy    (/ HEIGHT 2)])
       (place-image panel cx cy
       (place-image title cx (- cy 18)
       (place-image sub   cx (+ cy 36)
       bg))))]

    ;; ---- Win screen --------------------------------------------
    ['won
     (let* ([last?   (= (world-level w) NUM-LEVELS)]
            [panel   (rectangle 460 130 "solid" (rgba 0 12 0 210))]
            [title   (text "LEVEL COMPLETE!" 38 (rgba 55 255 115 240))]
            [sub     (if last?
                         (text "You beat the game!  Press R to replay."
                               15 (rgba 200 255 200 200))
                         (text "Press ENTER for next level"
                               18 (rgba 155 210 155 200)))]
            [cx    (/ WIDTH  2)]
            [cy    (/ HEIGHT 2)])
       (place-image panel cx cy
       (place-image title cx (- cy 18)
       (place-image sub   cx (+ cy 35)
       bg))))]

    ;; ---- Playing — no overlay ----------------------------------
    [else bg]))

;; ================================================================
;; Section 10 — Main Render Entry Point
;; ================================================================

;; Compose the complete scene by threading the image through each
;; rendering pass.  Higher passes are drawn on top of lower ones.
(define (render-world w)
  (let* ([bg0  (render-background (world-stars  w))]
         [bg1  (render-goal       (world-goal   w) (world-tick w) bg0)]
         [bg2  (render-planets    (world-planets w) bg1)]
         [bg3  (render-particles  (world-particles w) bg2)]
         [bg4  (render-ship       (world-ship    w) bg3)]
         [bg5  (render-hud        w bg4)]
         [bg6  (render-hint       w bg5)])
    (render-status-overlay w bg6)))
