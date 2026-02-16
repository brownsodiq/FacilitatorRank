;; title: FacilitatorRank
;; version: 1.0.0
;; summary: Knowledge facilitator reputation contract
;; description: Tracks course completion rates, learner outcomes, and knowledge verification via immutable assessment oracles

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-oracle (err u104))
(define-constant err-invalid-score (err u105))
(define-constant err-course-not-found (err u106))
(define-constant err-facilitator-not-found (err u107))
(define-constant err-assessment-failed (err u108))

;; data vars
;;
(define-data-var next-course-id uint u1)
(define-data-var next-assessment-id uint u1)
(define-data-var oracle-threshold uint u70) ;; Minimum passing score

;; data maps
;;

;; Facilitator reputation tracking
(define-map facilitators
  principal
  {
    total-courses: uint,
    total-learners: uint,
    total-completions: uint,
    average-score: uint,
    reputation-score: uint,
    is-active: bool,
    registered-at: uint
  }
)

;; Course information
(define-map courses
  uint
  {
    facilitator: principal,
    title: (string-ascii 100),
    learner-count: uint,
    completion-count: uint,
    average-outcome: uint,
    created-at: uint,
    is-active: bool
  }
)

;; Learner enrollment and outcomes
(define-map enrollments
  {course-id: uint, learner: principal}
  {
    enrolled-at: uint,
    completed: bool,
    completion-date: uint,
    outcome-score: uint
  }
)

;; Assessment oracle registry
(define-map assessment-oracles
  principal
  {
    is-authorized: bool,
    assessments-completed: uint,
    registered-at: uint
  }
)

;; Assessment records (immutable)
(define-map assessments
  uint
  {
    course-id: uint,
    learner: principal,
    oracle: principal,
    score: uint,
    verified-at: uint,
    metadata-hash: (string-ascii 64)
  }
)

;; public functions
;;

;; Register as a facilitator
(define-public (register-facilitator)
  (let
    (
      (existing-facilitator (map-get? facilitators tx-sender))
    )
    (asserts! (is-none existing-facilitator) err-already-exists)
    (ok (map-set facilitators tx-sender
      {
        total-courses: u0,
        total-learners: u0,
        total-completions: u0,
        average-score: u0,
        reputation-score: u100,
        is-active: true,
        registered-at: stacks-block-height
      }
    ))
  )
)

;; Create a new course
(define-public (create-course (title (string-ascii 100)))
  (let
    (
      (course-id (var-get next-course-id))
      (facilitator-data (unwrap! (map-get? facilitators tx-sender) err-facilitator-not-found))
    )
    (asserts! (get is-active facilitator-data) err-unauthorized)
    (map-set courses course-id
      {
        facilitator: tx-sender,
        title: title,
        learner-count: u0,
        completion-count: u0,
        average-outcome: u0,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    (map-set facilitators tx-sender
      (merge facilitator-data {total-courses: (+ (get total-courses facilitator-data) u1)})
    )
    (var-set next-course-id (+ course-id u1))
    (ok course-id)
  )
)

;; Enroll a learner in a course
(define-public (enroll-learner (course-id uint) (learner principal))
  (let
    (
      (course-data (unwrap! (map-get? courses course-id) err-course-not-found))
      (facilitator-data (unwrap! (map-get? facilitators (get facilitator course-data)) err-facilitator-not-found))
      (enrollment-key {course-id: course-id, learner: learner})
      (existing-enrollment (map-get? enrollments enrollment-key))
    )
    (asserts! (is-eq tx-sender (get facilitator course-data)) err-unauthorized)
    (asserts! (get is-active course-data) err-unauthorized)
    (asserts! (is-none existing-enrollment) err-already-exists)

    (map-set enrollments enrollment-key
      {
        enrolled-at: stacks-block-height,
        completed: false,
        completion-date: u0,
        outcome-score: u0
      }
    )
    (map-set courses course-id
      (merge course-data {learner-count: (+ (get learner-count course-data) u1)})
    )
    (map-set facilitators (get facilitator course-data)
      (merge facilitator-data {total-learners: (+ (get total-learners facilitator-data) u1)})
    )
    (ok true)
  )
)

;; Register an assessment oracle (owner only)
(define-public (register-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set assessment-oracles oracle
      {
        is-authorized: true,
        assessments-completed: u0,
        registered-at: stacks-block-height
      }
    ))
  )
)

;; Record assessment result (oracle only)
(define-public (record-assessment
    (course-id uint)
    (learner principal)
    (score uint)
    (metadata-hash (string-ascii 64)))
  (let
    (
      (assessment-id (var-get next-assessment-id))
      (oracle-data (unwrap! (map-get? assessment-oracles tx-sender) err-invalid-oracle))
      (course-data (unwrap! (map-get? courses course-id) err-course-not-found))
      (enrollment-key {course-id: course-id, learner: learner})
      (enrollment-data (unwrap! (map-get? enrollments enrollment-key) err-not-found))
      (facilitator-data (unwrap! (map-get? facilitators (get facilitator course-data)) err-facilitator-not-found))
    )
    (asserts! (get is-authorized oracle-data) err-unauthorized)
    (asserts! (<= score u100) err-invalid-score)

    ;; Record immutable assessment
    (map-set assessments assessment-id
      {
        course-id: course-id,
        learner: learner,
        oracle: tx-sender,
        score: score,
        verified-at: stacks-block-height,
        metadata-hash: metadata-hash
      }
    )

    ;; Update enrollment with completion status
    (map-set enrollments enrollment-key
      (merge enrollment-data
        {
          completed: (>= score (var-get oracle-threshold)),
          completion-date: stacks-block-height,
          outcome-score: score
        }
      )
    )

    ;; Update course statistics if passed
    (if (>= score (var-get oracle-threshold))
      (begin
        (map-set courses course-id
          (merge course-data
            {
              completion-count: (+ (get completion-count course-data) u1),
              average-outcome: (calculate-new-average
                (get average-outcome course-data)
                (get completion-count course-data)
                score)
            }
          )
        )
        ;; Update facilitator reputation
        (map-set facilitators (get facilitator course-data)
          (merge facilitator-data
            {
              total-completions: (+ (get total-completions facilitator-data) u1),
              average-score: (calculate-new-average
                (get average-score facilitator-data)
                (get total-completions facilitator-data)
                score),
              reputation-score: (calculate-reputation
                (+ (get total-completions facilitator-data) u1)
                (get total-learners facilitator-data)
                (calculate-new-average
                  (get average-score facilitator-data)
                  (get total-completions facilitator-data)
                  score))
            }
          )
        )
        true
      )
      false
    )

    ;; Update oracle stats
    (map-set assessment-oracles tx-sender
      (merge oracle-data {assessments-completed: (+ (get assessments-completed oracle-data) u1)})
    )

    (var-set next-assessment-id (+ assessment-id u1))
    (ok assessment-id)
  )
)

;; Deactivate a course (facilitator only)
(define-public (deactivate-course (course-id uint))
  (let
    (
      (course-data (unwrap! (map-get? courses course-id) err-course-not-found))
    )
    (asserts! (is-eq tx-sender (get facilitator course-data)) err-unauthorized)
    (ok (map-set courses course-id
      (merge course-data {is-active: false})
    ))
  )
)

;; Update oracle threshold (owner only)
(define-public (set-oracle-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-threshold u100) err-invalid-score)
    (ok (var-set oracle-threshold new-threshold))
  )
)

;; Revoke oracle authorization (owner only)
(define-public (revoke-oracle (oracle principal))
  (let
    (
      (oracle-data (unwrap! (map-get? assessment-oracles oracle) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set assessment-oracles oracle
      (merge oracle-data {is-authorized: false})
    ))
  )
)

;; read only functions
;;

;; Get facilitator information
(define-read-only (get-facilitator (facilitator principal))
  (ok (map-get? facilitators facilitator))
)

;; Get course information
(define-read-only (get-course (course-id uint))
  (ok (map-get? courses course-id))
)

;; Get enrollment information
(define-read-only (get-enrollment (course-id uint) (learner principal))
  (ok (map-get? enrollments {course-id: course-id, learner: learner}))
)

;; Get assessment information
(define-read-only (get-assessment (assessment-id uint))
  (ok (map-get? assessments assessment-id))
)

;; Get oracle information
(define-read-only (get-oracle (oracle principal))
  (ok (map-get? assessment-oracles oracle))
)

;; Get course completion rate
(define-read-only (get-completion-rate (course-id uint))
  (let
    (
      (course-data (unwrap! (map-get? courses course-id) err-course-not-found))
    )
    (ok {
      learners: (get learner-count course-data),
      completions: (get completion-count course-data),
      rate: (if (> (get learner-count course-data) u0)
              (/ (* (get completion-count course-data) u100) (get learner-count course-data))
              u0)
    })
  )
)

;; Get facilitator reputation metrics
(define-read-only (get-facilitator-metrics (facilitator principal))
  (let
    (
      (facilitator-data (unwrap! (map-get? facilitators facilitator) err-facilitator-not-found))
    )
    (ok {
      courses: (get total-courses facilitator-data),
      learners: (get total-learners facilitator-data),
      completions: (get total-completions facilitator-data),
      completion-rate: (if (> (get total-learners facilitator-data) u0)
                        (/ (* (get total-completions facilitator-data) u100) (get total-learners facilitator-data))
                        u0),
      average-score: (get average-score facilitator-data),
      reputation: (get reputation-score facilitator-data)
    })
  )
)

;; Get current oracle threshold
(define-read-only (get-oracle-threshold)
  (ok (var-get oracle-threshold))
)

;; private functions
;;

;; Calculate new average score
(define-private (calculate-new-average (current-avg uint) (count uint) (new-score uint))
  (if (is-eq count u0)
    new-score
    (/ (+ (* current-avg count) new-score) (+ count u1))
  )
)

;; Calculate reputation score based on completion rate and average scores
(define-private (calculate-reputation (completions uint) (total-learners uint) (avg-score uint))
  (let
    (
      (completion-rate (if (> total-learners u0)
                        (/ (* completions u100) total-learners)
                        u0))
      (weighted-completion (* completion-rate u60))
      (weighted-score (* avg-score u40))
    )
    (/ (+ weighted-completion weighted-score) u100)
  )
)
