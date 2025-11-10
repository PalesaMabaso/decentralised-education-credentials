;; Credential Vault Contract
;; Stores immutable academic credentials and professional certifications with cryptographic verification
;; Enables students to control access permissions for their educational records
;; Maintains cross-institutional compatibility for credit transfers
;; Provides automated degree audit and graduation tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-credential (err u104))
(define-constant err-access-denied (err u105))
(define-constant err-invalid-institution (err u106))

;; Data Variables
(define-data-var credential-nonce uint u0)
(define-data-var institution-nonce uint u0)

;; Data Maps

;; Store credential information
(define-map credentials
  { credential-id: uint }
  {
    student: principal,
    institution: principal,
    credential-type: (string-ascii 50),
    credential-name: (string-ascii 100),
    issue-date: uint,
    expiry-date: (optional uint),
    credits: uint,
    grade: (string-ascii 10),
    metadata-hash: (buff 32),
    status: (string-ascii 20),
    verified: bool
  }
)

;; Track student's credentials
(define-map student-credentials
  { student: principal }
  { credential-ids: (list 100 uint) }
)

;; Access control for credentials
(define-map credential-access
  { credential-id: uint, accessor: principal }
  { access-granted: bool, grant-date: uint, expiry: (optional uint) }
)

;; Registered institutions
(define-map institutions
  { institution-id: uint }
  {
    institution-address: principal,
    institution-name: (string-ascii 100),
    registered-date: uint,
    active: bool,
    credentials-issued: uint
  }
)

;; Map institution principal to ID
(define-map institution-lookup
  { institution-address: principal }
  { institution-id: uint }
)

;; Credit transfers
(define-map credit-transfers
  { transfer-id: uint }
  {
    student: principal,
    from-institution: uint,
    to-institution: uint,
    credential-id: uint,
    transfer-date: uint,
    accepted: bool
  }
)

;; Degree audit tracking
(define-map degree-progress
  { student: principal, institution: uint }
  {
    total-credits: uint,
    required-credits: uint,
    completed-courses: uint,
    gpa: uint,
    on-track: bool
  }
)

;; Read-only functions

(define-read-only (get-credential (credential-id uint))
  (map-get? credentials { credential-id: credential-id })
)

(define-read-only (get-student-credentials (student principal))
  (default-to 
    { credential-ids: (list) }
    (map-get? student-credentials { student: student })
  )
)

(define-read-only (has-access (credential-id uint) (accessor principal))
  (let (
    (credential (unwrap! (get-credential credential-id) false))
    (access-record (map-get? credential-access { credential-id: credential-id, accessor: accessor }))
  )
    (or 
      (is-eq accessor (get student credential))
      (is-eq accessor (get institution credential))
      (match access-record
        record (get access-granted record)
        false
      )
    )
  )
)

(define-read-only (get-institution (institution-id uint))
  (map-get? institutions { institution-id: institution-id })
)

(define-read-only (get-institution-by-address (institution-address principal))
  (match (map-get? institution-lookup { institution-address: institution-address })
    lookup (get-institution (get institution-id lookup))
    none
  )
)

(define-read-only (get-degree-progress (student principal) (institution-id uint))
  (map-get? degree-progress { student: student, institution: institution-id })
)

(define-read-only (verify-credential (credential-id uint))
  (match (get-credential credential-id)
    credential (ok (get verified credential))
    err-not-found
  )
)

;; Public functions

;; Register an institution
(define-public (register-institution (institution-name (string-ascii 100)))
  (let (
    (institution-id (+ (var-get institution-nonce) u1))
  )
    (asserts! (is-none (map-get? institution-lookup { institution-address: tx-sender })) err-already-exists)
    (map-set institutions
      { institution-id: institution-id }
      {
        institution-address: tx-sender,
        institution-name: institution-name,
        registered-date: stacks-block-height,
        active: true,
        credentials-issued: u0
      }
    )
    (map-set institution-lookup
      { institution-address: tx-sender }
      { institution-id: institution-id }
    )
    (var-set institution-nonce institution-id)
    (ok institution-id)
  )
)

;; Issue a credential
(define-public (issue-credential 
  (student principal)
  (credential-type (string-ascii 50))
  (credential-name (string-ascii 100))
  (credits uint)
  (grade (string-ascii 10))
  (metadata-hash (buff 32))
  (expiry-date (optional uint))
)
  (let (
    (credential-id (+ (var-get credential-nonce) u1))
    (institution-record (unwrap! (get-institution-by-address tx-sender) err-invalid-institution))
    (institution-id (unwrap! (get institution-id (map-get? institution-lookup { institution-address: tx-sender })) err-invalid-institution))
    (current-creds (default-to { credential-ids: (list) } (map-get? student-credentials { student: student })))
  )
    (asserts! (get active institution-record) err-unauthorized)
    (map-set credentials
      { credential-id: credential-id }
      {
        student: student,
        institution: tx-sender,
        credential-type: credential-type,
        credential-name: credential-name,
        issue-date: stacks-block-height,
        expiry-date: expiry-date,
        credits: credits,
        grade: grade,
        metadata-hash: metadata-hash,
        status: "active",
        verified: true
      }
    )
    (map-set student-credentials
      { student: student }
      { credential-ids: (unwrap! (as-max-len? (append (get credential-ids current-creds) credential-id) u100) err-invalid-credential) }
    )
    (map-set institutions
      { institution-id: institution-id }
      (merge institution-record { credentials-issued: (+ (get credentials-issued institution-record) u1) })
    )
    (var-set credential-nonce credential-id)
    (ok credential-id)
  )
)

;; Grant access to credential
(define-public (grant-access (credential-id uint) (accessor principal) (expiry (optional uint)))
  (let (
    (credential (unwrap! (get-credential credential-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get student credential)) err-unauthorized)
    (map-set credential-access
      { credential-id: credential-id, accessor: accessor }
      { access-granted: true, grant-date: stacks-block-height, expiry: expiry }
    )
    (ok true)
  )
)

;; Revoke access to credential
(define-public (revoke-access (credential-id uint) (accessor principal))
  (let (
    (credential (unwrap! (get-credential credential-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get student credential)) err-unauthorized)
    (map-set credential-access
      { credential-id: credential-id, accessor: accessor }
      { access-granted: false, grant-date: stacks-block-height, expiry: none }
    )
    (ok true)
  )
)

;; Update degree progress
(define-public (update-degree-progress 
  (student principal)
  (institution-id uint)
  (total-credits uint)
  (required-credits uint)
  (completed-courses uint)
  (gpa uint)
)
  (let (
    (institution-record (unwrap! (get-institution institution-id) err-invalid-institution))
  )
    (asserts! (is-eq tx-sender (get institution-address institution-record)) err-unauthorized)
    (map-set degree-progress
      { student: student, institution: institution-id }
      {
        total-credits: total-credits,
        required-credits: required-credits,
        completed-courses: completed-courses,
        gpa: gpa,
        on-track: (>= total-credits required-credits)
      }
    )
    (ok true)
  )
)

;; Verify and view credential (with access control)
(define-public (view-credential (credential-id uint))
  (let (
    (credential (unwrap! (get-credential credential-id) err-not-found))
  )
    (asserts! (has-access credential-id tx-sender) err-access-denied)
    (ok credential)
  )
)

;; title: credential-vault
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

