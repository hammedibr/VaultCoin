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
