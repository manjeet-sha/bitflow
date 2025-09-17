;; Title: BitFlow - Autonomous Bitcoin Payment Orchestration Protocol
;; 
;; Summary: Next-generation payment coordination system enabling 
;;          programmable Bitcoin transactions with automated settlement
;;          mechanics and decentralized fulfillment on Stacks
;;
;; Description: BitFlow revolutionizes Bitcoin commerce by introducing 
;;              smart payment contracts that bridge traditional finance
;;              with Bitcoin's security model. The protocol empowers
;;              merchants, service providers, and DeFi applications
;;              to create programmable payment requests that execute
;;              automatically based on predefined conditions. Each
;;              transaction leverages Bitcoin's immutable settlement
;;              layer while utilizing Stacks' smart contract infrastructure
;;              for advanced payment orchestration, real-time monitoring,
;;              and comprehensive dispute resolution mechanisms.
;;

;; ERROR CODES & CONSTANTS

(define-constant ERR-TAG-EXISTS u100)
(define-constant ERR-NOT-PENDING u101)
(define-constant ERR-INSUFFICIENT-FUNDS u102)
(define-constant ERR-NOT-FOUND u103)
(define-constant ERR-UNAUTHORIZED u104)
(define-constant ERR-EXPIRED u105)
(define-constant ERR-INVALID-AMOUNT u106)
(define-constant ERR-EMPTY-MEMO u107)
(define-constant ERR-MAX-EXPIRATION-EXCEEDED u108)
(define-constant ERR-SELF-PAYMENT u109)
(define-constant ERR-INVALID-RECIPIENT u110)

;; PAYMENT STATE DEFINITIONS

(define-constant STATE-PENDING "pending")
(define-constant STATE-PAID "paid")
(define-constant STATE-EXPIRED "expired")
(define-constant STATE-CANCELED "canceled")

;; PROTOCOL CONFIGURATION & PARAMETERS

;; Official sBTC token contract for Bitcoin-backed value transfers
(define-constant SBTC-CONTRACT 'ST1F7QA2MDF17S807EPA36TSS8AMEFY4KA9TVGWXT.sbtc-token)

;; Protocol governance authority for upgrades and maintenance
(define-constant CONTRACT-OWNER tx-sender)

;; Payment request validity window: 30 days maximum (~10 min blocks)
(define-constant MAX-EXPIRATION-BLOCKS u4320)

;; Minimum transaction amount (1 satoshi equivalent in sBTC)
(define-constant MIN-PAYMENT-AMOUNT u1)

;; Indexing optimization limits for query performance
(define-constant MAX-LIST-SIZE u50)

;; Batch processing limits for gas efficiency
(define-constant MAX-BATCH-SIZE u20)

;; CORE DATA STRUCTURES & MAPPINGS

;; Primary payment request storage with comprehensive metadata
(define-map payment-links
  { id: uint }
  {
    creator: principal,
    recipient: principal,
    amount: uint,
    created-at: uint,
    expires-at: uint,
    memo: (optional (string-ascii 256)),
    state: (string-ascii 16),
    payment-tx: (optional (buff 32)),
    fulfiller: (optional principal)
  }
)

;; Creator-to-payment-links index for portfolio tracking
(define-map links-by-creator
  { creator: principal }
  { ids: (list 50 uint) }
)

;; Recipient-to-payment-links index for receivables management
(define-map links-by-recipient
  { recipient: principal }
  { ids: (list 50 uint) }
)

;; Fulfiller activity index for payment history tracking
(define-map links-by-fulfiller
  { fulfiller: principal }
  { ids: (list 50 uint) }
)

;; PROTOCOL STATE VARIABLES

;; Global payment request counter for unique identification
(define-data-var last-id uint u0)

;; Protocol analytics and performance metrics
(define-data-var total-links-created uint u0)
(define-data-var total-links-fulfilled uint u0)
(define-data-var total-volume uint u0)

;; INTERNAL UTILITY FUNCTIONS

;; Append payment ID to creator's index with overflow protection
(define-private (add-id-to-creator-list (user principal) (id uint))
  (let (
    (current-data (default-to { ids: (list) } (map-get? links-by-creator { creator: user })))
    (current-list (get ids current-data))
    (new-list (unwrap! (as-max-len? (append current-list id) u50) current-list))
  )
  (begin
    (map-set links-by-creator { creator: user } { ids: new-list })
    new-list
  ))
)

;; Append payment ID to recipient's index with overflow protection
(define-private (add-id-to-recipient-list (user principal) (id uint))
  (let (
    (current-data (default-to { ids: (list) } (map-get? links-by-recipient { recipient: user })))
    (current-list (get ids current-data))
    (new-list (unwrap! (as-max-len? (append current-list id) u50) current-list))
  )
  (begin
    (map-set links-by-recipient { recipient: user } { ids: new-list })
    new-list
  ))
)

;; Append payment ID to fulfiller's index with overflow protection
(define-private (add-id-to-fulfiller-list (user principal) (id uint))
  (let (
    (current-data (default-to { ids: (list) } (map-get? links-by-fulfiller { fulfiller: user })))
    (current-list (get ids current-data))
    (new-list (unwrap! (as-max-len? (append current-list id) u50) current-list))
  )
  (begin
    (map-set links-by-fulfiller { fulfiller: user } { ids: new-list })
    new-list
  ))
)

;; Time-based expiration validation against current block height
(define-private (is-expired (expires-at uint))
  (>= stacks-block-height expires-at)
)

;; Safe payment link retrieval for batch operations
(define-private (get-link-or-none (id uint))
  (map-get? payment-links { id: id })
)

;; Memo field validation ensuring content and length compliance
(define-private (validate-memo (memo (optional (string-ascii 256))))
  (match memo
    some-memo (and (> (len some-memo) u0) (<= (len some-memo) u256))
    true
  )
)

;; Payment ID bounds validation for security
(define-private (validate-link-id (id uint))
  (and (> id u0) (<= id (var-get last-id)))
)

;; Recipient validation to prevent self-transaction exploits
(define-private (validate-recipient (recipient principal))
  (not (is-eq recipient tx-sender))
)

;; PUBLIC QUERY INTERFACE

;; Retrieve current global payment request counter
(define-read-only (get-last-id)
  (ok (var-get last-id))
)

;; Comprehensive protocol statistics and health metrics
(define-read-only (get-protocol-stats)
  (ok {
    total-links-created: (var-get total-links-created),
    total-links-fulfilled: (var-get total-links-fulfilled),
    total-volume: (var-get total-volume),
    current-block: stacks-block-height
  })
)

;; Detailed payment request retrieval by unique identifier
(define-read-only (get-payment-link (id uint))
  (match (map-get? payment-links { id: id })
    entry (ok entry)
    (err ERR-NOT-FOUND)
  )
)

;; Retrieve all payment requests created by specific principal
(define-read-only (get-creator-links (creator principal))
  (match (map-get? links-by-creator { creator: creator })
    entry (ok (get ids entry))
    (ok (list))
  )
)

;; Retrieve all payment requests targeting specific recipient
(define-read-only (get-recipient-links (recipient principal))
  (match (map-get? links-by-recipient { recipient: recipient })
    entry (ok (get ids entry))
    (ok (list))
  )
)

;; Retrieve payment history for specific fulfiller
(define-read-only (get-fulfiller-links (fulfiller principal))
  (match (map-get? links-by-fulfiller { fulfiller: fulfiller })
    entry (ok (get ids entry))
    (ok (list))
  )
)

;; Time-based expiration check for pending payments
(define-read-only (check-link-expired (id uint))
  (match (map-get? payment-links { id: id })
    link (if (and
        (is-eq (get state link) STATE-PENDING)
        (is-expired (get expires-at link))
      )
      (ok true)
      (ok false)
    )
    (err ERR-NOT-FOUND)
  )
)

;; Comprehensive payment status with time calculations
(define-read-only (get-link-status (id uint))
  (match (map-get? payment-links { id: id })
    link (ok {
      link: link,
      is-expired: (is-expired (get expires-at link)),
      blocks-remaining: (if (> (get expires-at link) stacks-block-height)
        (- (get expires-at link) stacks-block-height)
        u0
      ),
      can-fulfill: (and 
        (is-eq (get state link) STATE-PENDING)
        (< stacks-block-height (get expires-at link))
      )
    })
    (err ERR-NOT-FOUND)
  )
)

;; CORE TRANSACTION FUNCTIONS

;; Create time-locked payment request with automated expiration
(define-public (create-payment-link
    (recipient principal)
    (amount uint)
    (expires-in uint)
    (memo (optional (string-ascii 256)))
  )
  (let (
    (new-id (+ (var-get last-id) u1))
    (expiration-height (+ stacks-block-height expires-in))
  )
  (begin
    ;; Multi-layer input validation and security checks
    (asserts! (>= amount MIN-PAYMENT-AMOUNT) (err ERR-INVALID-AMOUNT))
    (asserts! (<= expires-in MAX-EXPIRATION-BLOCKS) (err ERR-MAX-EXPIRATION-EXCEEDED))
    (asserts! (> expires-in u0) (err ERR-INVALID-AMOUNT))
    (asserts! (validate-memo memo) (err ERR-EMPTY-MEMO))
    (asserts! (validate-recipient recipient) (err ERR-INVALID-RECIPIENT))
    
    ;; Overflow protection for expiration calculation
    (asserts! (< expires-in (- u340282366920938463463374607431768211455 stacks-block-height))
      (err ERR-MAX-EXPIRATION-EXCEEDED)
    )
    
    ;; Update global counters and protocol metrics
    (var-set last-id new-id)
    (var-set total-links-created (+ (var-get total-links-created) u1))
    
    ;; Initialize payment request with complete metadata
    (map-set payment-links { id: new-id } {
      creator: tx-sender,
      recipient: recipient,
      amount: amount,
      created-at: stacks-block-height,
      expires-at: expiration-height,
      memo: memo,
      state: STATE-PENDING,
      payment-tx: none,
      fulfiller: none
    })
    
    ;; Update search indices for efficient data retrieval
    (add-id-to-creator-list tx-sender new-id)
    (add-id-to-recipient-list recipient new-id)
    
    ;; Emit structured event for external monitoring systems
    (print {
      event: "payment-link-created",
      id: new-id,
      creator: tx-sender,
      recipient: recipient,
      amount: amount,
      expires-at: expiration-height,
      memo: memo
    })
    
    (ok new-id)
  ))
)

;; Execute payment fulfillment with automatic sBTC transfer
(define-public (fulfill-payment-link (id uint))
  (let (
    (link (unwrap! (map-get? payment-links { id: id }) (err ERR-NOT-FOUND)))
  )
  (begin
    ;; Comprehensive pre-execution validation
    (asserts! (validate-link-id id) (err ERR-NOT-FOUND))
    (asserts! (is-eq (get state link) STATE-PENDING) (err ERR-NOT-PENDING))
    (asserts! (< stacks-block-height (get expires-at link)) (err ERR-EXPIRED))
    (asserts! (not (is-eq tx-sender (get recipient link))) (err ERR-SELF-PAYMENT))
    
    ;; Execute atomic sBTC transfer to designated recipient
    (try! (contract-call? SBTC-CONTRACT transfer 
      (get amount link) 
      tx-sender
      (get recipient link) 
      none
    ))
    
    ;; Update payment state with fulfillment metadata
    (map-set payment-links { id: id }
      (merge link {
        state: STATE-PAID,
        fulfiller: (some tx-sender),
        payment-tx: none ;; Future enhancement: actual transaction hash
      })
    )
    
    ;; Update protocol analytics and fulfiller index
    (var-set total-links-fulfilled (+ (var-get total-links-fulfilled) u1))
    (var-set total-volume (+ (var-get total-volume) (get amount link)))
    (add-id-to-fulfiller-list tx-sender id)
    
    ;; Emit fulfillment completion event
    (print {
      event: "payment-link-fulfilled",
      id: id,
      fulfiller: tx-sender,
      recipient: (get recipient link),
      creator: (get creator link),
      amount: (get amount link),
      memo: (get memo link)
    })
    
    (ok id)
  ))
)

;; Creator-authorized payment request cancellation
(define-public (cancel-payment-link (id uint))
  (let (
    (link (unwrap! (map-get? payment-links { id: id }) (err ERR-NOT-FOUND)))
  )
  (begin
    ;; Authorization and state validation checks
    (asserts! (validate-link-id id) (err ERR-NOT-FOUND))
    (asserts! (is-eq tx-sender (get creator link)) (err ERR-UNAUTHORIZED))
    (asserts! (is-eq (get state link) STATE-PENDING) (err ERR-NOT-PENDING))
    
    ;; Update payment state to canceled
    (map-set payment-links { id: id }
      (merge link { state: STATE-CANCELED })
    )
    
    ;; Emit cancellation event for audit trail
    (print {
      event: "payment-link-canceled",
      id: id,
      creator: tx-sender,
      recipient: (get recipient link)
    })
    
    (ok id)
  ))
)

;; Public expiration marker for network cleanup operations
(define-public (mark-expired (id uint))
  (let (
    (link (unwrap! (map-get? payment-links { id: id }) (err ERR-NOT-FOUND)))
  )
  (begin
    ;; Expiration eligibility validation
    (asserts! (validate-link-id id) (err ERR-NOT-FOUND))
    (asserts! (is-eq (get state link) STATE-PENDING) (err ERR-NOT-PENDING))
    (asserts! (is-expired (get expires-at link)) (err ERR-EXPIRED))
    
    ;; Update state to expired for cleanup
    (map-set payment-links { id: id } 
      (merge link { state: STATE-EXPIRED })
    )
    
    ;; Emit expiration event for monitoring systems
    (print {
      event: "payment-link-expired",
      id: id,
      creator: (get creator link),
      recipient: (get recipient link)
    })
    
    (ok id)
  ))
)

;; BATCH OPERATIONS & OPTIMIZATION FUNCTIONS

;; Optimized batch retrieval for UI/frontend applications
(define-public (get-multiple-links (ids (list 20 uint)))
  (begin
    (asserts! (<= (len ids) MAX-BATCH-SIZE) (err ERR-INVALID-AMOUNT))
    (ok (map get-link-or-none ids))
  )
)

;; Smaller batch operation for lightweight queries
(define-public (get-links-batch (ids (list 10 uint)))
  (begin
    (asserts! (<= (len ids) u10) (err ERR-INVALID-AMOUNT))
    (ok (map get-link-or-none ids))
  )
)