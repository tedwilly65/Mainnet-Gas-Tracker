;; Real-time Gas Estimator for Mainnet Contracts
;; Provides accurate gas cost estimation for Stacks smart contract operations

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_CONTRACT (err u101))
(define-constant ERR_INVALID_FUNCTION (err u102))
(define-constant ERR_ESTIMATION_FAILED (err u103))
(define-constant ERR_INSUFFICIENT_DATA (err u104))
(define-constant ERR_NETWORK_ERROR (err u105))

;; Gas cost constants (in microSTX)
(define-constant BASE_EXECUTION_COST u1000)
(define-constant STORAGE_WRITE_COST u5000)
(define-constant STORAGE_READ_COST u1000)
(define-constant TRANSFER_COST u2500)
(define-constant CONTRACT_CALL_COST u3000)
(define-constant LOOP_ITERATION_COST u500)
(define-constant COMPLEXITY_MULTIPLIER u100)

;; Network congestion levels
(define-constant CONGESTION_LOW u1)
(define-constant CONGESTION_MEDIUM u2)
(define-constant CONGESTION_HIGH u3)
(define-constant CONGESTION_EXTREME u4)

;; Function complexity categories
(define-constant COMPLEXITY_SIMPLE u1)
(define-constant COMPLEXITY_MODERATE u2)
(define-constant COMPLEXITY_COMPLEX u3)
(define-constant COMPLEXITY_VERY_COMPLEX u4)

;; Contract gas profiles
(define-map contract-profiles
    principal
    {
        average-gas-cost: uint,
        function-count: uint,
        complexity-score: uint,
        total-executions: uint,
        last-updated: uint,
        verified: bool
    }
)

;; Function gas costs
(define-map function-gas-costs
    {contract: principal, function-name: (string-ascii 50)}
    {
        base-cost: uint,
        variable-cost: uint,
        complexity: uint,
        execution-count: uint,
        average-actual-cost: uint,
        last-execution: uint
    }
)

;; Real-time network metrics
(define-map network-metrics
    uint  ;; block height
    {
        total-transactions: uint,
        average-gas-used: uint,
        congestion-level: uint,
        gas-price-multiplier: uint,
        timestamp: uint
    }
)

;; Gas estimation history
(define-map estimation-history
    {user: principal, estimation-id: uint}
    {
        contract-address: principal,
        function-name: (string-ascii 50),
        parameters: (string-ascii 1000),
        estimated-gas: uint,
        actual-gas: (optional uint),
        accuracy-score: (optional uint),
        created-at: uint,
        executed-at: (optional uint)
    }
)

;; User estimation stats
(define-map user-stats
    principal
    {
        total-estimations: uint,
        accurate-estimations: uint,
        total-gas-saved: uint,
        subscription-tier: uint,
        api-calls-remaining: uint
    }
)

;; Data variables
(define-data-var current-network-congestion uint CONGESTION_LOW)
(define-data-var base-gas-price uint u1000)
(define-data-var next-estimation-id uint u1)
(define-data-var total-contracts-analyzed uint u0)
(define-data-var estimation-accuracy-threshold uint u95) ;; 95% accuracy

;; Real-time gas estimation for contract function calls
(define-public (estimate-gas
    (contract-address principal)
    (function-name (string-ascii 50))
    (parameters (string-ascii 1000))
)
    (let
        (
            (estimation-id (var-get next-estimation-id))
            (contract-profile (get-contract-profile contract-address))
            (function-cost (get-function-cost contract-address function-name))
            (network-congestion (var-get current-network-congestion))
            (base-estimate (calculate-base-gas-estimate contract-profile function-cost parameters))
            (congestion-adjusted (apply-congestion-multiplier base-estimate network-congestion))
            (final-estimate (apply-complexity-adjustments congestion-adjusted contract-profile function-cost))
            (user-stats-data (default-to 
                {total-estimations: u0, accurate-estimations: u0, total-gas-saved: u0, subscription-tier: u0, api-calls-remaining: u100}
                (map-get? user-stats tx-sender)
            ))
        )
        
        ;; Check API limits for non-premium users
        (asserts! (or 
            (> (get subscription-tier user-stats-data) u0)
            (> (get api-calls-remaining user-stats-data) u0)
        ) ERR_UNAUTHORIZED)
        
        ;; Store estimation
        (map-set estimation-history
            {user: tx-sender, estimation-id: estimation-id}
            {
                contract-address: contract-address,
                function-name: function-name,
                parameters: parameters,
                estimated-gas: final-estimate,
                actual-gas: none,
                accuracy-score: none,
                created-at: stacks-block-height,
                executed-at: none
            }
        )
        
        ;; Update user stats
        (map-set user-stats tx-sender
            (merge user-stats-data {
                total-estimations: (+ (get total-estimations user-stats-data) u1),
                api-calls-remaining: (if (is-eq (get subscription-tier user-stats-data) u0)
                    (- (get api-calls-remaining user-stats-data) u1)
                    (get api-calls-remaining user-stats-data)
                )
            })
        )
        
        (var-set next-estimation-id (+ estimation-id u1))
        
        (ok {
            estimation-id: estimation-id,
            estimated-gas: final-estimate,
            confidence-score: (calculate-confidence-score contract-profile function-cost),
            network-congestion: network-congestion,
            breakdown: {
                base-cost: base-estimate,
                congestion-multiplier: (get-congestion-multiplier network-congestion),
                complexity-adjustment: (- final-estimate congestion-adjusted)
            }
        })
    )
)

;; Batch gas estimation for multiple function calls
(define-public (estimate-gas-batch
    (calls (list 10 {contract: principal, function: (string-ascii 50), params: (string-ascii 1000)}))
)
    (let
        (
            (user-stats-data (default-to 
                {total-estimations: u0, accurate-estimations: u0, total-gas-saved: u0, subscription-tier: u0, api-calls-remaining: u100}
                (map-get? user-stats tx-sender)
            ))
            (batch-size (len calls))
            (api-cost (* batch-size u1))
        )
        
        ;; Check subscription tier for batch operations
        (asserts! (> (get subscription-tier user-stats-data) u1) ERR_UNAUTHORIZED)
        
        ;; Process batch estimation
        (ok (map estimate-single-call calls))
    )
)

;; Update actual gas cost after execution
(define-public (update-actual-gas
    (estimation-id uint)
    (actual-gas uint)
)
    (let
        (
            (estimation (unwrap! 
                (map-get? estimation-history {user: tx-sender, estimation-id: estimation-id})
                ERR_INVALID_CONTRACT
            ))
            (estimated-gas (get estimated-gas estimation))
            (accuracy (calculate-accuracy estimated-gas actual-gas))
            (user-stats-data (unwrap! (map-get? user-stats tx-sender) ERR_UNAUTHORIZED))
        )
        
        ;; Update estimation with actual results
        (map-set estimation-history
            {user: tx-sender, estimation-id: estimation-id}
            (merge estimation {
                actual-gas: (some actual-gas),
                accuracy-score: (some accuracy),
                executed-at: (some stacks-block-height)
            })
        )
        
        ;; Update function gas costs with real data
        (update-function-gas-data 
            (get contract-address estimation)
            (get function-name estimation)
            actual-gas
        )
        
        ;; Update user statistics
        (let
            (
                (is-accurate (>= accuracy (var-get estimation-accuracy-threshold)))
                (gas-diff (if (> estimated-gas actual-gas) 
                    (- estimated-gas actual-gas) 
                    u0
                ))
            )
            
            (map-set user-stats tx-sender
                (merge user-stats-data {
                    accurate-estimations: (if is-accurate 
                        (+ (get accurate-estimations user-stats-data) u1)
                        (get accurate-estimations user-stats-data)
                    ),
                    total-gas-saved: (+ (get total-gas-saved user-stats-data) gas-diff)
                })
            )
        )
        
        (ok {
            accuracy: accuracy,
            gas-difference: (if (> estimated-gas actual-gas) 
                (- estimated-gas actual-gas) 
                (- actual-gas estimated-gas)
            ),
            was-overestimate: (> estimated-gas actual-gas)
        })
    )
)

;; Analyze contract for gas patterns
(define-public (analyze-contract (contract-address principal))
    (let
        (
            (existing-profile (map-get? contract-profiles contract-address))
            (analysis-result (perform-contract-analysis contract-address))
        )
        
        ;; Only contract owner or platform admin can trigger analysis
        (asserts! (or 
            (is-eq tx-sender CONTRACT_OWNER)
            (is-eq tx-sender contract-address)
        ) ERR_UNAUTHORIZED)
        
        ;; Store or update contract profile
        (map-set contract-profiles contract-address analysis-result)
        
        ;; Update total contracts analyzed
        (var-set total-contracts-analyzed 
            (+ (var-get total-contracts-analyzed) u1)
        )
        
        (ok analysis-result)
    )
)

;; Update network metrics (called by oracle or admin)
(define-public (update-network-metrics
    (current-block uint)
    (total-txs uint)
    (avg-gas uint)
    (congestion uint)
)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        
        (map-set network-metrics current-block {
            total-transactions: total-txs,
            average-gas-used: avg-gas,
            congestion-level: congestion,
            gas-price-multiplier: (get-congestion-multiplier congestion),
            timestamp: stacks-block-height
        })
        
        (var-set current-network-congestion congestion)
        
        (ok true)
    )
)

;; Get gas estimation for specific contract and function
(define-read-only (get-gas-estimate
    (contract-address principal)
    (function-name (string-ascii 50))
)
    (let
        (
            (contract-profile (get-contract-profile contract-address))
            (function-cost (get-function-cost contract-address function-name))
            (base-estimate (+ 
                (get base-cost function-cost)
                (* (get complexity-score contract-profile) COMPLEXITY_MULTIPLIER)
            ))
            (network-multiplier (get-congestion-multiplier (var-get current-network-congestion)))
            (final-estimate (* base-estimate network-multiplier))
        )
        
        (ok {
            base-gas: base-estimate,
            network-adjusted: final-estimate,
            confidence: (calculate-confidence-score contract-profile function-cost),
            last-updated: (get last-updated contract-profile)
        })
    )
)

;; Get current network congestion and gas prices
(define-read-only (get-network-status)
    (let
        (
            (current-block stacks-block-height)
            (recent-metrics (default-to
                {total-transactions: u0, average-gas-used: u0, congestion-level: u1, gas-price-multiplier: u100, timestamp: u0}
                (map-get? network-metrics current-block)
            ))
        )
        
        (ok {
            congestion-level: (var-get current-network-congestion),
            base-gas-price: (var-get base-gas-price),
            current-multiplier: (get gas-price-multiplier recent-metrics),
            total-transactions: (get total-transactions recent-metrics),
            average-gas-used: (get average-gas-used recent-metrics),
            last-updated: (get timestamp recent-metrics)
        })
    )
)

;; Get user estimation statistics
(define-read-only (get-user-stats (user principal))
    (map-get? user-stats user)
)

;; Get estimation history for user
(define-read-only (get-estimation-history (user principal) (estimation-id uint))
    (map-get? estimation-history {user: user, estimation-id: estimation-id})
)

;; Get contract analysis profile
(define-read-only (get-contract-profile (contract-address principal))
    (default-to
        {average-gas-cost: BASE_EXECUTION_COST, function-count: u0, complexity-score: u1, total-executions: u0, last-updated: u0, verified: false}
        (map-get? contract-profiles contract-address)
    )
)

;; Private helper functions

(define-private (calculate-base-gas-estimate
    (contract-profile {average-gas-cost: uint, function-count: uint, complexity-score: uint, total-executions: uint, last-updated: uint, verified: bool})
    (function-cost {base-cost: uint, variable-cost: uint, complexity: uint, execution-count: uint, average-actual-cost: uint, last-execution: uint})
    (parameters (string-ascii 1000))
)
    (let
        (
            (base-cost (if (> (get base-cost function-cost) u0)
                (get base-cost function-cost)
                (get average-gas-cost contract-profile)
            ))
            (param-complexity (estimate-parameter-complexity parameters))
            (variable-cost (* (get variable-cost function-cost) param-complexity))
        )
        (+ base-cost variable-cost)
    )
)

(define-private (apply-congestion-multiplier (base-gas uint) (congestion uint))
    (let
        (
            (multiplier (get-congestion-multiplier congestion))
        )
        (/ (* base-gas multiplier) u100)
    )
)

(define-private (apply-complexity-adjustments
    (gas-estimate uint)
    (contract-profile {average-gas-cost: uint, function-count: uint, complexity-score: uint, total-executions: uint, last-updated: uint, verified: bool})
    (function-cost {base-cost: uint, variable-cost: uint, complexity: uint, execution-count: uint, average-actual-cost: uint, last-execution: uint})
)
    (let
        (
            (complexity-adjustment (* (get complexity function-cost) COMPLEXITY_MULTIPLIER))
            (verification-bonus (if (get verified contract-profile) u0 u500))
        )
        (+ gas-estimate complexity-adjustment verification-bonus)
    )
)

(define-private (get-congestion-multiplier (congestion uint))
    (if (is-eq congestion CONGESTION_LOW)
        u100  ;; 1.0x
        (if (is-eq congestion CONGESTION_MEDIUM)
            u150  ;; 1.5x
            (if (is-eq congestion CONGESTION_HIGH)
                u200  ;; 2.0x
                u300  ;; 3.0x (extreme)
            )
        )
    )
)

(define-private (calculate-confidence-score
    (contract-profile {average-gas-cost: uint, function-count: uint, complexity-score: uint, total-executions: uint, last-updated: uint, verified: bool})
    (function-cost {base-cost: uint, variable-cost: uint, complexity: uint, execution-count: uint, average-actual-cost: uint, last-execution: uint})
)
    (let
        (
            (raw-execution-score (* (get execution-count function-cost) u5))
            (execution-score (if (> raw-execution-score u100) u100 raw-execution-score))
            (verification-score (if (get verified contract-profile) u20 u0))
            (recency-score (if (> (get last-execution function-cost) (- stacks-block-height u1000)) u10 u0))
            (total-score (+ execution-score verification-score recency-score))
        )
        (if (> total-score u100) u100 total-score)
    )
)

(define-private (estimate-parameter-complexity (parameters (string-ascii 1000)))
    ;; Simplified parameter complexity estimation based on string length
    (let
        (
            (param-length (len parameters))
        )
        (if (< param-length u100)
            u1
            (if (< param-length u300)
                u2
                (if (< param-length u600)
                    u3
                    u4
                )
            )
        )
    )
)

(define-private (calculate-accuracy (estimated uint) (actual uint))
    (let
        (
            (difference (if (> estimated actual) 
                (- estimated actual) 
                (- actual estimated)
            ))
            (percentage-diff (/ (* difference u100) actual))
            (capped-diff (if (> percentage-diff u100) u100 percentage-diff))
        )
        (- u100 capped-diff)
    )
)

(define-private (get-function-cost (contract-address principal) (function-name (string-ascii 50)))
    (default-to
        {base-cost: BASE_EXECUTION_COST, variable-cost: u500, complexity: u1, execution-count: u0, average-actual-cost: u0, last-execution: u0}
        (map-get? function-gas-costs {contract: contract-address, function-name: function-name})
    )
)

(define-private (update-function-gas-data
    (contract-address principal)
    (function-name (string-ascii 50))
    (actual-gas uint)
)
    (let
        (
            (current-data (get-function-cost contract-address function-name))
            (new-execution-count (+ (get execution-count current-data) u1))
            (new-average (/ 
                (+ (* (get average-actual-cost current-data) (get execution-count current-data)) actual-gas)
                new-execution-count
            ))
        )
        
        (map-set function-gas-costs
            {contract: contract-address, function-name: function-name}
            (merge current-data {
                execution-count: new-execution-count,
                average-actual-cost: new-average,
                last-execution: stacks-block-height
            })
        )
    )
)

(define-private (perform-contract-analysis (contract-address principal))
    ;; Simplified contract analysis - in real implementation would analyze contract code
    {
        average-gas-cost: (* BASE_EXECUTION_COST u2),
        function-count: u5,
        complexity-score: u2,
        total-executions: u0,
        last-updated: stacks-block-height,
        verified: false
    }
)

(define-private (estimate-single-call (call {contract: principal, function: (string-ascii 50), params: (string-ascii 1000)}))
    (let
        (
            (contract-profile (get-contract-profile (get contract call)))
            (function-cost (get-function-cost (get contract call) (get function call)))
            (base-estimate (calculate-base-gas-estimate contract-profile function-cost (get params call)))
            (network-congestion (var-get current-network-congestion))
            (final-estimate (apply-congestion-multiplier base-estimate network-congestion))
        )
        {
            contract: (get contract call),
            function: (get function call),
            estimated-gas: final-estimate,
            confidence: (calculate-confidence-score contract-profile function-cost)
        }
    )
)

;; Subscription management
(define-public (subscribe (tier uint) (duration uint))
    (let
        (
            (cost (* tier duration u1000000))  ;; 1 STX per tier per 1000 blocks
            (api-limit (if (is-eq tier u1) u1000 (if (is-eq tier u2) u5000 u20000)))
        )
        (try! (stx-transfer? cost tx-sender CONTRACT_OWNER))
        
        (map-set user-stats tx-sender {
            total-estimations: u0,
            accurate-estimations: u0,
            total-gas-saved: u0,
            subscription-tier: tier,
            api-calls-remaining: api-limit
        })
        
        (ok true)
    )
)

;; Admin functions
(define-public (set-base-gas-price (new-price uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set base-gas-price new-price)
        (ok true)
    )
)

(define-public (set-accuracy-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-threshold u100) ERR_INVALID_CONTRACT)
        (var-set estimation-accuracy-threshold new-threshold)
        (ok true)
    )
)