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