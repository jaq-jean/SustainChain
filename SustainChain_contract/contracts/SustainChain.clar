;; title: SustainChain
;; version: 1.0.0
;; summary: Sustainability initiative protocol with community benchmarking and reward token distribution
;; description: SustainChain enables communities to register eco-practices, track adoption through
;;              benchmarks, vote on initiatives, and earn SUST tokens as rewards for sustainable behavior.

;; ===========================
;; token definitions
;; ===========================

(define-fungible-token sustain-token)

;; ===========================
;; constants
;; ===========================

(define-constant CONTRACT-OWNER tx-sender)

;; SIP-010 token metadata
(define-constant TOKEN-NAME "SustainToken")
(define-constant TOKEN-SYMBOL "SUST")
(define-constant TOKEN-DECIMALS u6)
(define-constant TOKEN-URI (some u"https://sustainchain.io/token"))

;; Error codes
(define-constant ERR-NOT-AUTHORIZED        (err u100))
(define-constant ERR-ALREADY-REGISTERED    (err u101))
(define-constant ERR-NOT-REGISTERED        (err u102))
(define-constant ERR-PRACTICE-NOT-FOUND    (err u103))
(define-constant ERR-PRACTICE-INACTIVE     (err u104))
(define-constant ERR-ALREADY-VOTED         (err u105))
(define-constant ERR-ALREADY-REPORTED      (err u106))
(define-constant ERR-CONTRACT-PAUSED       (err u107))
(define-constant ERR-INVALID-PARAMS        (err u108))
(define-constant ERR-TRANSFER-FAILED       (err u109))

;; Protocol parameters
(define-constant MIN-VOTES-TO-ACTIVATE     u3)          ;; community votes needed to activate a practice
(define-constant REPORT-COOLDOWN-BLOCKS    u144)        ;; ~1 day between reports (10-min Stacks blocks)
(define-constant MAX-REWARD-PER-PRACTICE   u1000000000) ;; 1,000 SUST max base reward (6 decimals)
(define-constant BENCHMARK-BONUS-MULTIPLIER u2)         ;; 2x reward bonus when benchmark is first achieved

;; Practice status codes
(define-constant STATUS-PENDING  u0)
(define-constant STATUS-ACTIVE   u1)
(define-constant STATUS-INACTIVE u2)

;; ===========================
;; data vars
;; ===========================

(define-data-var practice-count           uint u0)
(define-data-var total-participants       uint u0)
(define-data-var contract-active          bool true)
(define-data-var total-tokens-distributed uint u0)

;; ===========================
;; data maps
;; ===========================

;; Full details for each registered eco-practice
(define-map eco-practices
    uint  ;; practice-id
    {
        name:                 (string-ascii 64),
        description:          (string-ascii 256),
        benchmark-target:     uint,   ;; report count needed to achieve the community benchmark
        base-reward:          uint,   ;; micro-SUST awarded per valid report
        status:               uint,   ;; 0=pending, 1=active, 2=inactive
        total-reports:        uint,
        unique-participants:  uint,
        created-by:           principal,
        created-at-block:     uint
    }
)

;; Profile data for every registered participant
(define-map participant-profiles
    principal
    {
        registered-at-block:  uint,
        total-reports:        uint,
        total-rewards-earned: uint,
        benchmarks-achieved:  uint,
        active:               bool
    }
)

;; Per-participant, per-practice reporting history
(define-map practice-reports
    { participant: principal, practice-id: uint }
    {
        report-count:       uint,
        last-reported-block: uint,
        rewards-claimed:    uint,
        benchmark-achieved: bool
    }
)

;; Records whether a participant has already voted on a practice (and their choice)
(define-map practice-votes
    { voter: principal, practice-id: uint }
    bool
)

;; Running yes/no vote tallies per practice
(define-map practice-vote-counts
    uint  ;; practice-id
    { yes-votes: uint, no-votes: uint }
)

;; ===========================
;; public functions
;; ===========================

;; Register the caller as a SustainChain participant.
;; Must be called once before reporting eco-practices or voting.
(define-public (register-participant)
    (let ((caller tx-sender))
        (asserts! (var-get contract-active) ERR-CONTRACT-PAUSED)
        (asserts! (is-none (map-get? participant-profiles caller)) ERR-ALREADY-REGISTERED)
        (map-set participant-profiles caller {
            registered-at-block:  stacks-block-height,
            total-reports:        u0,
            total-rewards-earned: u0,
            benchmarks-achieved:  u0,
            active:               true
        })
        (var-set total-participants (+ (var-get total-participants) u1))
        (ok true)
    )
)

;; Admin: Add a new eco-practice to the protocol.
;; Newly added practices start in a PENDING state and require community votes to become ACTIVE.
;;
;; @param name             - Short display name for the practice (max 64 chars)
;; @param description      - Human-readable description (max 256 chars)
;; @param benchmark-target - Number of reports a participant must reach to achieve the benchmark
;; @param base-reward      - Micro-SUST tokens awarded per valid report
(define-public (add-eco-practice
    (name        (string-ascii 64))
    (description (string-ascii 256))
    (benchmark-target uint)
    (base-reward      uint))
    (let ((practice-id (+ (var-get practice-count) u1)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (var-get contract-active) ERR-CONTRACT-PAUSED)
        (asserts! (> (len name) u0) ERR-INVALID-PARAMS)
        (asserts! (> benchmark-target u0) ERR-INVALID-PARAMS)
        (asserts! (> base-reward u0) ERR-INVALID-PARAMS)
        (asserts! (<= base-reward MAX-REWARD-PER-PRACTICE) ERR-INVALID-PARAMS)
        (map-set eco-practices practice-id {
            name:                name,
            description:         description,
            benchmark-target:    benchmark-target,
            base-reward:         base-reward,
            status:              STATUS-PENDING,
            total-reports:       u0,
            unique-participants: u0,
            created-by:          tx-sender,
            created-at-block:    stacks-block-height
        })
        (map-set practice-vote-counts practice-id { yes-votes: u0, no-votes: u0 })
        (var-set practice-count practice-id)
        (ok practice-id)
    )
)

;; Registered participants vote to approve or reject a PENDING eco-practice.
;; Once a practice accumulates MIN-VOTES-TO-ACTIVATE approval votes it is automatically set ACTIVE.
;;
;; @param practice-id - ID of the practice to vote on
;; @param approve     - true to approve, false to reject
(define-public (vote-on-practice (practice-id uint) (approve bool))
    (let
        ((practice      (unwrap! (map-get? eco-practices practice-id)       ERR-PRACTICE-NOT-FOUND))
         (vote-key      { voter: tx-sender, practice-id: practice-id })
         (current-votes (unwrap! (map-get? practice-vote-counts practice-id) ERR-PRACTICE-NOT-FOUND)))
        (asserts! (var-get contract-active) ERR-CONTRACT-PAUSED)
        (asserts! (is-some (map-get? participant-profiles tx-sender)) ERR-NOT-REGISTERED)
        (asserts! (is-eq (get status practice) STATUS-PENDING) ERR-PRACTICE-INACTIVE)
        (asserts! (is-none (map-get? practice-votes vote-key)) ERR-ALREADY-VOTED)
        ;; Record the vote
        (map-set practice-votes vote-key approve)
        (if approve
            (let ((new-yes (+ (get yes-votes current-votes) u1)))
                (map-set practice-vote-counts practice-id
                    (merge current-votes { yes-votes: new-yes }))
                ;; Auto-activate when threshold is reached
                (if (>= new-yes MIN-VOTES-TO-ACTIVATE)
                    (map-set eco-practices practice-id (merge practice { status: STATUS-ACTIVE }))
                    false)
            )
            (map-set practice-vote-counts practice-id
                (merge current-votes { no-votes: (+ (get no-votes current-votes) u1) }))
        )
        (ok true)
    )
)

;; Participant reports adoption of an eco-practice.
;; A REPORT-COOLDOWN-BLOCKS cooldown is enforced between successive reports for the same practice.
;; SUST tokens are minted immediately: base-reward for the report, plus a 2x bonus when
;; the participant first reaches the community benchmark.
;;
;; @param practice-id - ID of the active eco-practice being reported
(define-public (report-eco-practice (practice-id uint))
    (let
        ((caller          tx-sender)
         (practice        (unwrap! (map-get? eco-practices practice-id) ERR-PRACTICE-NOT-FOUND))
         (profile         (unwrap! (map-get? participant-profiles caller) ERR-NOT-REGISTERED))
         (report-key      { participant: caller, practice-id: practice-id })
         (existing-report (default-to
             { report-count: u0, last-reported-block: u0, rewards-claimed: u0, benchmark-achieved: false }
             (map-get? practice-reports report-key)))
         ;; Derive key figures from existing state
         (is-new-participant       (is-eq (get report-count existing-report) u0))
         (new-count                (+ (get report-count existing-report) u1))
         (was-benchmark-achieved   (get benchmark-achieved existing-report))
         (benchmark-now-achieved   (>= new-count (get benchmark-target practice)))
         (newly-achieved-benchmark (and benchmark-now-achieved (not was-benchmark-achieved)))
         ;; Reward calculation
         (reward-amount  (get base-reward practice))
         (bonus-reward   (if newly-achieved-benchmark (* reward-amount BENCHMARK-BONUS-MULTIPLIER) u0))
         (total-reward   (+ reward-amount bonus-reward)))
        (asserts! (var-get contract-active) ERR-CONTRACT-PAUSED)
        (asserts! (is-eq (get status practice) STATUS-ACTIVE) ERR-PRACTICE-INACTIVE)
        (asserts! (get active profile) ERR-NOT-REGISTERED)
        ;; Enforce per-practice reporting cooldown
        (asserts!
            (or
                (is-eq (get last-reported-block existing-report) u0)
                (>= stacks-block-height (+ (get last-reported-block existing-report) REPORT-COOLDOWN-BLOCKS))
            )
            ERR-ALREADY-REPORTED)
        ;; Persist updated report record
        (map-set practice-reports report-key {
            report-count:        new-count,
            last-reported-block: stacks-block-height,
            rewards-claimed:     (+ (get rewards-claimed existing-report) total-reward),
            benchmark-achieved:  (or benchmark-now-achieved was-benchmark-achieved)
        })
        ;; Update participant profile counters
        (map-set participant-profiles caller
            (merge profile {
                total-reports:        (+ (get total-reports profile) u1),
                total-rewards-earned: (+ (get total-rewards-earned profile) total-reward),
                benchmarks-achieved:  (+ (get benchmarks-achieved profile)
                    (if newly-achieved-benchmark u1 u0))
            }))
        ;; Update practice community stats
        (map-set eco-practices practice-id
            (merge practice {
                total-reports:       (+ (get total-reports practice) u1),
                unique-participants: (if is-new-participant
                    (+ (get unique-participants practice) u1)
                    (get unique-participants practice))
            }))
        ;; Mint base reward to participant
        (try! (ft-mint? sustain-token reward-amount caller))
        ;; Mint benchmark-achievement bonus when first unlocked
        (if (> bonus-reward u0)
            (try! (ft-mint? sustain-token bonus-reward caller))
            true)
        ;; Track global distribution
        (var-set total-tokens-distributed (+ (var-get total-tokens-distributed) total-reward))
        (ok { reward: reward-amount, bonus: bonus-reward, total-reports: new-count })
    )
)

;; SIP-010 compatible SUST token transfer.
;; The caller must be the token sender.
;;
;; @param amount    - Amount of micro-SUST to transfer
;; @param sender    - Token sender (must equal tx-sender)
;; @param recipient - Token recipient
;; @param memo      - Optional memo buffer (accepted but not required)
(define-public (transfer
    (amount    uint)
    (sender    principal)
    (recipient principal)
    (memo      (optional (buff 34))))
    (begin
        (asserts! (is-eq tx-sender sender) ERR-NOT-AUTHORIZED)
        (asserts! (> amount u0) ERR-INVALID-PARAMS)
        (try! (ft-transfer? sustain-token amount sender recipient))
        (ok true)
    )
)

;; Admin: Update the benchmark target and base reward for an existing practice.
;;
;; @param practice-id   - Practice to update
;; @param new-benchmark - New report count threshold for the community benchmark
;; @param new-reward    - New micro-SUST base reward per report
(define-public (update-practice-benchmark
    (practice-id   uint)
    (new-benchmark uint)
    (new-reward    uint))
    (let ((practice (unwrap! (map-get? eco-practices practice-id) ERR-PRACTICE-NOT-FOUND)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> new-benchmark u0) ERR-INVALID-PARAMS)
        (asserts! (> new-reward u0) ERR-INVALID-PARAMS)
        (asserts! (<= new-reward MAX-REWARD-PER-PRACTICE) ERR-INVALID-PARAMS)
        (map-set eco-practices practice-id
            (merge practice { benchmark-target: new-benchmark, base-reward: new-reward }))
        (ok true)
    )
)

;; Admin: Set an ACTIVE or PENDING practice to INACTIVE, halting new reports.
;;
;; @param practice-id - Practice to deactivate
(define-public (deactivate-practice (practice-id uint))
    (let ((practice (unwrap! (map-get? eco-practices practice-id) ERR-PRACTICE-NOT-FOUND)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-set eco-practices practice-id (merge practice { status: STATUS-INACTIVE }))
        (ok true)
    )
)

;; Admin: Restore a previously deactivated practice to ACTIVE status.
;;
;; @param practice-id - Practice to reactivate
(define-public (reactivate-practice (practice-id uint))
    (let ((practice (unwrap! (map-get? eco-practices practice-id) ERR-PRACTICE-NOT-FOUND)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-set eco-practices practice-id (merge practice { status: STATUS-ACTIVE }))
        (ok true)
    )
)

;; Admin: Pause or resume all protocol interactions.
;;
;; @param active - true to resume, false to pause
(define-public (set-contract-active (active bool))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set contract-active active)
        (ok true)
    )
)

;; ===========================
;; read only functions
;; ===========================

;; Get full details of an eco-practice by its ID.
(define-read-only (get-eco-practice (practice-id uint))
    (map-get? eco-practices practice-id)
)

;; Get participant profile data.
(define-read-only (get-participant-profile (participant principal))
    (map-get? participant-profiles participant)
)

;; Get a participant's reporting history for a specific practice.
(define-read-only (get-practice-report (participant principal) (practice-id uint))
    (map-get? practice-reports { participant: participant, practice-id: practice-id })
)

;; Get aggregated community benchmark stats for a practice.
;; Includes adoption rate and average reports per participant.
(define-read-only (get-community-benchmark (practice-id uint))
    (match (map-get? eco-practices practice-id)
        practice (some {
            practice-name:              (get name practice),
            benchmark-target:           (get benchmark-target practice),
            total-reports:              (get total-reports practice),
            unique-participants:        (get unique-participants practice),
            status:                     (get status practice),
            avg-reports-per-participant: (if (> (get unique-participants practice) u0)
                (/ (get total-reports practice) (get unique-participants practice))
                u0)
        })
        none
    )
)

;; Get yes/no vote tallies for a practice.
(define-read-only (get-practice-votes (practice-id uint))
    (map-get? practice-vote-counts practice-id)
)

;; Check whether a principal has already voted on a given practice.
(define-read-only (has-voted (voter principal) (practice-id uint))
    (is-some (map-get? practice-votes { voter: voter, practice-id: practice-id }))
)

;; SIP-010: Return SUST token balance for an account.
(define-read-only (get-balance (account principal))
    (ok (ft-get-balance sustain-token account))
)

;; SIP-010: Return total SUST token supply.
(define-read-only (get-total-supply)
    (ok (ft-get-supply sustain-token))
)

;; SIP-010: Return token name.
(define-read-only (get-name)
    (ok TOKEN-NAME)
)

;; SIP-010: Return token symbol.
(define-read-only (get-symbol)
    (ok TOKEN-SYMBOL)
)

;; SIP-010: Return token decimals.
(define-read-only (get-decimals)
    (ok TOKEN-DECIMALS)
)

;; SIP-010: Return token URI.
(define-read-only (get-token-uri)
    (ok TOKEN-URI)
)

;; Return the total number of eco-practices ever registered.
(define-read-only (get-practice-count)
    (var-get practice-count)
)

;; Return the total number of registered participants.
(define-read-only (get-total-participants)
    (var-get total-participants)
)

;; Return the cumulative micro-SUST distributed as rewards.
(define-read-only (get-total-tokens-distributed)
    (var-get total-tokens-distributed)
)

;; Return true if the given principal is a registered participant.
(define-read-only (is-participant-registered (participant principal))
    (is-some (map-get? participant-profiles participant))
)

;; Return true if the contract is currently active (not paused).
(define-read-only (is-contract-active)
    (var-get contract-active)
)

;; Return true if the participant has achieved the benchmark for a given practice.
(define-read-only (has-achieved-benchmark (participant principal) (practice-id uint))
    (match (map-get? practice-reports { participant: participant, practice-id: practice-id })
        report (get benchmark-achieved report)
        false
    )
)

;; Return a high-level summary of protocol-wide statistics.
(define-read-only (get-protocol-stats)
    {
        total-practices:          (var-get practice-count),
        total-participants:       (var-get total-participants),
        total-tokens-distributed: (var-get total-tokens-distributed),
        contract-active:          (var-get contract-active)
    }
)
