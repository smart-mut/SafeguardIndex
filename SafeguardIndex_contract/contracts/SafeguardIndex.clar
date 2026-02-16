;; title: SafeguardIndex
;; version: 1.0.0
;; summary: Distributed oracle network for scoring digital asset protection providers
;; description: This contract manages security reputation tokens for protection providers,
;;              allowing oracles to submit scores based on cryptographic proofs,
;;              and users to query provider reputation.

;; traits
;;

;; token definitions
;; Define the security reputation token (SRT)
(define-fungible-token security-reputation-token)

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-oracle (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-not-registered (err u103))
(define-constant err-invalid-score (err u104))
(define-constant err-insufficient-stake (err u105))
(define-constant err-provider-not-found (err u106))
(define-constant err-invalid-proof (err u107))
(define-constant err-oracle-suspended (err u108))

(define-constant min-oracle-stake u1000000) ;; Minimum STX to stake as oracle
(define-constant max-score u10000) ;; Maximum reputation score (100.00 with 2 decimals)
(define-constant min-consensus-threshold u3) ;; Minimum oracles needed for consensus

;; data vars
;;
(define-data-var oracle-count uint u0)
(define-data-var provider-count uint u0)
(define-data-var total-assessments uint u0)

;; data maps
;;
;; Oracle registry
(define-map oracles
    principal
    {
        stake: uint,
        reputation: uint,
        assessments-submitted: uint,
        is-active: bool,
        registered-at: uint
    }
)

;; Protection provider registry
(define-map providers
    principal
    {
        name: (string-ascii 50),
        reputation-score: uint,
        total-assessments: uint,
        reputation-tokens: uint,
        registered-at: uint,
        last-updated: uint
    }
)

;; Assessment submissions from oracles
(define-map assessments
    {oracle: principal, provider: principal, assessment-id: uint}
    {
        score: uint,
        proof-hash: (buff 32),
        timestamp: uint,
        weight: uint
    }
)

;; Consensus tracking for provider scores
(define-map consensus-scores
    {provider: principal, round: uint}
    {
        total-score: uint,
        oracle-count: uint,
        finalized: bool
    }
)

;; Current consensus round for each provider
(define-map provider-rounds
    principal
    uint
)

;; public functions
;;

;; Register as an oracle (requires staking)
(define-public (register-oracle (stake-amount uint))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (>= stake-amount min-oracle-stake) err-insufficient-stake)
        (asserts! (is-none (map-get? oracles caller)) err-already-registered)

        ;; Transfer stake from oracle to contract
        (try! (stx-transfer? stake-amount caller (as-contract tx-sender)))

        ;; Register oracle
        (map-set oracles caller {
            stake: stake-amount,
            reputation: u10000, ;; Start with perfect reputation
            assessments-submitted: u0,
            is-active: true,
            registered-at: stacks-block-height
        })

        (var-set oracle-count (+ (var-get oracle-count) u1))
        (ok true)
    )
)

;; Register as a protection provider
(define-public (register-provider (provider-name (string-ascii 50)))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-none (map-get? providers caller)) err-already-registered)

        (map-set providers caller {
            name: provider-name,
            reputation-score: u0,
            total-assessments: u0,
            reputation-tokens: u0,
            registered-at: stacks-block-height,
            last-updated: stacks-block-height
        })

        (var-set provider-count (+ (var-get provider-count) u1))
        (ok true)
    )
)

;; Submit assessment as an oracle
(define-public (submit-assessment
    (provider principal)
    (score uint)
    (proof-hash (buff 32)))
    (let
        (
            (caller tx-sender)
            (oracle-data (unwrap! (map-get? oracles caller) err-not-oracle))
            (provider-data (unwrap! (map-get? providers provider) err-provider-not-found))
            (assessment-id (var-get total-assessments))
            (current-round (default-to u0 (map-get? provider-rounds provider)))
            (consensus-data (default-to
                {total-score: u0, oracle-count: u0, finalized: false}
                (map-get? consensus-scores {provider: provider, round: current-round})
            ))
        )
        ;; Validations
        (asserts! (get is-active oracle-data) err-oracle-suspended)
        (asserts! (<= score max-score) err-invalid-score)

        ;; Store assessment
        (map-set assessments
            {oracle: caller, provider: provider, assessment-id: assessment-id}
            {
                score: score,
                proof-hash: proof-hash,
                timestamp: stacks-block-height,
                weight: (get stake oracle-data)
            }
        )

        ;; Update oracle stats
        (map-set oracles caller
            (merge oracle-data {assessments-submitted: (+ (get assessments-submitted oracle-data) u1)})
        )

        ;; Update consensus tracking
        (map-set consensus-scores
            {provider: provider, round: current-round}
            {
                total-score: (+ (get total-score consensus-data) score),
                oracle-count: (+ (get oracle-count consensus-data) u1),
                finalized: false
            }
        )

        (var-set total-assessments (+ assessment-id u1))

        ;; Check if consensus reached and finalize
        (if (>= (+ (get oracle-count consensus-data) u1) min-consensus-threshold)
            (finalize-provider-score provider current-round)
            (ok true)
        )
    )
)

;; Finalize provider score after consensus
(define-private (finalize-provider-score (provider principal) (round uint))
    (let
        (
            (consensus-data (unwrap! (map-get? consensus-scores {provider: provider, round: round}) err-provider-not-found))
            (provider-data (unwrap! (map-get? providers provider) err-provider-not-found))
            (avg-score (/ (get total-score consensus-data) (get oracle-count consensus-data)))
            (tokens-to-mint (/ avg-score u100)) ;; Convert score to tokens
        )
        ;; Mark consensus as finalized
        (map-set consensus-scores
            {provider: provider, round: round}
            (merge consensus-data {finalized: true})
        )

        ;; Update provider data
        (map-set providers provider
            (merge provider-data {
                reputation-score: avg-score,
                total-assessments: (+ (get total-assessments provider-data) u1),
                reputation-tokens: (+ (get reputation-tokens provider-data) tokens-to-mint),
                last-updated: stacks-block-height
            })
        )

        ;; Mint reputation tokens to provider
        (try! (ft-mint? security-reputation-token tokens-to-mint provider))

        ;; Start new round
        (map-set provider-rounds provider (+ round u1))

        (ok true)
    )
)

;; Withdraw oracle stake (only if oracle wants to leave)
(define-public (withdraw-oracle-stake)
    (let
        (
            (caller tx-sender)
            (oracle-data (unwrap! (map-get? oracles caller) err-not-oracle))
            (stake-amount (get stake oracle-data))
        )
        (asserts! (get is-active oracle-data) err-oracle-suspended)

        ;; Deactivate oracle
        (map-set oracles caller (merge oracle-data {is-active: false}))

        ;; Return stake
        (try! (as-contract (stx-transfer? stake-amount tx-sender caller)))

        (ok stake-amount)
    )
)

;; Owner function to suspend malicious oracle
(define-public (suspend-oracle (oracle principal))
    (let
        (
            (oracle-data (unwrap! (map-get? oracles oracle) err-not-oracle))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)

        (map-set oracles oracle (merge oracle-data {is-active: false}))
        (ok true)
    )
)

;; read only functions
;;

;; Get oracle information
(define-read-only (get-oracle-info (oracle principal))
    (ok (map-get? oracles oracle))
)

;; Get provider information
(define-read-only (get-provider-info (provider principal))
    (ok (map-get? providers provider))
)

;; Get provider reputation score
(define-read-only (get-provider-score (provider principal))
    (ok (get reputation-score (default-to
        {name: "", reputation-score: u0, total-assessments: u0, reputation-tokens: u0, registered-at: u0, last-updated: u0}
        (map-get? providers provider)
    )))
)

;; Get provider reputation tokens
(define-read-only (get-provider-tokens (provider principal))
    (ok (ft-get-balance security-reputation-token provider))
)

;; Get assessment details
(define-read-only (get-assessment (oracle principal) (provider principal) (assessment-id uint))
    (ok (map-get? assessments {oracle: oracle, provider: provider, assessment-id: assessment-id}))
)

;; Get consensus data for a provider's current round
(define-read-only (get-consensus-data (provider principal))
    (let
        (
            (current-round (default-to u0 (map-get? provider-rounds provider)))
        )
        (ok (map-get? consensus-scores {provider: provider, round: current-round}))
    )
)

;; Get network statistics
(define-read-only (get-network-stats)
    (ok {
        oracle-count: (var-get oracle-count),
        provider-count: (var-get provider-count),
        total-assessments: (var-get total-assessments)
    })
)

;; Check if address is an active oracle
(define-read-only (is-active-oracle (oracle principal))
    (ok (get is-active (default-to
        {stake: u0, reputation: u0, assessments-submitted: u0, is-active: false, registered-at: u0}
        (map-get? oracles oracle)
    )))
)

;; private functions
;;
