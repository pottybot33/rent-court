;; RentCourt - Blockchain Rental Dispute Arbitration System
;; A decentralized platform for resolving rental disputes between landlords and tenants

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-insufficient-stake (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-already-voted (err u107))
(define-constant err-voting-closed (err u108))
(define-constant err-invalid-dispute-type (err u109))
(define-constant err-deadline-passed (err u110))
(define-constant err-not-assigned (err u111))
(define-constant err-insufficient-balance (err u112))

;; Dispute status codes
(define-constant status-created u1)
(define-constant status-responded u2)
(define-constant status-arbitration u3)
(define-constant status-voting u4)
(define-constant status-resolved u5)
(define-constant status-appealed u6)
(define-constant status-cancelled u7)

;; Dispute types
(define-constant type-deposit u1)
(define-constant type-damage u2)
(define-constant type-rent u3)
(define-constant type-maintenance u4)
(define-constant type-eviction u5)

;; Time periods (in blocks)
(define-constant response-period u1008)    ;; ~7 days
(define-constant evidence-period u2016)    ;; ~14 days
(define-constant voting-period u1008)      ;; ~7 days

;; Financial constants
(define-constant min-arbitrator-stake u100000000)  ;; 100 STX
(define-constant min-dispute-amount u1000000)      ;; 1 STX
(define-constant arbitrator-fee-percentage u5)      ;; 5%
(define-constant appeal-stake-multiplier u2)        ;; 2x original amount

;; Data Variables
(define-data-var dispute-nonce uint u0)
(define-data-var evidence-nonce uint u0)
(define-data-var arbitrator-count uint u0)
(define-data-var total-disputes-resolved uint u0)
(define-data-var platform-fee-pool uint u0)

;; Data Maps

;; Dispute records
(define-map disputes
  uint
  {
    claimant: principal,
    respondent: principal,
    dispute-type: uint,
    amount: uint,
    description: (string-ascii 500),
    status: uint,
    created-at: uint,
    response-deadline: uint,
    evidence-deadline: uint,
    voting-deadline: uint,
    votes-for-claimant: uint,
    votes-for-respondent: uint,
    total-votes: uint,
    verdict: (optional bool),
    resolved-at: (optional uint),
    escrow-amount: uint,
    appeal-count: uint
  }
)

;; Arbitrator records
(define-map arbitrators
  principal
  {
    stake: uint,
    registered-at: uint,
    total-cases: uint,
    cases-resolved: uint,
    reputation-score: uint,
    is-active: bool,
    current-cases: uint,
    total-votes-cast: uint,
    accurate-votes: uint
  }
)

;; Arbitrator assignments per dispute
(define-map dispute-arbitrators
  { dispute-id: uint, arbitrator: principal }
  {
    assigned-at: uint,
    has-voted: bool,
    vote: (optional bool),
    vote-reasoning: (optional (string-ascii 500))
  }
)

;; Evidence submissions
(define-map evidence
  uint
  {
    dispute-id: uint,
    submitter: principal,
    ipfs-hash: (string-ascii 100),
    description: (string-ascii 300),
    submitted-at: uint
  }
)

;; Dispute escrow tracking
(define-map escrow-balances
  uint
  { amount: uint, depositor: principal }
)

;; User statistics
(define-map user-stats
  principal
  {
    disputes-filed: uint,
    disputes-won: uint,
    disputes-lost: uint,
    total-amount-disputed: uint,
    reputation: uint
  }
)

;; Read-only functions

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes dispute-id)
)

(define-read-only (get-arbitrator (arbitrator principal))
  (map-get? arbitrators arbitrator)
)

(define-read-only (get-evidence (evidence-id uint))
  (map-get? evidence evidence-id)
)

(define-read-only (get-arbitrator-assignment (dispute-id uint) (arbitrator principal))
  (map-get? dispute-arbitrators { dispute-id: dispute-id, arbitrator: arbitrator })
)

(define-read-only (get-user-stats (user principal))
  (default-to
    { disputes-filed: u0, disputes-won: u0, disputes-lost: u0, total-amount-disputed: u0, reputation: u100 }
    (map-get? user-stats user)
  )
)

(define-read-only (get-dispute-count)
  (var-get dispute-nonce)
)

(define-read-only (get-arbitrator-count)
  (var-get arbitrator-count)
)

(define-read-only (get-platform-fee-pool)
  (var-get platform-fee-pool)
)

(define-read-only (calculate-arbitrator-fee (amount uint))
  (/ (* amount arbitrator-fee-percentage) u100)
)

(define-read-only (is-arbitrator-assigned (dispute-id uint) (arbitrator principal))
  (is-some (map-get? dispute-arbitrators { dispute-id: dispute-id, arbitrator: arbitrator }))
)

;; Private functions

(define-private (update-user-reputation (user principal) (won bool))
  (let
    (
      (current-stats (get-user-stats user))
      (new-wins (if won (+ (get disputes-won current-stats) u1) (get disputes-won current-stats)))
      (new-losses (if won (get disputes-lost current-stats) (+ (get disputes-lost current-stats) u1)))
      (total-disputes (+ new-wins new-losses))
      (win-rate (if (> total-disputes u0) (/ (* new-wins u100) total-disputes) u50))
    )
    (map-set user-stats user
      (merge current-stats
        {
          disputes-won: new-wins,
          disputes-lost: new-losses,
          reputation: win-rate
        }
      )
    )
  )
)

(define-private (increment-dispute-filed (user principal) (amount uint))
  (let
    (
      (current-stats (get-user-stats user))
    )
    (map-set user-stats user
      (merge current-stats
        {
          disputes-filed: (+ (get disputes-filed current-stats) u1),
          total-amount-disputed: (+ (get total-amount-disputed current-stats) amount)
        }
      )
    )
  )
)

;; Public functions

;; Register as an arbitrator
(define-public (register-arbitrator (stake-amount uint))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (>= stake-amount min-arbitrator-stake) err-insufficient-stake)
    (asserts! (is-none (map-get? arbitrators caller)) err-already-exists)
    
    ;; Transfer stake to contract
    (try! (stx-transfer? stake-amount caller (as-contract tx-sender)))
    
    ;; Register arbitrator
    (map-set arbitrators caller
      {
        stake: stake-amount,
        registered-at: burn-block-height,
        total-cases: u0,
        cases-resolved: u0,
        reputation-score: u100,
        is-active: true,
        current-cases: u0,
        total-votes-cast: u0,
        accurate-votes: u0
      }
    )
    (var-set arbitrator-count (+ (var-get arbitrator-count) u1))
    (ok true)
  )
)

;; Deregister as arbitrator
(define-public (deregister-arbitrator)
  (let
    (
      (caller tx-sender)
      (arbitrator-data (unwrap! (map-get? arbitrators caller) err-not-found))
    )
    (asserts! (get is-active arbitrator-data) err-invalid-status)
    (asserts! (is-eq (get current-cases arbitrator-data) u0) err-invalid-status)
    
    ;; Return stake
    (try! (as-contract (stx-transfer? (get stake arbitrator-data) tx-sender caller)))
    
    ;; Mark as inactive
    (map-set arbitrators caller
      (merge arbitrator-data { is-active: false })
    )
    (ok true)
  )
)

;; Create a new dispute
(define-public (create-dispute (respondent principal) (amount uint) (description (string-ascii 500)) (dispute-type uint))
  (let
    (
      (caller tx-sender)
      (dispute-id (+ (var-get dispute-nonce) u1))
      (current-block burn-block-height)
    )
    (asserts! (not (is-eq caller respondent)) err-unauthorized)
    (asserts! (>= amount min-dispute-amount) err-invalid-amount)
    (asserts! (and (>= dispute-type u1) (<= dispute-type u5)) err-invalid-dispute-type)
    
    ;; Transfer escrow amount to contract
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    
    ;; Create dispute record
    (map-set disputes dispute-id
      {
        claimant: caller,
        respondent: respondent,
        dispute-type: dispute-type,
        amount: amount,
        description: description,
        status: status-created,
        created-at: current-block,
        response-deadline: (+ current-block response-period),
        evidence-deadline: (+ current-block evidence-period),
        voting-deadline: (+ current-block (+ evidence-period voting-period)),
        votes-for-claimant: u0,
        votes-for-respondent: u0,
        total-votes: u0,
        verdict: none,
        resolved-at: none,
        escrow-amount: amount,
        appeal-count: u0
      }
    )
    
    ;; Track escrow
    (map-set escrow-balances dispute-id { amount: amount, depositor: caller })
    
    ;; Update statistics
    (increment-dispute-filed caller amount)
    
    (var-set dispute-nonce dispute-id)
    (ok dispute-id)
  )
)

;; Respondent acknowledges and responds to dispute
(define-public (respond-to-dispute (dispute-id uint) (response (string-ascii 500)))
  (let
    (
      (caller tx-sender)
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
    )
    (asserts! (is-eq caller (get respondent dispute)) err-unauthorized)
    (asserts! (is-eq (get status dispute) status-created) err-invalid-status)
    (asserts! (<= burn-block-height (get response-deadline dispute)) err-deadline-passed)
    
    ;; Update dispute status
    (map-set disputes dispute-id
      (merge dispute { status: status-responded })
    )
    (ok true)
  )
)

;; Submit evidence for a dispute
(define-public (submit-evidence (dispute-id uint) (ipfs-hash (string-ascii 100)) (description (string-ascii 300)))
  (let
    (
      (caller tx-sender)
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
      (evidence-id (+ (var-get evidence-nonce) u1))
    )
    (asserts! (or (is-eq caller (get claimant dispute)) (is-eq caller (get respondent dispute))) err-unauthorized)
    (asserts! (<= burn-block-height (get evidence-deadline dispute)) err-deadline-passed)
    (asserts! (or (is-eq (get status dispute) status-created) (is-eq (get status dispute) status-responded)) err-invalid-status)
    
    ;; Store evidence
    (map-set evidence evidence-id
      {
        dispute-id: dispute-id,
        submitter: caller,
        ipfs-hash: ipfs-hash,
        description: description,
        submitted-at: burn-block-height
      }
    )
    
    (var-set evidence-nonce evidence-id)
    (ok evidence-id)
  )
)

;; Assign arbitrator to dispute
(define-public (assign-arbitrator (dispute-id uint) (arbitrator principal))
  (let
    (
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
      (arbitrator-data (unwrap! (map-get? arbitrators arbitrator) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get is-active arbitrator-data) err-invalid-status)
    (asserts! (is-none (map-get? dispute-arbitrators { dispute-id: dispute-id, arbitrator: arbitrator })) err-already-exists)
    
    ;; Assign arbitrator
    (map-set dispute-arbitrators { dispute-id: dispute-id, arbitrator: arbitrator }
      {
        assigned-at: burn-block-height,
        has-voted: false,
        vote: none,
        vote-reasoning: none
      }
    )
    
    ;; Update arbitrator stats
    (map-set arbitrators arbitrator
      (merge arbitrator-data
        {
          current-cases: (+ (get current-cases arbitrator-data) u1),
          total-cases: (+ (get total-cases arbitrator-data) u1)
        }
      )
    )
    
    ;; Update dispute to arbitration status if not already
    (if (is-eq (get status dispute) status-responded)
      (map-set disputes dispute-id (merge dispute { status: status-arbitration }))
      true
    )
    
    (ok true)
  )
)

;; Cast vote on dispute
(define-public (cast-vote (dispute-id uint) (vote-for-claimant bool) (reasoning (string-ascii 500)))
  (let
    (
      (caller tx-sender)
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
      (assignment (unwrap! (map-get? dispute-arbitrators { dispute-id: dispute-id, arbitrator: caller }) err-not-assigned))
      (arbitrator-data (unwrap! (map-get? arbitrators caller) err-not-found))
    )
    (asserts! (get is-active arbitrator-data) err-invalid-status)
    (asserts! (not (get has-voted assignment)) err-already-voted)
    (asserts! (<= burn-block-height (get voting-deadline dispute)) err-deadline-passed)
    
    ;; Record vote
    (map-set dispute-arbitrators { dispute-id: dispute-id, arbitrator: caller }
      (merge assignment
        {
          has-voted: true,
          vote: (some vote-for-claimant),
          vote-reasoning: (some reasoning)
        }
      )
    )
    
    ;; Update dispute vote counts
    (map-set disputes dispute-id
      (merge dispute
        {
          votes-for-claimant: (if vote-for-claimant (+ (get votes-for-claimant dispute) u1) (get votes-for-claimant dispute)),
          votes-for-respondent: (if vote-for-claimant (get votes-for-respondent dispute) (+ (get votes-for-respondent dispute) u1)),
          total-votes: (+ (get total-votes dispute) u1),
          status: status-voting
        }
      )
    )
    
    ;; Update arbitrator stats
    (map-set arbitrators caller
      (merge arbitrator-data
        {
          total-votes-cast: (+ (get total-votes-cast arbitrator-data) u1)
        }
      )
    )
    
    (ok true)
  )
)

;; Finalize dispute and distribute funds
(define-public (finalize-dispute (dispute-id uint))
  (let
    (
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
      (escrow (unwrap! (map-get? escrow-balances dispute-id) err-not-found))
      (claimant-wins (> (get votes-for-claimant dispute) (get votes-for-respondent dispute)))
      (winner (if claimant-wins (get claimant dispute) (get respondent dispute)))
      (loser (if claimant-wins (get respondent dispute) (get claimant dispute)))
      (total-amount (get escrow-amount dispute))
      (arbitrator-fee (calculate-arbitrator-fee total-amount))
      (winner-amount (- total-amount arbitrator-fee))
    )
    (asserts! (> (get total-votes dispute) u0) err-voting-closed)
    (asserts! (or (is-eq (get status dispute) status-voting) (is-eq (get status dispute) status-arbitration)) err-invalid-status)
    (asserts! (or (is-eq tx-sender contract-owner) (> burn-block-height (get voting-deadline dispute))) err-unauthorized)
    
    ;; Distribute funds to winner
    (try! (as-contract (stx-transfer? winner-amount tx-sender winner)))
    
    ;; Add arbitrator fee to pool
    (var-set platform-fee-pool (+ (var-get platform-fee-pool) arbitrator-fee))
    
    ;; Update dispute
    (map-set disputes dispute-id
      (merge dispute
        {
          status: status-resolved,
          verdict: (some claimant-wins),
          resolved-at: (some burn-block-height)
        }
      )
    )
    
    ;; Update reputations
    (update-user-reputation (get claimant dispute) claimant-wins)
    (update-user-reputation (get respondent dispute) (not claimant-wins))
    
    ;; Update statistics
    (var-set total-disputes-resolved (+ (var-get total-disputes-resolved) u1))
    
    (ok claimant-wins)
  )
)

;; Withdraw arbitrator rewards
(define-public (withdraw-arbitrator-rewards)
  (let
    (
      (caller tx-sender)
      (arbitrator-data (unwrap! (map-get? arbitrators caller) err-not-found))
      (pool-balance (var-get platform-fee-pool))
      (total-arbitrators (var-get arbitrator-count))
      (share (if (> total-arbitrators u0) (/ pool-balance total-arbitrators) u0))
    )
    (asserts! (get is-active arbitrator-data) err-invalid-status)
    (asserts! (> share u0) err-insufficient-balance)
    (asserts! (> (get cases-resolved arbitrator-data) u0) err-unauthorized)
    
    ;; Transfer reward
    (try! (as-contract (stx-transfer? share tx-sender caller)))
    
    ;; Update pool
    (var-set platform-fee-pool (- pool-balance share))
    
    (ok share)
  )
)

;; Cancel dispute (only by claimant before response)
(define-public (cancel-dispute (dispute-id uint))
  (let
    (
      (caller tx-sender)
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
    )
    (asserts! (is-eq caller (get claimant dispute)) err-unauthorized)
    (asserts! (is-eq (get status dispute) status-created) err-invalid-status)
    
    ;; Refund escrow
    (try! (as-contract (stx-transfer? (get escrow-amount dispute) tx-sender caller)))
    
    ;; Update status
    (map-set disputes dispute-id
      (merge dispute { status: status-cancelled })
    )
    
    (ok true)
  )
)

;; Appeal a resolved dispute
(define-public (appeal-dispute (dispute-id uint))
  (let
    (
      (caller tx-sender)
      (dispute (unwrap! (map-get? disputes dispute-id) err-not-found))
      (appeal-stake (* (get amount dispute) appeal-stake-multiplier))
    )
    (asserts! (is-eq (get status dispute) status-resolved) err-invalid-status)
    (asserts! (or (is-eq caller (get claimant dispute)) (is-eq caller (get respondent dispute))) err-unauthorized)
    (asserts! (< (get appeal-count dispute) u2) err-invalid-status)
    
    ;; Transfer appeal stake
    (try! (stx-transfer? appeal-stake caller (as-contract tx-sender)))
    
    ;; Update dispute
    (map-set disputes dispute-id
      (merge dispute
        {
          status: status-appealed,
          appeal-count: (+ (get appeal-count dispute) u1),
          votes-for-claimant: u0,
          votes-for-respondent: u0,
          total-votes: u0,
          voting-deadline: (+ burn-block-height voting-period)
        }
      )
    )
    
    (ok true)
  )
)

;; title: rent-court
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

