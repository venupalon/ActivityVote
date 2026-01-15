;; title: ActivityVote
;; version: 1.0.0
;; summary: Decentralized decision platform for group activity planning
;; description: Enables preference voting and democratic activity funding for group entertainment choices

;; ==========================================
;; Constants
;; ==========================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ACTIVITY-NOT-FOUND (err u101))
(define-constant ERR-ACTIVITY-ALREADY-EXISTS (err u102))
(define-constant ERR-VOTING-CLOSED (err u103))
(define-constant ERR-VOTING-STILL-OPEN (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-INSUFFICIENT-FUNDS (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-ACTIVITY-NOT-FUNDED (err u108))
(define-constant ERR-ACTIVITY-ALREADY-EXECUTED (err u109))
(define-constant ERR-GROUP-NOT-FOUND (err u110))
(define-constant ERR-NOT-GROUP-MEMBER (err u111))
(define-constant ERR-INVALID-PREFERENCE (err u112))
(define-constant ERR-GROUP-ALREADY-EXISTS (err u113))

;; Activity status constants
(define-constant STATUS-PROPOSED u0)
(define-constant STATUS-VOTING u1)
(define-constant STATUS-FUNDED u2)
(define-constant STATUS-EXECUTED u3)
(define-constant STATUS-CANCELLED u4)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Maximum preference score (1-5 scale)
(define-constant MAX-PREFERENCE-SCORE u5)

;; ==========================================
;; Data Variables
;; ==========================================

;; Counter for activity IDs
(define-data-var activity-id-counter uint u0)

;; Counter for group IDs
(define-data-var group-id-counter uint u0)

;; Platform fee percentage (in basis points, e.g., 100 = 1%)
(define-data-var platform-fee-bps uint u100)

;; ==========================================
;; Data Maps
;; ==========================================

;; Groups for organizing voters
(define-map groups
  { group-id: uint }
  {
    name: (string-ascii 64),
    creator: principal,
    member-count: uint,
    created-at: uint,
    is-active: bool
  }
)

;; Group membership
(define-map group-members
  { group-id: uint, member: principal }
  { joined-at: uint, is-active: bool }
)

;; Activities that can be voted on
(define-map activities
  { activity-id: uint }
  {
    group-id: uint,
    title: (string-ascii 128),
    description: (string-ascii 256),
    proposer: principal,
    funding-goal: uint,
    current-funding: uint,
    status: uint,
    vote-count: uint,
    total-preference-score: uint,
    voting-deadline: uint,
    created-at: uint
  }
)

;; Individual votes with preference scores
(define-map votes
  { activity-id: uint, voter: principal }
  { preference-score: uint, voted-at: uint }
)

;; Funding contributions
(define-map contributions
  { activity-id: uint, contributor: principal }
  { amount: uint, contributed-at: uint }
)

;; Track activities per group
(define-map group-activities
  { group-id: uint, activity-index: uint }
  { activity-id: uint }
)

;; Counter for activities per group
(define-map group-activity-count
  { group-id: uint }
  { count: uint }
)

;; ==========================================
;; Private Functions
;; ==========================================

;; Check if caller is group member
(define-private (is-group-member (group-id uint) (user principal))
  (match (map-get? group-members { group-id: group-id, member: user })
    member-data (get is-active member-data)
    false
  )
)

;; Check if activity exists
(define-private (activity-exists (activity-id uint))
  (is-some (map-get? activities { activity-id: activity-id }))
)

;; Check if group exists
(define-private (group-exists (group-id uint))
  (is-some (map-get? groups { group-id: group-id }))
)

;; Calculate average preference score
(define-private (calculate-average-score (total-score uint) (vote-count uint))
  (if (> vote-count u0)
    (/ total-score vote-count)
    u0
  )
)

;; ==========================================
;; Public Functions - Group Management
;; ==========================================

;; Create a new group
(define-public (create-group (name (string-ascii 64)))
  (let
    (
      (new-group-id (+ (var-get group-id-counter) u1))
    )
    ;; Create the group
    (map-set groups
      { group-id: new-group-id }
      {
        name: name,
        creator: tx-sender,
        member-count: u1,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    ;; Add creator as first member
    (map-set group-members
      { group-id: new-group-id, member: tx-sender }
      { joined-at: stacks-block-height, is-active: true }
    )
    ;; Initialize activity count for group
    (map-set group-activity-count
      { group-id: new-group-id }
      { count: u0 }
    )
    ;; Update counter
    (var-set group-id-counter new-group-id)
    (ok new-group-id)
  )
)

;; Join an existing group
(define-public (join-group (group-id uint))
  (let
    (
      (group-data (unwrap! (map-get? groups { group-id: group-id }) ERR-GROUP-NOT-FOUND))
    )
    ;; Check if already a member
    (asserts! (not (is-group-member group-id tx-sender)) ERR-ACTIVITY-ALREADY-EXISTS)
    ;; Add member
    (map-set group-members
      { group-id: group-id, member: tx-sender }
      { joined-at: stacks-block-height, is-active: true }
    )
    ;; Update member count
    (map-set groups
      { group-id: group-id }
      (merge group-data { member-count: (+ (get member-count group-data) u1) })
    )
    (ok true)
  )
)

;; Leave a group
(define-public (leave-group (group-id uint))
  (let
    (
      (group-data (unwrap! (map-get? groups { group-id: group-id }) ERR-GROUP-NOT-FOUND))
      (member-data (unwrap! (map-get? group-members { group-id: group-id, member: tx-sender }) ERR-NOT-GROUP-MEMBER))
    )
    ;; Deactivate membership
    (map-set group-members
      { group-id: group-id, member: tx-sender }
      (merge member-data { is-active: false })
    )
    ;; Update member count
    (map-set groups
      { group-id: group-id }
      (merge group-data { member-count: (- (get member-count group-data) u1) })
    )
    (ok true)
  )
)

;; ==========================================
;; Public Functions - Activity Management
;; ==========================================

;; Propose a new activity
(define-public (propose-activity
  (group-id uint)
  (title (string-ascii 128))
  (description (string-ascii 256))
  (funding-goal uint)
  (voting-duration uint)
)
  (let
    (
      (new-activity-id (+ (var-get activity-id-counter) u1))
      (current-count (default-to { count: u0 } (map-get? group-activity-count { group-id: group-id })))
    )
    ;; Verify group exists
    (asserts! (group-exists group-id) ERR-GROUP-NOT-FOUND)
    ;; Verify caller is group member
    (asserts! (is-group-member group-id tx-sender) ERR-NOT-GROUP-MEMBER)
    ;; Create activity
    (map-set activities
      { activity-id: new-activity-id }
      {
        group-id: group-id,
        title: title,
        description: description,
        proposer: tx-sender,
        funding-goal: funding-goal,
        current-funding: u0,
        status: STATUS-VOTING,
        vote-count: u0,
        total-preference-score: u0,
        voting-deadline: (+ stacks-block-height voting-duration),
        created-at: stacks-block-height
      }
    )
    ;; Track activity in group
    (map-set group-activities
      { group-id: group-id, activity-index: (get count current-count) }
      { activity-id: new-activity-id }
    )
    ;; Update group activity count
    (map-set group-activity-count
      { group-id: group-id }
      { count: (+ (get count current-count) u1) }
    )
    ;; Update global counter
    (var-set activity-id-counter new-activity-id)
    (ok new-activity-id)
  )
)

;; Vote on an activity with preference score (1-5)
(define-public (vote-on-activity (activity-id uint) (preference-score uint))
  (let
    (
      (activity-data (unwrap! (map-get? activities { activity-id: activity-id }) ERR-ACTIVITY-NOT-FOUND))
      (group-id (get group-id activity-data))
    )
    ;; Verify caller is group member
    (asserts! (is-group-member group-id tx-sender) ERR-NOT-GROUP-MEMBER)
    ;; Verify voting is still open
    (asserts! (is-eq (get status activity-data) STATUS-VOTING) ERR-VOTING-CLOSED)
    (asserts! (<= stacks-block-height (get voting-deadline activity-data)) ERR-VOTING-CLOSED)
    ;; Verify not already voted
    (asserts! (is-none (map-get? votes { activity-id: activity-id, voter: tx-sender })) ERR-ALREADY-VOTED)
    ;; Verify valid preference score (1-5)
    (asserts! (and (>= preference-score u1) (<= preference-score MAX-PREFERENCE-SCORE)) ERR-INVALID-PREFERENCE)
    ;; Record vote
    (map-set votes
      { activity-id: activity-id, voter: tx-sender }
      { preference-score: preference-score, voted-at: stacks-block-height }
    )
    ;; Update activity vote counts
    (map-set activities
      { activity-id: activity-id }
      (merge activity-data {
        vote-count: (+ (get vote-count activity-data) u1),
        total-preference-score: (+ (get total-preference-score activity-data) preference-score)
      })
    )
    (ok true)
  )
)

;; Fund an activity
(define-public (fund-activity (activity-id uint) (amount uint))
  (let
    (
      (activity-data (unwrap! (map-get? activities { activity-id: activity-id }) ERR-ACTIVITY-NOT-FOUND))
      (group-id (get group-id activity-data))
      (existing-contribution (default-to { amount: u0, contributed-at: u0 }
        (map-get? contributions { activity-id: activity-id, contributor: tx-sender })))
      (new-funding (+ (get current-funding activity-data) amount))
    )
    ;; Verify valid amount
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    ;; Verify caller is group member
    (asserts! (is-group-member group-id tx-sender) ERR-NOT-GROUP-MEMBER)
    ;; Verify activity is in fundable state (voting or funded status)
    (asserts! (or (is-eq (get status activity-data) STATUS-VOTING)
                  (is-eq (get status activity-data) STATUS-FUNDED)) ERR-VOTING-CLOSED)
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    ;; Update contribution record
    (map-set contributions
      { activity-id: activity-id, contributor: tx-sender }
      {
        amount: (+ (get amount existing-contribution) amount),
        contributed-at: stacks-block-height
      }
    )
    ;; Update activity funding
    (map-set activities
      { activity-id: activity-id }
      (merge activity-data {
        current-funding: new-funding,
        status: (if (>= new-funding (get funding-goal activity-data))
                  STATUS-FUNDED
                  (get status activity-data))
      })
    )
    (ok true)
  )
)

;; Finalize voting and determine if activity proceeds
(define-public (finalize-voting (activity-id uint))
  (let
    (
      (activity-data (unwrap! (map-get? activities { activity-id: activity-id }) ERR-ACTIVITY-NOT-FOUND))
      (avg-score (calculate-average-score
                   (get total-preference-score activity-data)
                   (get vote-count activity-data)))
    )
    ;; Verify voting period has ended
    (asserts! (> stacks-block-height (get voting-deadline activity-data)) ERR-VOTING-STILL-OPEN)
    ;; Verify still in voting status
    (asserts! (is-eq (get status activity-data) STATUS-VOTING) ERR-VOTING-CLOSED)
    ;; Update status based on voting results
    ;; Activity proceeds if average score >= 3 (majority positive preference)
    (map-set activities
      { activity-id: activity-id }
      (merge activity-data {
        status: (if (and (> (get vote-count activity-data) u0) (>= avg-score u3))
                  STATUS-FUNDED
                  STATUS-CANCELLED)
      })
    )
    (ok avg-score)
  )
)

;; Execute a funded activity (release funds to proposer)
(define-public (execute-activity (activity-id uint))
  (let
    (
      (activity-data (unwrap! (map-get? activities { activity-id: activity-id }) ERR-ACTIVITY-NOT-FOUND))
      (funding-amount (get current-funding activity-data))
      (fee-amount (/ (* funding-amount (var-get platform-fee-bps)) u10000))
      (payout-amount (- funding-amount fee-amount))
    )
    ;; Verify activity is funded
    (asserts! (is-eq (get status activity-data) STATUS-FUNDED) ERR-ACTIVITY-NOT-FUNDED)
    ;; Verify funding goal is met
    (asserts! (>= (get current-funding activity-data) (get funding-goal activity-data)) ERR-INSUFFICIENT-FUNDS)
    ;; Transfer funds to proposer (minus platform fee)
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get proposer activity-data))))
    ;; Transfer platform fee to contract owner
    (if (> fee-amount u0)
      (try! (as-contract (stx-transfer? fee-amount tx-sender CONTRACT-OWNER)))
      true
    )
    ;; Update activity status
    (map-set activities
      { activity-id: activity-id }
      (merge activity-data { status: STATUS-EXECUTED })
    )
    (ok payout-amount)
  )
)

;; Cancel an activity and refund contributors
(define-public (cancel-activity (activity-id uint))
  (let
    (
      (activity-data (unwrap! (map-get? activities { activity-id: activity-id }) ERR-ACTIVITY-NOT-FOUND))
    )
    ;; Only proposer or contract owner can cancel
    (asserts! (or (is-eq tx-sender (get proposer activity-data))
                  (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    ;; Cannot cancel executed activities
    (asserts! (not (is-eq (get status activity-data) STATUS-EXECUTED)) ERR-ACTIVITY-ALREADY-EXECUTED)
    ;; Update status to cancelled
    (map-set activities
      { activity-id: activity-id }
      (merge activity-data { status: STATUS-CANCELLED })
    )
    (ok true)
  )
)

;; Claim refund for cancelled activity
(define-public (claim-refund (activity-id uint))
  (let
    (
      (activity-data (unwrap! (map-get? activities { activity-id: activity-id }) ERR-ACTIVITY-NOT-FOUND))
      (contribution-data (unwrap! (map-get? contributions { activity-id: activity-id, contributor: tx-sender }) ERR-INSUFFICIENT-FUNDS))
      (refund-amount (get amount contribution-data))
    )
    ;; Verify activity is cancelled
    (asserts! (is-eq (get status activity-data) STATUS-CANCELLED) ERR-NOT-AUTHORIZED)
    ;; Verify there's something to refund
    (asserts! (> refund-amount u0) ERR-INSUFFICIENT-FUNDS)
    ;; Process refund
    (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
    ;; Clear contribution record
    (map-set contributions
      { activity-id: activity-id, contributor: tx-sender }
      { amount: u0, contributed-at: stacks-block-height }
    )
    (ok refund-amount)
  )
)

;; ==========================================
;; Admin Functions
;; ==========================================

;; Update platform fee (owner only)
(define-public (set-platform-fee (new-fee-bps uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-fee-bps u1000) ERR-INVALID-AMOUNT) ;; Max 10% fee
    (var-set platform-fee-bps new-fee-bps)
    (ok true)
  )
)

;; ==========================================
;; Read-Only Functions
;; ==========================================

;; Get group details
(define-read-only (get-group (group-id uint))
  (map-get? groups { group-id: group-id })
)

;; Get activity details
(define-read-only (get-activity (activity-id uint))
  (map-get? activities { activity-id: activity-id })
)

;; Get vote details
(define-read-only (get-vote (activity-id uint) (voter principal))
  (map-get? votes { activity-id: activity-id, voter: voter })
)

;; Get contribution details
(define-read-only (get-contribution (activity-id uint) (contributor principal))
  (map-get? contributions { activity-id: activity-id, contributor: contributor })
)

;; Check if user is group member
(define-read-only (check-membership (group-id uint) (user principal))
  (is-group-member group-id user)
)

;; Get activity average preference score
(define-read-only (get-activity-score (activity-id uint))
  (match (map-get? activities { activity-id: activity-id })
    activity-data (ok (calculate-average-score
                        (get total-preference-score activity-data)
                        (get vote-count activity-data)))
    ERR-ACTIVITY-NOT-FOUND
  )
)

;; Get current activity count
(define-read-only (get-activity-count)
  (var-get activity-id-counter)
)

;; Get current group count
(define-read-only (get-group-count)
  (var-get group-id-counter)
)

;; Get platform fee
(define-read-only (get-platform-fee)
  (var-get platform-fee-bps)
)

;; Get group activity count
(define-read-only (get-group-activity-count (group-id uint))
  (default-to { count: u0 } (map-get? group-activity-count { group-id: group-id }))
)

;; Check if voting is still open for an activity
(define-read-only (is-voting-open (activity-id uint))
  (match (map-get? activities { activity-id: activity-id })
    activity-data (and
                    (is-eq (get status activity-data) STATUS-VOTING)
                    (<= stacks-block-height (get voting-deadline activity-data)))
    false
  )
)

;; Get funding progress percentage
(define-read-only (get-funding-progress (activity-id uint))
  (match (map-get? activities { activity-id: activity-id })
    activity-data (if (> (get funding-goal activity-data) u0)
                    (ok (/ (* (get current-funding activity-data) u100) (get funding-goal activity-data)))
                    (ok u0))
    ERR-ACTIVITY-NOT-FOUND
  )
)
