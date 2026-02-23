;; NexusSwap - Decentralized Exchange Protocol
;; Constant-product AMM on Stacks with Bitcoin finality

;; Constants
(define-constant nexus-controller tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-circuit-exists (err u306))
(define-constant err-circuit-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant basis u1000)
(define-constant nexus-fee u3) ;; 0.3% fee per swap

;; State Variables
(define-data-var circuit-incrementor uint u0)

;; Storage Maps
(define-map nexus-circuits
  { circuit-id: uint }
  {
    token-source: principal,
    token-target: principal,
    capacity-source: uint,
    capacity-target: uint,
    nexus-supply: uint
  }
)

(define-map nexus-allocations
  { circuit-id: uint, contributor: principal }
  { nexus-amount: uint }
)

(define-map circuit-mapping
  { supervisor: principal, token-source: principal, token-target: principal }
  { circuit-id: uint }
)

;; Read-only Functions

(define-read-only (get-circuit (circuit-id uint))
  (map-get? nexus-circuits { circuit-id: circuit-id })
)

(define-read-only (get-nexus-allocation (circuit-id uint) (contributor principal))
  (default-to
    { nexus-amount: u0 }
    (map-get? nexus-allocations { circuit-id: circuit-id, contributor: contributor })
  )
)

(define-read-only (identify-circuit (token-source principal) (token-target principal))
  (map-get? circuit-mapping { supervisor: nexus-controller, token-source: token-source, token-target: token-target })
)

(define-read-only (derive-amount-out (amount-in uint) (capacity-in uint) (capacity-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- basis nexus-fee)) u0))
      (numerator (* amount-in-with-fee capacity-out))
      (denominator-result (+ (* capacity-in basis) amount-in-with-fee))
    )
    (ok (/ numerator denominator-result))
  )
)

(define-read-only (project-transaction (circuit-id uint) (token-in principal) (amount-in uint))
  (let
    (
      (circuit (unwrap! (get-circuit circuit-id) err-circuit-not-found))
      (token-source (get token-source circuit))
      (token-target (get token-target circuit))
      (capacity-source (get capacity-source circuit))
      (capacity-target (get capacity-target circuit))
    )
    (if (is-eq token-in token-source)
      (derive-amount-out amount-in capacity-source capacity-target)
      (if (is-eq token-in token-target)
        (derive-amount-out amount-in capacity-target capacity-source)
        err-circuit-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-of (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (deploy-circuit (token-source principal) (token-target principal) (seed-source uint) (seed-target uint))
  (let
    (
      (circuit-id (var-get circuit-incrementor))
      (initial-nexus (sqrti (* seed-source seed-target)))
    )
    (asserts! (> seed-source u0) err-zero-amount)
    (asserts! (> seed-target u0) err-zero-amount)
    (asserts! (is-none (identify-circuit token-source token-target)) err-circuit-exists)

    ;; Store circuit state
    (map-set nexus-circuits
      { circuit-id: circuit-id }
      {
        token-source: token-source,
        token-target: token-target,
        capacity-source: seed-source,
        capacity-target: seed-target,
        nexus-supply: initial-nexus
      }
    )

    ;; Register circuit
    (map-set circuit-mapping
      { supervisor: nexus-controller, token-source: token-source, token-target: token-target }
      { circuit-id: circuit-id }
    )

    ;; Credit initial nexus tokens
    (map-set nexus-allocations
      { circuit-id: circuit-id, contributor: tx-sender }
      { nexus-amount: initial-nexus }
    )

    ;; Advance incrementor
    (var-set circuit-incrementor (+ circuit-id u1))

    (ok circuit-id)
  )
)

(define-public (energize-circuit (circuit-id uint) (amount-source uint) (amount-target uint) (min-nexus uint))
  (let
    (
      (circuit (unwrap! (get-circuit circuit-id) err-circuit-not-found))
      (capacity-source (get capacity-source circuit))
      (capacity-target (get capacity-target circuit))
      (nexus-supply (get nexus-supply circuit))
      (nexus-minted (min-of
        (/ (* amount-source nexus-supply) capacity-source)
        (/ (* amount-target nexus-supply) capacity-target)
      ))
      (current-nexus (get nexus-amount (get-nexus-allocation circuit-id tx-sender)))
    )
    (asserts! (> amount-source u0) err-zero-amount)
    (asserts! (> amount-target u0) err-zero-amount)
    (asserts! (>= nexus-minted min-nexus) err-slippage-exceeded)

    ;; Update capacities
    (map-set nexus-circuits
      { circuit-id: circuit-id }
      (merge circuit {
        capacity-source: (+ capacity-source amount-source),
        capacity-target: (+ capacity-target amount-target),
        nexus-supply: (+ nexus-supply nexus-minted)
      })
    )

    ;; Update nexus allocation
    (map-set nexus-allocations
      { circuit-id: circuit-id, contributor: tx-sender }
      { nexus-amount: (+ current-nexus nexus-minted) }
    )

    (ok nexus-minted)
  )
)

(define-public (deplete-circuit (circuit-id uint) (nexus-burned uint) (min-source uint) (min-target uint))
  (let
    (
      (circuit (unwrap! (get-circuit circuit-id) err-circuit-not-found))
      (capacity-source (get capacity-source circuit))
      (capacity-target (get capacity-target circuit))
      (nexus-supply (get nexus-supply circuit))
      (current-nexus (get nexus-amount (get-nexus-allocation circuit-id tx-sender)))
      (out-source (/ (* nexus-burned capacity-source) nexus-supply))
      (out-target (/ (* nexus-burned capacity-target) nexus-supply))
    )
    (asserts! (> nexus-burned u0) err-zero-amount)
    (asserts! (>= current-nexus nexus-burned) err-insufficient-balance)
    (asserts! (>= out-source min-source) err-slippage-exceeded)
    (asserts! (>= out-target min-target) err-slippage-exceeded)

    ;; Update capacities
    (map-set nexus-circuits
      { circuit-id: circuit-id }
      (merge circuit {
        capacity-source: (- capacity-source out-source),
        capacity-target: (- capacity-target out-target),
        nexus-supply: (- nexus-supply nexus-burned)
      })
    )

    ;; Update nexus allocation
    (map-set nexus-allocations
      { circuit-id: circuit-id, contributor: tx-sender }
      { nexus-amount: (- current-nexus nexus-burned) }
    )

    (ok { out-source: out-source, out-target: out-target })
  )
)

(define-public (transmit-source-to-target (circuit-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (circuit (unwrap! (get-circuit circuit-id) err-circuit-not-found))
      (capacity-source (get capacity-source circuit))
      (capacity-target (get capacity-target circuit))
      (amount-out (unwrap! (derive-amount-out amount-in capacity-source capacity-target) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update capacities
    (map-set nexus-circuits
      { circuit-id: circuit-id }
      (merge circuit {
        capacity-source: (+ capacity-source amount-in),
        capacity-target: (- capacity-target amount-out)
      })
    )

    (ok amount-out)
  )
)

(define-public (transmit-target-to-source (circuit-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (circuit (unwrap! (get-circuit circuit-id) err-circuit-not-found))
      (capacity-source (get capacity-source circuit))
      (capacity-target (get capacity-target circuit))
      (amount-out (unwrap! (derive-amount-out amount-in capacity-target capacity-source) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update capacities
    (map-set nexus-circuits
      { circuit-id: circuit-id }
      (merge circuit {
        capacity-source: (- capacity-source amount-out),
        capacity-target: (+ capacity-target amount-in)
      })
    )

    (ok amount-out)
  )
)