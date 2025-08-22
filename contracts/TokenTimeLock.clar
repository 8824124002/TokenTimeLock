;; Token Time Lock Contract
;; A smart contract for creating time-locked token transfers with release schedules

;; Define the fungible token for time-locked transfers
(define-fungible-token locked-token)

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-authorized (err u201))
(define-constant err-invalid-amount (err u202))
(define-constant err-lock-not-found (err u203))
(define-constant err-tokens-still-locked (err u204))
(define-constant err-invalid-unlock-time (err u205))

;; Data structures
(define-map token-locks
  { lock-id: uint }
  {
    beneficiary: principal,
    amount: uint,
    unlock-block: uint,
    is-released: bool,
    created-at: uint
  }
)

;; Variables
(define-data-var next-lock-id uint u1)
(define-data-var total-locked-tokens uint u0)

;; Function 1: Create a time-locked token transfer
(define-public (create-time-lock (beneficiary principal) (amount uint) (unlock-block uint))
  (let (
    (lock-id (var-get next-lock-id))
    (current-block stacks-block-height)
  )
    (begin
      ;; Validate inputs
      (asserts! (> amount u0) err-invalid-amount)
      (asserts! (> unlock-block current-block) err-invalid-unlock-time)
      
      ;; Transfer tokens to contract for locking
      (try! (ft-mint? locked-token amount (as-contract tx-sender)))
      
      ;; Create the lock record
      (map-set token-locks
        { lock-id: lock-id }
        {
          beneficiary: beneficiary,
          amount: amount,
          unlock-block: unlock-block,
          is-released: false,
          created-at: current-block
        }
      )
      
      ;; Update counters
      (var-set next-lock-id (+ lock-id u1))
      (var-set total-locked-tokens (+ (var-get total-locked-tokens) amount))
      
      (ok lock-id)
    )
  )
)

;; Function 2: Release time-locked tokens when unlock block is reached
(define-public (release-locked-tokens (lock-id uint))
  (let (
    (lock-info (unwrap! (map-get? token-locks { lock-id: lock-id }) err-lock-not-found))
    (current-block stacks-block-height)
  )
    (begin
      ;; Validate the lock exists and conditions are met
      (asserts! (not (get is-released lock-info)) err-tokens-still-locked)
      (asserts! (>= current-block (get unlock-block lock-info)) err-tokens-still-locked)
      (asserts! (is-eq tx-sender (get beneficiary lock-info)) err-not-authorized)
      
      ;; Transfer tokens to beneficiary
      (try! (as-contract (ft-transfer? locked-token (get amount lock-info) tx-sender (get beneficiary lock-info))))
      
      ;; Mark as released
      (map-set token-locks
        { lock-id: lock-id }
        (merge lock-info { is-released: true })
      )
      
      ;; Update total locked tokens
      (var-set total-locked-tokens (- (var-get total-locked-tokens) (get amount lock-info)))
      
      (ok (get amount lock-info))
    )
  )
)

;; Read-only functions for querying lock information
(define-read-only (get-lock-info (lock-id uint))
  (ok (map-get? token-locks { lock-id: lock-id }))
)

(define-read-only (get-total-locked-tokens)
  (ok (var-get total-locked-tokens))
)

(define-read-only (get-next-lock-id)
  (ok (var-get next-lock-id))
)