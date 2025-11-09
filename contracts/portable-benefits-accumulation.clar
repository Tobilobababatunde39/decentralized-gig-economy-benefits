;; Portable Benefits Accumulation Contract
;; Manages contribution collection, vesting schedules, and benefit account management

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-not-vested (err u105))
(define-constant err-platform-not-registered (err u106))
(define-constant err-invalid-percentage (err u107))
(define-constant err-unauthorized (err u108))

;; Default contribution rate (5% = 500 basis points)
(define-constant default-contribution-rate u500)
(define-constant basis-points u10000)

;; Vesting periods in blocks (approximately 144 blocks per day)
(define-constant vesting-period-short u4320)  ;; ~30 days
(define-constant vesting-period-medium u8640) ;; ~60 days
(define-constant vesting-period-long u17280)  ;; ~120 days

;; Data Variables
(define-data-var total-pooled-funds uint u0)
(define-data-var total-workers uint u0)
(define-data-var emergency-fund-reserve uint u0)

;; Data Maps

;; Worker benefit accounts
(define-map worker-accounts
  { worker: principal }
  {
    total-contributed: uint,
    vested-balance: uint,
    unvested-balance: uint,
    last-contribution-block: uint,
    vesting-tier: uint,
    retirement-balance: uint,
    health-pool-contribution: uint,
    emergency-fund-balance: uint
  }
)

;; Platform registrations
(define-map registered-platforms
  { platform-id: principal }
  {
    name: (string-ascii 50),
    contribution-rate: uint,
    total-workers: uint,
    total-contributions: uint,
    is-active: bool,
    matching-enabled: bool,
    matching-rate: uint
  }
)

;; Worker-Platform relationships
(define-map worker-platforms
  { worker: principal, platform: principal }
  {
    earnings-to-date: uint,
    contributions-to-date: uint,
    joined-block: uint,
    is-active: bool
  }
)

;; Vesting schedules
(define-map vesting-schedules
  { worker: principal, schedule-id: uint }
  {
    amount: uint,
    vesting-start: uint,
    vesting-end: uint,
    vesting-type: uint,
    is-claimed: bool
  }
)

;; Health insurance risk pool
(define-map health-pool-participants
  { worker: principal }
  {
    contribution-amount: uint,
    coverage-tier: uint,
    enrollment-block: uint,
    is-enrolled: bool
  }
)

;; Read-only functions

(define-read-only (get-worker-account (worker principal))
  (map-get? worker-accounts { worker: worker })
)

(define-read-only (get-platform-info (platform-id principal))
  (map-get? registered-platforms { platform-id: platform-id })
)

(define-read-only (get-worker-platform-info (worker principal) (platform principal))
  (map-get? worker-platforms { worker: worker, platform: platform })
)

(define-read-only (get-total-pooled-funds)
  (ok (var-get total-pooled-funds))
)

(define-read-only (get-total-workers)
  (ok (var-get total-workers))
)

(define-read-only (get-vested-amount (worker principal))
  (ok (get vested-balance (default-to 
    { total-contributed: u0, vested-balance: u0, unvested-balance: u0, 
      last-contribution-block: u0, vesting-tier: u0, retirement-balance: u0,
      health-pool-contribution: u0, emergency-fund-balance: u0 }
    (map-get? worker-accounts { worker: worker }))))
)

(define-read-only (calculate-contribution (amount uint) (rate uint))
  (ok (/ (* amount rate) basis-points))
)

;; Public functions

;; Register a new gig platform
(define-public (register-platform (platform-id principal) (name (string-ascii 50)) (matching-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? registered-platforms { platform-id: platform-id })) err-already-exists)
    (asserts! (<= matching-rate u1000) err-invalid-percentage)
    (ok (map-set registered-platforms
      { platform-id: platform-id }
      {
        name: name,
        contribution-rate: default-contribution-rate,
        total-workers: u0,
        total-contributions: u0,
        is-active: true,
        matching-enabled: true,
        matching-rate: matching-rate
      }
    ))
  )
)

;; Initialize worker account
(define-public (initialize-worker-account)
  (let
    (
      (worker tx-sender)
      (existing-account (map-get? worker-accounts { worker: worker }))
    )
    (asserts! (is-none existing-account) err-already-exists)
    (map-set worker-accounts
      { worker: worker }
      {
        total-contributed: u0,
        vested-balance: u0,
        unvested-balance: u0,
        last-contribution-block: stacks-block-height,
        vesting-tier: u1,
        retirement-balance: u0,
        health-pool-contribution: u0,
        emergency-fund-balance: u0
      }
    )
    (var-set total-workers (+ (var-get total-workers) u1))
    (ok true)
  )
)

;; Record earnings and calculate contributions
(define-public (record-contribution (worker principal) (platform principal) (earnings uint))
  (let
    (
      (platform-info (unwrap! (map-get? registered-platforms { platform-id: platform }) err-platform-not-registered))
      (contribution-rate (get contribution-rate platform-info))
      (contribution-amount (/ (* earnings contribution-rate) basis-points))
      (matching-amount (if (get matching-enabled platform-info)
        (/ (* contribution-amount (get matching-rate platform-info)) basis-points)
        u0))
      (total-contribution (+ contribution-amount matching-amount))
      (worker-account (unwrap! (map-get? worker-accounts { worker: worker }) err-not-found))
      (retirement-allocation (/ (* total-contribution u4000) basis-points))
      (health-allocation (/ (* total-contribution u3000) basis-points))
      (emergency-allocation (/ (* total-contribution u1000) basis-points))
      (vesting-allocation (- total-contribution (+ retirement-allocation (+ health-allocation emergency-allocation))))
    )
    (asserts! (> earnings u0) err-invalid-amount)
    (asserts! (get is-active platform-info) err-unauthorized)
    
    ;; Update worker account
    (map-set worker-accounts
      { worker: worker }
      (merge worker-account {
        total-contributed: (+ (get total-contributed worker-account) total-contribution),
        unvested-balance: (+ (get unvested-balance worker-account) vesting-allocation),
        retirement-balance: (+ (get retirement-balance worker-account) retirement-allocation),
        health-pool-contribution: (+ (get health-pool-contribution worker-account) health-allocation),
        emergency-fund-balance: (+ (get emergency-fund-balance worker-account) emergency-allocation),
        last-contribution-block: stacks-block-height
      })
    )
    
    ;; Update platform stats
    (map-set registered-platforms
      { platform-id: platform }
      (merge platform-info {
        total-contributions: (+ (get total-contributions platform-info) total-contribution)
      })
    )
    
    ;; Update worker-platform relationship
    (match (map-get? worker-platforms { worker: worker, platform: platform })
      existing-relation
        (map-set worker-platforms
          { worker: worker, platform: platform }
          (merge existing-relation {
            earnings-to-date: (+ (get earnings-to-date existing-relation) earnings),
            contributions-to-date: (+ (get contributions-to-date existing-relation) total-contribution)
          })
        )
      (map-set worker-platforms
        { worker: worker, platform: platform }
        {
          earnings-to-date: earnings,
          contributions-to-date: total-contribution,
          joined-block: stacks-block-height,
          is-active: true
        }
      )
    )
    
    (var-set total-pooled-funds (+ (var-get total-pooled-funds) total-contribution))
    (ok total-contribution)
  )
)

;; Process vesting for worker
(define-public (process-vesting (worker principal))
  (let
    (
      (worker-account (unwrap! (map-get? worker-accounts { worker: worker }) err-not-found))
      (blocks-since-contribution (- stacks-block-height (get last-contribution-block worker-account)))
      (unvested-amount (get unvested-balance worker-account))
      (vesting-tier (get vesting-tier worker-account))
      (vesting-period (if (is-eq vesting-tier u1) 
        vesting-period-short
        (if (is-eq vesting-tier u2) vesting-period-medium vesting-period-long)))
      (vesting-percentage (if (>= blocks-since-contribution vesting-period)
        basis-points
        (/ (* blocks-since-contribution basis-points) vesting-period)))
      (newly-vested (/ (* unvested-amount vesting-percentage) basis-points))
    )
    (asserts! (> unvested-amount u0) err-insufficient-balance)
    
    (map-set worker-accounts
      { worker: worker }
      (merge worker-account {
        vested-balance: (+ (get vested-balance worker-account) newly-vested),
        unvested-balance: (- unvested-amount newly-vested)
      })
    )
    (ok newly-vested)
  )
)

;; Enroll in health insurance pool
(define-public (enroll-health-insurance (coverage-tier uint))
  (let
    (
      (worker tx-sender)
      (worker-account (unwrap! (map-get? worker-accounts { worker: worker }) err-not-found))
      (health-contribution (get health-pool-contribution worker-account))
    )
    (asserts! (<= coverage-tier u3) err-invalid-amount)
    (asserts! (> health-contribution u0) err-insufficient-balance)
    
    (map-set health-pool-participants
      { worker: worker }
      {
        contribution-amount: health-contribution,
        coverage-tier: coverage-tier,
        enrollment-block: stacks-block-height,
        is-enrolled: true
      }
    )
    (ok true)
  )
)

;; Update worker vesting tier
(define-public (update-vesting-tier (worker principal) (new-tier uint))
  (let
    (
      (worker-account (unwrap! (map-get? worker-accounts { worker: worker }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-tier u3) err-invalid-amount)
    
    (map-set worker-accounts
      { worker: worker }
      (merge worker-account { vesting-tier: new-tier })
    )
    (ok true)
  )
)


;; title: portable-benefits-accumulation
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

