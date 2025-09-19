
;; title: InflationHedge
;; version: 1.0.0
;; summary: Synthetic assets smart contract providing exposure to inflation-protected securities
;; description: InflationHedge enables users to mint synthetic inflation-protected assets backed by STX collateral,
;;              providing exposure to real return instruments that hedge against inflation.

;; traits
;;

;; token definitions
(define-fungible-token synthetic-tips)  ;; Treasury Inflation-Protected Securities token
(define-fungible-token synthetic-real)  ;; Real Return Bond token

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-AUTHORIZED (err u101))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-ASSET-NOT-FOUND (err u105))
(define-constant ERR-POSITION-NOT-FOUND (err u106))
(define-constant ERR-LIQUIDATION-THRESHOLD (err u107))
(define-constant ERR-ORACLE-ERROR (err u108))

;; Collateralization ratios (150% = 1.5 * 10000 = 15000)
(define-constant MIN-COLLATERAL-RATIO u15000)
(define-constant LIQUIDATION-RATIO u12000)
(define-constant PRECISION u10000)

;; data vars
(define-data-var contract-paused bool false)
(define-data-var total-stx-locked uint u0)
(define-data-var base-inflation-rate uint u200) ;; 2% = 200 basis points
(define-data-var oracle-authorized principal CONTRACT-OWNER)

;; data maps
(define-map user-positions
  principal
  {
    stx-collateral: uint,
    tips-minted: uint,
    real-minted: uint,
    last-update: uint
  })

(define-map asset-prices
  {asset-type: (string-ascii 10)}
  {
    price: uint,        ;; Price in micro-STX
    last-updated: uint,
    inflation-factor: uint
  })

(define-map liquidation-rewards
  principal
  uint)

;; Initialize asset prices
(map-set asset-prices {asset-type: "TIPS"} {price: u1000000, last-updated: u0, inflation-factor: u10000})
(map-set asset-prices {asset-type: "REAL"} {price: u1100000, last-updated: u0, inflation-factor: u10500})

;; public functions

;; Deposit STX collateral and mint synthetic assets
(define-public (mint-synthetic-assets (stx-amount uint) (tips-amount uint) (real-amount uint))
  (let (
    (caller tx-sender)
    (current-position (default-to {stx-collateral: u0, tips-minted: u0, real-minted: u0, last-update: u0}
                                  (map-get? user-positions caller)))
    (new-stx-collateral (+ (get stx-collateral current-position) stx-amount))
    (new-tips-minted (+ (get tips-minted current-position) tips-amount))
    (new-real-minted (+ (get real-minted current-position) real-amount))
  )
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (or (> tips-amount u0) (> real-amount u0)) ERR-INVALID-AMOUNT)

    ;; Check collateralization ratio
    (asserts! (is-position-safe new-stx-collateral new-tips-minted new-real-minted) ERR-INSUFFICIENT-COLLATERAL)

    ;; Transfer STX collateral
    (try! (stx-transfer? stx-amount caller (as-contract tx-sender)))

    ;; Mint synthetic assets
    (if (> tips-amount u0)
      (try! (ft-mint? synthetic-tips tips-amount caller))
      true)

    (if (> real-amount u0)
      (try! (ft-mint? synthetic-real real-amount caller))
      true)

    ;; Update position and total locked
    (map-set user-positions caller {
      stx-collateral: new-stx-collateral,
      tips-minted: new-tips-minted,
      real-minted: new-real-minted,
      last-update: block-height
    })

    (var-set total-stx-locked (+ (var-get total-stx-locked) stx-amount))

    (ok {stx-deposited: stx-amount, tips-minted: tips-amount, real-minted: real-amount})
  ))

;; Burn synthetic assets and withdraw STX collateral
(define-public (burn-and-withdraw (tips-amount uint) (real-amount uint) (stx-withdraw uint))
  (let (
    (caller tx-sender)
    (current-position (unwrap! (map-get? user-positions caller) ERR-POSITION-NOT-FOUND))
    (new-tips-minted (- (get tips-minted current-position) tips-amount))
    (new-real-minted (- (get real-minted current-position) real-amount))
    (new-stx-collateral (- (get stx-collateral current-position) stx-withdraw))
  )
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (>= (get tips-minted current-position) tips-amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= (get real-minted current-position) real-amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= (get stx-collateral current-position) stx-withdraw) ERR-INSUFFICIENT-BALANCE)

    ;; Check remaining position is safe (if any synthetic assets remain)
    (if (or (> new-tips-minted u0) (> new-real-minted u0))
      (asserts! (is-position-safe new-stx-collateral new-tips-minted new-real-minted) ERR-INSUFFICIENT-COLLATERAL)
      true)

    ;; Burn synthetic assets
    (if (> tips-amount u0)
      (try! (ft-burn? synthetic-tips tips-amount caller))
      true)

    (if (> real-amount u0)
      (try! (ft-burn? synthetic-real real-amount caller))
      true)

    ;; Withdraw STX
    (try! (as-contract (stx-transfer? stx-withdraw tx-sender caller)))

    ;; Update position
    (if (and (is-eq new-tips-minted u0) (is-eq new-real-minted u0) (is-eq new-stx-collateral u0))
      (map-delete user-positions caller)
      (map-set user-positions caller {
        stx-collateral: new-stx-collateral,
        tips-minted: new-tips-minted,
        real-minted: new-real-minted,
        last-update: block-height
      }))

    (var-set total-stx-locked (- (var-get total-stx-locked) stx-withdraw))

    (ok {tips-burned: tips-amount, real-burned: real-amount, stx-withdrawn: stx-withdraw})
  ))

;; Update asset prices (oracle function)
(define-public (update-asset-price (asset-type (string-ascii 10)) (new-price uint) (inflation-factor uint))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-authorized)) ERR-NOT-AUTHORIZED)
    (asserts! (> new-price u0) ERR-INVALID-AMOUNT)

    (map-set asset-prices {asset-type: asset-type} {
      price: new-price,
      last-updated: block-height,
      inflation-factor: inflation-factor
    })

    (ok true)
  ))

;; Liquidate undercollateralized position
(define-public (liquidate-position (user principal))
  (let (
    (position (unwrap! (map-get? user-positions user) ERR-POSITION-NOT-FOUND))
    (stx-collateral (get stx-collateral position))
    (tips-minted (get tips-minted position))
    (real-minted (get real-minted position))
    (liquidator tx-sender)
  )
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-position-safe stx-collateral tips-minted real-minted)) ERR-LIQUIDATION-THRESHOLD)

    ;; Calculate liquidation amounts
    (let (
      (tips-value (* tips-minted (get-asset-price "TIPS")))
      (real-value (* real-minted (get-asset-price "REAL")))
      (total-debt (+ tips-value real-value))
      (liquidation-reward (/ (* stx-collateral u500) PRECISION)) ;; 5% reward
      (remaining-collateral (- stx-collateral liquidation-reward))
    )
      ;; Burn all synthetic assets from liquidator
      (if (> tips-minted u0)
        (try! (ft-burn? synthetic-tips tips-minted liquidator))
        true)

      (if (> real-minted u0)
        (try! (ft-burn? synthetic-real real-minted liquidator))
        true)

      ;; Transfer liquidation reward to liquidator
      (try! (as-contract (stx-transfer? liquidation-reward tx-sender liquidator)))

      ;; Return remaining collateral to user (if any)
      (if (> remaining-collateral u0)
        (try! (as-contract (stx-transfer? remaining-collateral tx-sender user)))
        true)

      ;; Remove position
      (map-delete user-positions user)
      (var-set total-stx-locked (- (var-get total-stx-locked) stx-collateral))

      (ok {liquidated-user: user, liquidation-reward: liquidation-reward})
    )
  ))

;; Admin functions
(define-public (set-contract-paused (paused bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set contract-paused paused)
    (ok paused)
  ))

(define-public (set-oracle-authorized (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set oracle-authorized new-oracle)
    (ok new-oracle)
  ))

(define-public (update-inflation-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-authorized)) ERR-NOT-AUTHORIZED)
    (var-set base-inflation-rate new-rate)
    (ok new-rate)
  ))

;; read only functions

;; Get user position
(define-read-only (get-user-position (user principal))
  (map-get? user-positions user))

;; Get asset price
(define-read-only (get-asset-price (asset-type (string-ascii 10)))
  (match (map-get? asset-prices {asset-type: asset-type})
    asset-data (get price asset-data)
    u0))

;; Get asset info
(define-read-only (get-asset-info (asset-type (string-ascii 10)))
  (map-get? asset-prices {asset-type: asset-type}))

;; Calculate collateralization ratio for a position
(define-read-only (get-collateralization-ratio (user principal))
  (match (map-get? user-positions user)
    position (let (
      (stx-collateral (get stx-collateral position))
      (tips-minted (get tips-minted position))
      (real-minted (get real-minted position))
    )
      (calculate-collateral-ratio stx-collateral tips-minted real-minted))
    u0))

;; Check if position is safe
(define-read-only (is-position-safe (stx-collateral uint) (tips-minted uint) (real-minted uint))
  (>= (calculate-collateral-ratio stx-collateral tips-minted real-minted) MIN-COLLATERAL-RATIO))

;; Get contract stats
(define-read-only (get-contract-stats)
  {
    total-stx-locked: (var-get total-stx-locked),
    total-tips-supply: (ft-get-supply synthetic-tips),
    total-real-supply: (ft-get-supply synthetic-real),
    base-inflation-rate: (var-get base-inflation-rate),
    contract-paused: (var-get contract-paused)
  })

;; Get maximum mintable amounts for given collateral
(define-read-only (get-max-mintable (stx-collateral uint))
  (let (
    (tips-price (get-asset-price "TIPS"))
    (real-price (get-asset-price "REAL"))
    (max-value (/ (* stx-collateral PRECISION) MIN-COLLATERAL-RATIO))
  )
    {
      max-tips: (if (> tips-price u0) (/ max-value tips-price) u0),
      max-real: (if (> real-price u0) (/ max-value real-price) u0),
      max-combined-value: max-value
    }))

;; private functions

;; Calculate collateralization ratio
(define-private (calculate-collateral-ratio (stx-collateral uint) (tips-minted uint) (real-minted uint))
  (let (
    (tips-value (* tips-minted (get-asset-price "TIPS")))
    (real-value (* real-minted (get-asset-price "REAL")))
    (total-debt (+ tips-value real-value))
  )
    (if (is-eq total-debt u0)
      u0
      (/ (* stx-collateral PRECISION) total-debt))))

