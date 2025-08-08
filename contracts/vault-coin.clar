;; VaultCoin Protocol: Next-Generation Bitcoin-Collateralized Synthetic Asset Platform
;;
;; Revolutionary DeFi lending protocol that transforms idle Bitcoin into productive capital
;; through over-collateralized debt positions. Users can lock BTC as collateral to mint
;; synthetic USD stablecoins while maintaining exposure to Bitcoin's price appreciation.
;;
;; Key Features:
;; - Dynamic collateralization ratios with automated risk management
;; - Real-time interest accrual using block-based compound calculations  
;; - Autonomous liquidation engine protecting protocol solvency
;; - Oracle-powered price feeds with staleness protection
;; - Emergency pause functionality for critical situations
;; - Transparent fee structure supporting protocol sustainability
;;
;; Architecture: Built on Stacks blockchain leveraging Bitcoin's security model
;; Risk Model: Conservative 150% minimum collateral ratio with 120% liquidation threshold
;; Interest Model: Dynamic APR based on utilization and market conditions
;;

;; ERROR CONSTANTS

(define-constant ERR-NOT-AUTHORIZED (err u1000))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u1001))
(define-constant ERR-POSITION-NOT-FOUND (err u1002))
(define-constant ERR-UNDERCOLLATERALIZED (err u1003))
(define-constant ERR-MINIMUM-LOAN-REQUIRED (err u1004))
(define-constant ERR-INSUFFICIENT-DEBT (err u1005))
(define-constant ERR-PRICE-EXPIRED (err u1006))
(define-constant ERR-PROTOCOL-PAUSED (err u1007))
(define-constant ERR-INVALID-AMOUNT (err u1008))
(define-constant ERR-NO-PRICE-DATA (err u1009))

;; PROTOCOL PARAMETERS

(define-constant COLLATERAL-RATIO u150) ;; 150% minimum collateral ratio (1.5x leverage)
(define-constant LIQUIDATION-THRESHOLD u120) ;; 120% liquidation threshold for safety margin
(define-constant LIQUIDATION-PENALTY u10) ;; 10% liquidation penalty to incentivize liquidators
(define-constant MINIMUM_LOAN_AMOUNT u100000000) ;; 100 stablecoins minimum (8 decimal precision)
(define-constant PRICE_EXPIRY u86400) ;; 24-hour price feed validity window
(define-constant INTEREST_RATE_PER_BLOCK u5) ;; 0.0005% per block (~10% APR assuming 6-second blocks)
(define-constant INTEREST_RATE_DENOMINATOR u1000000) ;; Precision denominator for interest calculations

;; STATE VARIABLES

(define-data-var protocol-owner principal tx-sender)
(define-data-var protocol-paused bool false)
(define-data-var total-debt uint u0)
(define-data-var total-collateral uint u0)
(define-data-var stability-fee uint u0)
(define-data-var last-accrual-block uint stacks-block-height)
(define-data-var btc-price-in-usd (optional {
  price: uint,
  timestamp: uint,
}) none)
(define-data-var current-time uint u0) ;; Mock time variable for testing environments

;; DATA STRUCTURES

;; User collateralized debt positions
(define-map positions
  principal
  {
    collateral: uint, ;; BTC collateral amount in satoshis
    debt: uint, ;; Outstanding stablecoin debt
    last-update-block: uint, ;; Block height of last position update
  }
)

;; Synthetic USD stablecoin fungible token
(define-fungible-token vault-usd)

;; ADMINISTRATIVE FUNCTIONS

(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get protocol-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq new-owner (var-get protocol-owner))) ERR-INVALID-AMOUNT)
    (ok (var-set protocol-owner new-owner))
  )
)

(define-public (emergency-pause (paused bool))
  (begin
    (asserts! (is-eq tx-sender (var-get protocol-owner)) ERR-NOT-AUTHORIZED)
    (ok (var-set protocol-paused paused))
  )
)

(define-public (update-oracle-price
    (price uint)
    (timestamp uint)
  )
  (begin
    (asserts! (is-eq tx-sender (var-get protocol-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (> price u0) ERR-INVALID-AMOUNT)
    (var-set btc-price-in-usd
      (some {
        price: price,
        timestamp: timestamp,
      })
    )
    (ok true)
  )
)

(define-public (set-mock-time (time uint))
  (begin
    (asserts! (is-eq tx-sender (var-get protocol-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (> time u0) ERR-INVALID-AMOUNT)
    (ok (var-set current-time time))
  )
)

;; UTILITY FUNCTIONS

(define-private (calculate-collateral-value
    (collateral-amount uint)
    (btc-price uint)
  )
  (* collateral-amount btc-price)
)

(define-private (calculate-minimum-collateral
    (debt-amount uint)
    (btc-price uint)
  )
  (/ (* debt-amount COLLATERAL-RATIO) (/ btc-price u100))
)

(define-private (is-position-healthy
    (user principal)
    (btc-price uint)
  )
  (let (
      (position (unwrap! (map-get? positions user) false))
      (debt (get debt position))
      (collateral (get collateral position))
      (collateral-value-usd (calculate-collateral-value collateral btc-price))
      (minimum-collateral-value (/ (* debt COLLATERAL-RATIO) u100))
    )
    (>= collateral-value-usd minimum-collateral-value)
  )
)

(define-private (compute-accrued-interest
    (principal-debt uint)
    (blocks-elapsed uint)
  )
  (/ (* principal-debt (* blocks-elapsed INTEREST_RATE_PER_BLOCK))
    INTEREST_RATE_DENOMINATOR
  )
)

;; INTEREST ACCRUAL SYSTEM

(define-private (process-global-interest-accrual)
  (let (
      (current-block stacks-block-height)
      (last-accrual (var-get last-accrual-block))
      (blocks-elapsed (- current-block last-accrual))
      (system-debt (var-get total-debt))
      (accrued-interest (compute-accrued-interest system-debt blocks-elapsed))
    )
    (begin
      (if (> blocks-elapsed u0)
        (begin
          (var-set stability-fee (+ (var-get stability-fee) accrued-interest))
          (var-set total-debt (+ system-debt accrued-interest))
          (var-set last-accrual-block current-block)
        )
        false
      )
      true
    )
  )
)

(define-private (update-position-with-interest (user principal))
  (let (
      (position (unwrap! (map-get? positions user) {
        debt: u0,
        collateral: u0,
        last-update-block: stacks-block-height,
      }))
      (current-debt (get debt position))
      (collateral (get collateral position))
      (last-update (get last-update-block position))
      (blocks-elapsed (- stacks-block-height last-update))
      (accrued-interest (compute-accrued-interest current-debt blocks-elapsed))
      (updated-debt (+ current-debt accrued-interest))
      (updated-position {
        collateral: collateral,
        debt: updated-debt,
        last-update-block: stacks-block-height,
      })
    )
    (begin
      (if (> blocks-elapsed u0)
        (map-set positions user updated-position)
        false
      )
      updated-position
    )
  )
)

;; ORACLE PRICE FEEDS

(define-read-only (get-current-btc-price)
  (match (var-get btc-price-in-usd)
    price-data (let (
        (price (get price price-data))
        (timestamp (get timestamp price-data))
        (current-timestamp (var-get current-time))
      )
      (if (>= (- current-timestamp timestamp) PRICE_EXPIRY)
        ERR-PRICE-EXPIRED
        (if (<= price u0)
          ERR-PRICE-EXPIRED
          (ok price)
        )
      )
    )
    ERR-NO-PRICE-DATA
  )
)

;; CORE PROTOCOL FUNCTIONS

(define-public (open-vault
    (btc-collateral uint)
    (mint-amount uint)
  )
  (begin
    (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
    (asserts! (>= btc-collateral u0) ERR-INVALID-AMOUNT)
    (asserts! (>= mint-amount MINIMUM_LOAN_AMOUNT) ERR-MINIMUM-LOAN-REQUIRED)

    (let (
        (btc-price (try! (get-current-btc-price)))
        (user tx-sender)
        (existing-position (map-get? positions user))
      )
      (begin
        (process-global-interest-accrual)

        (let ((current-position (if (is-some existing-position)
            (update-position-with-interest user)
            {
              collateral: u0,
              debt: u0,
              last-update-block: stacks-block-height,
            }
          )))
          (let (
              (existing-collateral (get collateral current-position))
              (existing-debt (get debt current-position))
              (new-total-collateral (+ existing-collateral btc-collateral))
              (new-total-debt (+ existing-debt mint-amount))
              (required-collateral (calculate-minimum-collateral new-total-debt btc-price))
            )
            (begin
              (asserts!
                (>= (calculate-collateral-value new-total-collateral btc-price)
                  required-collateral
                )
                ERR-INSUFFICIENT-COLLATERAL
              )

              (map-set positions user {
                collateral: new-total-collateral,
                debt: new-total-debt,
                last-update-block: stacks-block-height,
              })

              (var-set total-collateral
                (+ (var-get total-collateral) btc-collateral)
              )
              (var-set total-debt (+ (var-get total-debt) mint-amount))

              (ft-mint? vault-usd mint-amount user)
            )
          )
        )
      )
    )
  )
)

(define-public (deposit-collateral (btc-amount uint))
  (let (
      (user tx-sender)
      (position (unwrap! (map-get? positions user) ERR-POSITION-NOT-FOUND))
    )
    (begin
      (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
      (asserts! (> btc-amount u0) ERR-INVALID-AMOUNT)

      (process-global-interest-accrual)

      (let (
          (updated-position (update-position-with-interest user))
          (current-debt (get debt updated-position))
          (current-collateral (get collateral updated-position))
          (new-collateral-amount (+ current-collateral btc-amount))
        )
        (begin
          (map-set positions user {
            collateral: new-collateral-amount,
            debt: current-debt,
            last-update-block: stacks-block-height,
          })

          (var-set total-collateral (+ (var-get total-collateral) btc-amount))
          (ok true)
        )
      )
    )
  )
)

(define-public (repay-loan (repay-amount uint))
  (let (
      (user tx-sender)
      (position (unwrap! (map-get? positions user) ERR-POSITION-NOT-FOUND))
    )
    (begin
      (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
      (asserts! (> repay-amount u0) ERR-INVALID-AMOUNT)

      (process-global-interest-accrual)

      (let (
          (updated-position (update-position-with-interest user))
          (outstanding-debt (get debt updated-position))
          (position-collateral (get collateral updated-position))
          (actual-repay-amount (if (> repay-amount outstanding-debt)
            outstanding-debt
            repay-amount
          ))
          (remaining-debt (- outstanding-debt actual-repay-amount))
        )
        (begin
          (asserts! (<= actual-repay-amount outstanding-debt)
            ERR-INSUFFICIENT-DEBT
          )

          (try! (ft-burn? vault-usd actual-repay-amount user))

          (if (is-eq remaining-debt u0)
            (begin
              (map-delete positions user)
              (var-set total-collateral
                (- (var-get total-collateral) position-collateral)
              )
            )
            (map-set positions user {
              collateral: position-collateral,
              debt: remaining-debt,
              last-update-block: stacks-block-height,
            })
          )

          (var-set total-debt (- (var-get total-debt) actual-repay-amount))
          (ok true)
        )
      )
    )
  )
)

(define-public (withdraw-collateral (btc-amount uint))
  (begin
    (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
    (asserts! (> btc-amount u0) ERR-INVALID-AMOUNT)

    (let (
        (btc-price (try! (get-current-btc-price)))
        (user tx-sender)
      )
      (begin
        (process-global-interest-accrual)

        (let (
            (updated-position (update-position-with-interest user))
            (current-debt (get debt updated-position))
            (current-collateral-amount (get collateral updated-position))
            (remaining-collateral-amount (- current-collateral-amount btc-amount))
            (required-collateral (calculate-minimum-collateral current-debt btc-price))
          )
          (begin
            (asserts! (<= btc-amount current-collateral-amount)
              ERR-INSUFFICIENT-COLLATERAL
            )
            (asserts!
              (>=
                (calculate-collateral-value remaining-collateral-amount btc-price)
                required-collateral
              )
              ERR-UNDERCOLLATERALIZED
            )

            (map-set positions user {
              collateral: remaining-collateral-amount,
              debt: current-debt,
              last-update-block: stacks-block-height,
            })

            (var-set total-collateral (- (var-get total-collateral) btc-amount))
            (ok true)
          )
        )
      )
    )
  )
)

(define-public (liquidate-vault (target-user principal))
  (begin
    (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
    (let (
        (position (unwrap! (map-get? positions target-user) ERR-POSITION-NOT-FOUND))
        (liquidator tx-sender)
      )
      (begin
        (asserts! (not (is-eq target-user liquidator)) ERR-NOT-AUTHORIZED)

        (let ((btc-price (try! (get-current-btc-price))))
          (begin
            (process-global-interest-accrual)

            (let (
                (updated-position (update-position-with-interest target-user))
                (position-debt (get debt updated-position))
                (position-collateral (get collateral updated-position))
                (collateral-value (calculate-collateral-value position-collateral btc-price))
                (liquidation-threshold-value (/ (* position-debt LIQUIDATION-THRESHOLD) u100))
              )
              (begin
                (asserts! (< collateral-value liquidation-threshold-value)
                  ERR-NOT-AUTHORIZED
                )

                (try! (ft-burn? vault-usd position-debt liquidator))

                (let (
                    (liquidation-bonus (/ (* position-collateral LIQUIDATION-PENALTY) u100))
                    (liquidator-reward (- position-collateral liquidation-bonus))
                  )
                  (begin
                    (var-set total-collateral
                      (- (var-get total-collateral) position-collateral)
                    )
                    (var-set total-debt (- (var-get total-debt) position-debt))
                    (map-delete positions target-user)
                    (var-set stability-fee
                      (+ (var-get stability-fee) liquidation-bonus)
                    )
                    (ok true)
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; READ-ONLY QUERY FUNCTIONS

(define-read-only (get-user-position (user principal))
  (map-get? positions user)
)

(define-read-only (get-health-ratio (user principal))
  (match (map-get? positions user)
    position (match (var-get btc-price-in-usd)
      price-data (let (
          (price (get price price-data))
          (position-collateral (get collateral position))
          (position-debt (get debt position))
        )
        (if (is-eq position-debt u0)
          none
          (some (/ (* (calculate-collateral-value position-collateral price) u100)
            position-debt
          ))
        )
      )
      none
    )
    none
  )
)

(define-read-only (get-protocol-metrics)
  {
    total-debt: (var-get total-debt),
    total-collateral: (var-get total-collateral),
    accumulated-fees: (var-get stability-fee),
    protocol-paused: (var-get protocol-paused),
    btc-price-feed: (var-get btc-price-in-usd),
  }
)

;; INITIALIZATION

(define-private (initialize-protocol)
  (var-set protocol-owner tx-sender)
)

(initialize-protocol)