;; Crystallined Data Orchestrator Protocol
;; Advanced multi-layered information repository with cryptographic access controls
;; Implements hierarchical permission structures for distributed content management

;; Permission Level Constants
(define-constant PERMISSION_LEVEL_VIEWER "read")
(define-constant PERMISSION_LEVEL_EDITOR "write") 
(define-constant PERMISSION_LEVEL_ADMINISTRATOR "admin")

;; Protocol Status Indicators
(define-constant STATUS_ACCESS_FORBIDDEN (err u100))
(define-constant STATUS_STRUCTURE_MALFORMED (err u101))
(define-constant STATUS_REPOSITORY_MISSING (err u102))
(define-constant STATUS_REPOSITORY_EXISTS (err u103))
(define-constant STATUS_METADATA_INVALID (err u104))
(define-constant STATUS_AUTHORITY_INSUFFICIENT (err u105))
(define-constant STATUS_TIMEFRAME_INVALID (err u106))
(define-constant STATUS_PERMISSION_UNDEFINED (err u107))
(define-constant STATUS_CLASSIFICATION_INVALID (err u108))
(define-constant PROTOCOL_ADMINISTRATOR tx-sender)

;; Core State Management
(define-data-var repository-sequence-counter uint u0)

;; Primary Storage Structures
(define-map information-repositories
    { repository-sequence-id: uint }
    {
        data-identifier: (string-ascii 50),
        primary-controller: principal,
        security-hash: (string-ascii 64),
        content-description: (string-ascii 200),
        creation-timestamp: uint,
        modification-timestamp: uint,
        content-classification: (string-ascii 20),
        metadata-tags: (list 5 (string-ascii 30))
    }
)

;; Access Control Matrix
(define-map access-delegation-registry
    { repository-sequence-id: uint, authorized-entity: principal }
    {
        permission-level: (string-ascii 10),
        grant-timestamp: uint,
        expiration-timestamp: uint,
        modification-privileges: bool
    }
)

;; Secondary Repository Matrix for Enhanced Query Performance
(define-map indexed-information-repositories
    { repository-sequence-id: uint }
    {
        data-identifier: (string-ascii 50),
        primary-controller: principal,
        security-hash: (string-ascii 64),
        content-description: (string-ascii 200),
        creation-timestamp: uint,
        modification-timestamp: uint,
        content-classification: (string-ascii 20),
        metadata-tags: (list 5 (string-ascii 30))
    }
)

;; Data Validation Functions
(define-private (is-valid-data-identifier (identifier (string-ascii 50)))
    (and
        (> (len identifier) u0)
        (<= (len identifier) u50)
    )
)

(define-private (is-valid-security-hash (hash-value (string-ascii 64)))
    (and
        (is-eq (len hash-value) u64)
        (> (len hash-value) u0)
    )
)

(define-private (is-valid-content-description (description (string-ascii 200)))
    (and
        (>= (len description) u1)
        (<= (len description) u200)
    )
)

(define-private (is-valid-content-classification (classification (string-ascii 20)))
    (and
        (>= (len classification) u1)
        (<= (len classification) u20)
    )
)

(define-private (is-valid-metadata-tags (tags (list 5 (string-ascii 30))))
    (and
        (>= (len tags) u1)
        (<= (len tags) u5)
        (is-eq (len (filter is-valid-single-tag tags)) (len tags))
    )
)

(define-private (is-valid-single-tag (tag (string-ascii 30)))
    (and
        (> (len tag) u0)
        (<= (len tag) u30)
    )
)

(define-private (is-valid-permission-level (level (string-ascii 10)))
    (or
        (is-eq level PERMISSION_LEVEL_VIEWER)
        (is-eq level PERMISSION_LEVEL_EDITOR)
        (is-eq level PERMISSION_LEVEL_ADMINISTRATOR)
    )
)

(define-private (is-valid-timeframe (duration uint))
    (and
        (> duration u0)
        (<= duration u52560)
    )
)

(define-private (is-valid-authorized-entity (entity principal))
    (not (is-eq entity tx-sender))
)

(define-private (is-valid-modification-flag (can-modify bool))
    (or (is-eq can-modify true) (is-eq can-modify false))
)

;; Authorization Verification Functions
(define-private (verify-primary-controller (repository-id uint) (controller principal))
    (match (map-get? information-repositories { repository-sequence-id: repository-id })
        repo-data (is-eq (get primary-controller repo-data) controller)
        false
    )
)

(define-private (repository-exists (repository-id uint))
    (is-some (map-get? information-repositories { repository-sequence-id: repository-id }))
)

(define-private (verify-security-integrity 
    (repository-id uint) 
    (proposed-hash (string-ascii 64))
)
    (match (map-get? information-repositories { repository-sequence-id: repository-id })
        repo-data (is-eq (get security-hash repo-data) proposed-hash)
        false
    )
)

(define-private (verify-active-access-delegation
    (repository-id uint)
    (entity principal)
)
    (match (map-get? access-delegation-registry { repository-sequence-id: repository-id, authorized-entity: entity })
        delegation-data (< block-height (get expiration-timestamp delegation-data))
        false
    )
)

;; Primary Repository Management Functions
(define-public (initialize-information-repository 
    (data-identifier (string-ascii 50))
    (security-hash (string-ascii 64))
    (content-description (string-ascii 200))
    (content-classification (string-ascii 20))
    (metadata-tags (list 5 (string-ascii 30)))
)
    (let
        (
            (new-repository-id (+ (var-get repository-sequence-counter) u1))
            (current-block-height block-height)
        )
        ;; Validate input parameters
        (asserts! (is-valid-data-identifier data-identifier) STATUS_STRUCTURE_MALFORMED)
        (asserts! (is-valid-security-hash security-hash) STATUS_STRUCTURE_MALFORMED)
        (asserts! (is-valid-content-description content-description) STATUS_METADATA_INVALID)
        (asserts! (is-valid-content-classification content-classification) STATUS_CLASSIFICATION_INVALID)
        (asserts! (is-valid-metadata-tags metadata-tags) STATUS_METADATA_INVALID)

        ;; Create repository entry
        (map-set information-repositories
            { repository-sequence-id: new-repository-id }
            {
                data-identifier: data-identifier,
                primary-controller: tx-sender,
                security-hash: security-hash,
                content-description: content-description,
                creation-timestamp: current-block-height,
                modification-timestamp: current-block-height,
                content-classification: content-classification,
                metadata-tags: metadata-tags
            }
        )

        ;; Update sequence counter
        (var-set repository-sequence-counter new-repository-id)
        (ok new-repository-id)
    )
)

(define-public (modify-repository-content
    (repository-id uint)
    (new-data-identifier (string-ascii 50))
    (new-security-hash (string-ascii 64))
    (new-content-description (string-ascii 200))
    (new-metadata-tags (list 5 (string-ascii 30)))
)
    (let
        (
            (repository-data (unwrap! (map-get? information-repositories { repository-sequence-id: repository-id }) STATUS_REPOSITORY_MISSING))
        )
        ;; Verify authorization
        (asserts! (verify-primary-controller repository-id tx-sender) STATUS_ACCESS_FORBIDDEN)

        ;; Validate new data
        (asserts! (is-valid-data-identifier new-data-identifier) STATUS_STRUCTURE_MALFORMED)
        (asserts! (is-valid-security-hash new-security-hash) STATUS_STRUCTURE_MALFORMED)
        (asserts! (is-valid-content-description new-content-description) STATUS_METADATA_INVALID)
        (asserts! (is-valid-metadata-tags new-metadata-tags) STATUS_METADATA_INVALID)

        ;; Apply modifications
        (map-set information-repositories
            { repository-sequence-id: repository-id }
            (merge repository-data {
                data-identifier: new-data-identifier,
                security-hash: new-security-hash,
                content-description: new-content-description,
                modification-timestamp: block-height,
                metadata-tags: new-metadata-tags
            })
        )
        (ok true)
    )
)

(define-public (establish-access-delegation
    (repository-id uint)
    (authorized-entity principal)
    (permission-level (string-ascii 10))
    (access-duration uint)
    (modification-privileges bool)
)
    (let
        (
            (current-block-height block-height)
            (expiration-block-height (+ current-block-height access-duration))
        )
        ;; Validate parameters and permissions
        (asserts! (repository-exists repository-id) STATUS_REPOSITORY_MISSING)
        (asserts! (verify-primary-controller repository-id tx-sender) STATUS_ACCESS_FORBIDDEN)
        (asserts! (is-valid-authorized-entity authorized-entity) STATUS_STRUCTURE_MALFORMED)
        (asserts! (is-valid-permission-level permission-level) STATUS_PERMISSION_UNDEFINED)
        (asserts! (is-valid-timeframe access-duration) STATUS_TIMEFRAME_INVALID)
        (asserts! (is-valid-modification-flag modification-privileges) STATUS_STRUCTURE_MALFORMED)

        ;; Establish delegation entry
        (map-set access-delegation-registry
            { repository-sequence-id: repository-id, authorized-entity: authorized-entity }
            {
                permission-level: permission-level,
                grant-timestamp: current-block-height,
                expiration-timestamp: expiration-block-height,
                modification-privileges: modification-privileges
            }
        )
        (ok true)
    )
)

;; Advanced Repository Operations
(define-public (optimized-content-modification
    (repository-id uint)
    (new-data-identifier (string-ascii 50))
    (new-security-hash (string-ascii 64))
    (new-content-description (string-ascii 200))
    (new-metadata-tags (list 5 (string-ascii 30)))
)
    (let
        (
            (repository-data (unwrap! (map-get? information-repositories { repository-sequence-id: repository-id }) STATUS_REPOSITORY_MISSING))
        )
        ;; Verify authorization
        (asserts! (verify-primary-controller repository-id tx-sender) STATUS_ACCESS_FORBIDDEN)

        ;; Create modified repository structure
        (let
            (
                (updated-repository (merge repository-data {
                    data-identifier: new-data-identifier,
                    security-hash: new-security-hash,
                    content-description: new-content-description,
                    metadata-tags: new-metadata-tags
                }))
            )
            ;; Apply changes
            (map-set information-repositories { repository-sequence-id: repository-id } updated-repository)
            (ok true)
        )
    )
)

(define-public (secure-repository-reconfiguration
    (repository-id uint)
    (new-data-identifier (string-ascii 50))
    (new-security-hash (string-ascii 64))
    (new-content-description (string-ascii 200))
    (new-metadata-tags (list 5 (string-ascii 30)))
)
    (let
        (
            (repository-data (unwrap! (map-get? information-repositories { repository-sequence-id: repository-id }) STATUS_REPOSITORY_MISSING))
            (current-controller (get primary-controller repository-data))
        )
        ;; Enhanced security validation
        (asserts! (is-eq current-controller tx-sender) STATUS_ACCESS_FORBIDDEN)
        (asserts! (verify-primary-controller repository-id tx-sender) STATUS_ACCESS_FORBIDDEN)

        ;; Comprehensive input validation
        (asserts! (is-valid-data-identifier new-data-identifier) STATUS_STRUCTURE_MALFORMED)
        (asserts! (is-valid-security-hash new-security-hash) STATUS_STRUCTURE_MALFORMED)
        (asserts! (is-valid-content-description new-content-description) STATUS_METADATA_INVALID)
        (asserts! (is-valid-metadata-tags new-metadata-tags) STATUS_METADATA_INVALID)

        ;; Execute secure reconfiguration with timestamp update
        (map-set information-repositories
            { repository-sequence-id: repository-id }
            (merge repository-data {
                data-identifier: new-data-identifier,
                security-hash: new-security-hash,
                content-description: new-content-description,
                modification-timestamp: block-height,
                metadata-tags: new-metadata-tags
            })
        )
        (ok true)
    )
)

(define-public (multi-dimensional-repository-creation
    (data-identifier (string-ascii 50))
    (security-hash (string-ascii 64))
    (content-description (string-ascii 200))
    (content-classification (string-ascii 20))
    (metadata-tags (list 5 (string-ascii 30)))
)
    (let
        (
            (new-repository-id (+ (var-get repository-sequence-counter) u1))
            (current-block-height block-height)
            (repository-controller tx-sender)
        )
        ;; Sequential validation for enhanced clarity
        (asserts! (is-valid-data-identifier data-identifier) STATUS_STRUCTURE_MALFORMED)
        (asserts! (is-valid-security-hash security-hash) STATUS_STRUCTURE_MALFORMED)
        (asserts! (is-valid-content-description content-description) STATUS_METADATA_INVALID)
        (asserts! (is-valid-content-classification content-classification) STATUS_CLASSIFICATION_INVALID)
        (asserts! (is-valid-metadata-tags metadata-tags) STATUS_METADATA_INVALID)

        ;; Create entries in parallel repository systems
        (map-set indexed-information-repositories
            { repository-sequence-id: new-repository-id }
            {
                data-identifier: data-identifier,
                primary-controller: repository-controller,
                security-hash: security-hash,
                content-description: content-description,
                creation-timestamp: current-block-height,
                modification-timestamp: current-block-height,
                content-classification: content-classification,
                metadata-tags: metadata-tags
            }
        )

        ;; Update global sequence and return identifier
        (var-set repository-sequence-counter new-repository-id)
        (ok new-repository-id)
    )
)

(define-public (enhanced-access-bridge-establishment
    (repository-id uint)
    (authorized-entity principal)
    (permission-level (string-ascii 10))
    (access-duration uint)
    (modification-privileges bool)
)
    (let
        (
            (current-block-height block-height)
            (expiration-block-height (+ current-block-height access-duration))
            (repository-status (repository-exists repository-id))
        )
        ;; Comprehensive validation sequence
        (asserts! repository-status STATUS_REPOSITORY_MISSING)
        (asserts! (verify-primary-controller repository-id tx-sender) STATUS_ACCESS_FORBIDDEN)
        (asserts! (is-valid-authorized-entity authorized-entity) STATUS_STRUCTURE_MALFORMED)
        (asserts! (is-valid-permission-level permission-level) STATUS_PERMISSION_UNDEFINED)
        (asserts! (is-valid-timeframe access-duration) STATUS_TIMEFRAME_INVALID)
        (asserts! (is-valid-modification-flag modification-privileges) STATUS_STRUCTURE_MALFORMED)

        ;; Create multi-dimensional access bridge
        (map-set access-delegation-registry
            { repository-sequence-id: repository-id, authorized-entity: authorized-entity }
            {
                permission-level: permission-level,
                grant-timestamp: current-block-height,
                expiration-timestamp: expiration-block-height,
                modification-privileges: modification-privileges
            }
        )
        (ok true)
    )
)

