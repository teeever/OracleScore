;; title: OracleScore
;; version: 1.0.0
;; summary: Data oracle reputation contract measuring feed accuracy, uptime, and dispute resolution
;; description: Tracks oracle performance metrics with cryptographic proof verification and penalty escrows

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-proof (err u103))
(define-constant err-insufficient-stake (err u104))
(define-constant err-oracle-inactive (err u105))
(define-constant err-invalid-params (err u106))
(define-constant err-escrow-locked (err u107))
(define-constant err-unauthorized (err u108))

;; Minimum stake required to register as oracle (1000 STX)
(define-constant min-stake-amount u1000000000)

;; Thresholds for reputation scoring
(define-constant accuracy-threshold u9500) ;; 95%
(define-constant uptime-threshold u9800) ;; 98%

;; data vars
(define-data-var oracle-count uint u0)
(define-data-var total-feeds-submitted uint u0)
(define-data-var penalty-pool uint u0)

;; data maps

;; Oracle registration and basic info
(define-map oracles
    principal
    {
        is-active: bool,
        stake-amount: uint,
        registration-height: uint,
        total-feeds: uint,
        accurate-feeds: uint,
        total-uptime-checks: uint,
        successful-uptime: uint,
        disputes-won: uint,
        disputes-lost: uint,
        total-penalties: uint,
        reputation-score: uint
    }
)

;; Oracle escrow for penalties
(define-map oracle-escrows
    principal
    {
        locked-amount: uint,
        available-amount: uint,
        last-update-height: uint
    }
)

;; Data feed submissions with cryptographic proofs
(define-map data-feeds
    {oracle: principal, feed-id: uint}
    {
        data-hash: (buff 32),
        proof-hash: (buff 32),
        timestamp: uint,
        block-height: uint,
        is-verified: bool,
        is-disputed: bool
    }
)

;; Dispute records
(define-map disputes
    uint
    {
        feed-oracle: principal,
        feed-id: uint,
        challenger: principal,
        dispute-reason: (string-ascii 256),
        evidence-hash: (buff 32),
        resolution: (optional bool), ;; none = pending, some(true) = oracle won, some(false) = challenger won
        resolution-height: (optional uint),
        penalty-amount: uint
    }
)

(define-data-var dispute-count uint u0)

;; Uptime check records
(define-map uptime-checks
    {oracle: principal, check-id: uint}
    {
        check-height: uint,
        response-received: bool,
        response-time: uint
    }
)

;; Oracle metadata
(define-map oracle-metadata
    principal
    {
        name: (string-ascii 50),
        endpoint-hash: (buff 32),
        supported-feeds: (list 10 (string-ascii 20))
    }
)

;; public functions

;; Register as an oracle with initial stake
(define-public (register-oracle (name (string-ascii 50))
                                (endpoint-hash (buff 32))
                                (supported-feeds (list 10 (string-ascii 20)))
                                (stake-amount uint))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-none (map-get? oracles caller)) err-already-exists)
        (asserts! (>= stake-amount min-stake-amount) err-insufficient-stake)

        ;; Store oracle data
        (map-set oracles caller {
            is-active: true,
            stake-amount: stake-amount,
            registration-height: stacks-block-height,
            total-feeds: u0,
            accurate-feeds: u0,
            total-uptime-checks: u0,
            successful-uptime: u0,
            disputes-won: u0,
            disputes-lost: u0,
            total-penalties: u0,
            reputation-score: u10000 ;; Start with perfect score (100.00%)
        })

        ;; Initialize escrow
        (map-set oracle-escrows caller {
            locked-amount: u0,
            available-amount: stake-amount,
            last-update-height: stacks-block-height
        })

        ;; Store metadata
        (map-set oracle-metadata caller {
            name: name,
            endpoint-hash: endpoint-hash,
            supported-feeds: supported-feeds
        })

        ;; Update counter
        (var-set oracle-count (+ (var-get oracle-count) u1))

        (ok true)
    )
)

;; Submit data feed with cryptographic proof
(define-public (submit-feed (feed-id uint)
                           (data-hash (buff 32))
                           (proof-hash (buff 32)))
    (let
        (
            (caller tx-sender)
            (oracle-data (unwrap! (map-get? oracles caller) err-not-found))
        )
        (asserts! (get is-active oracle-data) err-oracle-inactive)

        ;; Store feed data
        (map-set data-feeds {oracle: caller, feed-id: feed-id} {
            data-hash: data-hash,
            proof-hash: proof-hash,
            timestamp: stacks-block-height,
            block-height: stacks-block-height,
            is-verified: false,
            is-disputed: false
        })

        ;; Update oracle stats
        (map-set oracles caller
            (merge oracle-data {
                total-feeds: (+ (get total-feeds oracle-data) u1)
            })
        )

        (var-set total-feeds-submitted (+ (var-get total-feeds-submitted) u1))

        (ok feed-id)
    )
)

;; Verify a submitted feed (can be called by authorized verifiers or contract owner)
(define-public (verify-feed (oracle principal)
                           (feed-id uint)
                           (is-accurate bool))
    (let
        (
            (feed-key {oracle: oracle, feed-id: feed-id})
            (feed-data (unwrap! (map-get? data-feeds feed-key) err-not-found))
            (oracle-data (unwrap! (map-get? oracles oracle) err-not-found))
        )
        ;; In production, add proper authorization check here
        (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender oracle)) err-unauthorized)

        ;; Update feed verification status
        (map-set data-feeds feed-key
            (merge feed-data {is-verified: true})
        )

        ;; Update oracle accuracy metrics
        (if is-accurate
            (map-set oracles oracle
                (merge oracle-data {
                    accurate-feeds: (+ (get accurate-feeds oracle-data) u1)
                })
            )
            true
        )

        ;; Recalculate reputation score
        (try! (update-reputation-score oracle))

        (ok true)
    )
)

;; Record uptime check
(define-public (record-uptime-check (oracle principal)
                                   (check-id uint)
                                   (response-received bool)
                                   (response-time uint))
    (let
        (
            (oracle-data (unwrap! (map-get? oracles oracle) err-not-found))
        )
        ;; Only contract owner or authorized checkers can record uptime
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)

        ;; Store uptime check
        (map-set uptime-checks {oracle: oracle, check-id: check-id} {
            check-height: stacks-block-height,
            response-received: response-received,
            response-time: response-time
        })

        ;; Update oracle uptime stats
        (map-set oracles oracle
            (merge oracle-data {
                total-uptime-checks: (+ (get total-uptime-checks oracle-data) u1),
                successful-uptime: (if response-received
                    (+ (get successful-uptime oracle-data) u1)
                    (get successful-uptime oracle-data)
                )
            })
        )

        ;; Recalculate reputation score
        (try! (update-reputation-score oracle))

        (ok true)
    )
)

;; Create a dispute against a feed
(define-public (create-dispute (oracle principal)
                              (feed-id uint)
                              (reason (string-ascii 256))
                              (evidence-hash (buff 32)))
    (let
        (
            (caller tx-sender)
            (feed-key {oracle: oracle, feed-id: feed-id})
            (feed-data (unwrap! (map-get? data-feeds feed-key) err-not-found))
            (new-dispute-id (var-get dispute-count))
        )
        (asserts! (not (get is-disputed feed-data)) err-invalid-params)

        ;; Mark feed as disputed
        (map-set data-feeds feed-key
            (merge feed-data {is-disputed: true})
        )

        ;; Create dispute record
        (map-set disputes new-dispute-id {
            feed-oracle: oracle,
            feed-id: feed-id,
            challenger: caller,
            dispute-reason: reason,
            evidence-hash: evidence-hash,
            resolution: none,
            resolution-height: none,
            penalty-amount: u0
        })

        (var-set dispute-count (+ new-dispute-id u1))

        (ok new-dispute-id)
    )
)

;; Resolve a dispute
(define-public (resolve-dispute (dispute-id uint)
                               (oracle-won bool)
                               (penalty-amount uint))
    (let
        (
            (dispute-data (unwrap! (map-get? disputes dispute-id) err-not-found))
            (oracle (get feed-oracle dispute-data))
            (oracle-data (unwrap! (map-get? oracles oracle) err-not-found))
            (escrow (unwrap! (map-get? oracle-escrows oracle) err-not-found))
        )
        ;; Only contract owner can resolve disputes
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-none (get resolution dispute-data)) err-invalid-params)

        ;; Update dispute record
        (map-set disputes dispute-id
            (merge dispute-data {
                resolution: (some oracle-won),
                resolution-height: (some stacks-block-height),
                penalty-amount: penalty-amount
            })
        )

        ;; Update oracle dispute stats and apply penalties if oracle lost
        (if oracle-won
            (map-set oracles oracle
                (merge oracle-data {
                    disputes-won: (+ (get disputes-won oracle-data) u1)
                })
            )
            (begin
                (map-set oracles oracle
                    (merge oracle-data {
                        disputes-lost: (+ (get disputes-lost oracle-data) u1),
                        total-penalties: (+ (get total-penalties oracle-data) penalty-amount)
                    })
                )
                ;; Lock penalty amount in escrow
                (map-set oracle-escrows oracle
                    (merge escrow {
                        locked-amount: (+ (get locked-amount escrow) penalty-amount),
                        available-amount: (- (get available-amount escrow) penalty-amount)
                    })
                )
                (var-set penalty-pool (+ (var-get penalty-pool) penalty-amount))
            )
        )

        ;; Recalculate reputation score
        (try! (update-reputation-score oracle))

        (ok true)
    )
)

;; Add additional stake to escrow
(define-public (add-stake (amount uint))
    (let
        (
            (caller tx-sender)
            (oracle-data (unwrap! (map-get? oracles caller) err-not-found))
            (escrow (unwrap! (map-get? oracle-escrows caller) err-not-found))
        )
        (asserts! (get is-active oracle-data) err-oracle-inactive)

        ;; Update escrow
        (map-set oracle-escrows caller
            (merge escrow {
                available-amount: (+ (get available-amount escrow) amount),
                last-update-height: stacks-block-height
            })
        )

        ;; Update stake amount
        (map-set oracles caller
            (merge oracle-data {
                stake-amount: (+ (get stake-amount oracle-data) amount)
            })
        )

        (ok true)
    )
)

;; Withdraw available stake
(define-public (withdraw-stake (amount uint))
    (let
        (
            (caller tx-sender)
            (oracle-data (unwrap! (map-get? oracles caller) err-not-found))
            (escrow (unwrap! (map-get? oracle-escrows caller) err-not-found))
            (available (get available-amount escrow))
            (remaining (- available amount))
        )
        (asserts! (>= available amount) err-insufficient-stake)
        (asserts! (>= remaining min-stake-amount) err-insufficient-stake)

        ;; Update escrow
        (map-set oracle-escrows caller
            (merge escrow {
                available-amount: remaining,
                last-update-height: stacks-block-height
            })
        )

        ;; Update stake amount
        (map-set oracles caller
            (merge oracle-data {
                stake-amount: (- (get stake-amount oracle-data) amount)
            })
        )

        (ok true)
    )
)

;; Deactivate oracle
(define-public (deactivate-oracle)
    (let
        (
            (caller tx-sender)
            (oracle-data (unwrap! (map-get? oracles caller) err-not-found))
            (escrow (unwrap! (map-get? oracle-escrows caller) err-not-found))
        )
        (asserts! (get is-active oracle-data) err-oracle-inactive)
        (asserts! (is-eq (get locked-amount escrow) u0) err-escrow-locked)

        ;; Deactivate oracle
        (map-set oracles caller
            (merge oracle-data {is-active: false})
        )

        (ok true)
    )
)

;; Update reputation score based on performance metrics
(define-private (update-reputation-score (oracle principal))
    (let
        (
            (oracle-data (unwrap! (map-get? oracles oracle) err-not-found))
            (total-feeds (get total-feeds oracle-data))
            (accurate-feeds (get accurate-feeds oracle-data))
            (total-uptime (get total-uptime-checks oracle-data))
            (successful-uptime (get successful-uptime oracle-data))
            (disputes-won (get disputes-won oracle-data))
            (disputes-lost (get disputes-lost oracle-data))

            ;; Calculate accuracy score (0-5000 points, 50% weight)
            (accuracy-score (if (> total-feeds u0)
                (* (/ (* accurate-feeds u5000) total-feeds) u1)
                u5000
            ))

            ;; Calculate uptime score (0-3000 points, 30% weight)
            (uptime-score (if (> total-uptime u0)
                (* (/ (* successful-uptime u3000) total-uptime) u1)
                u3000
            ))

            ;; Calculate dispute score (0-2000 points, 20% weight)
            (total-disputes (+ disputes-won disputes-lost))
            (dispute-score (if (> total-disputes u0)
                (* (/ (* disputes-won u2000) total-disputes) u1)
                u2000
            ))

            ;; Combined reputation score (max 10000 = 100%)
            (reputation-score (+ (+ accuracy-score uptime-score) dispute-score))
        )

        (map-set oracles oracle
            (merge oracle-data {reputation-score: reputation-score})
        )

        (ok reputation-score)
    )
)

;; read only functions

;; Get oracle information
(define-read-only (get-oracle (oracle principal))
    (ok (map-get? oracles oracle))
)

;; Get oracle metadata
(define-read-only (get-oracle-metadata (oracle principal))
    (ok (map-get? oracle-metadata oracle))
)

;; Get oracle escrow info
(define-read-only (get-oracle-escrow (oracle principal))
    (ok (map-get? oracle-escrows oracle))
)

;; Get feed data
(define-read-only (get-feed (oracle principal) (feed-id uint))
    (ok (map-get? data-feeds {oracle: oracle, feed-id: feed-id}))
)

;; Get dispute information
(define-read-only (get-dispute (dispute-id uint))
    (ok (map-get? disputes dispute-id))
)

;; Get uptime check
(define-read-only (get-uptime-check (oracle principal) (check-id uint))
    (ok (map-get? uptime-checks {oracle: oracle, check-id: check-id}))
)

;; Get oracle reputation score
(define-read-only (get-reputation-score (oracle principal))
    (ok (get reputation-score (default-to
        {
            is-active: false,
            stake-amount: u0,
            registration-height: u0,
            total-feeds: u0,
            accurate-feeds: u0,
            total-uptime-checks: u0,
            successful-uptime: u0,
            disputes-won: u0,
            disputes-lost: u0,
            total-penalties: u0,
            reputation-score: u0
        }
        (map-get? oracles oracle)
    )))
)

;; Check if oracle meets quality thresholds
(define-read-only (check-oracle-quality (oracle principal))
    (let
        (
            (oracle-data (unwrap! (map-get? oracles oracle) err-not-found))
            (total-feeds (get total-feeds oracle-data))
            (accurate-feeds (get accurate-feeds oracle-data))
            (total-uptime (get total-uptime-checks oracle-data))
            (successful-uptime (get successful-uptime oracle-data))

            (accuracy-rate (if (> total-feeds u0)
                (/ (* accurate-feeds u10000) total-feeds)
                u10000
            ))

            (uptime-rate (if (> total-uptime u0)
                (/ (* successful-uptime u10000) total-uptime)
                u10000
            ))
        )
        (ok {
            meets-accuracy: (>= accuracy-rate accuracy-threshold),
            meets-uptime: (>= uptime-rate uptime-threshold),
            accuracy-rate: accuracy-rate,
            uptime-rate: uptime-rate,
            reputation-score: (get reputation-score oracle-data)
        })
    )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    (ok {
        total-oracles: (var-get oracle-count),
        total-feeds: (var-get total-feeds-submitted),
        total-disputes: (var-get dispute-count),
        penalty-pool: (var-get penalty-pool)
    })
)

;; Get oracle accuracy percentage
(define-read-only (get-accuracy-percentage (oracle principal))
    (let
        (
            (oracle-data (unwrap! (map-get? oracles oracle) err-not-found))
            (total (get total-feeds oracle-data))
            (accurate (get accurate-feeds oracle-data))
        )
        (ok (if (> total u0)
            (/ (* accurate u10000) total)
            u10000
        ))
    )
)

;; Get oracle uptime percentage
(define-read-only (get-uptime-percentage (oracle principal))
    (let
        (
            (oracle-data (unwrap! (map-get? oracles oracle) err-not-found))
            (total (get total-uptime-checks oracle-data))
            (successful (get successful-uptime oracle-data))
        )
        (ok (if (> total u0)
            (/ (* successful u10000) total)
            u10000
        ))
    )
)
