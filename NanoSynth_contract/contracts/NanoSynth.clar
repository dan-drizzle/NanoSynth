;; title: NanoSynth
;; version: 1.0.0
;; summary: Synthetic asset protocol for nanotech exposure tokens
;; description: Mints synthetic nanotech exposure tokens backed by oracle-fed
;;              materials innovation indices and advanced manufacturing data feeds

;; ============================================================================
;; TRAITS
;; ============================================================================

;; ============================================================================
;; TOKEN DEFINITIONS
;; ============================================================================

;; Fungible token for nanotech synthetic exposure (NANO token)
(define-fungible-token nano-synth)

;; ============================================================================
;; CONSTANTS
;; ============================================================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_AMOUNT (err u101))
(define-constant ERR_INSUFFICIENT_COLLATERAL (err u102))
(define-constant ERR_ORACLE_NOT_SET (err u103))
(define-constant ERR_STALE_PRICE (err u104))
(define-constant ERR_POSITION_NOT_FOUND (err u105))
(define-constant ERR_BELOW_MIN_COLLATERAL (err u106))
(define-constant ERR_LIQUIDATION_NOT_ALLOWED (err u107))
(define-constant ERR_INVALID_ORACLE (err u108))
(define-constant ERR_TRANSFER_FAILED (err u109))
(define-constant ERR_MINT_FAILED (err u110))
(define-constant ERR_BURN_FAILED (err u111))

;; Protocol parameters
(define-constant MIN_COLLATERAL_RATIO u150) ;; 150% minimum collateral ratio
(define-constant LIQUIDATION_THRESHOLD u120) ;; 120% liquidation threshold
(define-constant LIQUIDATION_PENALTY u10) ;; 10% penalty on liquidation
(define-constant PRICE_STALENESS_THRESHOLD u144) ;; ~24 hours in blocks (assuming 10 min blocks)
(define-constant PRECISION u1000000) ;; 6 decimal precision for calculations

;; ============================================================================
;; DATA VARIABLES
;; ============================================================================

;; Oracle price data for materials innovation index
(define-data-var materials-index-price uint u0)
(define-data-var materials-index-timestamp uint u0)

;; Oracle price data for manufacturing data feed
(define-data-var manufacturing-index-price uint u0)
(define-data-var manufacturing-index-timestamp uint u0)

;; Composite nanotech index (weighted average)
(define-data-var nanotech-index-price uint u0)

;; Oracle authorized addresses
(define-data-var materials-oracle (optional principal) none)
(define-data-var manufacturing-oracle (optional principal) none)

;; Protocol state
(define-data-var protocol-paused bool false)
(define-data-var total-collateral-locked uint u0)
(define-data-var total-synth-minted uint u0)

;; Weight configuration for index calculation (out of 100)
(define-data-var materials-weight uint u60) ;; 60% weight
(define-data-var manufacturing-weight uint u40) ;; 40% weight

;; ============================================================================
;; DATA MAPS
;; ============================================================================

;; User collateral positions
(define-map user-positions
    principal
    {
        collateral: uint,
        minted-synth: uint,
        last-update-block: uint
    }
)

;; Authorized oracle operators
(define-map authorized-oracles principal bool)

;; ============================================================================
;; PRIVATE FUNCTIONS
;; ============================================================================

;; Check if caller is contract owner
(define-private (is-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

;; Check if caller is an authorized oracle
(define-private (is-authorized-oracle (caller principal))
    (default-to false (map-get? authorized-oracles caller))
)

;; Calculate composite nanotech index from data feeds
(define-private (calculate-composite-index)
    (let (
        (mat-price (var-get materials-index-price))
        (mfg-price (var-get manufacturing-index-price))
        (mat-weight (var-get materials-weight))
        (mfg-weight (var-get manufacturing-weight))
    )
        (/ (+ (* mat-price mat-weight) (* mfg-price mfg-weight)) u100)
    )
)

;; Check if price data is fresh
(define-private (is-price-fresh (timestamp uint))
    (< (- stacks-block-height timestamp) PRICE_STALENESS_THRESHOLD)
)

;; Calculate collateral ratio for a position
(define-private (calculate-collateral-ratio (collateral uint) (minted uint))
    (if (is-eq minted u0)
        u999999 ;; Return max if no synth minted
        (/ (* collateral PRECISION) (* minted (var-get nanotech-index-price)))
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - ORACLE MANAGEMENT
;; ============================================================================

;; Set authorized oracle address for materials index
(define-public (set-materials-oracle (oracle principal))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (var-set materials-oracle (some oracle))
        (map-set authorized-oracles oracle true)
        (ok true)
    )
)

;; Set authorized oracle address for manufacturing index
(define-public (set-manufacturing-oracle (oracle principal))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (var-set manufacturing-oracle (some oracle))
        (map-set authorized-oracles oracle true)
        (ok true)
    )
)

;; Update materials innovation index price (oracle only)
(define-public (update-materials-price (new-price uint))
    (let (
        (oracle-opt (var-get materials-oracle))
    )
        (asserts! (is-some oracle-opt) ERR_ORACLE_NOT_SET)
        (asserts! (is-eq tx-sender (unwrap-panic oracle-opt)) ERR_UNAUTHORIZED)
        (asserts! (> new-price u0) ERR_INVALID_AMOUNT)
        (var-set materials-index-price new-price)
        (var-set materials-index-timestamp stacks-block-height)
        (var-set nanotech-index-price (calculate-composite-index))
        (ok new-price)
    )
)

;; Update manufacturing data feed price (oracle only)
(define-public (update-manufacturing-price (new-price uint))
    (let (
        (oracle-opt (var-get manufacturing-oracle))
    )
        (asserts! (is-some oracle-opt) ERR_ORACLE_NOT_SET)
        (asserts! (is-eq tx-sender (unwrap-panic oracle-opt)) ERR_UNAUTHORIZED)
        (asserts! (> new-price u0) ERR_INVALID_AMOUNT)
        (var-set manufacturing-index-price new-price)
        (var-set manufacturing-index-timestamp stacks-block-height)
        (var-set nanotech-index-price (calculate-composite-index))
        (ok new-price)
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - COLLATERAL MANAGEMENT
;; ============================================================================

;; Deposit STX collateral to open or add to position
(define-public (deposit-collateral (amount uint))
    (let (
        (current-position (default-to
            { collateral: u0, minted-synth: u0, last-update-block: u0 }
            (map-get? user-positions tx-sender)
        ))
        (new-collateral (+ (get collateral current-position) amount))
    )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (not (var-get protocol-paused)) ERR_UNAUTHORIZED)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update position
        (map-set user-positions tx-sender {
            collateral: new-collateral,
            minted-synth: (get minted-synth current-position),
            last-update-block: stacks-block-height
        })

        ;; Update global state
        (var-set total-collateral-locked (+ (var-get total-collateral-locked) amount))

        (ok new-collateral)
    )
)

;; Withdraw excess collateral (maintaining minimum ratio)
(define-public (withdraw-collateral (amount uint))
    (let (
        (position (unwrap! (map-get? user-positions tx-sender) ERR_POSITION_NOT_FOUND))
        (current-collateral (get collateral position))
        (minted (get minted-synth position))
        (new-collateral (- current-collateral amount))
        (new-ratio (calculate-collateral-ratio new-collateral minted))
    )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= current-collateral amount) ERR_INSUFFICIENT_COLLATERAL)
        (asserts! (>= new-ratio (* MIN_COLLATERAL_RATIO (/ PRECISION u100))) ERR_BELOW_MIN_COLLATERAL)

        ;; Transfer STX back to user
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))

        ;; Update position
        (map-set user-positions tx-sender {
            collateral: new-collateral,
            minted-synth: minted,
            last-update-block: stacks-block-height
        })

        ;; Update global state
        (var-set total-collateral-locked (- (var-get total-collateral-locked) amount))

        (ok new-collateral)
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - SYNTHETIC ASSET MINTING/BURNING
;; ============================================================================

;; Mint NANO synthetic tokens against collateral
(define-public (mint-synth (amount uint))
    (let (
        (position (unwrap! (map-get? user-positions tx-sender) ERR_POSITION_NOT_FOUND))
        (collateral (get collateral position))
        (current-minted (get minted-synth position))
        (new-minted (+ current-minted amount))
        (index-price (var-get nanotech-index-price))
        (new-ratio (calculate-collateral-ratio collateral new-minted))
    )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (> index-price u0) ERR_ORACLE_NOT_SET)
        (asserts! (is-price-fresh (var-get materials-index-timestamp)) ERR_STALE_PRICE)
        (asserts! (is-price-fresh (var-get manufacturing-index-timestamp)) ERR_STALE_PRICE)
        (asserts! (>= new-ratio (* MIN_COLLATERAL_RATIO (/ PRECISION u100))) ERR_BELOW_MIN_COLLATERAL)

        ;; Mint synthetic tokens
        (try! (ft-mint? nano-synth amount tx-sender))

        ;; Update position
        (map-set user-positions tx-sender {
            collateral: collateral,
            minted-synth: new-minted,
            last-update-block: stacks-block-height
        })

        ;; Update global state
        (var-set total-synth-minted (+ (var-get total-synth-minted) amount))

        (ok amount)
    )
)

;; Burn NANO synthetic tokens to reduce debt
(define-public (burn-synth (amount uint))
    (let (
        (position (unwrap! (map-get? user-positions tx-sender) ERR_POSITION_NOT_FOUND))
        (current-minted (get minted-synth position))
    )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= current-minted amount) ERR_INVALID_AMOUNT)

        ;; Burn synthetic tokens
        (try! (ft-burn? nano-synth amount tx-sender))

        ;; Update position
        (map-set user-positions tx-sender {
            collateral: (get collateral position),
            minted-synth: (- current-minted amount),
            last-update-block: stacks-block-height
        })

        ;; Update global state
        (var-set total-synth-minted (- (var-get total-synth-minted) amount))

        (ok amount)
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - LIQUIDATION
;; ============================================================================

;; Liquidate undercollateralized position
(define-public (liquidate-position (target principal))
    (let (
        (position (unwrap! (map-get? user-positions target) ERR_POSITION_NOT_FOUND))
        (collateral (get collateral position))
        (minted (get minted-synth position))
        (current-ratio (calculate-collateral-ratio collateral minted))
        (liquidation-ratio (* LIQUIDATION_THRESHOLD (/ PRECISION u100)))
        (penalty-amount (/ (* collateral LIQUIDATION_PENALTY) u100))
        (collateral-to-liquidator (- collateral penalty-amount))
    )
        (asserts! (> minted u0) ERR_POSITION_NOT_FOUND)
        (asserts! (< current-ratio liquidation-ratio) ERR_LIQUIDATION_NOT_ALLOWED)

        ;; Liquidator must burn the synth debt
        (try! (ft-burn? nano-synth minted tx-sender))

        ;; Transfer collateral to liquidator (minus penalty)
        (try! (as-contract (stx-transfer? collateral-to-liquidator tx-sender tx-sender)))

        ;; Clear the position
        (map-delete user-positions target)

        ;; Update global state
        (var-set total-collateral-locked (- (var-get total-collateral-locked) collateral))
        (var-set total-synth-minted (- (var-get total-synth-minted) minted))

        (ok { liquidated-collateral: collateral-to-liquidator, debt-cleared: minted })
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - ADMIN
;; ============================================================================

;; Pause/unpause protocol
(define-public (set-protocol-paused (paused bool))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (var-set protocol-paused paused)
        (ok paused)
    )
)

;; Update index weights
(define-public (set-index-weights (mat-weight uint) (mfg-weight uint))
    (begin
        (asserts! (is-owner) ERR_UNAUTHORIZED)
        (asserts! (is-eq (+ mat-weight mfg-weight) u100) ERR_INVALID_AMOUNT)
        (var-set materials-weight mat-weight)
        (var-set manufacturing-weight mfg-weight)
        (var-set nanotech-index-price (calculate-composite-index))
        (ok true)
    )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - TOKEN TRANSFERS
;; ============================================================================

;; Transfer NANO tokens
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (begin
        (asserts! (is-eq tx-sender sender) ERR_UNAUTHORIZED)
        (try! (ft-transfer? nano-synth amount sender recipient))
        (match memo to-print (print to-print) 0x)
        (ok true)
    )
)

;; ============================================================================
;; READ-ONLY FUNCTIONS
;; ============================================================================

;; Get current nanotech composite index price
(define-read-only (get-nanotech-index-price)
    (ok (var-get nanotech-index-price))
)

;; Get materials index price
(define-read-only (get-materials-price)
    (ok { price: (var-get materials-index-price), timestamp: (var-get materials-index-timestamp) })
)

;; Get manufacturing index price
(define-read-only (get-manufacturing-price)
    (ok { price: (var-get manufacturing-index-price), timestamp: (var-get manufacturing-index-timestamp) })
)

;; Get user position
(define-read-only (get-position (user principal))
    (ok (map-get? user-positions user))
)

;; Get user collateral ratio
(define-read-only (get-collateral-ratio (user principal))
    (let (
        (position-opt (map-get? user-positions user))
    )
        (match position-opt
            position (ok (calculate-collateral-ratio (get collateral position) (get minted-synth position)))
            ERR_POSITION_NOT_FOUND
        )
    )
)

;; Check if position is liquidatable
(define-read-only (is-liquidatable (user principal))
    (let (
        (position-opt (map-get? user-positions user))
        (liquidation-ratio (* LIQUIDATION_THRESHOLD (/ PRECISION u100)))
    )
        (match position-opt
            position (ok (< (calculate-collateral-ratio (get collateral position) (get minted-synth position)) liquidation-ratio))
            ERR_POSITION_NOT_FOUND
        )
    )
)

;; Get protocol statistics
(define-read-only (get-protocol-stats)
    (ok {
        total-collateral: (var-get total-collateral-locked),
        total-synth: (var-get total-synth-minted),
        nanotech-index: (var-get nanotech-index-price),
        paused: (var-get protocol-paused),
        materials-weight: (var-get materials-weight),
        manufacturing-weight: (var-get manufacturing-weight)
    })
)

;; Get token name
(define-read-only (get-name)
    (ok "NanoSynth Token")
)

;; Get token symbol
(define-read-only (get-symbol)
    (ok "NANO")
)

;; Get token decimals
(define-read-only (get-decimals)
    (ok u6)
)

;; Get token balance
(define-read-only (get-balance (account principal))
    (ok (ft-get-balance nano-synth account))
)

;; Get total supply
(define-read-only (get-total-supply)
    (ok (ft-get-supply nano-synth))
)

;; Get token URI
(define-read-only (get-token-uri)
    (ok (some u"https://nanosynth.io/token-metadata.json"))
)

;; Check if protocol is paused
(define-read-only (is-paused)
    (ok (var-get protocol-paused))
)

;; Get minimum collateral ratio
(define-read-only (get-min-collateral-ratio)
    (ok MIN_COLLATERAL_RATIO)
)

;; Get liquidation threshold
(define-read-only (get-liquidation-threshold)
    (ok LIQUIDATION_THRESHOLD)
)
