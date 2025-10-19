;; Bitcoin Savings Protocol - Robust Savings Contract

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-balance (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-account-exists (err u103))
(define-constant err-account-not-found (err u104))
(define-constant err-withdrawal-locked (err u105))
(define-constant err-goal-not-met (err u106))
(define-constant err-invalid-lock-period (err u107))
(define-constant err-transfer-failed (err u108))
(define-constant err-already-withdrawn (err u109))

(define-constant min-deposit u1000000) ;; 1 STX minimum
(define-constant max-lock-period u52560000) ;; ~10 years in blocks
(define-constant reward-rate u5) ;; 5% annual reward

;; Data Variables
(define-data-var total-savings uint u0)
(define-data-var total-accounts uint u0)
(define-data-var protocol-fee uint u2) ;; 2% fee
(define-data-var emergency-pause bool false)

;; Data Maps
(define-map savings-accounts
  principal
  {
    balance: uint,
    goal-amount: uint,
    lock-until: uint,
    created-at: uint,
    last-deposit: uint,
    total-deposited: uint,
    reward-accumulated: uint,
    withdrawn: bool
  }
)

(define-map account-milestones
  principal
  {
    milestone-25: bool,
    milestone-50: bool,
    milestone-75: bool,
    milestone-100: bool
  }
)

(define-map withdrawal-history
  {account: principal, timestamp: uint}
  {amount: uint, reward: uint}
)

;; Read-only functions
(define-read-only (get-account (account principal))
  (map-get? savings-accounts account)
)

(define-read-only (get-balance (account principal))
  (default-to u0 (get balance (map-get? savings-accounts account)))
)

(define-read-only (get-total-savings)
  (var-get total-savings)
)

(define-read-only (get-total-accounts)
  (var-get total-accounts)
)

(define-read-only (get-protocol-fee)
  (var-get protocol-fee)
)

(define-read-only (is-paused)
  (var-get emergency-pause)
)

(define-read-only (calculate-reward (account principal))
  (let (
    (acct (unwrap! (map-get? savings-accounts account) u0))
    (balance (get balance acct))
    (blocks-passed (- block-height (get last-deposit acct)))
    (annual-blocks u52560)
  )
    (/ (* (* balance reward-rate) blocks-passed) (* annual-blocks u100))
  )
)

(define-read-only (is-goal-reached (account principal))
  (let ((acct (unwrap! (map-get? savings-accounts account) false)))
    (>= (get balance acct) (get goal-amount acct))
  )
)

(define-read-only (can-withdraw (account principal))
  (let ((acct (unwrap! (map-get? savings-accounts account) false)))
    (and 
      (>= block-height (get lock-until acct))
      (not (get withdrawn acct))
    )
  )
)

(define-read-only (get-milestones (account principal))
  (map-get? account-milestones account)
)

;; Private functions
(define-private (update-milestones (account principal))
  (let (
    (acct (unwrap! (map-get? savings-accounts account) false))
    (progress (/ (* (get balance acct) u100) (get goal-amount acct)))
  )
    (map-set account-milestones account {
      milestone-25: (>= progress u25),
      milestone-50: (>= progress u50),
      milestone-75: (>= progress u75),
      milestone-100: (>= progress u100)
    })
    true
  )
)

(define-private (apply-fee (amount uint))
  (let ((fee (/ (* amount (var-get protocol-fee)) u100)))
    {fee: fee, net: (- amount fee)}
  )
)

;; Public functions
(define-public (create-account (goal-amount uint) (lock-blocks uint))
  (let (
    (account tx-sender)
    (existing (map-get? savings-accounts account))
  )
    (asserts! (not (var-get emergency-pause)) err-owner-only)
    (asserts! (is-none existing) err-account-exists)
    (asserts! (> goal-amount min-deposit) err-invalid-amount)
    (asserts! (<= lock-blocks max-lock-period) err-invalid-lock-period)
    
    (map-set savings-accounts account {
      balance: u0,
      goal-amount: goal-amount,
      lock-until: (+ block-height lock-blocks),
      created-at: block-height,
      last-deposit: block-height,
      total-deposited: u0,
      reward-accumulated: u0,
      withdrawn: false
    })
    
    (map-set account-milestones account {
      milestone-25: false,
      milestone-50: false,
      milestone-75: false,
      milestone-100: false
    })
    
    (var-set total-accounts (+ (var-get total-accounts) u1))
    (ok true)
  )
)

(define-public (deposit (amount uint))
  (let (
    (account tx-sender)
    (acct (unwrap! (map-get? savings-accounts account) err-account-not-found))
    (reward (calculate-reward account))
    (new-balance (+ (+ (get balance acct) amount) reward))
  )
    (asserts! (not (var-get emergency-pause)) err-owner-only)
    (asserts! (>= amount min-deposit) err-invalid-amount)
    (asserts! (not (get withdrawn acct)) err-already-withdrawn)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set savings-accounts account (merge acct {
      balance: new-balance,
      last-deposit: block-height,
      total-deposited: (+ (get total-deposited acct) amount),
      reward-accumulated: (+ (get reward-accumulated acct) reward)
    }))
    
    (update-milestones account)
    (var-set total-savings (+ (var-get total-savings) amount))
    (ok new-balance)
  )
)

(define-public (withdraw)
  (let (
    (account tx-sender)
    (acct (unwrap! (map-get? savings-accounts account) err-account-not-found))
    (reward (calculate-reward account))
    (total-amount (+ (get balance acct) reward))
    (fee-calc (apply-fee total-amount))
    (net-amount (get net fee-calc))
  )
    (asserts! (not (var-get emergency-pause)) err-owner-only)
    (asserts! (>= block-height (get lock-until acct)) err-withdrawal-locked)
    (asserts! (not (get withdrawn acct)) err-already-withdrawn)
    (asserts! (> total-amount u0) err-insufficient-balance)
    
    (try! (as-contract (stx-transfer? net-amount tx-sender account)))
    
    (map-set savings-accounts account (merge acct {
      balance: u0,
      reward-accumulated: (+ (get reward-accumulated acct) reward),
      withdrawn: true
    }))
    
    (map-set withdrawal-history {account: account, timestamp: block-height}
      {amount: (get balance acct), reward: reward}
    )
    
    (var-set total-savings (- (var-get total-savings) (get balance acct)))
    (ok net-amount)
  )
)

(define-public (emergency-withdraw)
  (let (
    (account tx-sender)
    (acct (unwrap! (map-get? savings-accounts account) err-account-not-found))
    (balance (get balance acct))
    (penalty (/ (* balance u10) u100)) ;; 10% penalty
    (withdraw-amount (- balance penalty))
  )
    (asserts! (not (var-get emergency-pause)) err-owner-only)
    (asserts! (> balance u0) err-insufficient-balance)
    (asserts! (not (get withdrawn acct)) err-already-withdrawn)
    
    (try! (as-contract (stx-transfer? withdraw-amount tx-sender account)))
    
    (map-set savings-accounts account (merge acct {
      balance: u0,
      withdrawn: true
    }))
    
    (var-set total-savings (- (var-get total-savings) balance))
    (ok withdraw-amount)
  )
)

(define-public (extend-lock (additional-blocks uint))
  (let (
    (account tx-sender)
    (acct (unwrap! (map-get? savings-accounts account) err-account-not-found))
    (new-lock (+ (get lock-until acct) additional-blocks))
  )
    (asserts! (not (var-get emergency-pause)) err-owner-only)
    (asserts! (<= (- new-lock block-height) max-lock-period) err-invalid-lock-period)
    (asserts! (not (get withdrawn acct)) err-already-withdrawn)
    
    (map-set savings-accounts account (merge acct {lock-until: new-lock}))
    (ok new-lock)
  )
)

;; Admin functions
(define-public (set-protocol-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-amount)
    (var-set protocol-fee new-fee)
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set emergency-pause (not (var-get emergency-pause)))
    (ok (var-get emergency-pause))
  )
)

(define-public (collect-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (ok amount)
  )
)