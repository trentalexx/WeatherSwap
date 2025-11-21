;; title: WeatherSwap
;; version: 1.0.0
;; summary: On-chain derivatives oracle for weather events
;; description: Enables users to mint and trade synthetic positions on temperature, rainfall, and climate phenomena

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-POSITION (err u101))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u102))
(define-constant ERR-POSITION-NOT-FOUND (err u103))
(define-constant ERR-ORACLE-NOT-FOUND (err u104))
(define-constant ERR-POSITION-EXPIRED (err u105))
(define-constant ERR-POSITION-NOT-EXPIRED (err u106))
(define-constant ERR-INVALID-WEATHER-TYPE (err u107))
(define-constant ERR-INSUFFICIENT-BALANCE (err u108))
(define-constant ERR-TRANSFER-FAILED (err u109))

;; Weather types
(define-constant WEATHER-TYPE-TEMPERATURE u1)
(define-constant WEATHER-TYPE-RAINFALL u2)
(define-constant WEATHER-TYPE-CLIMATE u3)

;; Minimum collateral ratio (150%)
(define-constant MIN-COLLATERAL-RATIO u150)

;; Data Variables
(define-data-var position-nonce uint u0)
(define-data-var oracle-nonce uint u0)
(define-data-var protocol-fee-rate uint u25) ;; 0.25% (in basis points)

;; Data Maps

;; Weather oracle data
(define-map weather-oracles
    uint ;; oracle-id
    {
        location: (string-ascii 50),
        weather-type: uint, ;; 1=temperature, 2=rainfall, 3=climate
        last-update: uint,
        current-value: int,
        reporter: principal,
        active: bool
    }
)

;; Synthetic positions
(define-map positions
    uint ;; position-id
    {
        owner: principal,
        oracle-id: uint,
        position-type: bool, ;; true=long, false=short
        strike-value: int,
        collateral: uint,
        size: uint,
        entry-timestamp: uint,
        expiry-timestamp: uint,
        settled: bool
    }
)

;; User balances (for settled positions)
(define-map user-balances
    principal
    uint
)

;; Position ownership tracking
(define-map user-positions
    {user: principal, position-id: uint}
    bool
)

;; Authorized oracle reporters
(define-map authorized-reporters
    principal
    bool
)

;; Oracle price history
(define-map oracle-history
    {oracle-id: uint, timestamp: uint}
    int
)

;; Private Functions

(define-private (get-balance (user principal))
    (default-to u0 (map-get? user-balances user))
)

(define-private (set-balance (user principal) (amount uint))
    (begin
        (map-set user-balances user amount)
        (ok true)
    )
)

(define-private (calculate-payout (position-data {owner: principal, oracle-id: uint, position-type: bool, strike-value: int, collateral: uint, size: uint, entry-timestamp: uint, expiry-timestamp: uint, settled: bool}) (final-value int))
    (let
        (
            (strike (get strike-value position-data))
            (is-long (get position-type position-data))
            (size (get size position-data))
            (collateral (get collateral position-data))
            (diff (- final-value strike))
        )
        (if is-long
            ;; Long position: profit if final-value > strike
            (if (> diff 0)
                (+ collateral (* (to-uint diff) size))
                (if (< (+ diff (to-int collateral)) 0)
                    u0
                    (to-uint (+ (to-int collateral) (* diff (to-int size))))
                )
            )
            ;; Short position: profit if final-value < strike
            (if (< diff 0)
                (+ collateral (* (to-uint (- 0 diff)) size))
                (if (< (- (to-int collateral) (* diff (to-int size))) 0)
                    u0
                    (to-uint (- (to-int collateral) (* diff (to-int size))))
                )
            )
        )
    )
)

;; Read-Only Functions

(define-read-only (get-position (position-id uint))
    (map-get? positions position-id)
)

(define-read-only (get-oracle (oracle-id uint))
    (map-get? weather-oracles oracle-id)
)

(define-read-only (get-user-balance (user principal))
    (ok (get-balance user))
)

(define-read-only (get-oracle-value (oracle-id uint))
    (match (map-get? weather-oracles oracle-id)
        oracle-data (ok (get current-value oracle-data))
        ERR-ORACLE-NOT-FOUND
    )
)

(define-read-only (get-position-value (position-id uint))
    (match (map-get? positions position-id)
        position-data
            (match (map-get? weather-oracles (get oracle-id position-data))
                oracle-data
                    (let
                        (
                            (current-value (get current-value oracle-data))
                            (payout (calculate-payout position-data current-value))
                        )
                        (ok payout)
                    )
                ERR-ORACLE-NOT-FOUND
            )
        ERR-POSITION-NOT-FOUND
    )
)

(define-read-only (is-authorized-reporter (reporter principal))
    (default-to false (map-get? authorized-reporters reporter))
)

(define-read-only (get-protocol-fee-rate)
    (ok (var-get protocol-fee-rate))
)

(define-read-only (get-position-nonce)
    (ok (var-get position-nonce))
)

(define-read-only (get-oracle-nonce)
    (ok (var-get oracle-nonce))
)

(define-read-only (owns-position (user principal) (position-id uint))
    (default-to false (map-get? user-positions {user: user, position-id: position-id}))
)

;; Public Functions

;; Oracle Management

(define-public (register-oracle (location (string-ascii 50)) (weather-type uint))
    (let
        (
            (oracle-id (var-get oracle-nonce))
        )
        (asserts! (or (is-eq tx-sender CONTRACT-OWNER) (is-authorized-reporter tx-sender)) ERR-NOT-AUTHORIZED)
        (asserts! (or (is-eq weather-type WEATHER-TYPE-TEMPERATURE)
                      (is-eq weather-type WEATHER-TYPE-RAINFALL)
                      (is-eq weather-type WEATHER-TYPE-CLIMATE)) ERR-INVALID-WEATHER-TYPE)
        (map-set weather-oracles oracle-id
            {
                location: location,
                weather-type: weather-type,
                last-update: stacks-block-height,
                current-value: 0,
                reporter: tx-sender,
                active: true
            }
        )
        (var-set oracle-nonce (+ oracle-id u1))
        (ok oracle-id)
    )
)

(define-public (update-oracle (oracle-id uint) (new-value int))
    (match (map-get? weather-oracles oracle-id)
        oracle-data
            (begin
                (asserts! (or (is-eq tx-sender CONTRACT-OWNER)
                             (and (is-authorized-reporter tx-sender)
                                  (is-eq (get reporter oracle-data) tx-sender))) ERR-NOT-AUTHORIZED)
                (asserts! (get active oracle-data) ERR-ORACLE-NOT-FOUND)
                (map-set oracle-history {oracle-id: oracle-id, timestamp: stacks-block-height} new-value)
                (map-set weather-oracles oracle-id
                    (merge oracle-data {
                        current-value: new-value,
                        last-update: stacks-block-height
                    })
                )
                (ok true)
            )
        ERR-ORACLE-NOT-FOUND
    )
)

(define-public (authorize-reporter (reporter principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ok (map-set authorized-reporters reporter true))
    )
)

(define-public (revoke-reporter (reporter principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ok (map-set authorized-reporters reporter false))
    )
)

;; Position Management

(define-public (mint-position (oracle-id uint) (is-long bool) (strike-value int) (collateral uint) (size uint) (expiry-blocks uint))
    (let
        (
            (position-id (var-get position-nonce))
            (expiry-timestamp (+ stacks-block-height expiry-blocks))
        )
        (asserts! (is-some (map-get? weather-oracles oracle-id)) ERR-ORACLE-NOT-FOUND)
        (asserts! (> collateral u0) ERR-INSUFFICIENT-COLLATERAL)
        (asserts! (> size u0) ERR-INVALID-POSITION)
        (asserts! (> expiry-blocks u0) ERR-INVALID-POSITION)

        ;; Create position
        (map-set positions position-id
            {
                owner: tx-sender,
                oracle-id: oracle-id,
                position-type: is-long,
                strike-value: strike-value,
                collateral: collateral,
                size: size,
                entry-timestamp: stacks-block-height,
                expiry-timestamp: expiry-timestamp,
                settled: false
            }
        )

        ;; Track ownership
        (map-set user-positions {user: tx-sender, position-id: position-id} true)

        (var-set position-nonce (+ position-id u1))
        (ok position-id)
    )
)

(define-public (settle-position (position-id uint))
    (match (map-get? positions position-id)
        position-data
            (let
                (
                    (owner (get owner position-data))
                    (oracle-id (get oracle-id position-data))
                    (expiry (get expiry-timestamp position-data))
                    (settled (get settled position-data))
                )
                (asserts! (>= stacks-block-height expiry) ERR-POSITION-NOT-EXPIRED)
                (asserts! (not settled) ERR-INVALID-POSITION)
                (match (map-get? weather-oracles oracle-id)
                    oracle-data
                        (let
                            (
                                (final-value (get current-value oracle-data))
                                (payout (calculate-payout position-data final-value))
                                (current-balance (get-balance owner))
                            )
                            ;; Update position as settled
                            (map-set positions position-id
                                (merge position-data {settled: true})
                            )
                            ;; Credit payout to user balance
                            (begin
                                (unwrap-panic (set-balance owner (+ current-balance payout)))
                                (ok payout)
                            )
                        )
                    ERR-ORACLE-NOT-FOUND
                )
            )
        ERR-POSITION-NOT-FOUND
    )
)

(define-public (withdraw (amount uint))
    (let
        (
            (balance (get-balance tx-sender))
        )
        (asserts! (>= balance amount) ERR-INSUFFICIENT-BALANCE)
        (begin
            (unwrap-panic (set-balance tx-sender (- balance amount)))
            (ok amount)
        )
    )
)

(define-public (close-position (position-id uint))
    (match (map-get? positions position-id)
        position-data
            (let
                (
                    (owner (get owner position-data))
                    (collateral (get collateral position-data))
                    (expiry (get expiry-timestamp position-data))
                    (settled (get settled position-data))
                )
                (asserts! (is-eq tx-sender owner) ERR-NOT-AUTHORIZED)
                (asserts! (< stacks-block-height expiry) ERR-POSITION-EXPIRED)
                (asserts! (not settled) ERR-INVALID-POSITION)

                ;; Mark as settled and return collateral
                (map-set positions position-id
                    (merge position-data {settled: true})
                )

                (let
                    (
                        (current-balance (get-balance owner))
                    )
                    (begin
                        (unwrap-panic (set-balance owner (+ current-balance collateral)))
                        (ok collateral)
                    )
                )
            )
        ERR-POSITION-NOT-FOUND
    )
)

;; Admin Functions

(define-public (set-protocol-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-fee u1000) ERR-INVALID-POSITION) ;; Max 10%
        (ok (var-set protocol-fee-rate new-fee))
    )
)

(define-public (deactivate-oracle (oracle-id uint))
    (match (map-get? weather-oracles oracle-id)
        oracle-data
            (begin
                (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
                (map-set weather-oracles oracle-id
                    (merge oracle-data {active: false})
                )
                (ok true)
            )
        ERR-ORACLE-NOT-FOUND
    )
)
