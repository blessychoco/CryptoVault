;; CryptoVault: Decentralized Intellectual Property Immutability Protocol
;; A blockchain-based system for timestamped proof-of-creation and ownership verification

;; Define system fault codes
(define-constant FAULT-UNAUTHORIZED-ACCESSOR (err u2001))
(define-constant FAULT-INVALID-DIGEST-SIZE (err u2002))
(define-constant FAULT-NULL-DIGEST-REJECTED (err u2003))
(define-constant FAULT-DIGEST-COLLISION-DETECTED (err u2004))
(define-constant FAULT-VAULT-ENTRY-MISSING (err u2005))
(define-constant FAULT-INVALID-VAULT-IDENTIFIER (err u2006))
(define-constant FAULT-VAULT-ID-BOUNDARY-EXCEEDED (err u2007))

;; Initialize protocol administrator
(define-data-var protocol-administrator principal tx-sender)

;; Core registry for intellectual property vault entries
(define-map intellectual-vault-registry
  { vault-identifier: uint }
  { asset-curator: principal, genesis-timestamp: uint, content-digest: (buff 32) }
)

;; Reverse lookup registry for digest uniqueness validation
(define-map digest-uniqueness-registry
  { content-digest: (buff 32) }
  { vault-identifier: uint }
)

;; Sequential vault identifier generator
(define-data-var vault-sequence-counter uint u0)

;; Primary function: Register intellectual property with cryptographic proof
(define-public (vault-intellectual-asset (asset-digest (buff 32)))
  (let
    (
      (next-vault-id (+ (var-get vault-sequence-counter) u1))
    )
    ;; Comprehensive input validation pipeline
    (asserts! (is-eq (len asset-digest) u32) FAULT-INVALID-DIGEST-SIZE)
    (asserts! (not (is-eq asset-digest 0x0000000000000000000000000000000000000000000000000000000000000000)) FAULT-NULL-DIGEST-REJECTED)
    (asserts! (is-none (map-get? digest-uniqueness-registry { content-digest: asset-digest })) FAULT-DIGEST-COLLISION-DETECTED)
    
    ;; Immutable registration process
    (map-set intellectual-vault-registry
      { vault-identifier: next-vault-id }
      { asset-curator: tx-sender, genesis-timestamp: block-height, content-digest: asset-digest }
    )
    
    ;; Establish reverse lookup for collision prevention
    (map-set digest-uniqueness-registry
      { content-digest: asset-digest }
      { vault-identifier: next-vault-id }
    )
    
    ;; Increment global sequence counter
    (var-set vault-sequence-counter next-vault-id)
    (ok next-vault-id)
  )
)

;; Query function: Retrieve asset curator information
(define-read-only (retrieve-asset-curator (vault-identifier uint))
  (let
    (
      (vault-metadata (map-get? intellectual-vault-registry { vault-identifier: vault-identifier }))
    )
    (if (is-some vault-metadata)
      (ok (get asset-curator (unwrap-panic vault-metadata)))
      FAULT-VAULT-ENTRY-MISSING
    )
  )
)

;; Verification function: Authenticate content digest against vault record
(define-read-only (authenticate-content-digest (vault-identifier uint) (verification-digest (buff 32)))
  (let
    (
      (vault-metadata (map-get? intellectual-vault-registry { vault-identifier: vault-identifier }))
    )
    (if (is-some vault-metadata)
      (ok (is-eq (get content-digest (unwrap-panic vault-metadata)) verification-digest))
      FAULT-VAULT-ENTRY-MISSING
    )
  )
)

;; Transfer function: Migrate asset curation rights
(define-public (migrate-curation-rights (vault-identifier uint) (successor-curator principal))
  (let
    (
      (current-sequence-limit (var-get vault-sequence-counter))
    )
    ;; Boundary and validity checks
    (asserts! (<= vault-identifier current-sequence-limit) FAULT-VAULT-ID-BOUNDARY-EXCEEDED)
    (asserts! (> vault-identifier u0) FAULT-INVALID-VAULT-IDENTIFIER)
    
    (let
      (
        (vault-metadata (map-get? intellectual-vault-registry { vault-identifier: vault-identifier }))
      )
      (asserts! (is-some vault-metadata) FAULT-VAULT-ENTRY-MISSING)
      (let
        (
          (current-metadata (unwrap-panic vault-metadata))
        )
        ;; Authorization verification
        (asserts! (is-eq tx-sender (get asset-curator current-metadata)) FAULT-UNAUTHORIZED-ACCESSOR)
        
        ;; Execute curation transfer
        (map-set intellectual-vault-registry
          { vault-identifier: vault-identifier }
          (merge current-metadata { asset-curator: successor-curator })
        )
        (ok true)
      )
    )
  )
)

;; Utility function: Check digest registration status
(define-read-only (probe-digest-registration (asset-digest (buff 32)))
  (is-some (map-get? digest-uniqueness-registry { content-digest: asset-digest }))
)

;; Analytics function: Retrieve comprehensive vault metadata
(define-read-only (fetch-vault-metadata (vault-identifier uint))
  (map-get? intellectual-vault-registry { vault-identifier: vault-identifier })
)

;; System function: Get current vault sequence counter
(define-read-only (get-vault-sequence-status)
  (var-get vault-sequence-counter)
)

