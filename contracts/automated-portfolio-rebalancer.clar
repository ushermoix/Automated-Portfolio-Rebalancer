(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-invalid-percentage (err u104))
(define-constant err-portfolio-not-found (err u105))
(define-constant err-token-not-supported (err u106))
(define-constant err-rebalance-not-needed (err u107))
(define-constant err-unauthorized (err u108))
(define-constant err-snapshot-not-found (err u109))
(define-constant err-contract-paused (err u110))
(define-constant err-invalid-name (err u111))

(define-data-var next-portfolio-id uint u1)
(define-data-var rebalance-threshold uint u500)
(define-data-var platform-fee uint u100)
(define-data-var next-snapshot-id uint u1)
(define-data-var contract-paused bool false)

(define-map portfolios
    uint
    {
        owner: principal,
        name: (string-ascii 64),
        total-value: uint,
        last-rebalance: uint,
        active: bool
    }
)

(define-map portfolio-holdings
    { portfolio-id: uint, token: (string-ascii 12) }
    {
        amount: uint,
        target-percentage: uint,
        current-percentage: uint
    }
)

(define-map user-portfolios
    principal
    (list 10 uint)
)

(define-map supported-tokens
    (string-ascii 12)
    {
        contract-address: principal,
        decimals: uint,
        active: bool
    }
)

(define-map token-prices
    (string-ascii 12)
    {
        price: uint,
        last-updated: uint
    }
)

(define-map price-updaters
    principal
    bool
)

(define-map performance-snapshots
    uint
    {
        portfolio-id: uint,
        snapshot-block: uint,
        portfolio-value: uint,
        total-deposits: uint,
        total-withdrawals: uint
    }
)

(define-map portfolio-performance
    uint
    {
        initial-value: uint,
        current-value: uint,
        total-deposits: uint,
        total-withdrawals: uint,
        last-snapshot-id: uint
    }
)

(define-map portfolio-managers
    uint
    principal
)

(define-private (is-contract-owner)
    (is-eq tx-sender contract-owner)
)

(define-private (is-portfolio-owner (portfolio-id uint))
    (match (map-get? portfolios portfolio-id)
        portfolio (is-eq tx-sender (get owner portfolio))
        false
    )
)

(define-private (is-portfolio-operator (portfolio-id uint))
    (match (map-get? portfolios portfolio-id)
        portfolio
        (or
            (is-eq tx-sender (get owner portfolio))
            (match (map-get? portfolio-managers portfolio-id)
                manager (is-eq tx-sender manager)
                false
            )
        )
        false
    )
)

(define-private (calculate-percentage (amount uint) (total uint))
    (if (is-eq total u0)
        u0
        (/ (* amount u10000) total)
    )
)

(define-private (get-token-value (token (string-ascii 12)) (amount uint))
    (match (map-get? token-prices token)
        price-data (* amount (get price price-data))
        u0
    )
)

(define-private (update-portfolio-value (portfolio-id uint))
    (let (
        (portfolio (unwrap! (map-get? portfolios portfolio-id) (err err-portfolio-not-found)))
        (token-list (list "STX" "BTC" "ETH" "USDC"))
    )
    (let (
        (result (fold calculate-total-holding-value token-list { acc: u0, portfolio-id: portfolio-id }))
        (total-value (get acc result))
    )
    (map-set portfolios portfolio-id (merge portfolio { total-value: total-value }))
    (ok total-value)
    ))
)

(define-private (calculate-total-holding-value (token (string-ascii 12)) (context { acc: uint, portfolio-id: uint }))
    (let (
        (acc (get acc context))
        (portfolio-id (get portfolio-id context))
    )
    (match (map-get? portfolio-holdings { portfolio-id: portfolio-id, token: token })
        holding { acc: (+ acc (get-token-value token (get amount holding))), portfolio-id: portfolio-id }
        context
    ))
)

(define-private (needs-rebalancing (portfolio-id uint) (token (string-ascii 12)))
    (match (map-get? portfolio-holdings { portfolio-id: portfolio-id, token: token })
        holding 
        (let (
            (target (get target-percentage holding))
            (current (get current-percentage holding))
            (threshold (var-get rebalance-threshold))
        )
        (or 
            (>= current (+ target threshold))
            (<= current (- target threshold))
        ))
        false
    )
)

(define-public (pause-contract)
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (var-set contract-paused true)
        (ok true)
    )
)

(define-public (resume-contract)
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (var-set contract-paused false)
        (ok true)
    )
)

(define-read-only (is-paused)
    (var-get contract-paused)
)

(define-public (add-supported-token (token (string-ascii 12)) (contract-addr principal) (decimals uint))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (map-set supported-tokens token {
            contract-address: contract-addr,
            decimals: decimals,
            active: true
        })
        (ok true)
    )
)

(define-public (update-token-price (token (string-ascii 12)) (price uint))
    (begin
        (asserts! (or (is-contract-owner) (is-some (map-get? price-updaters tx-sender))) err-owner-only)
        (map-set token-prices token {
            price: price,
            last-updated: stacks-block-height
        })
        (ok true)
    )
)

(define-public (create-portfolio (name (string-ascii 64)))
    (begin
        (asserts! (not (var-get contract-paused)) err-contract-paused)
        (asserts! (> (len name) u0) err-invalid-name)
        (let (
            (portfolio-id (var-get next-portfolio-id))
            (user-portfolio-list (default-to (list) (map-get? user-portfolios tx-sender)))
        )
        (map-set portfolios portfolio-id {
            owner: tx-sender,
            name: name,
            total-value: u0,
            last-rebalance: stacks-block-height,
            active: true
        })
        (map-set user-portfolios tx-sender (unwrap! (as-max-len? (append user-portfolio-list portfolio-id) u10) err-not-found))
        (var-set next-portfolio-id (+ portfolio-id u1))
        (ok portfolio-id)
        )
    )
)

(define-public (grant-price-updater (who principal))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (map-set price-updaters who true)
        (ok true)
    )
)

(define-public (revoke-price-updater (who principal))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (map-delete price-updaters who)
        (ok true)
    )
)

(define-public (set-target-allocation (portfolio-id uint) (token (string-ascii 12)) (target-percentage uint))
    (begin
        (asserts! (is-portfolio-operator portfolio-id) err-unauthorized)
        (asserts! (<= target-percentage u10000) err-invalid-percentage)
        (asserts! (is-some (map-get? supported-tokens token)) err-token-not-supported)
        
        (match (map-get? portfolio-holdings { portfolio-id: portfolio-id, token: token })
            existing-holding
            (map-set portfolio-holdings 
                { portfolio-id: portfolio-id, token: token }
                (merge existing-holding { target-percentage: target-percentage }))
            (map-set portfolio-holdings 
                { portfolio-id: portfolio-id, token: token }
                {
                    amount: u0,
                    target-percentage: target-percentage,
                    current-percentage: u0
                })
        )
        (ok true)
    )
)

(define-public (deposit-token (portfolio-id uint) (token (string-ascii 12)) (amount uint))
    (begin
        (asserts! (is-portfolio-operator portfolio-id) err-unauthorized)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (is-some (map-get? supported-tokens token)) err-token-not-supported)
        
        (match (map-get? portfolio-holdings { portfolio-id: portfolio-id, token: token })
            existing-holding
            (let (
                (new-amount (+ (get amount existing-holding) amount))
            )
            (map-set portfolio-holdings 
                { portfolio-id: portfolio-id, token: token }
                (merge existing-holding { amount: new-amount }))
            (unwrap! (update-portfolio-value portfolio-id) err-not-found)
            (ok true)
            )
            (begin
                (map-set portfolio-holdings 
                    { portfolio-id: portfolio-id, token: token }
                    {
                        amount: amount,
                        target-percentage: u0,
                        current-percentage: u0
                    })
                (unwrap! (update-portfolio-value portfolio-id) err-not-found)
                (ok true)
            )
        )
    )
)

(define-public (withdraw-token (portfolio-id uint) (token (string-ascii 12)) (amount uint))
    (begin
        (asserts! (not (var-get contract-paused)) err-contract-paused)
        (asserts! (is-portfolio-operator portfolio-id) err-unauthorized)
        (asserts! (> amount u0) err-invalid-amount)
        
        (match (map-get? portfolio-holdings { portfolio-id: portfolio-id, token: token })
            holding
            (begin
                (asserts! (>= (get amount holding) amount) err-insufficient-balance)
                (let (
                    (new-amount (- (get amount holding) amount))
                )
                (if (is-eq new-amount u0)
                    (map-delete portfolio-holdings { portfolio-id: portfolio-id, token: token })
                    (map-set portfolio-holdings 
                        { portfolio-id: portfolio-id, token: token }
                        (merge holding { amount: new-amount }))
                )
                (unwrap! (update-portfolio-value portfolio-id) err-not-found)
                (ok true)
                ))
            err-not-found
        )
    )
)

(define-public (rebalance-portfolio (portfolio-id uint))
    (let (
        (portfolio (unwrap! (map-get? portfolios portfolio-id) err-portfolio-not-found))
        (token-list (list "STX" "BTC" "ETH" "USDC"))
    )
    (begin
        (asserts! (is-portfolio-operator portfolio-id) err-unauthorized)
        (unwrap! (update-portfolio-value portfolio-id) err-not-found)
        (unwrap! (fold execute-rebalance-for-token token-list (ok portfolio-id)) err-not-found)
        (map-set portfolios portfolio-id (merge portfolio { last-rebalance: stacks-block-height }))
        (ok true)
    ))
)

(define-private (execute-rebalance-for-token (token (string-ascii 12)) (result (response uint uint)))
    (match result
        ok-value
        (if (needs-rebalancing ok-value token)
            (perform-token-rebalance ok-value token)
            (ok ok-value)
        )
        err-value
        (err err-value)
    )
)

(define-private (perform-token-rebalance (portfolio-id uint) (token (string-ascii 12)))
    (match (map-get? portfolio-holdings { portfolio-id: portfolio-id, token: token })
        holding
        (let (
            (portfolio (unwrap! (map-get? portfolios portfolio-id) err-portfolio-not-found))
            (total-value (get total-value portfolio))
            (target-percentage (get target-percentage holding))
            (target-value (/ (* total-value target-percentage) u10000))
            (current-value (get-token-value token (get amount holding)))
            (token-price (unwrap! (map-get? token-prices token) err-not-found))
        )
        (let (
            (target-amount (/ target-value (get price token-price)))
            (current-amount (get amount holding))
        )
        (map-set portfolio-holdings 
            { portfolio-id: portfolio-id, token: token }
            (merge holding { 
                amount: target-amount,
                current-percentage: (calculate-percentage target-value total-value)
            }))
        (ok portfolio-id)
        ))
        (ok portfolio-id)
    )
)

(define-public (auto-rebalance-all)
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (let (
            (portfolio-ids (list u1 u2 u3 u4 u5))
        )
        (fold trigger-auto-rebalance portfolio-ids (ok u0))
        )
    )
)

(define-private (trigger-auto-rebalance (portfolio-id uint) (result (response uint uint)))
    (match result
        ok-value
        (match (map-get? portfolios portfolio-id)
            portfolio
            (if (get active portfolio)
                (begin 
                    (unwrap! (rebalance-portfolio portfolio-id) err-not-found)
                    (ok portfolio-id)
                )
                (ok portfolio-id)
            )
            (ok portfolio-id)
        )
        err-value
        (err err-value)
    )
)

(define-public (set-rebalance-threshold (new-threshold uint))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (<= new-threshold u2000) err-invalid-percentage)
        (var-set rebalance-threshold new-threshold)
        (ok true)
    )
)

(define-public (toggle-portfolio-status (portfolio-id uint))
    (begin
        (asserts! (not (var-get contract-paused)) err-contract-paused)
        (asserts! (is-portfolio-operator portfolio-id) err-unauthorized)
        (match (map-get? portfolios portfolio-id)
            portfolio
            (begin
                (map-set portfolios portfolio-id
                    (merge portfolio { active: (not (get active portfolio)) }))
                (ok true)
            )
            err-portfolio-not-found
        )
    )
)

(define-public (rename-portfolio (portfolio-id uint) (new-name (string-ascii 64)))
    (begin
        (asserts! (not (var-get contract-paused)) err-contract-paused)
        (asserts! (is-portfolio-operator portfolio-id) err-unauthorized)
        (asserts! (> (len new-name) u0) err-invalid-name)
        (match (map-get? portfolios portfolio-id)
            portfolio
            (begin
                (map-set portfolios portfolio-id
                    (merge portfolio { name: new-name }))
                (ok true)
            )
            err-portfolio-not-found
        )
    )
)

(define-public (set-portfolio-manager (portfolio-id uint) (manager principal))
    (begin
        (asserts! (is-portfolio-owner portfolio-id) err-unauthorized)
        (map-set portfolio-managers portfolio-id manager)
        (ok true)
    )
)

(define-public (clear-portfolio-manager (portfolio-id uint))
    (begin
        (asserts! (is-portfolio-owner portfolio-id) err-unauthorized)
        (map-delete portfolio-managers portfolio-id)
        (ok true)
    )
)

(define-read-only (get-portfolio-manager (portfolio-id uint))
    (map-get? portfolio-managers portfolio-id)
)

(define-public (initialize-performance-tracking (portfolio-id uint))
    (begin
        (asserts! (not (var-get contract-paused)) err-contract-paused)
        (asserts! (is-portfolio-operator portfolio-id) err-unauthorized)
        (asserts! (is-none (map-get? portfolio-performance portfolio-id)) err-not-found)
        (let (
            (portfolio (unwrap! (map-get? portfolios portfolio-id) err-portfolio-not-found))
            (current-value (get total-value portfolio))
        )
        (map-set portfolio-performance portfolio-id {
            initial-value: current-value,
            current-value: current-value,
            total-deposits: u0,
            total-withdrawals: u0,
            last-snapshot-id: u0
        })
        (ok true)
        )
    )
)

(define-public (record-performance-snapshot (portfolio-id uint))
    (begin
        (asserts! (is-portfolio-operator portfolio-id) err-unauthorized)
        (let (
            (portfolio (unwrap! (map-get? portfolios portfolio-id) err-portfolio-not-found))
            (perf (unwrap! (map-get? portfolio-performance portfolio-id) err-snapshot-not-found))
            (snapshot-id (var-get next-snapshot-id))
            (current-value (get total-value portfolio))
        )
        (map-set performance-snapshots snapshot-id {
            portfolio-id: portfolio-id,
            snapshot-block: stacks-block-height,
            portfolio-value: current-value,
            total-deposits: (get total-deposits perf),
            total-withdrawals: (get total-withdrawals perf)
        })
        (map-set portfolio-performance portfolio-id (merge perf {
            current-value: current-value,
            last-snapshot-id: snapshot-id
        }))
        (var-set next-snapshot-id (+ snapshot-id u1))
        (ok snapshot-id)
        )
    )
)

(define-public (update-performance-deposits (portfolio-id uint) (amount uint))
    (begin
        (asserts! (is-portfolio-operator portfolio-id) err-unauthorized)
        (match (map-get? portfolio-performance portfolio-id)
            perf
            (let (
                (new-deposits (+ (get total-deposits perf) amount))
            )
            (map-set portfolio-performance portfolio-id (merge perf {
                total-deposits: new-deposits
            }))
            (ok true)
            )
            (ok true)
        )
    )
)

(define-public (update-performance-withdrawals (portfolio-id uint) (amount uint))
    (begin
        (asserts! (not (var-get contract-paused)) err-contract-paused)
        (asserts! (is-portfolio-operator portfolio-id) err-unauthorized)
        (match (map-get? portfolio-performance portfolio-id)
            perf
            (let (
                (new-withdrawals (+ (get total-withdrawals perf) amount))
            )
            (map-set portfolio-performance portfolio-id (merge perf {
                total-withdrawals: new-withdrawals
            }))
            (ok true)
            )
            (ok true)
        )
    )
)

(define-private (calculate-roi (initial uint) (current uint) (deposits uint) (withdrawals uint))
    (let (
        (net-deposits (- deposits withdrawals))
        (gain (if (>= current (+ initial net-deposits))
            (- current (+ initial net-deposits))
            u0
        ))
    )
    (if (is-eq (+ initial net-deposits) u0)
        u0
        (/ (* gain u10000) (+ initial net-deposits))
    )
    )
)

(define-read-only (get-portfolio (portfolio-id uint))
    (map-get? portfolios portfolio-id)
)

(define-read-only (get-portfolio-holding (portfolio-id uint) (token (string-ascii 12)))
    (map-get? portfolio-holdings { portfolio-id: portfolio-id, token: token })
)

(define-read-only (get-user-portfolios (user principal))
    (map-get? user-portfolios user)
)

(define-read-only (get-token-info (token (string-ascii 12)))
    (map-get? supported-tokens token)
)

(define-read-only (get-token-price (token (string-ascii 12)))
    (map-get? token-prices token)
)

(define-read-only (get-rebalance-threshold)
    (var-get rebalance-threshold)
)

(define-read-only (check-rebalance-needed (portfolio-id uint))
    (let (
        (token-list (list "STX" "BTC" "ETH" "USDC"))
    )
    (fold check-token-rebalance-needed token-list { needed: false, portfolio-id: portfolio-id })
    )
)

(define-private (check-token-rebalance-needed (token (string-ascii 12)) (context { needed: bool, portfolio-id: uint }))
    {
        needed: (or (get needed context) (needs-rebalancing (get portfolio-id context) token)),
        portfolio-id: (get portfolio-id context)
    }
) 

(define-read-only (get-portfolio-performance (portfolio-id uint))
    (map-get? portfolio-performance portfolio-id)
)

(define-read-only (get-performance-snapshot (snapshot-id uint))
    (map-get? performance-snapshots snapshot-id)
)

(define-read-only (calculate-portfolio-roi (portfolio-id uint))
    (match (map-get? portfolio-performance portfolio-id)
        perf
        (ok (calculate-roi
            (get initial-value perf)
            (get current-value perf)
            (get total-deposits perf)
            (get total-withdrawals perf)
        ))
        err-snapshot-not-found
    )
)

(define-read-only (get-portfolio-gain-loss (portfolio-id uint))
    (match (map-get? portfolio-performance portfolio-id)
        perf
        (let (
            (net-deposits (- (get total-deposits perf) (get total-withdrawals perf)))
            (invested-total (+ (get initial-value perf) net-deposits))
            (current (get current-value perf))
        )
        (ok {
            gain-loss: (if (>= current invested-total)
                (- current invested-total)
                (- invested-total current)
            ),
            is-positive: (>= current invested-total)
        })
        )
        err-snapshot-not-found
    )
)