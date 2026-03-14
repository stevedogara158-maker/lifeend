;; LifeEnd - Digital Death Certificate Registry
;; Immutable end-of-life registry system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-not-found (err u103))
(define-constant err-invalid-data (err u104))
(define-constant err-already-registered (err u105))
(define-constant err-contract-paused (err u106))
(define-constant err-invalid-date (err u107))
(define-constant err-registrar-inactive (err u108))

;; Data Variables
(define-data-var certificate-nonce uint u0)
(define-data-var total-certificates uint u0)
(define-data-var contract-paused bool false)
(define-data-var total-registrars uint u0)

;; Data Maps

;; Death Certificate Structure
(define-map death-certificates
  { certificate-id: uint }
  {
    deceased-name: (string-ascii 100),
    deceased-id-hash: (buff 32),
    date-of-death: uint,
    date-of-birth: uint,
    location-of-death: (string-ascii 200),
    cause-of-death-hash: (buff 32),
    medical-certifier: (string-ascii 100),
    registrar: principal,
    registration-timestamp: uint,
    registration-block: uint,
    certificate-hash: (buff 32),
    next-of-kin: (optional principal),
    is-verified: bool,
    notes: (optional (string-ascii 500))
  }
)

;; Map deceased ID hash to certificate IDs
(define-map deceased-to-certificate
  { deceased-id-hash: (buff 32) }
  { certificate-id: uint }
)

;; Authorized Registrars
(define-map authorized-registrars
  { registrar: principal }
  {
    name: (string-ascii 100),
    registration-type: (string-ascii 50),
    authorized-at: uint,
    authorized-by: principal,
    is-active: bool,
    total-registrations: uint
  }
)

;; Certificate verification requests
(define-map verification-requests
  { request-id: uint }
  {
    certificate-id: uint,
    requester: principal,
    request-timestamp: uint,
    purpose: (string-ascii 200),
    is-approved: bool
  }
)

;; Audit log for administrative actions
(define-map admin-audit-log
  { log-id: uint }
  {
    action: (string-ascii 100),
    actor: principal,
    timestamp: uint,
    target: (optional principal),
    details: (string-ascii 200)
  }
)

(define-data-var verification-request-nonce uint u0)
(define-data-var audit-log-nonce uint u0)

;; Read-only functions

;; Get certificate by ID
(define-read-only (get-certificate (certificate-id uint))
  (map-get? death-certificates { certificate-id: certificate-id })
)

;; Get certificate by deceased ID hash
(define-read-only (get-certificate-by-deceased (deceased-id-hash (buff 32)))
  (match (map-get? deceased-to-certificate { deceased-id-hash: deceased-id-hash })
    mapping (map-get? death-certificates { certificate-id: (get certificate-id mapping) })
    none
  )
)

;; Check if registrar is authorized
(define-read-only (is-authorized-registrar (registrar principal))
  (match (map-get? authorized-registrars { registrar: registrar })
    registrar-data (get is-active registrar-data)
    false
  )
)

;; Get registrar info
(define-read-only (get-registrar-info (registrar principal))
  (map-get? authorized-registrars { registrar: registrar })
)

;; Get total certificates registered
(define-read-only (get-total-certificates)
  (ok (var-get total-certificates))
)

;; Get total authorized registrars
(define-read-only (get-total-registrars)
  (ok (var-get total-registrars))
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Get verification request
(define-read-only (get-verification-request (request-id uint))
  (map-get? verification-requests { request-id: request-id })
)

;; Get audit log entry
(define-read-only (get-audit-log (log-id uint))
  (map-get? admin-audit-log { log-id: log-id })
)

;; Verify certificate authenticity by comparing hash
(define-read-only (verify-certificate-hash (certificate-id uint) (provided-hash (buff 32)))
  (match (map-get? death-certificates { certificate-id: certificate-id })
    cert (ok (is-eq (get certificate-hash cert) provided-hash))
    err-not-found
  )
)

;; Check if deceased already has certificate
(define-read-only (has-certificate (deceased-id-hash (buff 32)))
  (is-some (map-get? deceased-to-certificate { deceased-id-hash: deceased-id-hash }))
)

;; Private functions

;; Create audit log entry
(define-private (create-audit-log (action (string-ascii 100)) (target (optional principal)) (details (string-ascii 200)))
  (let
    (
      (log-id (var-get audit-log-nonce))
    )
    (map-set admin-audit-log
      { log-id: log-id }
      {
        action: action,
        actor: tx-sender,
        timestamp: stacks-block-height,
        target: target,
        details: details
      }
    )
    (var-set audit-log-nonce (+ log-id u1))
    (ok log-id)
  )
)

;; Generate certificate hash
(define-private (generate-certificate-hash (deceased-id-hash (buff 32)) (date-of-death uint) (registrar principal))
  (sha256 (concat
    (concat deceased-id-hash (unwrap-panic (to-consensus-buff? date-of-death)))
    (unwrap-panic (to-consensus-buff? registrar))
  ))
)

;; Public functions

;; Add authorized registrar (owner only)
(define-public (add-authorized-registrar (registrar principal) (name (string-ascii 100)) (registration-type (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? authorized-registrars { registrar: registrar })) err-already-registered)
    
    (map-set authorized-registrars
      { registrar: registrar }
      {
        name: name,
        registration-type: registration-type,
        authorized-at: stacks-block-height,
        authorized-by: tx-sender,
        is-active: true,
        total-registrations: u0
      }
    )
    
    (var-set total-registrars (+ (var-get total-registrars) u1))
    (unwrap-panic (create-audit-log "ADD_REGISTRAR" (some registrar) name))
    (ok true)
  )
)

;; Deactivate registrar (owner only)
(define-public (deactivate-registrar (registrar principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (match (map-get? authorized-registrars { registrar: registrar })
      registrar-data
        (begin
          (map-set authorized-registrars
            { registrar: registrar }
            (merge registrar-data { is-active: false })
          )
          (unwrap-panic (create-audit-log "DEACTIVATE_REGISTRAR" (some registrar) "Registrar deactivated"))
          (ok true)
        )
      err-not-found
    )
  )
)

;; Reactivate registrar (owner only)
(define-public (reactivate-registrar (registrar principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (match (map-get? authorized-registrars { registrar: registrar })
      registrar-data
        (begin
          (map-set authorized-registrars
            { registrar: registrar }
            (merge registrar-data { is-active: true })
          )
          (unwrap-panic (create-audit-log "REACTIVATE_REGISTRAR" (some registrar) "Registrar reactivated"))
          (ok true)
        )
      err-not-found
    )
  )
)

;; Register death certificate (authorized registrars only)
(define-public (register-death-certificate
  (deceased-name (string-ascii 100))
  (deceased-id-hash (buff 32))
  (date-of-death uint)
  (date-of-birth uint)
  (location-of-death (string-ascii 200))
  (cause-of-death-hash (buff 32))
  (medical-certifier (string-ascii 100))
  (next-of-kin (optional principal))
  (notes (optional (string-ascii 500)))
)
  (let
    (
      (certificate-id (var-get certificate-nonce))
      (cert-hash (generate-certificate-hash deceased-id-hash date-of-death tx-sender))
    )
    ;; Validation checks
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-authorized-registrar tx-sender) err-not-authorized)
    (asserts! (not (has-certificate deceased-id-hash)) err-already-exists)
    (asserts! (> date-of-death u0) err-invalid-date)
    (asserts! (>= date-of-death date-of-birth) err-invalid-date)
    (asserts! (> (len deceased-name) u0) err-invalid-data)
    
    ;; Create certificate
    (map-set death-certificates
      { certificate-id: certificate-id }
      {
        deceased-name: deceased-name,
        deceased-id-hash: deceased-id-hash,
        date-of-death: date-of-death,
        date-of-birth: date-of-birth,
        location-of-death: location-of-death,
        cause-of-death-hash: cause-of-death-hash,
        medical-certifier: medical-certifier,
        registrar: tx-sender,
        registration-timestamp: stacks-block-height,
        registration-block: stacks-block-height,
        certificate-hash: cert-hash,
        next-of-kin: next-of-kin,
        is-verified: true,
        notes: notes
      }
    )
    
    ;; Map deceased ID to certificate
    (map-set deceased-to-certificate
      { deceased-id-hash: deceased-id-hash }
      { certificate-id: certificate-id }
    )
    
    ;; Update registrar statistics
    (match (map-get? authorized-registrars { registrar: tx-sender })
      registrar-data
        (map-set authorized-registrars
          { registrar: tx-sender }
          (merge registrar-data { total-registrations: (+ (get total-registrations registrar-data) u1) })
        )
      false
    )
    
    ;; Update counters
    (var-set certificate-nonce (+ certificate-id u1))
    (var-set total-certificates (+ (var-get total-certificates) u1))
    
    (ok certificate-id)
  )
)

;; Request verification access
(define-public (request-verification (certificate-id uint) (purpose (string-ascii 200)))
  (let
    (
      (request-id (var-get verification-request-nonce))
    )
    (asserts! (is-some (map-get? death-certificates { certificate-id: certificate-id })) err-not-found)
    
    (map-set verification-requests
      { request-id: request-id }
      {
        certificate-id: certificate-id,
        requester: tx-sender,
        request-timestamp: stacks-block-height,
        purpose: purpose,
        is-approved: false
      }
    )
    
    (var-set verification-request-nonce (+ request-id u1))
    (ok request-id)
  )
)

;; Approve verification request (next of kin or owner)
(define-public (approve-verification-request (request-id uint))
  (match (map-get? verification-requests { request-id: request-id })
    request-data
      (match (map-get? death-certificates { certificate-id: (get certificate-id request-data) })
        cert-data
          (begin
            (asserts! 
              (or 
                (is-eq tx-sender contract-owner)
                (is-eq (some tx-sender) (get next-of-kin cert-data))
              ) 
              err-not-authorized
            )
            (map-set verification-requests
              { request-id: request-id }
              (merge request-data { is-approved: true })
            )
            (ok true)
          )
        err-not-found
      )
    err-not-found
  )
)

;; Pause contract (owner only, emergency use)
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused true)
    (unwrap-panic (create-audit-log "PAUSE_CONTRACT" none "Contract paused by owner"))
    (ok true)
  )
)

;; Unpause contract (owner only)
(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused false)
    (unwrap-panic (create-audit-log "UNPAUSE_CONTRACT" none "Contract unpaused by owner"))
    (ok true)
  )
)

;; Update certificate verification status (registrar only)
(define-public (update-verification-status (certificate-id uint) (verified bool))
  (match (map-get? death-certificates { certificate-id: certificate-id })
    cert-data
      (begin
        (asserts! (is-eq tx-sender (get registrar cert-data)) err-not-authorized)
        (map-set death-certificates
          { certificate-id: certificate-id }
          (merge cert-data { is-verified: verified })
        )
        (ok true)
      )
    err-not-found
  )
)

;; Batch query - check multiple certificates exist
(define-public (batch-verify-certificates (certificate-ids (list 10 uint)))
  (ok (map check-certificate-exists certificate-ids))
)

(define-private (check-certificate-exists (certificate-id uint))
  (is-some (map-get? death-certificates { certificate-id: certificate-id }))
)

;; Get certificate count by registrar
(define-read-only (get-registrar-certificate-count (registrar principal))
  (match (map-get? authorized-registrars { registrar: registrar })
    registrar-data (ok (get total-registrations registrar-data))
    err-not-found
  )
)

;; title: death-certificate-registry
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

