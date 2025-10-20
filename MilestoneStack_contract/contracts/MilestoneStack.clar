;; title: MilestoneStack
;; version: 1.0.0
;; summary: A project milestone invoicing protocol with staged payment releases
;; description: This contract enables project-based payments with milestone tracking,
;;              deliverable verification, and staged fund releases.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-milestone-not-completed (err u106))
(define-constant err-already-verified (err u107))
(define-constant err-already-released (err u108))
(define-constant err-invalid-amount (err u109))

;; data vars
(define-data-var project-nonce uint u0)
(define-data-var milestone-nonce uint u0)

;; data maps
(define-map projects
  { project-id: uint }
  {
    client: principal,
    contractor: principal,
    total-amount: uint,
    paid-amount: uint,
    title: (string-ascii 100),
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map milestones
  { milestone-id: uint }
  {
    project-id: uint,
    title: (string-ascii 100),
    description: (string-utf8 500),
    amount: uint,
    status: (string-ascii 20),
    deliverable-hash: (optional (buff 32)),
    verified: bool,
    released: bool,
    created-at: uint,
    completed-at: (optional uint),
    verified-at: (optional uint)
  }
)

(define-map project-milestones
  { project-id: uint, index: uint }
  { milestone-id: uint }
)

(define-map project-milestone-count
  { project-id: uint }
  { count: uint }
)

;; public functions

;; Create a new project
(define-public (create-project
  (contractor principal)
  (total-amount uint)
  (title (string-ascii 100)))
  (let
    (
      (project-id (var-get project-nonce))
    )
    (asserts! (> total-amount u0) err-invalid-amount)
    (map-set projects
      { project-id: project-id }
      {
        client: tx-sender,
        contractor: contractor,
        total-amount: total-amount,
        paid-amount: u0,
        title: title,
        status: "active",
        created-at: stacks-block-height
      }
    )
    (map-set project-milestone-count
      { project-id: project-id }
      { count: u0 }
    )
    (var-set project-nonce (+ project-id u1))
    (ok project-id)
  )
)

;; Create a milestone for a project
(define-public (create-milestone
  (project-id uint)
  (title (string-ascii 100))
  (description (string-utf8 500))
  (amount uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone-id (var-get milestone-nonce))
      (current-count (default-to { count: u0 } (map-get? project-milestone-count { project-id: project-id })))
    )
    (asserts! (or (is-eq tx-sender (get client project)) (is-eq tx-sender (get contractor project))) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= (+ (get paid-amount project) amount) (get total-amount project)) err-invalid-amount)

    (map-set milestones
      { milestone-id: milestone-id }
      {
        project-id: project-id,
        title: title,
        description: description,
        amount: amount,
        status: "pending",
        deliverable-hash: none,
        verified: false,
        released: false,
        created-at: stacks-block-height,
        completed-at: none,
        verified-at: none
      }
    )

    (map-set project-milestones
      { project-id: project-id, index: (get count current-count) }
      { milestone-id: milestone-id }
    )

    (map-set project-milestone-count
      { project-id: project-id }
      { count: (+ (get count current-count) u1) }
    )

    (var-set milestone-nonce (+ milestone-id u1))
    (ok milestone-id)
  )
)

;; Submit deliverable for a milestone
(define-public (submit-deliverable
  (milestone-id uint)
  (deliverable-hash (buff 32)))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (project (unwrap! (map-get? projects { project-id: (get project-id milestone) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get contractor project)) err-unauthorized)
    (asserts! (is-eq (get status milestone) "pending") err-invalid-status)

    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone {
        status: "submitted",
        deliverable-hash: (some deliverable-hash),
        completed-at: (some stacks-block-height)
      })
    )
    (ok true)
  )
)

;; Verify a milestone deliverable
(define-public (verify-milestone (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (project (unwrap! (map-get? projects { project-id: (get project-id milestone) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (is-eq (get status milestone) "submitted") err-invalid-status)
    (asserts! (not (get verified milestone)) err-already-verified)

    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone {
        status: "verified",
        verified: true,
        verified-at: (some stacks-block-height)
      })
    )
    (ok true)
  )
)

;; Release payment for a verified milestone
(define-public (release-payment (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (project (unwrap! (map-get? projects { project-id: (get project-id milestone) }) err-not-found))
      (amount (get amount milestone))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (get verified milestone) err-milestone-not-completed)
    (asserts! (not (get released milestone)) err-already-released)

    ;; Transfer payment to contractor
    (try! (stx-transfer? amount tx-sender (get contractor project)))

    ;; Update milestone status
    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone {
        status: "paid",
        released: true
      })
    )

    ;; Update project paid amount
    (map-set projects
      { project-id: (get project-id milestone) }
      (merge project {
        paid-amount: (+ (get paid-amount project) amount)
      })
    )

    (ok true)
  )
)

;; Reject a milestone deliverable
(define-public (reject-milestone
  (milestone-id uint)
  (reason (string-utf8 500)))
  (let
    (
      (milestone (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (project (unwrap! (map-get? projects { project-id: (get project-id milestone) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (is-eq (get status milestone) "submitted") err-invalid-status)

    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone {
        status: "rejected",
        deliverable-hash: none
      })
    )
    (ok true)
  )
)

;; Complete a project
(define-public (complete-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (is-eq (get status project) "active") err-invalid-status)

    (map-set projects
      { project-id: project-id }
      (merge project { status: "completed" })
    )
    (ok true)
  )
)

;; read only functions

;; Get project details
(define-read-only (get-project (project-id uint))
  (ok (map-get? projects { project-id: project-id }))
)

;; Get milestone details
(define-read-only (get-milestone (milestone-id uint))
  (ok (map-get? milestones { milestone-id: milestone-id }))
)

;; Get milestone by project and index
(define-read-only (get-project-milestone (project-id uint) (index uint))
  (ok (map-get? project-milestones { project-id: project-id, index: index }))
)

;; Get total milestone count for a project
(define-read-only (get-milestone-count (project-id uint))
  (ok (map-get? project-milestone-count { project-id: project-id }))
)

;; Get project progress (percentage of amount paid)
(define-read-only (get-project-progress (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project
      (if (is-eq (get total-amount project) u0)
        (ok u0)
        (ok (/ (* (get paid-amount project) u100) (get total-amount project)))
      )
    err-not-found
  )
)

;; Check if milestone is ready for payment
(define-read-only (is-milestone-payable (milestone-id uint))
  (match (map-get? milestones { milestone-id: milestone-id })
    milestone
      (ok (and (get verified milestone) (not (get released milestone))))
    err-not-found
  )
)
