;; WasteTrack - Blockchain Waste Logistics Smart Contract
;; Transparent waste transport and disposal tracking system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-quantity (err u105))
(define-constant err-facility-not-registered (err u106))
(define-constant err-operator-not-registered (err u107))
(define-constant err-invalid-waste-type (err u108))
(define-constant err-transport-in-progress (err u109))
(define-constant err-not-transported (err u110))

;; Waste status constants
(define-constant status-generated u1)
(define-constant status-collected u2)
(define-constant status-in-transit u3)
(define-constant status-at-facility u4)
(define-constant status-processed u5)
(define-constant status-disposed u6)

;; Waste type constants
(define-constant type-general u1)
(define-constant type-recyclable u2)
(define-constant type-hazardous u3)
(define-constant type-medical u4)
(define-constant type-electronic u5)
(define-constant type-organic u6)

;; Operator role constants
(define-constant role-collector u1)
(define-constant role-transporter u2)
(define-constant role-facility-operator u3)
(define-constant role-regulator u4)

;; Data Variables
(define-data-var waste-id-nonce uint u0)
(define-data-var facility-id-nonce uint u0)
(define-data-var transport-id-nonce uint u0)
(define-data-var operator-count uint u0)

;; Data Maps

;; Waste records with comprehensive tracking information
(define-map waste-records
  { waste-id: uint }
  {
    generator: principal,
    waste-type: uint,
    quantity: uint,
    hazard-level: uint,
    source-location: (string-ascii 100),
    status: uint,
    created-at: uint,
    updated-at: uint,
    description: (string-ascii 200)
  }
)

;; Collection events
(define-map collection-events
  { waste-id: uint }
  {
    collector: principal,
    collected-at: uint,
    collection-location: (string-ascii 100),
    vehicle-id: (string-ascii 50),
    verified: bool
  }
)

;; Transport records
(define-map transport-records
  { transport-id: uint }
  {
    waste-id: uint,
    transporter: principal,
    vehicle-id: (string-ascii 50),
    origin: (string-ascii 100),
    destination: (string-ascii 100),
    started-at: uint,
    completed-at: uint,
    distance-km: uint,
    verified: bool
  }
)

;; Facility records
(define-map facilities
  { facility-id: uint }
  {
    operator: principal,
    facility-name: (string-ascii 100),
    facility-type: (string-ascii 50),
    location: (string-ascii 100),
    capacity: uint,
    current-load: uint,
    certified: bool,
    registered-at: uint
  }
)

;; Processing records
(define-map processing-records
  { waste-id: uint, facility-id: uint }
  {
    arrived-at: uint,
    processed-at: uint,
    process-type: (string-ascii 50),
    final-quantity: uint,
    verified: bool
  }
)

;; Operator registry
(define-map operators
  { operator: principal }
  {
    role: uint,
    certified: bool,
    registered-at: uint,
    total-operations: uint,
    active: bool
  }
)

;; Waste to current transport mapping
(define-map waste-transport
  { waste-id: uint }
  { transport-id: uint }
)

;; Waste to facility mapping
(define-map waste-facility
  { waste-id: uint }
  { facility-id: uint }
)

;; Read-only functions

(define-read-only (get-waste-record (waste-id uint))
  (map-get? waste-records { waste-id: waste-id })
)

(define-read-only (get-collection-event (waste-id uint))
  (map-get? collection-events { waste-id: waste-id })
)

(define-read-only (get-transport-record (transport-id uint))
  (map-get? transport-records { transport-id: transport-id })
)

(define-read-only (get-facility (facility-id uint))
  (map-get? facilities { facility-id: facility-id })
)

(define-read-only (get-processing-record (waste-id uint) (facility-id uint))
  (map-get? processing-records { waste-id: waste-id, facility-id: facility-id })
)

(define-read-only (get-operator (operator principal))
  (map-get? operators { operator: operator })
)

(define-read-only (get-current-transport (waste-id uint))
  (map-get? waste-transport { waste-id: waste-id })
)

(define-read-only (get-waste-facility (waste-id uint))
  (map-get? waste-facility { waste-id: waste-id })
)

(define-read-only (get-waste-id-nonce)
  (ok (var-get waste-id-nonce))
)

(define-read-only (get-facility-id-nonce)
  (ok (var-get facility-id-nonce))
)

(define-read-only (get-transport-id-nonce)
  (ok (var-get transport-id-nonce))
)

(define-read-only (get-operator-count)
  (ok (var-get operator-count))
)

;; Private functions

(define-private (is-valid-waste-type (waste-type uint))
  (and (>= waste-type type-general) (<= waste-type type-organic))
)

(define-private (is-valid-status (status uint))
  (and (>= status status-generated) (<= status status-disposed))
)

;; Public functions

;; Register an operator (collector, transporter, facility operator, or regulator)
(define-public (register-operator (role uint))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? operators { operator: caller })) err-already-exists)
    (asserts! (and (>= role role-collector) (<= role role-regulator)) err-unauthorized)
    (map-set operators
      { operator: caller }
      {
        role: role,
        certified: true,
        registered-at: stacks-block-height,
        total-operations: u0,
        active: true
      }
    )
    (var-set operator-count (+ (var-get operator-count) u1))
    (ok true)
  )
)

;; Update operator status
(define-public (update-operator-status (operator principal) (active bool))
  (let
    (
      (operator-data (unwrap! (map-get? operators { operator: operator }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set operators
      { operator: operator }
      (merge operator-data { active: active })
    )
    (ok true)
  )
)

;; Register a waste processing facility
(define-public (register-facility 
  (facility-name (string-ascii 100))
  (facility-type (string-ascii 50))
  (location (string-ascii 100))
  (capacity uint)
)
  (let
    (
      (facility-id (+ (var-get facility-id-nonce) u1))
      (operator-data (unwrap! (map-get? operators { operator: tx-sender }) err-operator-not-registered))
    )
    (asserts! (is-eq (get role operator-data) role-facility-operator) err-unauthorized)
    (asserts! (get active operator-data) err-unauthorized)
    (map-set facilities
      { facility-id: facility-id }
      {
        operator: tx-sender,
        facility-name: facility-name,
        facility-type: facility-type,
        location: location,
        capacity: capacity,
        current-load: u0,
        certified: true,
        registered-at: stacks-block-height
      }
    )
    (var-set facility-id-nonce facility-id)
    (ok facility-id)
  )
)

;; Create a new waste record
(define-public (create-waste-record
  (waste-type uint)
  (quantity uint)
  (hazard-level uint)
  (source-location (string-ascii 100))
  (description (string-ascii 200))
)
  (let
    (
      (waste-id (+ (var-get waste-id-nonce) u1))
    )
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (is-valid-waste-type waste-type) err-invalid-waste-type)
    (map-set waste-records
      { waste-id: waste-id }
      {
        generator: tx-sender,
        waste-type: waste-type,
        quantity: quantity,
        hazard-level: hazard-level,
        source-location: source-location,
        status: status-generated,
        created-at: stacks-block-height,
        updated-at: stacks-block-height,
        description: description
      }
    )
    (var-set waste-id-nonce waste-id)
    (ok waste-id)
  )
)

;; Record waste collection
(define-public (record-collection
  (waste-id uint)
  (collection-location (string-ascii 100))
  (vehicle-id (string-ascii 50))
)
  (let
    (
      (waste-data (unwrap! (map-get? waste-records { waste-id: waste-id }) err-not-found))
      (operator-data (unwrap! (map-get? operators { operator: tx-sender }) err-operator-not-registered))
    )
    (asserts! (is-eq (get role operator-data) role-collector) err-unauthorized)
    (asserts! (get active operator-data) err-unauthorized)
    (asserts! (is-eq (get status waste-data) status-generated) err-invalid-status)
    (map-set collection-events
      { waste-id: waste-id }
      {
        collector: tx-sender,
        collected-at: stacks-block-height,
        collection-location: collection-location,
        vehicle-id: vehicle-id,
        verified: true
      }
    )
    (map-set waste-records
      { waste-id: waste-id }
      (merge waste-data { status: status-collected, updated-at: stacks-block-height })
    )
    (map-set operators
      { operator: tx-sender }
      (merge operator-data { total-operations: (+ (get total-operations operator-data) u1) })
    )
    (ok true)
  )
)

;; Start waste transport
(define-public (start-transport
  (waste-id uint)
  (vehicle-id (string-ascii 50))
  (origin (string-ascii 100))
  (destination (string-ascii 100))
  (distance-km uint)
)
  (let
    (
      (waste-data (unwrap! (map-get? waste-records { waste-id: waste-id }) err-not-found))
      (operator-data (unwrap! (map-get? operators { operator: tx-sender }) err-operator-not-registered))
      (transport-id (+ (var-get transport-id-nonce) u1))
    )
    (asserts! (is-eq (get role operator-data) role-transporter) err-unauthorized)
    (asserts! (get active operator-data) err-unauthorized)
    (asserts! (is-eq (get status waste-data) status-collected) err-invalid-status)
    (map-set transport-records
      { transport-id: transport-id }
      {
        waste-id: waste-id,
        transporter: tx-sender,
        vehicle-id: vehicle-id,
        origin: origin,
        destination: destination,
        started-at: stacks-block-height,
        completed-at: u0,
        distance-km: distance-km,
        verified: false
      }
    )
    (map-set waste-transport
      { waste-id: waste-id }
      { transport-id: transport-id }
    )
    (map-set waste-records
      { waste-id: waste-id }
      (merge waste-data { status: status-in-transit, updated-at: stacks-block-height })
    )
    (var-set transport-id-nonce transport-id)
    (map-set operators
      { operator: tx-sender }
      (merge operator-data { total-operations: (+ (get total-operations operator-data) u1) })
    )
    (ok transport-id)
  )
)

;; Complete waste transport
(define-public (complete-transport (waste-id uint))
  (let
    (
      (waste-data (unwrap! (map-get? waste-records { waste-id: waste-id }) err-not-found))
      (transport-mapping (unwrap! (map-get? waste-transport { waste-id: waste-id }) err-not-found))
      (transport-data (unwrap! (map-get? transport-records { transport-id: (get transport-id transport-mapping) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get transporter transport-data)) err-unauthorized)
    (asserts! (is-eq (get status waste-data) status-in-transit) err-invalid-status)
    (map-set transport-records
      { transport-id: (get transport-id transport-mapping) }
      (merge transport-data { completed-at: stacks-block-height, verified: true })
    )
    (map-set waste-records
      { waste-id: waste-id }
      (merge waste-data { status: status-at-facility, updated-at: stacks-block-height })
    )
    (ok true)
  )
)

;; Record waste arrival at facility
(define-public (record-facility-arrival (waste-id uint) (facility-id uint))
  (let
    (
      (waste-data (unwrap! (map-get? waste-records { waste-id: waste-id }) err-not-found))
      (facility-data (unwrap! (map-get? facilities { facility-id: facility-id }) err-facility-not-registered))
      (operator-data (unwrap! (map-get? operators { operator: tx-sender }) err-operator-not-registered))
    )
    (asserts! (is-eq tx-sender (get operator facility-data)) err-unauthorized)
    (asserts! (is-eq (get role operator-data) role-facility-operator) err-unauthorized)
    (asserts! (get active operator-data) err-unauthorized)
    (asserts! (is-eq (get status waste-data) status-at-facility) err-invalid-status)
    (map-set waste-facility
      { waste-id: waste-id }
      { facility-id: facility-id }
    )
    (map-set processing-records
      { waste-id: waste-id, facility-id: facility-id }
      {
        arrived-at: stacks-block-height,
        processed-at: u0,
        process-type: "pending",
        final-quantity: u0,
        verified: false
      }
    )
    (map-set facilities
      { facility-id: facility-id }
      (merge facility-data { current-load: (+ (get current-load facility-data) (get quantity waste-data)) })
    )
    (ok true)
  )
)

;; Record waste processing
(define-public (record-processing
  (waste-id uint)
  (facility-id uint)
  (process-type (string-ascii 50))
  (final-quantity uint)
)
  (let
    (
      (waste-data (unwrap! (map-get? waste-records { waste-id: waste-id }) err-not-found))
      (facility-data (unwrap! (map-get? facilities { facility-id: facility-id }) err-facility-not-registered))
      (processing-data (unwrap! (map-get? processing-records { waste-id: waste-id, facility-id: facility-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get operator facility-data)) err-unauthorized)
    (asserts! (is-eq (get status waste-data) status-at-facility) err-invalid-status)
    (map-set processing-records
      { waste-id: waste-id, facility-id: facility-id }
      (merge processing-data {
        processed-at: stacks-block-height,
        process-type: process-type,
        final-quantity: final-quantity,
        verified: true
      })
    )
    (map-set waste-records
      { waste-id: waste-id }
      (merge waste-data { status: status-processed, updated-at: stacks-block-height })
    )
    (ok true)
  )
)

;; Record final disposal
(define-public (record-disposal (waste-id uint) (facility-id uint))
  (let
    (
      (waste-data (unwrap! (map-get? waste-records { waste-id: waste-id }) err-not-found))
      (facility-data (unwrap! (map-get? facilities { facility-id: facility-id }) err-facility-not-registered))
      (processing-data (unwrap! (map-get? processing-records { waste-id: waste-id, facility-id: facility-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get operator facility-data)) err-unauthorized)
    (asserts! (is-eq (get status waste-data) status-processed) err-invalid-status)
    (asserts! (get verified processing-data) err-unauthorized)
    (map-set waste-records
      { waste-id: waste-id }
      (merge waste-data { status: status-disposed, updated-at: stacks-block-height })
    )
    (map-set facilities
      { facility-id: facility-id }
      (merge facility-data { current-load: (- (get current-load facility-data) (get quantity waste-data)) })
    )
    (ok true)
  )
)

;; Update facility capacity
(define-public (update-facility-capacity (facility-id uint) (new-capacity uint))
  (let
    (
      (facility-data (unwrap! (map-get? facilities { facility-id: facility-id }) err-facility-not-registered))
    )
    (asserts! (is-eq tx-sender (get operator facility-data)) err-unauthorized)
    (map-set facilities
      { facility-id: facility-id }
      (merge facility-data { capacity: new-capacity })
    )
    (ok true)
  )
)

;; title: waste-logistics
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

