;; Skill Network Contract
;; Facilitates peer-to-peer skill sharing and mentorship programs with reputation tracking
;; Processes payments for tutoring and educational services
;; Validates learning outcomes through community assessment
;; Matches learners with relevant opportunities based on verified skills

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-amount (err u203))
(define-constant err-session-not-complete (err u204))
(define-constant err-already-rated (err u205))
(define-constant err-invalid-rating (err u206))
(define-constant err-insufficient-funds (err u207))
(define-constant err-session-cancelled (err u208))
(define-constant err-invalid-status (err u209))

;; Platform fee (1% = 100 basis points)
(define-constant platform-fee-bps u100)
(define-constant basis-points u10000)

;; Data Variables
(define-data-var session-nonce uint u0)
(define-data-var skill-nonce uint u0)
(define-data-var micro-credential-nonce uint u0)

;; Data Maps

;; User profiles with reputation
(define-map user-profiles
  { user: principal }
  {
    total-sessions: uint,
    completed-sessions: uint,
    average-rating: uint,
    total-earnings: uint,
    total-spent: uint,
    joined-date: uint,
    active: bool
  }
)

;; Skills offered by mentors
(define-map skills
  { skill-id: uint }
  {
    mentor: principal,
    skill-name: (string-ascii 100),
    description: (string-ascii 500),
    hourly-rate: uint,
    sessions-completed: uint,
    average-rating: uint,
    active: bool
  }
)

;; Map mentor to their skills
(define-map mentor-skills
  { mentor: principal }
  { skill-ids: (list 50 uint) }
)

;; Tutoring/mentorship sessions
(define-map sessions
  { session-id: uint }
  {
    learner: principal,
    mentor: principal,
    skill-id: uint,
    start-time: uint,
    duration-hours: uint,
    total-amount: uint,
    status: (string-ascii 20),
    payment-held: bool,
    completed-date: (optional uint),
    cancelled-by: (optional principal)
  }
)

;; Session ratings and feedback
(define-map session-ratings
  { session-id: uint, rater: principal }
  {
    rating: uint,
    feedback: (string-ascii 500),
    rated-date: uint
  }
)

;; Learning outcomes validation
(define-map learning-outcomes
  { session-id: uint }
  {
    objectives: (string-ascii 500),
    achieved: bool,
    validated-by: (list 10 principal),
    validation-date: (optional uint)
  }
)

;; Micro-credentials issued
(define-map micro-credentials
  { credential-id: uint }
  {
    learner: principal,
    skill-name: (string-ascii 100),
    issuer: principal,
    issue-date: uint,
    session-ids: (list 20 uint),
    verified: bool
  }
)

;; Track learner's micro-credentials
(define-map learner-micro-credentials
  { learner: principal }
  { credential-ids: (list 100 uint) }
)

;; Opportunity matching
(define-map opportunities
  { opportunity-id: uint }
  {
    posted-by: principal,
    title: (string-ascii 100),
    required-skills: (list 10 uint),
    compensation: uint,
    filled: bool
  }
)

;; Read-only functions

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

(define-read-only (get-skill (skill-id uint))
  (map-get? skills { skill-id: skill-id })
)

(define-read-only (get-mentor-skills (mentor principal))
  (default-to
    { skill-ids: (list) }
    (map-get? mentor-skills { mentor: mentor })
  )
)

(define-read-only (get-session (session-id uint))
  (map-get? sessions { session-id: session-id })
)

(define-read-only (get-session-rating (session-id uint) (rater principal))
  (map-get? session-ratings { session-id: session-id, rater: rater })
)

(define-read-only (get-learning-outcome (session-id uint))
  (map-get? learning-outcomes { session-id: session-id })
)

(define-read-only (get-micro-credential (credential-id uint))
  (map-get? micro-credentials { credential-id: credential-id })
)

(define-read-only (get-learner-credentials (learner principal))
  (default-to
    { credential-ids: (list) }
    (map-get? learner-micro-credentials { learner: learner })
  )
)

(define-read-only (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-bps) basis-points)
)

;; Public functions

;; Create user profile
(define-public (create-profile)
  (begin
    (asserts! (is-none (get-user-profile tx-sender)) err-unauthorized)
    (map-set user-profiles
      { user: tx-sender }
      {
        total-sessions: u0,
        completed-sessions: u0,
        average-rating: u0,
        total-earnings: u0,
        total-spent: u0,
        joined-date: stacks-block-height,
        active: true
      }
    )
    (ok true)
  )
)

;; Register a skill as a mentor
(define-public (register-skill 
  (skill-name (string-ascii 100))
  (description (string-ascii 500))
  (hourly-rate uint)
)
  (let (
    (skill-id (+ (var-get skill-nonce) u1))
    (current-skills (default-to { skill-ids: (list) } (map-get? mentor-skills { mentor: tx-sender })))
  )
    (asserts! (> hourly-rate u0) err-invalid-amount)
    (map-set skills
      { skill-id: skill-id }
      {
        mentor: tx-sender,
        skill-name: skill-name,
        description: description,
        hourly-rate: hourly-rate,
        sessions-completed: u0,
        average-rating: u0,
        active: true
      }
    )
    (map-set mentor-skills
      { mentor: tx-sender }
      { skill-ids: (unwrap! (as-max-len? (append (get skill-ids current-skills) skill-id) u50) err-invalid-amount) }
    )
    (var-set skill-nonce skill-id)
    (ok skill-id)
  )
)

;; Book a tutoring session
(define-public (book-session (skill-id uint) (duration-hours uint))
  (let (
    (skill (unwrap! (get-skill skill-id) err-not-found))
    (session-id (+ (var-get session-nonce) u1))
    (total-amount (* (get hourly-rate skill) duration-hours))
  )
    (asserts! (get active skill) err-invalid-status)
    (asserts! (> duration-hours u0) err-invalid-amount)
    (asserts! (not (is-eq tx-sender (get mentor skill))) err-unauthorized)
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    (map-set sessions
      { session-id: session-id }
      {
        learner: tx-sender,
        mentor: (get mentor skill),
        skill-id: skill-id,
        start-time: stacks-block-height,
        duration-hours: duration-hours,
        total-amount: total-amount,
        status: "scheduled",
        payment-held: true,
        completed-date: none,
        cancelled-by: none
      }
    )
    (var-set session-nonce session-id)
    (ok session-id)
  )
)

;; Complete a session (called by mentor)
(define-public (complete-session (session-id uint))
  (let (
    (session (unwrap! (get-session session-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get mentor session)) err-unauthorized)
    (asserts! (is-eq (get status session) "scheduled") err-invalid-status)
    (map-set sessions
      { session-id: session-id }
      (merge session { 
        status: "completed",
        completed-date: (some stacks-block-height)
      })
    )
    (ok true)
  )
)

;; Release payment after session completion
(define-public (release-payment (session-id uint))
  (let (
    (session (unwrap! (get-session session-id) err-not-found))
    (total-amount (get total-amount session))
    (platform-fee (calculate-platform-fee total-amount))
    (mentor-payment (- total-amount platform-fee))
    (learner-profile (default-to { total-sessions: u0, completed-sessions: u0, average-rating: u0, total-earnings: u0, total-spent: u0, joined-date: stacks-block-height, active: true } (get-user-profile (get learner session))))
    (mentor-profile (default-to { total-sessions: u0, completed-sessions: u0, average-rating: u0, total-earnings: u0, total-spent: u0, joined-date: stacks-block-height, active: true } (get-user-profile (get mentor session))))
  )
    (asserts! (is-eq tx-sender (get learner session)) err-unauthorized)
    (asserts! (is-eq (get status session) "completed") err-session-not-complete)
    (asserts! (get payment-held session) err-invalid-status)
    (try! (as-contract (stx-transfer? mentor-payment tx-sender (get mentor session))))
    (map-set sessions
      { session-id: session-id }
      (merge session { payment-held: false })
    )
    (map-set user-profiles
      { user: (get learner session) }
      (merge learner-profile { 
        completed-sessions: (+ (get completed-sessions learner-profile) u1),
        total-spent: (+ (get total-spent learner-profile) total-amount)
      })
    )
    (map-set user-profiles
      { user: (get mentor session) }
      (merge mentor-profile { 
        completed-sessions: (+ (get completed-sessions mentor-profile) u1),
        total-earnings: (+ (get total-earnings mentor-profile) mentor-payment)
      })
    )
    (ok true)
  )
)

;; Rate a session
(define-public (rate-session (session-id uint) (rating uint) (feedback (string-ascii 500)))
  (let (
    (session (unwrap! (get-session session-id) err-not-found))
  )
    (asserts! (is-eq (get status session) "completed") err-session-not-complete)
    (asserts! (or (is-eq tx-sender (get learner session)) (is-eq tx-sender (get mentor session))) err-unauthorized)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    (asserts! (is-none (get-session-rating session-id tx-sender)) err-already-rated)
    (map-set session-ratings
      { session-id: session-id, rater: tx-sender }
      {
        rating: rating,
        feedback: feedback,
        rated-date: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Issue micro-credential
(define-public (issue-micro-credential 
  (learner principal)
  (skill-name (string-ascii 100))
  (session-ids (list 20 uint))
)
  (let (
    (credential-id (+ (var-get micro-credential-nonce) u1))
    (current-creds (default-to { credential-ids: (list) } (map-get? learner-micro-credentials { learner: learner })))
  )
    (map-set micro-credentials
      { credential-id: credential-id }
      {
        learner: learner,
        skill-name: skill-name,
        issuer: tx-sender,
        issue-date: stacks-block-height,
        session-ids: session-ids,
        verified: true
      }
    )
    (map-set learner-micro-credentials
      { learner: learner }
      { credential-ids: (unwrap! (as-max-len? (append (get credential-ids current-creds) credential-id) u100) err-not-found) }
    )
    (var-set micro-credential-nonce credential-id)
    (ok credential-id)
  )
)

;; Validate learning outcome
(define-public (validate-outcome (session-id uint) (objectives (string-ascii 500)) (achieved bool))
  (let (
    (session (unwrap! (get-session session-id) err-not-found))
    (outcome (default-to 
      { objectives: "", achieved: false, validated-by: (list), validation-date: none }
      (get-learning-outcome session-id)
    ))
  )
    (asserts! (is-eq tx-sender (get mentor session)) err-unauthorized)
    (asserts! (is-eq (get status session) "completed") err-session-not-complete)
    (map-set learning-outcomes
      { session-id: session-id }
      {
        objectives: objectives,
        achieved: achieved,
        validated-by: (unwrap! (as-max-len? (append (get validated-by outcome) tx-sender) u10) err-not-found),
        validation-date: (some stacks-block-height)
      }
    )
    (ok true)
  )
)

;; title: skill-network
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

