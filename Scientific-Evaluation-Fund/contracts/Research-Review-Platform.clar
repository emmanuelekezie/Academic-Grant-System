;; Decentralized Research Grant Smart Contract
;; A transparent, automated system for peer-reviewed research funding allocation
;; Enables researchers to submit proposals that are evaluated by authorized experts
;; Funding is distributed automatically based on consensus scoring above threshold

;; Administrative configuration
(define-constant contract-owner tx-sender)
(define-constant proposal-title-max-length u200)
(define-constant proposal-description-max-length u2000)
(define-constant funding-amount-minimum u1000000)
(define-constant funding-amount-maximum u100000000000)
(define-constant evaluation-window-blocks u144)
(define-constant evaluator-quorum-minimum u3)
(define-constant score-maximum-value u100)
(define-constant approval-score-threshold u70)
(define-constant contract-balance-ceiling u1000000000000)

;; Error code definitions for operational failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-INVALID-PROPOSAL-TITLE (err u102))
(define-constant ERR-INVALID-PROPOSAL-DESCRIPTION (err u103))
(define-constant ERR-INVALID-FUNDING-AMOUNT (err u104))
(define-constant ERR-PROPOSAL-ALREADY-EXISTS (err u105))
(define-constant ERR-PROPOSAL-ALREADY-EVALUATED (err u106))
(define-constant ERR-EVALUATION-PERIOD-NOT-ENDED (err u107))
(define-constant ERR-INSUFFICIENT-CONTRACT-BALANCE (err u108))
(define-constant ERR-EVALUATOR-ALREADY-VOTED (err u109))
(define-constant ERR-INVALID-SCORE (err u110))
(define-constant ERR-NOT-AUTHORIZED-EVALUATOR (err u111))
(define-constant ERR-PROPOSAL-ALREADY-FUNDED (err u112))
(define-constant ERR-PROPOSAL-NOT-APPROVED (err u113))
(define-constant ERR-EVALUATION-PERIOD-ACTIVE (err u114))
(define-constant ERR-INSUFFICIENT-EVALUATIONS (err u115))
(define-constant ERR-TRANSFER-FAILED (err u116))
(define-constant ERR-INVALID-EVALUATOR (err u117))
(define-constant ERR-CONTRACT-BALANCE-OVERFLOW (err u118))

;; Global state tracking for proposal sequencing and funding totals
(define-data-var proposal-sequence-counter uint u1)
(define-data-var cumulative-grants-awarded uint u0)
(define-data-var treasury-balance uint u0)

;; Core proposal registry containing all submission details and evaluation results
(define-map research-proposals
    { proposal-id: uint }
    {
        title: (string-ascii 200),
        description: (string-ascii 2000),
        researcher: principal,
        funding-requested: uint,
        submission-block: uint,
        status: (string-ascii 20),
        total-score: uint,
        evaluation-count: uint,
        final-score: uint
    }
)

;; Granular evaluation records storing individual reviewer assessments
(define-map evaluation-records
    { proposal-id: uint, evaluator: principal }
    {
        technical-score: uint,
        innovation-score: uint,
        feasibility-score: uint,
        impact-score: uint,
        overall-score: uint,
        evaluation-block: uint
    }
)

;; Registry of approved evaluators with performance tracking
(define-map evaluator-registry
    { evaluator: principal }
    { 
        authorized: bool,
        evaluation-count: uint,
        reputation-score: uint
    }
)

;; Transaction ledger for disbursed grants
(define-map disbursement-ledger
    { proposal-id: uint }
    {
        amount-funded: uint,
        funding-block: uint,
        funding-transaction: (optional (buff 32))
    }
)

;; Retrieve complete proposal information by identifier
(define-read-only (get-proposal-details (proposal-id uint))
    (map-get? research-proposals { proposal-id: proposal-id })
)

;; Fetch evaluation data for specific proposal and evaluator combination
(define-read-only (get-evaluation-record (proposal-id uint) (evaluator principal))
    (map-get? evaluation-records { proposal-id: proposal-id, evaluator: evaluator })
)

;; Verify evaluator authorization status
(define-read-only (check-evaluator-authorization (evaluator principal))
    (match (map-get? evaluator-registry { evaluator: evaluator })
        evaluator-data (get authorized evaluator-data)
        false
    )
)

;; Retrieve current protocol statistics and financial state
(define-read-only (get-protocol-statistics)
    {
        next-proposal-id: (var-get proposal-sequence-counter),
        total-grants-distributed: (var-get cumulative-grants-awarded),
        contract-balance: (var-get treasury-balance)
    }
)

;; Access historical disbursement information for proposal
(define-read-only (get-disbursement-record (proposal-id uint))
    (map-get? disbursement-ledger { proposal-id: proposal-id })
)

;; Determine if evaluation window has closed based on block height
(define-read-only (has-evaluation-window-closed (submission-block uint))
    (>= (- block-height submission-block) evaluation-window-blocks)
)

;; Validate proposal title meets length requirements
(define-private (validate-title-format (title (string-ascii 200)))
    (and 
        (> (len title) u0)
        (<= (len title) proposal-title-max-length)
    )
)

;; Validate proposal description meets length requirements
(define-private (validate-description-format (description (string-ascii 2000)))
    (and 
        (> (len description) u0)
        (<= (len description) proposal-description-max-length)
    )
)

;; Verify funding request falls within acceptable bounds
(define-private (validate-funding-range (amount uint))
    (and 
        (>= amount funding-amount-minimum)
        (<= amount funding-amount-maximum)
    )
)

;; Confirm evaluation score does not exceed maximum
(define-private (validate-score-value (score uint))
    (<= score score-maximum-value)
)

;; Ensure evaluator principal meets eligibility criteria
(define-private (validate-evaluator-principal (evaluator principal))
    (and
        (not (is-eq evaluator (as-contract tx-sender)))
        (not (is-eq evaluator contract-owner))
        true
    )
)

;; Verify treasury deposit will not cause overflow or exceed ceiling
(define-private (validate-treasury-deposit (amount uint))
    (let 
        (
            (current-treasury (var-get treasury-balance))
            (projected-balance (+ current-treasury amount))
        )
        (and
            (> amount u0)
            (> projected-balance current-treasury)
            (<= projected-balance contract-balance-ceiling)
        )
    )
)

;; Compute weighted composite score from evaluation components
(define-private (compute-weighted-score (technical uint) (innovation uint) (feasibility uint) (impact uint))
    (/ (+ (* technical u25) (* innovation u30) (* feasibility u25) (* impact u20)) u100)
)

;; Create new research proposal submission for peer evaluation
(define-public (create-research-proposal 
    (title (string-ascii 200)) 
    (description (string-ascii 2000)) 
    (funding-requested uint))
    (let 
        (
            (new-proposal-id (var-get proposal-sequence-counter))
        )
        (asserts! (validate-title-format title) ERR-INVALID-PROPOSAL-TITLE)
        (asserts! (validate-description-format description) ERR-INVALID-PROPOSAL-DESCRIPTION)
        (asserts! (validate-funding-range funding-requested) ERR-INVALID-FUNDING-AMOUNT)
        
        (map-set research-proposals
            { proposal-id: new-proposal-id }
            {
                title: title,
                description: description,
                researcher: tx-sender,
                funding-requested: funding-requested,
                submission-block: block-height,
                status: "pending",
                total-score: u0,
                evaluation-count: u0,
                final-score: u0
            }
        )
        
        (var-set proposal-sequence-counter (+ new-proposal-id u1))
        
        (ok new-proposal-id)
    )
)

;; Submit comprehensive evaluation scores for research proposal
(define-public (submit-proposal-evaluation 
    (proposal-id uint) 
    (technical-score uint) 
    (innovation-score uint) 
    (feasibility-score uint) 
    (impact-score uint))
    (let 
        (
            (proposal-data (unwrap! (get-proposal-details proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (composite-score (compute-weighted-score technical-score innovation-score feasibility-score impact-score))
        )
        (asserts! (check-evaluator-authorization tx-sender) ERR-NOT-AUTHORIZED-EVALUATOR)
        (asserts! (validate-score-value technical-score) ERR-INVALID-SCORE)
        (asserts! (validate-score-value innovation-score) ERR-INVALID-SCORE)
        (asserts! (validate-score-value feasibility-score) ERR-INVALID-SCORE)
        (asserts! (validate-score-value impact-score) ERR-INVALID-SCORE)
        (asserts! (is-none (get-evaluation-record proposal-id tx-sender)) ERR-EVALUATOR-ALREADY-VOTED)
        (asserts! (not (has-evaluation-window-closed (get submission-block proposal-data))) ERR-EVALUATION-PERIOD-NOT-ENDED)
        
        (map-set evaluation-records
            { proposal-id: proposal-id, evaluator: tx-sender }
            {
                technical-score: technical-score,
                innovation-score: innovation-score,
                feasibility-score: feasibility-score,
                impact-score: impact-score,
                overall-score: composite-score,
                evaluation-block: block-height
            }
        )
        
        (map-set research-proposals
            { proposal-id: proposal-id }
            (merge proposal-data {
                total-score: (+ (get total-score proposal-data) composite-score),
                evaluation-count: (+ (get evaluation-count proposal-data) u1)
            })
        )
        
        (match (map-get? evaluator-registry { evaluator: tx-sender })
            evaluator-data
            (map-set evaluator-registry
                { evaluator: tx-sender }
                (merge evaluator-data {
                    evaluation-count: (+ (get evaluation-count evaluator-data) u1)
                })
            )
            false
        )
        
        (ok composite-score)
    )
)

;; Calculate final scores and determine approval status after evaluation window
(define-public (complete-proposal-evaluation (proposal-id uint))
    (let 
        (
            (proposal-data (unwrap! (get-proposal-details proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (calculated-final-score (if (> (get evaluation-count proposal-data) u0)
                           (/ (get total-score proposal-data) (get evaluation-count proposal-data))
                           u0))
            (determined-status (if (>= calculated-final-score approval-score-threshold) "approved" "rejected"))
        )
        (asserts! (has-evaluation-window-closed (get submission-block proposal-data)) ERR-EVALUATION-PERIOD-ACTIVE)
        (asserts! (>= (get evaluation-count proposal-data) evaluator-quorum-minimum) ERR-INSUFFICIENT-EVALUATIONS)
        (asserts! (is-eq (get status proposal-data) "pending") ERR-PROPOSAL-ALREADY-EVALUATED)
        
        (map-set research-proposals
            { proposal-id: proposal-id }
            (merge proposal-data {
                status: determined-status,
                final-score: calculated-final-score
            })
        )
        
        (ok { final-score: calculated-final-score, status: determined-status })
    )
)

;; Execute automatic funding transfer for approved proposals
(define-public (execute-grant-disbursement (proposal-id uint))
    (let 
        (
            (proposal-data (unwrap! (get-proposal-details proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (disbursement-amount (get funding-requested proposal-data))
        )
        (asserts! (is-eq (get status proposal-data) "approved") ERR-PROPOSAL-NOT-APPROVED)
        (asserts! (is-none (get-disbursement-record proposal-id)) ERR-PROPOSAL-ALREADY-FUNDED)
        (asserts! (>= (var-get treasury-balance) disbursement-amount) ERR-INSUFFICIENT-CONTRACT-BALANCE)
        
        (match (stx-transfer? disbursement-amount (as-contract tx-sender) (get researcher proposal-data))
            success
            (begin
                (var-set treasury-balance (- (var-get treasury-balance) disbursement-amount))
                (var-set cumulative-grants-awarded (+ (var-get cumulative-grants-awarded) disbursement-amount))
                
                (map-set disbursement-ledger
                    { proposal-id: proposal-id }
                    {
                        amount-funded: disbursement-amount,
                        funding-block: block-height,
                        funding-transaction: none
                    }
                )
                
                (map-set research-proposals
                    { proposal-id: proposal-id }
                    (merge proposal-data { status: "funded" })
                )
                
                (ok disbursement-amount)
            )
            error ERR-TRANSFER-FAILED
        )
    )
)

;; Grant evaluation privileges to qualified reviewers
(define-public (authorize-evaluator (evaluator principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-evaluator-principal evaluator) ERR-INVALID-EVALUATOR)
        
        (map-set evaluator-registry
            { evaluator: evaluator }
            {
                authorized: true,
                evaluation-count: u0,
                reputation-score: u50
            }
        )
        
        (ok true)
    )
)

;; Revoke evaluation privileges from reviewers
(define-public (revoke-evaluator-authorization (evaluator principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-evaluator-principal evaluator) ERR-INVALID-EVALUATOR)
        
        (map-set evaluator-registry
            { evaluator: evaluator }
            {
                authorized: false,
                evaluation-count: u0,
                reputation-score: u0
            }
        )
        
        (ok true)
    )
)

;; Deposit funds into contract treasury for grant distribution
(define-public (deposit-to-treasury (amount uint))
    (begin
        (asserts! (validate-treasury-deposit amount) ERR-CONTRACT-BALANCE-OVERFLOW)
        
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        
        (ok (var-get treasury-balance))
    )
)