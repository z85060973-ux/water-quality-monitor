;; Water Quality Tracker Smart Contract
;; A decentralized system for recording and verifying water quality test results

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-sample (err u102))
(define-constant err-sample-exists (err u103))
(define-constant err-sample-not-found (err u104))
(define-constant err-already-verified (err u105))
(define-constant err-invalid-parameters (err u106))
(define-constant err-not-verifier (err u107))
(define-constant err-verifier-exists (err u108))
(define-constant err-location-exists (err u109))
(define-constant err-invalid-threshold (err u110))

;; pH scale: 0-1400 (representing 0.0-14.0 pH)
(define-constant max-ph u1400)
(define-constant min-safe-ph u650)
(define-constant max-safe-ph u850)

;; Dissolved oxygen thresholds (mg/L * 100)
(define-constant min-safe-oxygen u500)

;; Turbidity threshold (NTU * 10)
(define-constant max-safe-turbidity u50)

;; Lead threshold (ppb)
(define-constant max-safe-lead u15)

;; Arsenic threshold (ppb)
(define-constant max-safe-arsenic u10)

;; Nitrate threshold (mg/L)
(define-constant max-safe-nitrate u10)

;; Data Variables
(define-data-var sample-counter uint u0)
(define-data-var location-counter uint u0)
(define-data-var alert-counter uint u0)
(define-data-var total-verified-samples uint u0)
(define-data-var total-flagged-samples uint u0)

;; Data Maps
(define-map water-samples
  { sample-id: uint }
  {
    submitter: principal,
    location-id: uint,
    latitude: int,
    longitude: int,
    collection-timestamp: uint,
    submission-timestamp: uint,
    ph-level: uint,
    dissolved-oxygen: uint,
    turbidity: uint,
    total-coliform: uint,
    ecoli-present: bool,
    lead-concentration: uint,
    arsenic-level: uint,
    nitrate-level: uint,
    verified: bool,
    verifier: (optional principal),
    flagged: bool,
    compliance-score: uint
  }
)

(define-map sample-locations
  { location-id: uint }
  {
    name: (string-ascii 100),
    latitude: int,
    longitude: int,
    location-type: (string-ascii 50),
    registered-by: principal,
    registration-timestamp: uint,
    total-samples: uint,
    last-sample-id: uint,
    average-compliance: uint
  }
)

(define-map authorized-verifiers
  { verifier: principal }
  {
    authorized-by: principal,
    authorization-timestamp: uint,
    lab-name: (string-ascii 100),
    certification-id: (string-ascii 50),
    total-verifications: uint,
    active: bool
  }
)

(define-map submitter-statistics
  { submitter: principal }
  {
    total-submissions: uint,
    verified-submissions: uint,
    flagged-submissions: uint,
    first-submission: uint,
    last-submission: uint
  }
)

(define-map location-coordinates
  { latitude: int, longitude: int }
  { location-id: uint }
)

(define-map safety-alerts
  { alert-id: uint }
  {
    sample-id: uint,
    alert-type: (string-ascii 50),
    severity: uint,
    timestamp: uint,
    resolved: bool
  }
)

(define-map sample-verifications
  { sample-id: uint, verifier: principal }
  {
    verification-timestamp: uint,
    notes: (string-ascii 200),
    approved: bool
  }
)

;; Private Functions
(define-private (calculate-compliance-score
  (ph uint)
  (oxygen uint)
  (turbidity uint)
  (coliform uint)
  (ecoli bool)
  (lead uint)
  (arsenic uint)
  (nitrate uint))
  (let
    (
      (ph-score (if (and (>= ph min-safe-ph) (<= ph max-safe-ph)) u100 u0))
      (oxygen-score (if (>= oxygen min-safe-oxygen) u100 u0))
      (turbidity-score (if (<= turbidity max-safe-turbidity) u100 u0))
      (coliform-score (if (<= coliform u500) u100 u0))
      (ecoli-score (if (not ecoli) u100 u0))
      (lead-score (if (<= lead max-safe-lead) u100 u0))
      (arsenic-score (if (<= arsenic max-safe-arsenic) u100 u0))
      (nitrate-score (if (<= nitrate max-safe-nitrate) u100 u0))
    )
    (/ (+ ph-score oxygen-score turbidity-score coliform-score ecoli-score lead-score arsenic-score nitrate-score) u8)
  )
)

(define-private (check-safety-thresholds
  (sample-id uint)
  (ph uint)
  (oxygen uint)
  (turbidity uint)
  (ecoli bool)
  (lead uint)
  (arsenic uint)
  (nitrate uint))
  (begin
    (if (or (< ph min-safe-ph) (> ph max-safe-ph))
      (create-alert sample-id "pH-violation" u3)
      true
    )
    (if (< oxygen min-safe-oxygen)
      (create-alert sample-id "low-oxygen" u4)
      true
    )
    (if (> turbidity max-safe-turbidity)
      (create-alert sample-id "high-turbidity" u2)
      true
    )
    (if ecoli
      (create-alert sample-id "ecoli-detected" u5)
      true
    )
    (if (> lead max-safe-lead)
      (create-alert sample-id "lead-contamination" u5)
      true
    )
    (if (> arsenic max-safe-arsenic)
      (create-alert sample-id "arsenic-contamination" u5)
      true
    )
    (if (> nitrate max-safe-nitrate)
      (create-alert sample-id "nitrate-violation" u3)
      true
    )
    true
  )
)

(define-private (create-alert (sample-id uint) (alert-type (string-ascii 50)) (severity uint))
  (let
    (
      (alert-id (+ (var-get alert-counter) u1))
    )
    (var-set alert-counter alert-id)
    (map-set safety-alerts
      { alert-id: alert-id }
      {
        sample-id: sample-id,
        alert-type: alert-type,
        severity: severity,
        timestamp: stacks-block-height,
        resolved: false
      }
    )
    true
  )
)

(define-private (update-submitter-stats (submitter principal) (verified bool) (flagged bool))
  (let
    (
      (current-stats (default-to
        {
          total-submissions: u0,
          verified-submissions: u0,
          flagged-submissions: u0,
          first-submission: stacks-block-height,
          last-submission: stacks-block-height
        }
        (map-get? submitter-statistics { submitter: submitter })
      ))
    )
    (map-set submitter-statistics
      { submitter: submitter }
      {
        total-submissions: (+ (get total-submissions current-stats) u1),
        verified-submissions: (if verified (+ (get verified-submissions current-stats) u1) (get verified-submissions current-stats)),
        flagged-submissions: (if flagged (+ (get flagged-submissions current-stats) u1) (get flagged-submissions current-stats)),
        first-submission: (get first-submission current-stats),
        last-submission: stacks-block-height
      }
    )
  )
)

(define-private (update-location-stats (location-id uint) (sample-id uint) (compliance uint))
  (let
    (
      (location-data (unwrap! (map-get? sample-locations { location-id: location-id }) false))
      (current-total (get total-samples location-data))
      (current-avg (get average-compliance location-data))
      (new-total (+ current-total u1))
      (new-avg (/ (+ (* current-avg current-total) compliance) new-total))
    )
    (map-set sample-locations
      { location-id: location-id }
      (merge location-data {
        total-samples: new-total,
        last-sample-id: sample-id,
        average-compliance: new-avg
      })
    )
    true
  )
)

;; Public Functions

;; Register a new water source location
(define-public (register-location
  (name (string-ascii 100))
  (latitude int)
  (longitude int)
  (location-type (string-ascii 50)))
  (let
    (
      (location-id (+ (var-get location-counter) u1))
    )
    (asserts! (is-none (map-get? location-coordinates { latitude: latitude, longitude: longitude })) err-location-exists)
    (var-set location-counter location-id)
    (map-set sample-locations
      { location-id: location-id }
      {
        name: name,
        latitude: latitude,
        longitude: longitude,
        location-type: location-type,
        registered-by: tx-sender,
        registration-timestamp: stacks-block-height,
        total-samples: u0,
        last-sample-id: u0,
        average-compliance: u0
      }
    )
    (map-set location-coordinates
      { latitude: latitude, longitude: longitude }
      { location-id: location-id }
    )
    (ok location-id)
  )
)

;; Submit a water quality sample
(define-public (submit-water-sample
  (location-id uint)
  (latitude int)
  (longitude int)
  (collection-timestamp uint)
  (ph-level uint)
  (dissolved-oxygen uint)
  (turbidity uint)
  (total-coliform uint)
  (ecoli-present bool)
  (lead-concentration uint)
  (arsenic-level uint)
  (nitrate-level uint))
  (let
    (
      (sample-id (+ (var-get sample-counter) u1))
      (compliance (calculate-compliance-score ph-level dissolved-oxygen turbidity total-coliform ecoli-present lead-concentration arsenic-level nitrate-level))
      (is-flagged (< compliance u60))
    )
    (asserts! (<= ph-level max-ph) err-invalid-parameters)
    (asserts! (> dissolved-oxygen u0) err-invalid-parameters)
    (asserts! (is-some (map-get? sample-locations { location-id: location-id })) err-invalid-sample)
    
    (var-set sample-counter sample-id)
    
    (map-set water-samples
      { sample-id: sample-id }
      {
        submitter: tx-sender,
        location-id: location-id,
        latitude: latitude,
        longitude: longitude,
        collection-timestamp: collection-timestamp,
        submission-timestamp: stacks-block-height,
        ph-level: ph-level,
        dissolved-oxygen: dissolved-oxygen,
        turbidity: turbidity,
        total-coliform: total-coliform,
        ecoli-present: ecoli-present,
        lead-concentration: lead-concentration,
        arsenic-level: arsenic-level,
        nitrate-level: nitrate-level,
        verified: false,
        verifier: none,
        flagged: is-flagged,
        compliance-score: compliance
      }
    )
    
    (check-safety-thresholds sample-id ph-level dissolved-oxygen turbidity ecoli-present lead-concentration arsenic-level nitrate-level)
    (update-submitter-stats tx-sender false is-flagged)
    (update-location-stats location-id sample-id compliance)
    
    (if is-flagged
      (var-set total-flagged-samples (+ (var-get total-flagged-samples) u1))
      true
    )
    
    (ok sample-id)
  )
)

;; Authorize a verifier
(define-public (authorize-verifier
  (verifier principal)
  (lab-name (string-ascii 100))
  (certification-id (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? authorized-verifiers { verifier: verifier })) err-verifier-exists)
    
    (map-set authorized-verifiers
      { verifier: verifier }
      {
        authorized-by: tx-sender,
        authorization-timestamp: stacks-block-height,
        lab-name: lab-name,
        certification-id: certification-id,
        total-verifications: u0,
        active: true
      }
    )
    (ok true)
  )
)

;; Verify a water sample
(define-public (verify-sample
  (sample-id uint)
  (notes (string-ascii 200))
  (approved bool))
  (let
    (
      (sample (unwrap! (map-get? water-samples { sample-id: sample-id }) err-sample-not-found))
      (verifier-data (unwrap! (map-get? authorized-verifiers { verifier: tx-sender }) err-not-verifier))
    )
    (asserts! (get active verifier-data) err-not-authorized)
    (asserts! (not (get verified sample)) err-already-verified)
    
    (map-set water-samples
      { sample-id: sample-id }
      (merge sample {
        verified: true,
        verifier: (some tx-sender)
      })
    )
    
    (map-set sample-verifications
      { sample-id: sample-id, verifier: tx-sender }
      {
        verification-timestamp: stacks-block-height,
        notes: notes,
        approved: approved
      }
    )
    
    (map-set authorized-verifiers
      { verifier: tx-sender }
      (merge verifier-data {
        total-verifications: (+ (get total-verifications verifier-data) u1)
      })
    )
    
    (var-set total-verified-samples (+ (var-get total-verified-samples) u1))
    (update-submitter-stats (get submitter sample) true (get flagged sample))
    
    (ok true)
  )
)

;; Deactivate a verifier
(define-public (deactivate-verifier (verifier principal))
  (let
    (
      (verifier-data (unwrap! (map-get? authorized-verifiers { verifier: verifier }) err-not-verifier))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-verifiers
      { verifier: verifier }
      (merge verifier-data { active: false })
    )
    (ok true)
  )
)

;; Resolve a safety alert
(define-public (resolve-alert (alert-id uint))
  (let
    (
      (alert (unwrap! (map-get? safety-alerts { alert-id: alert-id }) err-invalid-sample))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set safety-alerts
      { alert-id: alert-id }
      (merge alert { resolved: true })
    )
    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-sample (sample-id uint))
  (map-get? water-samples { sample-id: sample-id })
)

(define-read-only (get-location (location-id uint))
  (map-get? sample-locations { location-id: location-id })
)

(define-read-only (get-verifier-info (verifier principal))
  (map-get? authorized-verifiers { verifier: verifier })
)

(define-read-only (get-submitter-stats (submitter principal))
  (map-get? submitter-statistics { submitter: submitter })
)

(define-read-only (get-alert (alert-id uint))
  (map-get? safety-alerts { alert-id: alert-id })
)

(define-read-only (get-verification (sample-id uint) (verifier principal))
  (map-get? sample-verifications { sample-id: sample-id, verifier: verifier })
)

(define-read-only (get-location-by-coordinates (latitude int) (longitude int))
  (map-get? location-coordinates { latitude: latitude, longitude: longitude })
)

(define-read-only (get-total-samples)
  (var-get sample-counter)
)

(define-read-only (get-total-locations)
  (var-get location-counter)
)

(define-read-only (get-total-alerts)
  (var-get alert-counter)
)

(define-read-only (get-total-verified)
  (var-get total-verified-samples)
)

(define-read-only (get-total-flagged)
  (var-get total-flagged-samples)
)

(define-read-only (is-sample-safe (sample-id uint))
  (match (map-get? water-samples { sample-id: sample-id })
    sample (ok (>= (get compliance-score sample) u60))
    err-sample-not-found
  )
)

(define-read-only (get-contract-owner)
  contract-owner
)

;; title: water-quality-tracker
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

