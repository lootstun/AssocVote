;; title: AssocVote
;; version: 1.0.0
;; summary: On-chain voting system for residential association bylaws and community decisions
;; description: Features weighted voting based on property ownership and escrow-locked execution of approved changes

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-proposal-not-found (err u103))
(define-constant err-voting-closed (err u104))
(define-constant err-voting-active (err u105))
(define-constant err-proposal-not-passed (err u106))
(define-constant err-already-executed (err u107))
(define-constant err-execution-locked (err u108))
(define-constant err-insufficient-quorum (err u109))
(define-constant err-invalid-weight (err u110))

;; Minimum percentage of total voting weight required for quorum (50%)
(define-constant quorum-percentage u50)

;; Minimum percentage of votes required to pass (60%)
(define-constant pass-threshold u60)

;; Voting period in blocks (approximately 7 days at ~10 min per block)
(define-constant voting-period u1008)

;; Escrow lock period after approval before execution (approximately 48 hours)
(define-constant escrow-period u288)

;; data vars
(define-data-var proposal-counter uint u0)
(define-data-var total-voting-weight uint u0)

;; data maps

;; Member registry with voting weight
(define-map members
    principal
    {
        weight: uint,
        active: bool
    }
)

;; Proposal structure
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        proposal-type: (string-ascii 20),
        start-block: uint,
        end-block: uint,
        votes-for: uint,
        votes-against: uint,
        total-votes: uint,
        executed: bool,
        approved: bool,
        approval-block: (optional uint)
    }
)

;; Track who voted on which proposal
(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote: bool,  ;; true = for, false = against
        weight: uint
    }
)

;; private functions

;; Calculate if quorum is met
(define-private (check-quorum (vote-count uint))
    (let
        (
            (total-weight (var-get total-voting-weight))
            (required-votes (/ (* total-weight quorum-percentage) u100))
        )
        (>= vote-count required-votes)
    )
)

;; Calculate if proposal passed
(define-private (check-passed (votes-for uint) (total-votes uint))
    (>= (* votes-for u100) (* total-votes pass-threshold))
)

;; read only functions

;; Get member information
(define-read-only (get-member (member principal))
    (map-get? members member)
)

;; Get proposal information
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get vote information
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get total voting weight
(define-read-only (get-total-voting-weight)
    (ok (var-get total-voting-weight))
)

;; Get current proposal counter
(define-read-only (get-proposal-counter)
    (ok (var-get proposal-counter))
)

;; Check if address is a member
(define-read-only (is-member (address principal))
    (match (map-get? members address)
        member-data (get active member-data)
        false
    )
)

;; Check if proposal is active at given block height
(define-read-only (is-proposal-active-at-height (proposal-id uint) (height uint))
    (match (map-get? proposals proposal-id)
        proposal
            (and
                (>= height (get start-block proposal))
                (<= height (get end-block proposal))
                (not (get executed proposal))
            )
        false
    )
)

;; Check if proposal can be executed at given block height
(define-read-only (can-execute-proposal-at-height (proposal-id uint) (height uint))
    (match (map-get? proposals proposal-id)
        proposal
            (let
                (
                    (approval-height (get approval-block proposal))
                )
                (and
                    (get approved proposal)
                    (not (get executed proposal))
                    (is-some approval-height)
                    (>= height (+ (unwrap-panic approval-height) escrow-period))
                )
            )
        false
    )
)

;; Get proposal results
(define-read-only (get-proposal-results (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
            (ok {
                votes-for: (get votes-for proposal),
                votes-against: (get votes-against proposal),
                total-votes: (get total-votes proposal),
                quorum-met: (check-quorum (get total-votes proposal)),
                passed: (and
                    (check-quorum (get total-votes proposal))
                    (check-passed (get votes-for proposal) (get total-votes proposal))
                ),
                executed: (get executed proposal)
            })
        err-proposal-not-found
    )
)

;; public functions

;; Add or update member (owner only)
(define-public (add-member (member principal) (weight uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> weight u0) err-invalid-weight)

        ;; Get existing weight if any
        (match (map-get? members member)
            existing-member
                ;; Update total weight (subtract old, add new)
                (var-set total-voting-weight
                    (+ (- (var-get total-voting-weight) (get weight existing-member)) weight)
                )
            ;; New member, just add weight
            (var-set total-voting-weight (+ (var-get total-voting-weight) weight))
        )

        ;; Set or update member
        (map-set members member { weight: weight, active: true })
        (ok true)
    )
)

;; Remove member (owner only)
(define-public (remove-member (member principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)

        ;; Update total weight
        (match (map-get? members member)
            existing-member
                (var-set total-voting-weight
                    (- (var-get total-voting-weight) (get weight existing-member))
                )
            false
        )

        ;; Deactivate member
        (match (map-get? members member)
            existing-member
                (map-set members member { weight: (get weight existing-member), active: false })
            false
        )
        (ok true)
    )
)

;; Create a new proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-utf8 500))
    (proposal-type (string-ascii 20))
)
    (let
        (
            (proposal-id (+ (var-get proposal-counter) u1))
            (member-data (unwrap! (map-get? members tx-sender) err-not-member))
        )
        ;; Check if sender is active member
        (asserts! (get active member-data) err-not-member)

        ;; Create proposal
        (map-set proposals proposal-id
            {
                proposer: tx-sender,
                title: title,
                description: description,
                proposal-type: proposal-type,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height voting-period),
                votes-for: u0,
                votes-against: u0,
                total-votes: u0,
                executed: false,
                approved: false,
                approval-block: none
            }
        )

        ;; Increment counter
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

;; Cast vote on a proposal
(define-public (cast-vote (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
            (member-data (unwrap! (map-get? members tx-sender) err-not-member))
            (voter-weight (get weight member-data))
        )
        ;; Validate member is active
        (asserts! (get active member-data) err-not-member)

        ;; Check if voting is still open
        (asserts! (>= stacks-block-height (get start-block proposal)) err-voting-closed)
        (asserts! (<= stacks-block-height (get end-block proposal)) err-voting-closed)

        ;; Check if already voted
        (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
            err-already-voted)

        ;; Record vote
        (map-set votes
            { proposal-id: proposal-id, voter: tx-sender }
            { vote: vote-for, weight: voter-weight }
        )

        ;; Update proposal counts
        (map-set proposals proposal-id
            (merge proposal {
                votes-for: (if vote-for
                    (+ (get votes-for proposal) voter-weight)
                    (get votes-for proposal)
                ),
                votes-against: (if vote-for
                    (get votes-against proposal)
                    (+ (get votes-against proposal) voter-weight)
                ),
                total-votes: (+ (get total-votes proposal) voter-weight)
            })
        )

        (ok true)
    )
)

;; Finalize proposal after voting period ends
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
        )
        ;; Check voting period has ended
        (asserts! (> stacks-block-height (get end-block proposal)) err-voting-active)

        ;; Check not already executed
        (asserts! (not (get executed proposal)) err-already-executed)

        ;; Check quorum and if passed
        (let
            (
                (quorum-met (check-quorum (get total-votes proposal)))
                (vote-passed (check-passed (get votes-for proposal) (get total-votes proposal)))
            )
            ;; Update proposal status
            (map-set proposals proposal-id
                (merge proposal {
                    approved: (and quorum-met vote-passed),
                    approval-block: (if (and quorum-met vote-passed)
                        (some stacks-block-height)
                        none
                    )
                })
            )

            (ok (and quorum-met vote-passed))
        )
    )
)

;; Execute approved proposal after escrow period
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
            (approval-height (unwrap! (get approval-block proposal) err-proposal-not-passed))
        )
        ;; Check proposal was approved
        (asserts! (get approved proposal) err-proposal-not-passed)

        ;; Check not already executed
        (asserts! (not (get executed proposal)) err-already-executed)

        ;; Check escrow period has passed
        (asserts! (>= stacks-block-height (+ approval-height escrow-period)) err-execution-locked)

        ;; Mark as executed
        (map-set proposals proposal-id
            (merge proposal { executed: true })
        )

        ;; In a real implementation, this would trigger the actual changes
        ;; For now, we just mark it as executed
        (ok true)
    )
)
