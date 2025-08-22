;; Mining Insurance Automation Smart Contract
;; This contract automates insurance policies for mining operations

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-POLICY-EXPIRED (err u104))
(define-constant ERR-POLICY-NOT-ACTIVE (err u105))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u106))
(define-constant ERR-INVALID-CLAIM (err u107))
(define-constant ERR-PREMIUM-NOT-PAID (err u108))
(define-constant ERR-INVALID-AMOUNT (err u109))
(define-constant ERR-UNAUTHORIZED (err u110))
(define-constant ERR-INVALID-INPUT (err u111))

;; Data Variables
(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var contract-balance uint u0)
(define-data-var minimum-premium uint u1000000) ;; 1 STX in microSTX

;; Policy status constants
(define-constant POLICY-ACTIVE u1)
(define-constant POLICY-EXPIRED u2)
(define-constant POLICY-CANCELLED u3)

;; Claim status constants
(define-constant CLAIM-PENDING u1)
(define-constant CLAIM-APPROVED u2)
(define-constant CLAIM-REJECTED u3)
(define-constant CLAIM-PAID u4)

;; Risk levels
(define-constant RISK-LOW u1)
(define-constant RISK-MEDIUM u2)
(define-constant RISK-HIGH u3)

;; Data Maps
(define-map policies
    { policy-id: uint }
    {
        holder: principal,
        coverage-amount: uint,
        premium: uint,
        risk-level: uint,
        start-block: uint,
        end-block: uint,
        status: uint,
        mining-site: (string-ascii 100),
        equipment-value: uint,
        last-premium-payment: uint
    }
)

(define-map claims
    { claim-id: uint }
    {
        policy-id: uint,
        claimant: principal,
        amount: uint,
        description: (string-ascii 500),
        incident-block: uint,
        claim-block: uint,
        status: uint,
        assessor: (optional principal),
        payout-amount: uint
    }
)

(define-map premium-payments
    { policy-id: uint, payment-id: uint }
    {
        amount: uint,
        payment-block: uint,
        period-start: uint,
        period-end: uint
    }
)

(define-map authorized-assessors
    { assessor: principal }
    { authorized: bool }
)

(define-map policy-holders
    { holder: principal }
    { active-policies: (list 100 uint) }
)

;; Input validation functions
(define-private (is-valid-string (input (string-ascii 500)))
    (> (len input) u0)
)

(define-private (is-valid-mining-site (site (string-ascii 100)))
    (and (> (len site) u0) (<= (len site) u100))
)

(define-private (is-valid-policy-id (policy-id uint))
    (and (> policy-id u0) (< policy-id (var-get next-policy-id)))
)

(define-private (is-valid-claim-id (claim-id uint))
    (and (> claim-id u0) (< claim-id (var-get next-claim-id)))
)

(define-private (is-valid-principal (user principal))
    (not (is-eq user (as-contract tx-sender)))
)

;; Private Functions
(define-private (calculate-premium (coverage-amount uint) (risk-level uint) (duration uint))
    (let
        (
            (base-rate (/ coverage-amount u100)) ;; 1% of coverage as base
            (risk-multiplier 
                (if (is-eq risk-level RISK-LOW) u1
                (if (is-eq risk-level RISK-MEDIUM) u2 u3)))
            (duration-blocks duration)
        )
        (* base-rate (* risk-multiplier (/ duration-blocks u2100))) ;; Adjust for duration
    )
)

(define-private (is-policy-active (policy-id uint))
    (match (map-get? policies { policy-id: policy-id })
        policy-data 
        (and 
            (is-eq (get status policy-data) POLICY-ACTIVE)
            (< block-height (get end-block policy-data))
        )
        false
    )
)

(define-private (is-premium-current (policy-id uint))
    (match (map-get? policies { policy-id: policy-id })
        policy-data
        (let
            (
                (blocks-per-month u4320) ;; Approximate blocks per month
                (last-payment (get last-premium-payment policy-data))
                (grace-period u1440) ;; 10 days in blocks
            )
            (< (- block-height last-payment) (+ blocks-per-month grace-period))
        )
        false
    )
)

(define-private (add-policy-to-holder (holder principal) (policy-id uint))
    (let
        (
            (current-policies 
                (default-to 
                    (list) 
                    (get active-policies (map-get? policy-holders { holder: holder }))
                )
            )
            (updated-policies (unwrap! (as-max-len? (append current-policies policy-id) u100) (err u999)))
        )
        (begin
            (map-set policy-holders 
                { holder: holder }
                { active-policies: updated-policies }
            )
            (ok true)
        )
    )
)

;; Public Functions

;; Create a new insurance policy
(define-public (create-policy 
    (coverage-amount uint) 
    (risk-level uint) 
    (duration uint) 
    (mining-site (string-ascii 100))
    (equipment-value uint)
)
    (let
        (
            (validated-site mining-site) ;; Keep original for validation
            (policy-id (var-get next-policy-id))
            (premium (calculate-premium coverage-amount risk-level duration))
            (start-block block-height)
            (end-block (+ block-height duration))
        )
        ;; Input validation
        (asserts! (> coverage-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= equipment-value u0) ERR-INVALID-AMOUNT)
        (asserts! (>= premium (var-get minimum-premium)) ERR-INVALID-AMOUNT)
        (asserts! (or (is-eq risk-level RISK-LOW) 
                     (or (is-eq risk-level RISK-MEDIUM) (is-eq risk-level RISK-HIGH))) 
                 ERR-INVALID-AMOUNT)
        (asserts! (is-valid-mining-site validated-site) ERR-INVALID-INPUT)
        (asserts! (> duration u0) ERR-INVALID-AMOUNT)
        
        ;; Transfer premium payment
        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
        
        ;; Create policy with validated inputs
        (map-set policies
            { policy-id: policy-id }
            {
                holder: tx-sender,
                coverage-amount: coverage-amount,
                premium: premium,
                risk-level: risk-level,
                start-block: start-block,
                end-block: end-block,
                status: POLICY-ACTIVE,
                mining-site: validated-site,
                equipment-value: equipment-value,
                last-premium-payment: block-height
            }
        )
        
        ;; Add to holder's policy list
        (try! (add-policy-to-holder tx-sender policy-id))
        
        ;; Update contract balance
        (var-set contract-balance (+ (var-get contract-balance) premium))
        (var-set next-policy-id (+ policy-id u1))
        
        (ok policy-id)
    )
)

;; Pay monthly premium
(define-public (pay-premium (policy-id uint))
    (let
        (
            (validated-policy-id policy-id)
        )
        ;; Input validation
        (asserts! (is-valid-policy-id validated-policy-id) ERR-INVALID-INPUT)
        
        (match (map-get? policies { policy-id: validated-policy-id })
            policy-data
            (let
                (
                    (premium (get premium policy-data))
                    (holder (get holder policy-data))
                )
                (asserts! (is-eq tx-sender holder) ERR-UNAUTHORIZED)
                (asserts! (is-eq (get status policy-data) POLICY-ACTIVE) ERR-POLICY-NOT-ACTIVE)
                (asserts! (< block-height (get end-block policy-data)) ERR-POLICY-EXPIRED)
                
                ;; Transfer premium
                (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
                
                ;; Update policy
                (map-set policies
                    { policy-id: validated-policy-id }
                    (merge policy-data { last-premium-payment: block-height })
                )
                
                ;; Update contract balance
                (var-set contract-balance (+ (var-get contract-balance) premium))
                
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Submit an insurance claim
(define-public (submit-claim 
    (policy-id uint) 
    (claim-amount uint) 
    (description (string-ascii 500))
    (incident-block uint)
)
    (let
        (
            (validated-policy-id policy-id)
            (validated-description description)
            (claim-id (var-get next-claim-id))
        )
        ;; Input validation
        (asserts! (is-valid-policy-id validated-policy-id) ERR-INVALID-INPUT)
        (asserts! (is-valid-string validated-description) ERR-INVALID-INPUT)
        (asserts! (> claim-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= incident-block block-height) ERR-INVALID-CLAIM)
        
        (asserts! (is-some (map-get? policies { policy-id: validated-policy-id })) ERR-NOT-FOUND)
        (asserts! (is-policy-active validated-policy-id) ERR-POLICY-NOT-ACTIVE)
        (asserts! (is-premium-current validated-policy-id) ERR-PREMIUM-NOT-PAID)
        
        (let
            (
                (policy-data (unwrap! (map-get? policies { policy-id: validated-policy-id }) ERR-NOT-FOUND))
            )
            (asserts! (is-eq tx-sender (get holder policy-data)) ERR-UNAUTHORIZED)
            (asserts! (<= claim-amount (get coverage-amount policy-data)) ERR-INVALID-AMOUNT)
            (asserts! (>= incident-block (get start-block policy-data)) ERR-INVALID-CLAIM)
            (asserts! (<= incident-block (get end-block policy-data)) ERR-INVALID-CLAIM)
            
            ;; Create claim with validated inputs
            (map-set claims
                { claim-id: claim-id }
                {
                    policy-id: validated-policy-id,
                    claimant: tx-sender,
                    amount: claim-amount,
                    description: validated-description,
                    incident-block: incident-block,
                    claim-block: block-height,
                    status: CLAIM-PENDING,
                    assessor: none,
                    payout-amount: u0
                }
            )
            
            (var-set next-claim-id (+ claim-id u1))
            (ok claim-id)
        )
    )
)

;; Authorize an assessor (owner only)
(define-public (authorize-assessor (assessor principal))
    (let
        (
            (validated-assessor assessor)
        )
        ;; Input validation
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (is-valid-principal validated-assessor) ERR-INVALID-INPUT)
        
        (map-set authorized-assessors { assessor: validated-assessor } { authorized: true })
        (ok true)
    )
)

;; Assess a claim (authorized assessors only)
(define-public (assess-claim (claim-id uint) (approved bool) (payout-amount uint))
    (let
        (
            (validated-claim-id claim-id)
        )
        ;; Input validation
        (asserts! (is-valid-claim-id validated-claim-id) ERR-INVALID-INPUT)
        (asserts! (>= payout-amount u0) ERR-INVALID-AMOUNT)
        
        (match (map-get? claims { claim-id: validated-claim-id })
            claim-data
            (begin
                (asserts! (default-to false (get authorized (map-get? authorized-assessors { assessor: tx-sender }))) ERR-UNAUTHORIZED)
                (asserts! (is-eq (get status claim-data) CLAIM-PENDING) ERR-CLAIM-ALREADY-PROCESSED)
                
                (let
                    (
                        (new-status (if approved CLAIM-APPROVED CLAIM-REJECTED))
                        (final-payout (if approved payout-amount u0))
                    )
                    (asserts! (<= payout-amount (get amount claim-data)) ERR-INVALID-AMOUNT)
                    
                    ;; Update claim
                    (map-set claims
                        { claim-id: validated-claim-id }
                        (merge claim-data {
                            status: new-status,
                            assessor: (some tx-sender),
                            payout-amount: final-payout
                        })
                    )
                    
                    ;; If approved and payout > 0, process payment
                    (if (and approved (> final-payout u0))
                        (process-payout validated-claim-id)
                        (ok true)
                    )
                )
            )
            ERR-NOT-FOUND
        )
    )
)

;; Process payout for approved claim
(define-private (process-payout (claim-id uint))
    (match (map-get? claims { claim-id: claim-id })
        claim-data
        (begin
            (asserts! (is-eq (get status claim-data) CLAIM-APPROVED) ERR-INVALID-CLAIM)
            (asserts! (>= (var-get contract-balance) (get payout-amount claim-data)) ERR-INSUFFICIENT-FUNDS)
            
            ;; Transfer payout
            (try! (as-contract (stx-transfer? (get payout-amount claim-data) tx-sender (get claimant claim-data))))
            
            ;; Update claim status
            (map-set claims
                { claim-id: claim-id }
                (merge claim-data { status: CLAIM-PAID })
            )
            
            ;; Update contract balance
            (var-set contract-balance (- (var-get contract-balance) (get payout-amount claim-data)))
            
            (ok true)
        )
        ERR-NOT-FOUND
    )
)

;; Cancel policy (holder only)
(define-public (cancel-policy (policy-id uint))
    (let
        (
            (validated-policy-id policy-id)
        )
        ;; Input validation
        (asserts! (is-valid-policy-id validated-policy-id) ERR-INVALID-INPUT)
        
        (match (map-get? policies { policy-id: validated-policy-id })
            policy-data
            (begin
                (asserts! (is-eq tx-sender (get holder policy-data)) ERR-UNAUTHORIZED)
                (asserts! (is-eq (get status policy-data) POLICY-ACTIVE) ERR-POLICY-NOT-ACTIVE)
                
                ;; Update policy status
                (map-set policies
                    { policy-id: validated-policy-id }
                    (merge policy-data { status: POLICY-CANCELLED })
                )
                
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; Read-only functions

;; Get policy details
(define-read-only (get-policy (policy-id uint))
    (map-get? policies { policy-id: policy-id })
)

;; Get claim details
(define-read-only (get-claim (claim-id uint))
    (map-get? claims { claim-id: claim-id })
)

;; Get policy holder's active policies
(define-read-only (get-holder-policies (holder principal))
    (get active-policies (map-get? policy-holders { holder: holder }))
)

;; Check if assessor is authorized
(define-read-only (is-authorized-assessor (assessor principal))
    (default-to false (get authorized (map-get? authorized-assessors { assessor: assessor })))
)

;; Get contract balance
(define-read-only (get-contract-balance)
    (var-get contract-balance)
)

;; Get next policy ID
(define-read-only (get-next-policy-id)
    (var-get next-policy-id)
)

;; Get next claim ID
(define-read-only (get-next-claim-id)
    (var-get next-claim-id)
)

;; Check if policy is active and premium is current
(define-read-only (is-policy-valid (policy-id uint))
    (let
        (
            (validated-policy-id policy-id)
        )
        (and (is-policy-active validated-policy-id) (is-premium-current validated-policy-id))
    )
)

;; Calculate premium quote
(define-read-only (get-premium-quote (coverage-amount uint) (risk-level uint) (duration uint))
    (calculate-premium coverage-amount risk-level duration)
)

;; Owner functions

;; Withdraw contract funds (owner only)
(define-public (withdraw-funds (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= amount (var-get contract-balance)) ERR-INSUFFICIENT-FUNDS)
        
        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER)))
        (var-set contract-balance (- (var-get contract-balance) amount))
        
        (ok amount)
    )
)

;; Update minimum premium (owner only)
(define-public (set-minimum-premium (new-minimum uint))
    (let
        (
            (validated-minimum new-minimum)
        )
        ;; Input validation
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (> validated-minimum u0) ERR-INVALID-AMOUNT)
        
        (var-set minimum-premium validated-minimum)
        (ok true)
    )
)