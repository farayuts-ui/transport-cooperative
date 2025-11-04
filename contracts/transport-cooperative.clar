;; Transport Cooperative System
;; A blockchain platform for driver-owned transport fleets with profit sharing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-member (err u102))
(define-constant err-insufficient-shares (err u103))
(define-constant err-vehicle-not-found (err u104))
(define-constant err-vehicle-unavailable (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-no-earnings (err u107))
(define-constant err-transfer-failed (err u108))
(define-constant err-invalid-vehicle (err u109))
(define-constant err-ride-not-found (err u110))
(define-constant err-unauthorized (err u111))

;; Data Variables
(define-data-var share-price uint u1000000) ;; Price per share in microSTX
(define-data-var total-revenue uint u0)
(define-data-var total-shares uint u0)
(define-data-var revenue-pool uint u0)
(define-data-var next-vehicle-id uint u1)
(define-data-var next-ride-id uint u1)
(define-data-var distribution-percentage uint u80) ;; 80% to drivers, 20% reserve
(define-data-var minimum-shares uint u1)
(define-data-var cooperative-active bool true)

;; Data Maps
(define-map drivers
  principal
  {
    shares: uint,
    total-rides: uint,
    total-earnings: uint,
    pending-earnings: uint,
    joined-at: uint,
    active: bool
  }
)

(define-map vehicles
  uint
  {
    vehicle-type: (string-ascii 50),
    capacity: uint,
    license-plate: (string-ascii 20),
    assigned-driver: (optional principal),
    available: bool,
    total-rides: uint,
    registration-block: uint
  }
)

(define-map rides
  uint
  {
    driver: principal,
    vehicle-id: uint,
    fare-amount: uint,
    distance: uint,
    completed-at: uint,
    distributed: bool
  }
)

(define-map driver-vehicles
  { driver: principal, vehicle-id: uint }
  { assigned: bool }
)

;; Read-only functions
(define-read-only (get-driver-info (driver principal))
  (map-get? drivers driver)
)

(define-read-only (get-vehicle-info (vehicle-id uint))
  (map-get? vehicles vehicle-id)
)

(define-read-only (get-ride-info (ride-id uint))
  (map-get? rides ride-id)
)

(define-read-only (get-share-price)
  (var-get share-price)
)

(define-read-only (get-total-revenue)
  (var-get total-revenue)
)

(define-read-only (get-revenue-pool)
  (var-get revenue-pool)
)

(define-read-only (get-total-shares)
  (var-get total-shares)
)

(define-read-only (is-member (driver principal))
  (match (map-get? drivers driver)
    member (get active member)
    false
  )
)

(define-read-only (get-driver-share-percentage (driver principal))
  (let
    (
      (total (var-get total-shares))
      (driver-data (map-get? drivers driver))
    )
    (match driver-data
      member
        (if (> total u0)
          (/ (* (get shares member) u10000) total)
          u0
        )
      u0
    )
  )
)

(define-read-only (calculate-earnings (driver principal))
  (let
    (
      (driver-data (unwrap! (map-get? drivers driver) u0))
      (share-pct (get-driver-share-percentage driver))
      (pool (var-get revenue-pool))
    )
    (/ (* pool share-pct) u10000)
  )
)

(define-read-only (is-vehicle-available (vehicle-id uint))
  (match (map-get? vehicles vehicle-id)
    vehicle (get available vehicle)
    false
  )
)

(define-read-only (get-cooperative-status)
  {
    active: (var-get cooperative-active),
    total-shares: (var-get total-shares),
    share-price: (var-get share-price),
    revenue-pool: (var-get revenue-pool),
    total-revenue: (var-get total-revenue),
    distribution-rate: (var-get distribution-percentage)
  }
)

;; Public functions
(define-public (register-driver (initial-shares uint))
  (let
    (
      (caller tx-sender)
      (cost (* initial-shares (var-get share-price)))
    )
    (asserts! (var-get cooperative-active) err-unauthorized)
    (asserts! (is-none (map-get? drivers caller)) err-already-member)
    (asserts! (>= initial-shares (var-get minimum-shares)) err-insufficient-shares)
    (asserts! (> cost u0) err-invalid-amount)
    
    (try! (stx-transfer? cost caller (as-contract tx-sender)))
    
    (map-set drivers caller {
      shares: initial-shares,
      total-rides: u0,
      total-earnings: u0,
      pending-earnings: u0,
      joined-at: stacks-block-height,
      active: true
    })
    
    (var-set total-shares (+ (var-get total-shares) initial-shares))
    (var-set revenue-pool (+ (var-get revenue-pool) cost))
    
    (ok true)
  )
)

(define-public (purchase-shares (share-count uint))
  (let
    (
      (caller tx-sender)
      (cost (* share-count (var-get share-price)))
      (driver-data (unwrap! (map-get? drivers caller) err-not-member))
    )
    (asserts! (var-get cooperative-active) err-unauthorized)
    (asserts! (> share-count u0) err-invalid-amount)
    (asserts! (get active driver-data) err-unauthorized)
    
    (try! (stx-transfer? cost caller (as-contract tx-sender)))
    
    (map-set drivers caller
      (merge driver-data {
        shares: (+ (get shares driver-data) share-count)
      })
    )
    
    (var-set total-shares (+ (var-get total-shares) share-count))
    (var-set revenue-pool (+ (var-get revenue-pool) cost))
    
    (ok true)
  )
)

(define-public (register-vehicle (vehicle-type (string-ascii 50)) (capacity uint) (license-plate (string-ascii 20)))
  (let
    (
      (vehicle-id (var-get next-vehicle-id))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> capacity u0) err-invalid-amount)
    
    (map-set vehicles vehicle-id {
      vehicle-type: vehicle-type,
      capacity: capacity,
      license-plate: license-plate,
      assigned-driver: none,
      available: true,
      total-rides: u0,
      registration-block: stacks-block-height
    })
    
    (var-set next-vehicle-id (+ vehicle-id u1))
    (ok vehicle-id)
  )
)

(define-public (assign-vehicle (vehicle-id uint) (driver principal))
  (let
    (
      (vehicle-data (unwrap! (map-get? vehicles vehicle-id) err-vehicle-not-found))
      (driver-data (unwrap! (map-get? drivers driver) err-not-member))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get available vehicle-data) err-vehicle-unavailable)
    (asserts! (get active driver-data) err-unauthorized)
    
    (map-set vehicles vehicle-id
      (merge vehicle-data {
        assigned-driver: (some driver),
        available: false
      })
    )
    
    (map-set driver-vehicles { driver: driver, vehicle-id: vehicle-id }
      { assigned: true }
    )
    
    (ok true)
  )
)

(define-public (unassign-vehicle (vehicle-id uint))
  (let
    (
      (vehicle-data (unwrap! (map-get? vehicles vehicle-id) err-vehicle-not-found))
      (assigned-driver (unwrap! (get assigned-driver vehicle-data) err-invalid-vehicle))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set vehicles vehicle-id
      (merge vehicle-data {
        assigned-driver: none,
        available: true
      })
    )
    
    (map-set driver-vehicles { driver: assigned-driver, vehicle-id: vehicle-id }
      { assigned: false }
    )
    
    (ok true)
  )
)

(define-public (record-ride (vehicle-id uint) (fare-amount uint) (distance uint))
  (let
    (
      (caller tx-sender)
      (ride-id (var-get next-ride-id))
      (vehicle-data (unwrap! (map-get? vehicles vehicle-id) err-vehicle-not-found))
      (driver-data (unwrap! (map-get? drivers caller) err-not-member))
    )
    (asserts! (var-get cooperative-active) err-unauthorized)
    (asserts! (get active driver-data) err-unauthorized)
    (asserts! (> fare-amount u0) err-invalid-amount)
    (asserts! (is-some (get assigned-driver vehicle-data)) err-vehicle-unavailable)
    
    (map-set rides ride-id {
      driver: caller,
      vehicle-id: vehicle-id,
      fare-amount: fare-amount,
      distance: distance,
      completed-at: stacks-block-height,
      distributed: false
    })
    
    (map-set drivers caller
      (merge driver-data {
        total-rides: (+ (get total-rides driver-data) u1)
      })
    )
    
    (map-set vehicles vehicle-id
      (merge vehicle-data {
        total-rides: (+ (get total-rides vehicle-data) u1)
      })
    )
    
    (var-set next-ride-id (+ ride-id u1))
    (var-set total-revenue (+ (var-get total-revenue) fare-amount))
    
    (ok ride-id)
  )
)

(define-public (deposit-revenue (amount uint))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (is-member caller) err-not-member)
    
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    
    (let
      (
        (distributable (/ (* amount (var-get distribution-percentage)) u100))
      )
      (var-set revenue-pool (+ (var-get revenue-pool) distributable))
      (var-set total-revenue (+ (var-get total-revenue) amount))
    )
    
    (ok true)
  )
)

(define-public (claim-earnings)
  (let
    (
      (caller tx-sender)
      (driver-data (unwrap! (map-get? drivers caller) err-not-member))
      (earnings (calculate-earnings caller))
    )
    (asserts! (get active driver-data) err-unauthorized)
    (asserts! (> earnings u0) err-no-earnings)
    (asserts! (>= (var-get revenue-pool) earnings) err-insufficient-shares)
    
    (match (as-contract (stx-transfer? earnings tx-sender caller))
      success
        (begin
          (map-set drivers caller
            (merge driver-data {
              total-earnings: (+ (get total-earnings driver-data) earnings),
              pending-earnings: u0
            })
          )
          (var-set revenue-pool (- (var-get revenue-pool) earnings))
          (ok earnings)
        )
      error err-transfer-failed
    )
  )
)

;; Administrative functions
(define-public (update-share-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-price u0) err-invalid-amount)
    (var-set share-price new-price)
    (ok true)
  )
)

(define-public (update-distribution-percentage (new-percentage uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-percentage u100) err-invalid-amount)
    (var-set distribution-percentage new-percentage)
    (ok true)
  )
)

(define-public (update-minimum-shares (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-minimum u0) err-invalid-amount)
    (var-set minimum-shares new-minimum)
    (ok true)
  )
)

(define-public (toggle-cooperative-status)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set cooperative-active (not (var-get cooperative-active)))
    (ok (var-get cooperative-active))
  )
)

(define-public (deactivate-driver (driver principal))
  (let
    (
      (driver-data (unwrap! (map-get? drivers driver) err-not-member))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set drivers driver
      (merge driver-data { active: false })
    )
    (ok true)
  )
)

(define-public (reactivate-driver (driver principal))
  (let
    (
      (driver-data (unwrap! (map-get? drivers driver) err-not-member))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set drivers driver
      (merge driver-data { active: true })
    )
    (ok true)
  )
)

;; title: transport-cooperative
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

