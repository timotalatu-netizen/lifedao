;; LifeDAO - Decentralized Organ Donation Ledger Smart Contract
;; This contract manages organ donors, recipients, and matching logic

;; Constants for error handling
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_BLOOD_TYPE (err u103))
(define-constant ERR_INVALID_ORGAN_TYPE (err u104))
(define-constant ERR_INVALID_URGENCY (err u105))
(define-constant ERR_DONOR_NOT_ACTIVE (err u106))
(define-constant ERR_RECIPIENT_NOT_ACTIVE (err u107))
(define-constant ERR_NO_COMPATIBLE_DONORS (err u108))
(define-constant ERR_INVALID_MEDICAL_PROVIDER (err u109))
(define-constant ERR_INSUFFICIENT_PERMISSIONS (err u110))

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Blood type constants (1-8 representing different blood types)
;; 1=O-, 2=O+, 3=A-, 4=A+, 5=B-, 6=B+, 7=AB-, 8=AB+
(define-constant BLOOD_TYPE_O_NEG u1)
(define-constant BLOOD_TYPE_O_POS u2)
(define-constant BLOOD_TYPE_A_NEG u3)
(define-constant BLOOD_TYPE_A_POS u4)
(define-constant BLOOD_TYPE_B_NEG u5)
(define-constant BLOOD_TYPE_B_POS u6)
(define-constant BLOOD_TYPE_AB_NEG u7)
(define-constant BLOOD_TYPE_AB_POS u8)

;; Organ type constants
(define-constant ORGAN_HEART u1)
(define-constant ORGAN_LIVER u2)
(define-constant ORGAN_KIDNEY u3)
(define-constant ORGAN_LUNG u4)
(define-constant ORGAN_PANCREAS u5)
(define-constant ORGAN_INTESTINE u6)

;; Urgency levels (1-10, where 10 is most urgent)
(define-constant URGENCY_LOW u1)
(define-constant URGENCY_MEDIUM u5)
(define-constant URGENCY_HIGH u8)
(define-constant URGENCY_CRITICAL u10)

;; Data Maps

;; Donor registry
(define-map donors
  { donor-id: uint }
  {
    name: (string-ascii 100),
    blood-type: uint,
    age: uint,
    organs-available: (list 6 uint),
    active: bool,
    medical-hash: (buff 32),
    location-code: uint,
    registration-block: uint,
    last-updated: uint
  }
)

;; Recipient registry
(define-map recipients
  { recipient-id: uint }
  {
    name: (string-ascii 100),
    blood-type: uint,
    organ-needed: uint,
    urgency-level: uint,
    days-waiting: uint,
    active: bool,
    medical-hash: (buff 32),
    location-code: uint,
    registration-block: uint,
    last-updated: uint
  }
)

;; Medical provider registry
(define-map medical-providers
  { provider-id: principal }
  {
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    verified: bool,
    permissions: uint,
    registration-block: uint
  }
)

;; Match history for tracking allocations
(define-map match-history
  { match-id: uint }
  {
    donor-id: uint,
    recipient-id: uint,
    compatibility-score: uint,
    match-timestamp: uint,
    status: uint,
    allocated-organ: uint
  }
)

;; Blood compatibility matrix for donation eligibility
(define-map blood-compatibility
  { donor-blood: uint, recipient-blood: uint }
  { compatible: bool }
)

;; Counter variables
(define-data-var next-donor-id uint u1)
(define-data-var next-recipient-id uint u1)
(define-data-var next-match-id uint u1)
(define-data-var total-donors uint u0)
(define-data-var total-recipients uint u0)
(define-data-var total-matches uint u0)

;; Emergency contact for critical cases
(define-data-var emergency-contact principal CONTRACT_OWNER)

;; Initialize blood compatibility matrix
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_NEG, recipient-blood: BLOOD_TYPE_O_NEG } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_NEG, recipient-blood: BLOOD_TYPE_O_POS } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_NEG, recipient-blood: BLOOD_TYPE_A_NEG } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_NEG, recipient-blood: BLOOD_TYPE_A_POS } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_NEG, recipient-blood: BLOOD_TYPE_B_NEG } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_NEG, recipient-blood: BLOOD_TYPE_B_POS } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_NEG, recipient-blood: BLOOD_TYPE_AB_NEG } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_NEG, recipient-blood: BLOOD_TYPE_AB_POS } { compatible: true })

(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_POS, recipient-blood: BLOOD_TYPE_O_POS } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_POS, recipient-blood: BLOOD_TYPE_A_POS } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_POS, recipient-blood: BLOOD_TYPE_B_POS } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_O_POS, recipient-blood: BLOOD_TYPE_AB_POS } { compatible: true })

(map-set blood-compatibility { donor-blood: BLOOD_TYPE_A_NEG, recipient-blood: BLOOD_TYPE_A_NEG } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_A_NEG, recipient-blood: BLOOD_TYPE_A_POS } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_A_NEG, recipient-blood: BLOOD_TYPE_AB_NEG } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_A_NEG, recipient-blood: BLOOD_TYPE_AB_POS } { compatible: true })

(map-set blood-compatibility { donor-blood: BLOOD_TYPE_A_POS, recipient-blood: BLOOD_TYPE_A_POS } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_A_POS, recipient-blood: BLOOD_TYPE_AB_POS } { compatible: true })

(map-set blood-compatibility { donor-blood: BLOOD_TYPE_B_NEG, recipient-blood: BLOOD_TYPE_B_NEG } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_B_NEG, recipient-blood: BLOOD_TYPE_B_POS } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_B_NEG, recipient-blood: BLOOD_TYPE_AB_NEG } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_B_NEG, recipient-blood: BLOOD_TYPE_AB_POS } { compatible: true })

(map-set blood-compatibility { donor-blood: BLOOD_TYPE_B_POS, recipient-blood: BLOOD_TYPE_B_POS } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_B_POS, recipient-blood: BLOOD_TYPE_AB_POS } { compatible: true })

(map-set blood-compatibility { donor-blood: BLOOD_TYPE_AB_NEG, recipient-blood: BLOOD_TYPE_AB_NEG } { compatible: true })
(map-set blood-compatibility { donor-blood: BLOOD_TYPE_AB_NEG, recipient-blood: BLOOD_TYPE_AB_POS } { compatible: true })

(map-set blood-compatibility { donor-blood: BLOOD_TYPE_AB_POS, recipient-blood: BLOOD_TYPE_AB_POS } { compatible: true })

;; Utility Functions

;; Check if blood types are compatible for donation
(define-private (is-blood-compatible (donor-blood uint) (recipient-blood uint))
  (default-to false (get compatible (map-get? blood-compatibility { donor-blood: donor-blood, recipient-blood: recipient-blood })))
)

;; Validate blood type range
(define-private (is-valid-blood-type (blood-type uint))
  (and (>= blood-type u1) (<= blood-type u8))
)

;; Validate organ type
(define-private (is-valid-organ-type (organ uint))
  (and (>= organ u1) (<= organ u6))
)

;; Validate urgency level
(define-private (is-valid-urgency (urgency uint))
  (and (>= urgency u1) (<= urgency u10))
)

;; Check if organ is in donor's available list
(define-private (donor-has-organ (organs (list 6 uint)) (needed-organ uint))
  (is-some (index-of organs needed-organ))
)

;; Calculate compatibility score for donor-recipient pair
(define-private (calculate-compatibility-score (donor-blood uint) (recipient-blood uint) (urgency uint) (days-waiting uint))
  (let (
    (blood-score (if (is-blood-compatible donor-blood recipient-blood) u50 u0))
    (urgency-score (* urgency u5))
    (waiting-score (if (> days-waiting u365) u20 (/ days-waiting u18)))
  )
    (+ blood-score urgency-score waiting-score)
  )
)

;; Public Functions

;; Register a new organ donor
(define-public (register-donor 
    (name (string-ascii 100))
    (blood-type uint)
    (age uint)
    (organs-available (list 6 uint))
    (medical-hash (buff 32))
    (location-code uint))
  (let (
    (donor-id (var-get next-donor-id))
  )
    (asserts! (is-valid-blood-type blood-type) ERR_INVALID_BLOOD_TYPE)
    (asserts! (> age u0) (err u111))
    (asserts! (>= (len organs-available) u1) ERR_INVALID_ORGAN_TYPE)
    
    ;; Validate all organs in the list
    (asserts! (fold validate-organ-in-list organs-available true) ERR_INVALID_ORGAN_TYPE)
    
    (map-set donors 
      { donor-id: donor-id }
      {
        name: name,
        blood-type: blood-type,
        age: age,
        organs-available: organs-available,
        active: true,
        medical-hash: medical-hash,
        location-code: location-code,
        registration-block: stacks-block-height,
        last-updated: stacks-block-height
      }
    )
    
    (var-set next-donor-id (+ donor-id u1))
    (var-set total-donors (+ (var-get total-donors) u1))
    
    (print { event: "donor-registered", donor-id: donor-id, name: name })
    (ok donor-id)
  )
)

;; Helper function to validate organs in list
(define-private (validate-organ-in-list (organ uint) (acc bool))
  (and acc (is-valid-organ-type organ))
)

;; Register a new organ recipient
(define-public (register-recipient
    (name (string-ascii 100))
    (blood-type uint)
    (organ-needed uint)
    (urgency-level uint)
    (days-waiting uint)
    (medical-hash (buff 32))
    (location-code uint))
  (let (
    (recipient-id (var-get next-recipient-id))
  )
    (asserts! (is-valid-blood-type blood-type) ERR_INVALID_BLOOD_TYPE)
    (asserts! (is-valid-organ-type organ-needed) ERR_INVALID_ORGAN_TYPE)
    (asserts! (is-valid-urgency urgency-level) ERR_INVALID_URGENCY)
    
    (map-set recipients
      { recipient-id: recipient-id }
      {
        name: name,
        blood-type: blood-type,
        organ-needed: organ-needed,
        urgency-level: urgency-level,
        days-waiting: days-waiting,
        active: true,
        medical-hash: medical-hash,
        location-code: location-code,
        registration-block: stacks-block-height,
        last-updated: stacks-block-height
      }
    )
    
    (var-set next-recipient-id (+ recipient-id u1))
    (var-set total-recipients (+ (var-get total-recipients) u1))
    
    (print { event: "recipient-registered", recipient-id: recipient-id, name: name })
    (ok recipient-id)
  )
)

;; Register a medical provider
(define-public (register-medical-provider
    (provider principal)
    (name (string-ascii 100))
    (license-number (string-ascii 50))
    (permissions uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set medical-providers
      { provider-id: provider }
      {
        name: name,
        license-number: license-number,
        verified: true,
        permissions: permissions,
        registration-block: stacks-block-height
      }
    )
    
    (print { event: "medical-provider-registered", provider: provider, name: name })
    (ok true)
  )
)

;; Update donor status (active/inactive)
(define-public (update-donor-status (donor-id uint) (active bool))
  (let (
    (donor (unwrap! (map-get? donors { donor-id: donor-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set donors
      { donor-id: donor-id }
      (merge donor { active: active, last-updated: stacks-block-height })
    )
    
    (print { event: "donor-status-updated", donor-id: donor-id, active: active })
    (ok true)
  )
)

;; Update recipient status and urgency
(define-public (update-recipient-status (recipient-id uint) (active bool) (new-urgency uint))
  (let (
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
  )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-some (map-get? medical-providers { provider-id: tx-sender }))) ERR_UNAUTHORIZED)
    (asserts! (is-valid-urgency new-urgency) ERR_INVALID_URGENCY)
    
    (map-set recipients
      { recipient-id: recipient-id }
      (merge recipient { 
        active: active, 
        urgency-level: new-urgency,
        last-updated: stacks-block-height
      })
    )
    
    (print { event: "recipient-status-updated", recipient-id: recipient-id, active: active, urgency: new-urgency })
    (ok true)
  )
)

;; Find compatible donors for a specific recipient (simplified version)
(define-public (find-compatible-donors (recipient-id uint))
  (let (
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
    (recipient-blood (get blood-type recipient))
    (needed-organ (get organ-needed recipient))
  )
    (asserts! (get active recipient) ERR_RECIPIENT_NOT_ACTIVE)
    
    ;; Simplified matching - check first few donors for demonstration
    (if (or
          (check-single-donor u1 recipient-blood needed-organ)
          (check-single-donor u2 recipient-blood needed-organ)
          (check-single-donor u3 recipient-blood needed-organ)
          (check-single-donor u4 recipient-blood needed-organ)
          (check-single-donor u5 recipient-blood needed-organ))
      (ok "Compatible donors found")
      ERR_NO_COMPATIBLE_DONORS
    )
  )
)

;; Check if a single donor is compatible
(define-private (check-single-donor (donor-id uint) (recipient-blood uint) (needed-organ uint))
  (match (map-get? donors { donor-id: donor-id })
    donor (and 
            (get active donor)
            (is-blood-compatible (get blood-type donor) recipient-blood)
            (donor-has-organ (get organs-available donor) needed-organ))
    false
  )
)

;; Create a match between donor and recipient
(define-public (create-match (donor-id uint) (recipient-id uint))
  (let (
    (donor (unwrap! (map-get? donors { donor-id: donor-id }) ERR_NOT_FOUND))
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
    (match-id (var-get next-match-id))
  )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-some (map-get? medical-providers { provider-id: tx-sender }))) ERR_UNAUTHORIZED)
    (asserts! (get active donor) ERR_DONOR_NOT_ACTIVE)
    (asserts! (get active recipient) ERR_RECIPIENT_NOT_ACTIVE)
    (asserts! (is-blood-compatible (get blood-type donor) (get blood-type recipient)) ERR_INVALID_BLOOD_TYPE)
    (asserts! (donor-has-organ (get organs-available donor) (get organ-needed recipient)) ERR_INVALID_ORGAN_TYPE)
    
    (let (
      (compatibility-score (calculate-compatibility-score 
                             (get blood-type donor)
                             (get blood-type recipient)
                             (get urgency-level recipient)
                             (get days-waiting recipient)))
    )
      (map-set match-history
        { match-id: match-id }
        {
          donor-id: donor-id,
          recipient-id: recipient-id,
          compatibility-score: compatibility-score,
          match-timestamp: stacks-block-height,
          status: u1, ;; 1 = pending, 2 = confirmed, 3 = completed, 4 = cancelled
          allocated-organ: (get organ-needed recipient)
        }
      )
      
      (var-set next-match-id (+ match-id u1))
      (var-set total-matches (+ (var-get total-matches) u1))
      
      (print { 
        event: "match-created", 
        match-id: match-id,
        donor-id: donor-id,
        recipient-id: recipient-id,
        score: compatibility-score
      })
      
      (ok match-id)
    )
  )
)

;; Emergency matching for critical cases
(define-public (emergency-match (recipient-id uint))
  (let (
    (recipient (unwrap! (map-get? recipients { recipient-id: recipient-id }) ERR_NOT_FOUND))
  )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-eq tx-sender (var-get emergency-contact))) ERR_UNAUTHORIZED)
    (asserts! (>= (get urgency-level recipient) u9) ERR_INVALID_URGENCY) ;; Only for high urgency cases
    
    ;; Emergency search - check more donors for critical cases
    (let (
      (recipient-blood (get blood-type recipient))
      (needed-organ (get organ-needed recipient))
    )
      (if (or
            (check-single-donor u1 recipient-blood needed-organ)
            (check-single-donor u2 recipient-blood needed-organ)
            (check-single-donor u3 recipient-blood needed-organ)
            (check-single-donor u4 recipient-blood needed-organ)
            (check-single-donor u5 recipient-blood needed-organ)
            (check-single-donor u6 recipient-blood needed-organ)
            (check-single-donor u7 recipient-blood needed-organ)
            (check-single-donor u8 recipient-blood needed-organ)
            (check-single-donor u9 recipient-blood needed-organ)
            (check-single-donor u10 recipient-blood needed-organ))
        (ok "Emergency compatible donors found - contact medical team immediately")
        ERR_NO_COMPATIBLE_DONORS
      )
    )
  )
)

;; Read-only functions

;; Get donor information
(define-read-only (get-donor (donor-id uint))
  (map-get? donors { donor-id: donor-id })
)

;; Get recipient information
(define-read-only (get-recipient (recipient-id uint))
  (map-get? recipients { recipient-id: recipient-id })
)

;; Get match information
(define-read-only (get-match (match-id uint))
  (map-get? match-history { match-id: match-id })
)

;; Get medical provider information
(define-read-only (get-medical-provider (provider principal))
  (map-get? medical-providers { provider-id: provider })
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-donors: (var-get total-donors),
    total-recipients: (var-get total-recipients),
    total-matches: (var-get total-matches),
    next-donor-id: (var-get next-donor-id),
    next-recipient-id: (var-get next-recipient-id)
  }
)

;; Check if two blood types are compatible
(define-read-only (check-blood-compatibility (donor-blood uint) (recipient-blood uint))
  (is-blood-compatible donor-blood recipient-blood)
)

;; Get emergency contact
(define-read-only (get-emergency-contact)
  (var-get emergency-contact)
)

;; Administrative functions

;; Set emergency contact
(define-public (set-emergency-contact (new-contact principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set emergency-contact new-contact)
    (print { event: "emergency-contact-updated", contact: new-contact })
    (ok true)
  )
)

;; title: organ-donation-ledger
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

