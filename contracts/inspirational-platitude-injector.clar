;; Inspirational Platitude Injector Contract
;; Adds "Let that sink in." and rocket emojis to mundane statements

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))

;; Rocket emoji intensity levels
(define-constant rocket-low u1)
(define-constant rocket-medium u3)
(define-constant rocket-high u5)
(define-constant rocket-extreme u10)

;; Data Variables
(define-data-var content-counter uint u0)
(define-data-var total-engagements uint u0)
(define-data-var platitude-counter uint u0)

;; Data Maps
(define-map content-registry
  { content-id: uint }
  {
    creator: principal,
    original-text: (string-ascii 500),
    enhanced-text: (string-ascii 500),
    rocket-count: uint,
    engagement-score: uint,
    timestamp: uint,
    has-platitude: bool
  }
)

(define-map platitudes
  { platitude-id: uint }
  {
    phrase: (string-ascii 200),
    usage-count: uint,
    avg-engagement: uint,
    is-active: bool
  }
)

(define-map user-content-count
  { user: principal }
  { count: uint }
)

(define-map engagement-tracking
  { content-id: uint }
  {
    views: uint,
    likes: uint,
    shares: uint,
    comments: uint
  }
)

;; Private Functions
(define-private (calculate-engagement-score (rockets uint) (has-platitude bool))
  (let
    (
      (base-score (* rockets u20))
      (platitude-bonus (if has-platitude u50 u0))
    )
    (+ base-score platitude-bonus)
  )
)

(define-private (increment-user-content (user principal))
  (let
    (
      (current-count (default-to u0 (get count (map-get? user-content-count { user: user }))))
    )
    (map-set user-content-count
      { user: user }
      { count: (+ current-count u1) }
    )
  )
)

(define-private (validate-rocket-count (rockets uint))
  (and (>= rockets rocket-low) (<= rockets rocket-extreme))
)

;; Read Only Functions
(define-read-only (get-content (content-id uint))
  (ok (map-get? content-registry { content-id: content-id }))
)

(define-read-only (get-platitude (platitude-id uint))
  (ok (map-get? platitudes { platitude-id: platitude-id }))
)

(define-read-only (get-engagement-metrics (content-id uint))
  (ok (map-get? engagement-tracking { content-id: content-id }))
)

(define-read-only (get-user-content-count (user principal))
  (ok (default-to u0 (get count (map-get? user-content-count { user: user }))))
)

(define-read-only (get-total-content)
  (ok (var-get content-counter))
)

(define-read-only (get-total-engagements)
  (ok (var-get total-engagements))
)

(define-read-only (get-content-engagement-score (content-id uint))
  (match (map-get? content-registry { content-id: content-id })
    content (ok (get engagement-score content))
    err-not-found
  )
)

(define-read-only (is-content-enhanced (content-id uint))
  (match (map-get? content-registry { content-id: content-id })
    content (ok (get has-platitude content))
    err-not-found
  )
)

;; Public Functions
(define-public (inject-platitude (original (string-ascii 500)) (rocket-count uint))
  (let
    (
      (content-id (+ (var-get content-counter) u1))
      (enhanced original)
      (has-platitude true)
      (score (calculate-engagement-score rocket-count has-platitude))
    )
    (asserts! (validate-rocket-count rocket-count) err-invalid-input)
    
    (map-set content-registry
      { content-id: content-id }
      {
        creator: tx-sender,
        original-text: original,
        enhanced-text: enhanced,
        rocket-count: rocket-count,
        engagement-score: score,
        timestamp: stacks-block-height,
        has-platitude: has-platitude
      }
    )
    
    (map-set engagement-tracking
      { content-id: content-id }
      {
        views: u0,
        likes: u0,
        shares: u0,
        comments: u0
      }
    )
    
    (increment-user-content tx-sender)
    (var-set content-counter content-id)
    (var-set total-engagements (+ (var-get total-engagements) score))
    
    (ok content-id)
  )
)

(define-public (add-platitude (phrase (string-ascii 200)))
  (let
    (
      (platitude-id (+ (var-get platitude-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set platitudes
      { platitude-id: platitude-id }
      {
        phrase: phrase,
        usage-count: u0,
        avg-engagement: u0,
        is-active: true
      }
    )
    
    (var-set platitude-counter platitude-id)
    (ok platitude-id)
  )
)

(define-public (update-engagement (content-id uint) (views uint) (likes uint) (shares uint) (comments uint))
  (let
    (
      (content (unwrap! (map-get? content-registry { content-id: content-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator content)) err-unauthorized)
    
    (map-set engagement-tracking
      { content-id: content-id }
      {
        views: views,
        likes: likes,
        shares: shares,
        comments: comments
      }
    )
    
    (ok true)
  )
)

(define-public (toggle-platitude-status (platitude-id uint) (active bool))
  (let
    (
      (platitude (unwrap! (map-get? platitudes { platitude-id: platitude-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set platitudes
      { platitude-id: platitude-id }
      (merge platitude { is-active: active })
    )
    
    (ok true)
  )
)

(define-public (boost-content (content-id uint) (additional-rockets uint))
  (let
    (
      (content (unwrap! (map-get? content-registry { content-id: content-id }) err-not-found))
      (new-rocket-count (+ (get rocket-count content) additional-rockets))
      (new-score (calculate-engagement-score new-rocket-count (get has-platitude content)))
    )
    (asserts! (is-eq tx-sender (get creator content)) err-unauthorized)
    (asserts! (validate-rocket-count new-rocket-count) err-invalid-input)
    
    (map-set content-registry
      { content-id: content-id }
      (merge content { 
        rocket-count: new-rocket-count,
        engagement-score: new-score 
      })
    )
    
    (ok new-score)
  )
)

;; Initialization
(begin
  (var-set content-counter u0)
  (var-set total-engagements u0)
  (var-set platitude-counter u0)
)

;; title: inspirational-platitude-injector
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

