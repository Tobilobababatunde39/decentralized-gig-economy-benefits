;; Benefit Utilization and Claims Contract
;; Manages benefit withdrawals, claims processing, and time-off scheduling

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-insufficient-balance (err u203))
(define-constant err-invalid-amount (err u204))
(define-constant err-claim-pending (err u205))
(define-constant err-claim-denied (err u206))
(define-constant err-not-enrolled (err u207))
(define-constant err-unauthorized (err u208))
(define-constant err-invalid-claim-type (err u209))
(define-constant err-time-off-conflict (err u210))

;; Claim types
(define-constant claim-type-health u1)
(define-constant claim-type-disability u2)
(define-constant claim-type-time-off u3)
(define-constant claim-type-emergency u4)
(define-constant claim-type-retirement u5)

;; Claim statuses
(define-constant status-pending u1)
(define-constant status-approved u2)
(define-constant status-denied u3)
(define-constant status-paid u4)

;; Maximum emergency loan percentage (50%)
(define-constant max-emergency-loan-rate u5000)
(define-constant basis-points u10000)

;; Data Variables
(define-data-var total-claims-processed uint u0)
(define-data-var total-benefits-paid uint u0)
(define-data-var claim-id-nonce uint u0)
(define-data-var time-off-id-nonce uint u0)

;; Data Maps

;; Claims registry
(define-map benefit-claims
  { claim-id: uint }
  {
    worker: principal,
    claim-type: uint,
    amount-requested: uint,
    amount-approved: uint,
    submission-block: uint,
    resolution-block: uint,
    status: uint,
    notes: (string-ascii 200)
  }
)

;; Worker claims history
(define-map worker-claims
  { worker: principal, claim-id: uint }
  {
    claim-type: uint,
    amount: uint,
    status: uint,
    submission-block: uint
  }
)

;; Time-off schedules
(define-map time-off-requests
  { time-off-id: uint }
  {
    worker: principal,
    start-block: uint,
    end-block: uint,
    income-replacement-rate: uint,
    total-replacement-amount: uint,
    is-approved: bool,
    is-paid: bool
  }
)

;; Worker time-off balances
(define-map time-off-balances
  { worker: principal }
  {
    available-balance: uint,
    used-balance: uint,
    pending-requests: uint
  }
)

;; Emergency loans
(define-map emergency-loans
  { worker: principal, loan-id: uint }
  {
    principal-amount: uint,
    remaining-balance: uint,
    disbursement-block: uint,
    repayment-rate: uint,
    is-active: bool
  }
)

;; Disability claims
(define-map disability-claims
  { worker: principal, claim-id: uint }
  {
    start-block: uint,
    estimated-duration: uint,
    monthly-benefit: uint,
    total-paid: uint,
    is-active: bool,
    medical-verification: bool
  }
)

;; Health insurance claims
(define-map health-insurance-claims
  { claim-id: uint }
  {
    worker: principal,
    provider: (string-ascii 100),
    service-date: uint,
    claim-amount: uint,
    approved-amount: uint,
    status: uint
  }
)

;; Retirement distributions
(define-map retirement-distributions
  { worker: principal }
  {
    total-balance: uint,
    distribution-start-block: uint,
    monthly-distribution: uint,
    total-distributed: uint,
    is-active: bool
  }
)

;; Read-only functions

(define-read-only (get-claim-info (claim-id uint))
  (map-get? benefit-claims { claim-id: claim-id })
)

(define-read-only (get-worker-claim (worker principal) (claim-id uint))
  (map-get? worker-claims { worker: worker, claim-id: claim-id })
)

(define-read-only (get-time-off-balance (worker principal))
  (map-get? time-off-balances { worker: worker })
)

(define-read-only (get-time-off-request (time-off-id uint))
  (map-get? time-off-requests { time-off-id: time-off-id })
)

(define-read-only (get-total-claims-processed)
  (ok (var-get total-claims-processed))
)

(define-read-only (get-total-benefits-paid)
  (ok (var-get total-benefits-paid))
)

(define-read-only (get-emergency-loan (worker principal) (loan-id uint))
  (map-get? emergency-loans { worker: worker, loan-id: loan-id })
)

;; Public functions

;; Submit a benefit claim
(define-public (submit-claim (claim-type uint) (amount uint) (notes (string-ascii 200)))
  (let
    (
      (worker tx-sender)
      (new-claim-id (+ (var-get claim-id-nonce) u1))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= claim-type claim-type-retirement) err-invalid-claim-type)
    
    ;; Create claim record
    (map-set benefit-claims
      { claim-id: new-claim-id }
      {
        worker: worker,
        claim-type: claim-type,
        amount-requested: amount,
        amount-approved: u0,
        submission-block: stacks-block-height,
        resolution-block: u0,
        status: status-pending,
        notes: notes
      }
    )
    
    ;; Add to worker's claim history
    (map-set worker-claims
      { worker: worker, claim-id: new-claim-id }
      {
        claim-type: claim-type,
        amount: amount,
        status: status-pending,
        submission-block: stacks-block-height
      }
    )
    
    (var-set claim-id-nonce new-claim-id)
    (ok new-claim-id)
  )
)

;; Approve or deny a claim
(define-public (process-claim (claim-id uint) (approved bool) (approved-amount uint))
  (let
    (
      (claim (unwrap! (map-get? benefit-claims { claim-id: claim-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status claim) status-pending) err-claim-pending)
    
    (map-set benefit-claims
      { claim-id: claim-id }
      (merge claim {
        amount-approved: (if approved approved-amount u0),
        resolution-block: stacks-block-height,
        status: (if approved status-approved status-denied)
      })
    )
    
    ;; Update worker claim history
    (map-set worker-claims
      { worker: (get worker claim), claim-id: claim-id }
      {
        claim-type: (get claim-type claim),
        amount: approved-amount,
        status: (if approved status-approved status-denied),
        submission-block: (get submission-block claim)
      }
    )
    
    (var-set total-claims-processed (+ (var-get total-claims-processed) u1))
    (ok approved)
  )
)

;; Request time off with income replacement
(define-public (request-time-off (start-block uint) (end-block uint) (replacement-rate uint))
  (let
    (
      (worker tx-sender)
      (new-time-off-id (+ (var-get time-off-id-nonce) u1))
      (duration (- end-block start-block))
      (time-off-balance (default-to 
        { available-balance: u0, used-balance: u0, pending-requests: u0 }
        (map-get? time-off-balances { worker: worker })))
    )
    (asserts! (> duration u0) err-invalid-amount)
    (asserts! (<= replacement-rate basis-points) err-invalid-amount)
    (asserts! (> (get available-balance time-off-balance) u0) err-insufficient-balance)
    
    (map-set time-off-requests
      { time-off-id: new-time-off-id }
      {
        worker: worker,
        start-block: start-block,
        end-block: end-block,
        income-replacement-rate: replacement-rate,
        total-replacement-amount: u0,
        is-approved: false,
        is-paid: false
      }
    )
    
    (map-set time-off-balances
      { worker: worker }
      (merge time-off-balance {
        pending-requests: (+ (get pending-requests time-off-balance) u1)
      })
    )
    
    (var-set time-off-id-nonce new-time-off-id)
    (ok new-time-off-id)
  )
)

;; Approve time-off request
(define-public (approve-time-off (time-off-id uint) (replacement-amount uint))
  (let
    (
      (request (unwrap! (map-get? time-off-requests { time-off-id: time-off-id }) err-not-found))
      (worker (get worker request))
      (balance (unwrap! (map-get? time-off-balances { worker: worker }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get is-approved request)) err-already-exists)
    
    (map-set time-off-requests
      { time-off-id: time-off-id }
      (merge request {
        total-replacement-amount: replacement-amount,
        is-approved: true
      })
    )
    
    (map-set time-off-balances
      { worker: worker }
      (merge balance {
        available-balance: (- (get available-balance balance) replacement-amount),
        pending-requests: (- (get pending-requests balance) u1)
      })
    )
    
    (ok true)
  )
)

;; Request emergency fund loan
(define-public (request-emergency-loan (amount uint) (repayment-rate uint))
  (let
    (
      (worker tx-sender)
      (loan-id u1)
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= repayment-rate u1000) err-invalid-amount)
    
    (map-set emergency-loans
      { worker: worker, loan-id: loan-id }
      {
        principal-amount: amount,
        remaining-balance: amount,
        disbursement-block: stacks-block-height,
        repayment-rate: repayment-rate,
        is-active: true
      }
    )
    
    (ok loan-id)
  )
)

;; Submit disability claim
(define-public (submit-disability-claim (duration uint) (monthly-benefit uint))
  (let
    (
      (worker tx-sender)
      (claim-id (+ (var-get claim-id-nonce) u1))
    )
    (asserts! (> duration u0) err-invalid-amount)
    (asserts! (> monthly-benefit u0) err-invalid-amount)
    
    (map-set disability-claims
      { worker: worker, claim-id: claim-id }
      {
        start-block: stacks-block-height,
        estimated-duration: duration,
        monthly-benefit: monthly-benefit,
        total-paid: u0,
        is-active: true,
        medical-verification: false
      }
    )
    
    (var-set claim-id-nonce claim-id)
    (ok claim-id)
  )
)

;; Submit health insurance claim
(define-public (submit-health-claim (provider (string-ascii 100)) (service-date uint) (claim-amount uint))
  (let
    (
      (worker tx-sender)
      (new-claim-id (+ (var-get claim-id-nonce) u1))
    )
    (asserts! (> claim-amount u0) err-invalid-amount)
    
    (map-set health-insurance-claims
      { claim-id: new-claim-id }
      {
        worker: worker,
        provider: provider,
        service-date: service-date,
        claim-amount: claim-amount,
        approved-amount: u0,
        status: status-pending
      }
    )
    
    (var-set claim-id-nonce new-claim-id)
    (ok new-claim-id)
  )
)

;; Process health insurance claim
(define-public (process-health-claim (claim-id uint) (approved-amount uint) (approved bool))
  (let
    (
      (claim (unwrap! (map-get? health-insurance-claims { claim-id: claim-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status claim) status-pending) err-claim-pending)
    
    (map-set health-insurance-claims
      { claim-id: claim-id }
      (merge claim {
        approved-amount: approved-amount,
        status: (if approved status-approved status-denied)
      })
    )
    
    (if approved
      (var-set total-benefits-paid (+ (var-get total-benefits-paid) approved-amount))
      true
    )
    
    (ok approved)
  )
)

;; Initialize retirement distribution
(define-public (initialize-retirement (monthly-amount uint))
  (let
    (
      (worker tx-sender)
    )
    (asserts! (> monthly-amount u0) err-invalid-amount)
    (asserts! (is-none (map-get? retirement-distributions { worker: worker })) err-already-exists)
    
    (map-set retirement-distributions
      { worker: worker }
      {
        total-balance: u0,
        distribution-start-block: stacks-block-height,
        monthly-distribution: monthly-amount,
        total-distributed: u0,
        is-active: true
      }
    )
    
    (ok true)
  )
)

;; Process retirement withdrawal
(define-public (process-retirement-withdrawal (worker principal) (amount uint))
  (let
    (
      (distribution (unwrap! (map-get? retirement-distributions { worker: worker }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get is-active distribution) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set retirement-distributions
      { worker: worker }
      (merge distribution {
        total-distributed: (+ (get total-distributed distribution) amount)
      })
    )
    
    (var-set total-benefits-paid (+ (var-get total-benefits-paid) amount))
    (ok amount)
  )
)


;; title: benefit-utilization-and-claims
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

