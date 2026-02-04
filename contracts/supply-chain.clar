;; Medical Supply Chain Tracking Smart Contract
;; Manages hospital inventory, expiration dates, and supply movement verification

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-supply-not-found (err u102))
(define-constant err-insufficient-quantity (err u103))
(define-constant err-invalid-quantity (err u104))
(define-constant err-expired (err u105))
(define-constant err-invalid-date (err u106))
(define-constant err-department-not-found (err u107))
(define-constant err-already-exists (err u108))
(define-constant err-invalid-role (err u109))
(define-constant err-supply-expired (err u110))
(define-constant err-below-reorder (err u111))
(define-constant err-invalid-movement (err u112))

;; Role constants
(define-constant role-admin u1)
(define-constant role-manager u2)
(define-constant role-staff u3)

;; Movement type constants
(define-constant movement-receipt u1)
(define-constant movement-transfer u2)
(define-constant movement-dispensing u3)
(define-constant movement-disposal u4)

;; Supply category constants
(define-constant category-medication u1)
(define-constant category-equipment u2)
(define-constant category-consumable u3)
(define-constant category-diagnostic u4)

;; Data Variables
(define-data-var supply-id-nonce uint u0)
(define-data-var movement-id-nonce uint u0)
(define-data-var department-id-nonce uint u0)
(define-data-var alert-threshold-days uint u30)

;; Data Maps

;; User roles and permissions
(define-map user-roles
  principal
  {
    role: uint,
    department-id: uint,
    active: bool,
    assigned-at: uint
  }
)

;; Department registry
(define-map departments
  uint
  {
    name: (string-ascii 50),
    location: (string-ascii 100),
    manager: principal,
    active: bool,
    created-at: uint
  }
)

;; Main supply catalog
(define-map supplies
  uint
  {
    name: (string-ascii 100),
    description: (string-ascii 200),
    category: uint,
    manufacturer: (string-ascii 100),
    supplier: (string-ascii 100),
    batch-number: (string-ascii 50),
    manufacturing-date: uint,
    expiration-date: uint,
    storage-requirements: (string-ascii 100),
    reorder-level: uint,
    unit-price: uint,
    registered-by: principal,
    registered-at: uint,
    active: bool
  }
)

;; Inventory tracking per department
(define-map inventory
  { supply-id: uint, department-id: uint }
  {
    quantity: uint,
    reserved-quantity: uint,
    last-updated: uint,
    last-updated-by: principal,
    location-details: (string-ascii 100)
  }
)

;; Movement history
(define-map movements
  uint
  {
    supply-id: uint,
    from-department: uint,
    to-department: uint,
    quantity: uint,
    movement-type: uint,
    authorized-by: principal,
    timestamp: uint,
    notes: (string-ascii 200),
    verified: bool
  }
)

;; Expiry alerts
(define-map expiry-alerts
  { supply-id: uint, department-id: uint }
  {
    alert-date: uint,
    days-until-expiry: uint,
    acknowledged: bool,
    acknowledged-by: (optional principal),
    acknowledged-at: (optional uint)
  }
)

;; Supply verification records
(define-map verification-records
  { supply-id: uint, batch-number: (string-ascii 50) }
  {
    verified: bool,
    verification-date: uint,
    verified-by: principal,
    authenticity-confirmed: bool,
    quality-check-passed: bool,
    notes: (string-ascii 200)
  }
)

;; Read-only functions

(define-read-only (get-supply (supply-id uint))
  (map-get? supplies supply-id)
)

(define-read-only (get-inventory (supply-id uint) (department-id uint))
  (map-get? inventory { supply-id: supply-id, department-id: department-id })
)

(define-read-only (get-department (department-id uint))
  (map-get? departments department-id)
)

(define-read-only (get-user-role (user principal))
  (map-get? user-roles user)
)

(define-read-only (get-movement (movement-id uint))
  (map-get? movements movement-id)
)

(define-read-only (get-expiry-alert (supply-id uint) (department-id uint))
  (map-get? expiry-alerts { supply-id: supply-id, department-id: department-id })
)

(define-read-only (get-verification-record (supply-id uint) (batch-number (string-ascii 50)))
  (map-get? verification-records { supply-id: supply-id, batch-number: batch-number })
)

(define-read-only (is-supply-expired (supply-id uint) (current-block uint))
  (match (map-get? supplies supply-id)
    supply (ok (>= current-block (get expiration-date supply)))
    (err err-supply-not-found)
  )
)

(define-read-only (check-reorder-needed (supply-id uint) (department-id uint))
  (match (map-get? supplies supply-id)
    supply
      (match (map-get? inventory { supply-id: supply-id, department-id: department-id })
        inv (ok (<= (get quantity inv) (get reorder-level supply)))
        (ok false)
      )
    (err err-supply-not-found)
  )
)

(define-read-only (get-available-quantity (supply-id uint) (department-id uint))
  (match (map-get? inventory { supply-id: supply-id, department-id: department-id })
    inv (ok (- (get quantity inv) (get reserved-quantity inv)))
    (ok u0)
  )
)

(define-read-only (has-role (user principal) (required-role uint))
  (match (map-get? user-roles user)
    role-data
      (and 
        (get active role-data)
        (<= required-role (get role role-data))
      )
    false
  )
)

(define-read-only (get-supply-count)
  (ok (var-get supply-id-nonce))
)

(define-read-only (get-movement-count)
  (ok (var-get movement-id-nonce))
)

(define-read-only (get-department-count)
  (ok (var-get department-id-nonce))
)

;; Authorization helpers

(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-admin-or-owner)
  (or (is-owner) (has-role tx-sender role-admin))
)

(define-private (is-manager-or-above)
  (or (is-admin-or-owner) (has-role tx-sender role-manager))
)

;; Public functions

;; Initialize contract owner as admin
(define-public (initialize)
  (begin
    (asserts! (is-owner) err-owner-only)
    (ok (map-set user-roles contract-owner {
      role: role-admin,
      department-id: u0,
      active: true,
      assigned-at: stacks-block-height
    }))
  )
)

;; Department management

(define-public (register-department (name (string-ascii 50)) (location (string-ascii 100)) (manager principal))
  (let
    (
      (department-id (+ (var-get department-id-nonce) u1))
    )
    (asserts! (is-admin-or-owner) err-not-authorized)
    (map-set departments department-id {
      name: name,
      location: location,
      manager: manager,
      active: true,
      created-at: stacks-block-height
    })
    (var-set department-id-nonce department-id)
    (ok department-id)
  )
)

(define-public (update-department-manager (department-id uint) (new-manager principal))
  (let
    (
      (department (unwrap! (map-get? departments department-id) err-department-not-found))
    )
    (asserts! (is-admin-or-owner) err-not-authorized)
    (ok (map-set departments department-id (merge department { manager: new-manager })))
  )
)

(define-public (deactivate-department (department-id uint))
  (let
    (
      (department (unwrap! (map-get? departments department-id) err-department-not-found))
    )
    (asserts! (is-admin-or-owner) err-not-authorized)
    (ok (map-set departments department-id (merge department { active: false })))
  )
)

;; User role management

(define-public (assign-role (user principal) (role uint) (department-id uint))
  (begin
    (asserts! (is-admin-or-owner) err-not-authorized)
    (asserts! (<= role role-admin) err-invalid-role)
    (ok (map-set user-roles user {
      role: role,
      department-id: department-id,
      active: true,
      assigned-at: stacks-block-height
    }))
  )
)

(define-public (revoke-role (user principal))
  (let
    (
      (role-data (unwrap! (map-get? user-roles user) err-not-authorized))
    )
    (asserts! (is-admin-or-owner) err-not-authorized)
    (ok (map-set user-roles user (merge role-data { active: false })))
  )
)

;; Supply registration

(define-public (register-supply
  (name (string-ascii 100))
  (description (string-ascii 200))
  (category uint)
  (manufacturer (string-ascii 100))
  (supplier (string-ascii 100))
  (batch-number (string-ascii 50))
  (manufacturing-date uint)
  (expiration-date uint)
  (storage-requirements (string-ascii 100))
  (reorder-level uint)
  (unit-price uint)
)
  (let
    (
      (supply-id (+ (var-get supply-id-nonce) u1))
    )
    (asserts! (is-manager-or-above) err-not-authorized)
    (asserts! (< manufacturing-date expiration-date) err-invalid-date)
    (asserts! (<= category category-diagnostic) err-invalid-role)
    (map-set supplies supply-id {
      name: name,
      description: description,
      category: category,
      manufacturer: manufacturer,
      supplier: supplier,
      batch-number: batch-number,
      manufacturing-date: manufacturing-date,
      expiration-date: expiration-date,
      storage-requirements: storage-requirements,
      reorder-level: reorder-level,
      unit-price: unit-price,
      registered-by: tx-sender,
      registered-at: stacks-block-height,
      active: true
    })
    (var-set supply-id-nonce supply-id)
    (ok supply-id)
  )
)

(define-public (update-supply-status (supply-id uint) (active bool))
  (let
    (
      (supply (unwrap! (map-get? supplies supply-id) err-supply-not-found))
    )
    (asserts! (is-manager-or-above) err-not-authorized)
    (ok (map-set supplies supply-id (merge supply { active: active })))
  )
)

(define-public (update-reorder-level (supply-id uint) (new-reorder-level uint))
  (let
    (
      (supply (unwrap! (map-get? supplies supply-id) err-supply-not-found))
    )
    (asserts! (is-manager-or-above) err-not-authorized)
    (ok (map-set supplies supply-id (merge supply { reorder-level: new-reorder-level })))
  )
)

;; Inventory management

(define-public (add-inventory (supply-id uint) (department-id uint) (quantity uint) (location-details (string-ascii 100)))
  (let
    (
      (supply (unwrap! (map-get? supplies supply-id) err-supply-not-found))
      (department (unwrap! (map-get? departments department-id) err-department-not-found))
      (current-inv (default-to 
        { quantity: u0, reserved-quantity: u0, last-updated: u0, last-updated-by: tx-sender, location-details: "" }
        (map-get? inventory { supply-id: supply-id, department-id: department-id })
      ))
    )
    (asserts! (is-manager-or-above) err-not-authorized)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (get active supply) err-supply-not-found)
    (asserts! (get active department) err-department-not-found)
    (map-set inventory { supply-id: supply-id, department-id: department-id } {
      quantity: (+ (get quantity current-inv) quantity),
      reserved-quantity: (get reserved-quantity current-inv),
      last-updated: stacks-block-height,
      last-updated-by: tx-sender,
      location-details: location-details
    })
    (unwrap! (record-movement supply-id u0 department-id quantity movement-receipt "Initial stock receipt") err-invalid-movement)
    (ok true)
  )
)

(define-public (reduce-inventory (supply-id uint) (department-id uint) (quantity uint))
  (let
    (
      (supply (unwrap! (map-get? supplies supply-id) err-supply-not-found))
      (current-inv (unwrap! (map-get? inventory { supply-id: supply-id, department-id: department-id }) err-supply-not-found))
    )
    (asserts! (is-manager-or-above) err-not-authorized)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (>= (get quantity current-inv) quantity) err-insufficient-quantity)
    (map-set inventory { supply-id: supply-id, department-id: department-id } {
      quantity: (- (get quantity current-inv) quantity),
      reserved-quantity: (get reserved-quantity current-inv),
      last-updated: stacks-block-height,
      last-updated-by: tx-sender,
      location-details: (get location-details current-inv)
    })
    (unwrap! (record-movement supply-id department-id u0 quantity movement-dispensing "Stock dispensed") err-invalid-movement)
    (ok true)
  )
)

(define-public (reserve-quantity (supply-id uint) (department-id uint) (quantity uint))
  (let
    (
      (current-inv (unwrap! (map-get? inventory { supply-id: supply-id, department-id: department-id }) err-supply-not-found))
      (available (- (get quantity current-inv) (get reserved-quantity current-inv)))
    )
    (asserts! (>= available quantity) err-insufficient-quantity)
    (ok (map-set inventory { supply-id: supply-id, department-id: department-id } 
      (merge current-inv { 
        reserved-quantity: (+ (get reserved-quantity current-inv) quantity),
        last-updated: stacks-block-height,
        last-updated-by: tx-sender
      })
    ))
  )
)

(define-public (release-reservation (supply-id uint) (department-id uint) (quantity uint))
  (let
    (
      (current-inv (unwrap! (map-get? inventory { supply-id: supply-id, department-id: department-id }) err-supply-not-found))
    )
    (asserts! (>= (get reserved-quantity current-inv) quantity) err-invalid-quantity)
    (ok (map-set inventory { supply-id: supply-id, department-id: department-id } 
      (merge current-inv { 
        reserved-quantity: (- (get reserved-quantity current-inv) quantity),
        last-updated: stacks-block-height,
        last-updated-by: tx-sender
      })
    ))
  )
)

;; Transfer supplies between departments

(define-public (transfer-supply (supply-id uint) (from-department uint) (to-department uint) (quantity uint) (notes (string-ascii 200)))
  (let
    (
      (supply (unwrap! (map-get? supplies supply-id) err-supply-not-found))
      (from-dept (unwrap! (map-get? departments from-department) err-department-not-found))
      (to-dept (unwrap! (map-get? departments to-department) err-department-not-found))
      (from-inv (unwrap! (map-get? inventory { supply-id: supply-id, department-id: from-department }) err-supply-not-found))
      (to-inv (default-to 
        { quantity: u0, reserved-quantity: u0, last-updated: u0, last-updated-by: tx-sender, location-details: "" }
        (map-get? inventory { supply-id: supply-id, department-id: to-department })
      ))
    )
    (asserts! (is-manager-or-above) err-not-authorized)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (get active supply) err-supply-not-found)
    (asserts! (get active from-dept) err-department-not-found)
    (asserts! (get active to-dept) err-department-not-found)
    (asserts! (>= (get quantity from-inv) quantity) err-insufficient-quantity)
    
    ;; Reduce from source
    (map-set inventory { supply-id: supply-id, department-id: from-department } {
      quantity: (- (get quantity from-inv) quantity),
      reserved-quantity: (get reserved-quantity from-inv),
      last-updated: stacks-block-height,
      last-updated-by: tx-sender,
      location-details: (get location-details from-inv)
    })
    
    ;; Add to destination
    (map-set inventory { supply-id: supply-id, department-id: to-department } {
      quantity: (+ (get quantity to-inv) quantity),
      reserved-quantity: (get reserved-quantity to-inv),
      last-updated: stacks-block-height,
      last-updated-by: tx-sender,
      location-details: (get location-details to-inv)
    })
    
    (unwrap! (record-movement supply-id from-department to-department quantity movement-transfer notes) err-invalid-movement)
    (ok true)
  )
)

;; Movement tracking

(define-public (record-movement 
  (supply-id uint) 
  (from-department uint) 
  (to-department uint) 
  (quantity uint) 
  (movement-type uint) 
  (notes (string-ascii 200))
)
  (let
    (
      (movement-id (+ (var-get movement-id-nonce) u1))
    )
    (map-set movements movement-id {
      supply-id: supply-id,
      from-department: from-department,
      to-department: to-department,
      quantity: quantity,
      movement-type: movement-type,
      authorized-by: tx-sender,
      timestamp: stacks-block-height,
      notes: notes,
      verified: false
    })
    (var-set movement-id-nonce movement-id)
    (ok movement-id)
  )
)

(define-public (verify-movement (movement-id uint))
  (let
    (
      (movement (unwrap! (map-get? movements movement-id) err-invalid-movement))
    )
    (asserts! (is-manager-or-above) err-not-authorized)
    (ok (map-set movements movement-id (merge movement { verified: true })))
  )
)

;; Supply verification

(define-public (verify-supply 
  (supply-id uint) 
  (batch-number (string-ascii 50))
  (authenticity-confirmed bool)
  (quality-check-passed bool)
  (notes (string-ascii 200))
)
  (let
    (
      (supply (unwrap! (map-get? supplies supply-id) err-supply-not-found))
    )
    (asserts! (is-manager-or-above) err-not-authorized)
    (asserts! (is-eq (get batch-number supply) batch-number) err-supply-not-found)
    (ok (map-set verification-records { supply-id: supply-id, batch-number: batch-number } {
      verified: true,
      verification-date: stacks-block-height,
      verified-by: tx-sender,
      authenticity-confirmed: authenticity-confirmed,
      quality-check-passed: quality-check-passed,
      notes: notes
    }))
  )
)

;; Expiry alert management

(define-public (create-expiry-alert (supply-id uint) (department-id uint) (days-until-expiry uint))
  (let
    (
      (supply (unwrap! (map-get? supplies supply-id) err-supply-not-found))
    )
    (asserts! (is-manager-or-above) err-not-authorized)
    (ok (map-set expiry-alerts { supply-id: supply-id, department-id: department-id } {
      alert-date: stacks-block-height,
      days-until-expiry: days-until-expiry,
      acknowledged: false,
      acknowledged-by: none,
      acknowledged-at: none
    }))
  )
)

(define-public (acknowledge-expiry-alert (supply-id uint) (department-id uint))
  (let
    (
      (alert (unwrap! (map-get? expiry-alerts { supply-id: supply-id, department-id: department-id }) err-supply-not-found))
    )
    (ok (map-set expiry-alerts { supply-id: supply-id, department-id: department-id } (merge alert {
      acknowledged: true,
      acknowledged-by: (some tx-sender),
      acknowledged-at: (some stacks-block-height)
    })))
  )
)

;; Dispose expired supplies

(define-public (dispose-expired-supply (supply-id uint) (department-id uint) (quantity uint) (notes (string-ascii 200)))
  (let
    (
      (supply (unwrap! (map-get? supplies supply-id) err-supply-not-found))
      (current-inv (unwrap! (map-get? inventory { supply-id: supply-id, department-id: department-id }) err-supply-not-found))
    )
    (asserts! (is-manager-or-above) err-not-authorized)
    (asserts! (>= stacks-block-height (get expiration-date supply)) err-invalid-date)
    (asserts! (>= (get quantity current-inv) quantity) err-insufficient-quantity)
    
    (map-set inventory { supply-id: supply-id, department-id: department-id } {
      quantity: (- (get quantity current-inv) quantity),
      reserved-quantity: (get reserved-quantity current-inv),
      last-updated: stacks-block-height,
      last-updated-by: tx-sender,
      location-details: (get location-details current-inv)
    })
    
    (unwrap! (record-movement supply-id department-id u0 quantity movement-disposal notes) err-invalid-movement)
    (ok true)
  )
)

;; Update alert threshold

(define-public (set-alert-threshold (days uint))
  (begin
    (asserts! (is-admin-or-owner) err-not-authorized)
    (ok (var-set alert-threshold-days days))
  )
)

(define-read-only (get-alert-threshold)
  (ok (var-get alert-threshold-days))
)

;; title: supply-chain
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

