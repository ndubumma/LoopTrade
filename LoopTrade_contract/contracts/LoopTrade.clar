;; title: LoopTrade
;; version: 1.0.0
;; summary: A looping trade system for periodic token swaps
;; description: Executes periodic swaps between two tokens based on predefined market conditions using the Stacks DEX protocol

;; traits
(define-trait sip010-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-balance (principal) (response uint uint))
    (get-decimals () (response uint uint))
  )
)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PARAMS (err u101))
(define-constant ERR-TRADE-INACTIVE (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-SWAP-FAILED (err u104))
(define-constant ERR-TRADE-NOT-FOUND (err u105))
(define-constant ERR-MIN-PRICE-NOT-MET (err u106))
(define-constant ERR-MAX-PRICE-EXCEEDED (err u107))
(define-constant ERR-COOLDOWN-ACTIVE (err u108))

;; data vars
(define-data-var trade-nonce uint u0)
(define-data-var protocol-fee-percent uint u25) ;; 0.25% fee (25 basis points)

;; data maps
(define-map trades
  { trade-id: uint }
  {
    owner: principal,
    token-a: principal,
    token-b: principal,
    amount-per-swap: uint,
    min-price-ratio: uint, ;; minimum acceptable price (token-b per token-a, scaled by 1e6)
    max-price-ratio: uint, ;; maximum acceptable price (token-b per token-a, scaled by 1e6)
    interval-blocks: uint, ;; minimum blocks between swaps
    last-swap-block: uint,
    total-swaps: uint,
    is-active: bool
  }
)

(define-map user-trades
  { owner: principal, index: uint }
  { trade-id: uint }
)

(define-map user-trade-count
  { owner: principal }
  { count: uint }
)

;; private functions

(define-private (calculate-fee (amount uint))
  (/ (* amount (var-get protocol-fee-percent)) u10000)
)

(define-private (get-user-trade-count-or-default (owner principal))
  (default-to u0
    (get count (map-get? user-trade-count { owner: owner }))
  )
)

;; read only functions

(define-read-only (get-trade (trade-id uint))
  (map-get? trades { trade-id: trade-id })
)

(define-read-only (get-user-trade (owner principal) (index uint))
  (match (map-get? user-trades { owner: owner, index: index })
    entry (get-trade (get trade-id entry))
    none
  )
)

(define-read-only (get-user-trade-count (owner principal))
  (get-user-trade-count-or-default owner)
)

(define-read-only (get-protocol-fee)
  (var-get protocol-fee-percent)
)

(define-read-only (can-execute-swap (trade-id uint))
  (match (get-trade trade-id)
    trade
      (let
        (
          (blocks-since-last-swap (- block-height (get last-swap-block trade)))
        )
        (and
          (get is-active trade)
          (>= blocks-since-last-swap (get interval-blocks trade))
        )
      )
    false
  )
)

(define-read-only (get-next-swap-block (trade-id uint))
  (match (get-trade trade-id)
    trade
      (ok (+ (get last-swap-block trade) (get interval-blocks trade)))
    ERR-TRADE-NOT-FOUND
  )
)

;; public functions

(define-public (create-trade
    (token-a principal)
    (token-b principal)
    (amount-per-swap uint)
    (min-price-ratio uint)
    (max-price-ratio uint)
    (interval-blocks uint)
  )
  (let
    (
      (trade-id (var-get trade-nonce))
      (user-count (get-user-trade-count-or-default tx-sender))
    )
    (asserts! (> amount-per-swap u0) ERR-INVALID-PARAMS)
    (asserts! (> interval-blocks u0) ERR-INVALID-PARAMS)
    (asserts! (< min-price-ratio max-price-ratio) ERR-INVALID-PARAMS)
    (asserts! (not (is-eq token-a token-b)) ERR-INVALID-PARAMS)

    (map-set trades
      { trade-id: trade-id }
      {
        owner: tx-sender,
        token-a: token-a,
        token-b: token-b,
        amount-per-swap: amount-per-swap,
        min-price-ratio: min-price-ratio,
        max-price-ratio: max-price-ratio,
        interval-blocks: interval-blocks,
        last-swap-block: block-height,
        total-swaps: u0,
        is-active: true
      }
    )

    (map-set user-trades
      { owner: tx-sender, index: user-count }
      { trade-id: trade-id }
    )

    (map-set user-trade-count
      { owner: tx-sender }
      { count: (+ user-count u1) }
    )

    (var-set trade-nonce (+ trade-id u1))
    (ok trade-id)
  )
)

(define-public (toggle-trade-status (trade-id uint))
  (let
    (
      (trade (unwrap! (get-trade trade-id) ERR-TRADE-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner trade)) ERR-NOT-AUTHORIZED)

    (map-set trades
      { trade-id: trade-id }
      (merge trade { is-active: (not (get is-active trade)) })
    )
    (ok (not (get is-active trade)))
  )
)

(define-public (update-trade-params
    (trade-id uint)
    (amount-per-swap uint)
    (min-price-ratio uint)
    (max-price-ratio uint)
    (interval-blocks uint)
  )
  (let
    (
      (trade (unwrap! (get-trade trade-id) ERR-TRADE-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner trade)) ERR-NOT-AUTHORIZED)
    (asserts! (> amount-per-swap u0) ERR-INVALID-PARAMS)
    (asserts! (> interval-blocks u0) ERR-INVALID-PARAMS)
    (asserts! (< min-price-ratio max-price-ratio) ERR-INVALID-PARAMS)

    (map-set trades
      { trade-id: trade-id }
      (merge trade {
        amount-per-swap: amount-per-swap,
        min-price-ratio: min-price-ratio,
        max-price-ratio: max-price-ratio,
        interval-blocks: interval-blocks
      })
    )
    (ok true)
  )
)

(define-public (execute-swap
    (trade-id uint)
    (current-price-ratio uint)
  )
  (let
    (
      (trade (unwrap! (get-trade trade-id) ERR-TRADE-NOT-FOUND))
      (blocks-since-last-swap (- block-height (get last-swap-block trade)))
    )
    ;; Validate trade is active
    (asserts! (get is-active trade) ERR-TRADE-INACTIVE)

    ;; Validate cooldown period has passed
    (asserts! (>= blocks-since-last-swap (get interval-blocks trade)) ERR-COOLDOWN-ACTIVE)

    ;; Validate price is within acceptable range
    (asserts! (>= current-price-ratio (get min-price-ratio trade)) ERR-MIN-PRICE-NOT-MET)
    (asserts! (<= current-price-ratio (get max-price-ratio trade)) ERR-MAX-PRICE-EXCEEDED)

    ;; Update trade state
    (map-set trades
      { trade-id: trade-id }
      (merge trade {
        last-swap-block: block-height,
        total-swaps: (+ (get total-swaps trade) u1)
      })
    )

    ;; Return swap details for external execution
    (ok {
      token-a: (get token-a trade),
      token-b: (get token-b trade),
      amount: (get amount-per-swap trade),
      price-ratio: current-price-ratio
    })
  )
)

(define-public (set-protocol-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-fee u500) ERR-INVALID-PARAMS) ;; max 5%
    (var-set protocol-fee-percent new-fee)
    (ok true)
  )
)

;; Initialize contract
(begin
  (var-set trade-nonce u0)
)
