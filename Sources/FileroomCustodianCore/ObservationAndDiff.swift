// SPDX-License-Identifier: MIT
// Copyright (c) 2026 James Au

import Foundation

/// Honest coverage state for a granted scope (FR05, EX01, EX02).
public enum CustodianCoverageState: String, Codable, Hashable, Sendable, CaseIterable {
    case current
    case catchingUp
    case waitingForDisk
    case paused
    case grantRequired
    case resourceDeferred
    case notScanned
    case partial

    public var isAllClearEligible: Bool {
        self == .current
    }
}

/// Persisted interval describing whether observation was continuous or interrupted by quit, sleep, gap, or disconnect.
public struct CoverageInterval: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var scopeID: String
    public var volumeID: String
    public var grantRevision: Int
    public var startedAt: Date
    public var endedAt: Date?
    public var state: CustodianCoverageState
    public var isGap: Bool
    public var witnessedEventCount: Int
    public var reconciledDiffCount: Int
    public var cursorStart: UInt64?
    public var cursorEnd: UInt64?
    public var note: String?

    public init(
        id: String = UUID().uuidString,
        scopeID: String,
        volumeID: String,
        grantRevision: Int,
        startedAt: Date,
        endedAt: Date? = nil,
        state: CustodianCoverageState,
        isGap: Bool,
        witnessedEventCount: Int = 0,
        reconciledDiffCount: Int = 0,
        cursorStart: UInt64? = nil,
        cursorEnd: UInt64? = nil,
        note: String? = nil
    ) {
        self.id = id
        self.scopeID = scopeID
        self.volumeID = volumeID
        self.grantRevision = grantRevision
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.state = state
        self.isGap = isGap
        self.witnessedEventCount = witnessedEventCount
        self.reconciledDiffCount = reconciledDiffCount
        self.cursorStart = cursorStart
        self.cursorEnd = cursorEnd
        self.note = note
    }
}

/// Kind of filesystem entry observed within a scope.
public enum ObservedItemKind: String, Codable, Hashable, Sendable {
    case file, directory, symlink, package, other
}

/// Snapshot of one observed item keyed by stable `(volumeID, inode)` when available.
public struct ObservedFileSnapshot: Codable, Hashable, Sendable {
    public var itemID: String
    public var scopeID: String
    public var volumeID: String
    public var inode: UInt64
    public var relativePath: String
    public var sizeBytes: Int64
    public var modifiedNanos: Int64
    public var kind: ObservedItemKind
    public var projectTag: String?
    public var isPlaceholder: Bool
    public var isStable: Bool
    public var observedAt: Date

    public init(
        itemID: String,
        scopeID: String,
        volumeID: String,
        inode: UInt64,
        relativePath: String,
        sizeBytes: Int64,
        modifiedNanos: Int64,
        kind: ObservedItemKind = .file,
        projectTag: String? = nil,
        isPlaceholder: Bool = false,
        isStable: Bool = true,
        observedAt: Date
    ) {
        self.itemID = itemID
        self.scopeID = scopeID
        self.volumeID = volumeID
        self.inode = inode
        self.relativePath = relativePath
        self.sizeBytes = sizeBytes
        self.modifiedNanos = modifiedNanos
        self.kind = kind
        self.projectTag = projectTag
        self.isPlaceholder = isPlaceholder
        self.isStable = isStable
        self.observedAt = observedAt
    }

    public var identityKey: String { "\(volumeID):\(inode)" }
}

/// Net identity-level change record inside a reporting window.
public enum FileDeltaKind: String, Codable, Hashable, Sendable {
    case added
    case modified
    case moved
    case removed
    case uncertain
    case discoveredAfterGap
}

/// Coalesced file delta entry.
public struct FileDeltaRecord: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var scopeID: String
    public var volumeID: String
    public var identityKey: String
    public var kind: FileDeltaKind
    public var previousPath: String?
    public var currentPath: String?
    public var sizeBytes: Int64
    public var projectIDs: [String]
    public var observedAt: Date
    public var discoveredAt: Date
    public var isGapDiscovery: Bool
    public var note: String?

    public init(
        id: String = UUID().uuidString,
        scopeID: String,
        volumeID: String,
        identityKey: String,
        kind: FileDeltaKind,
        previousPath: String?,
        currentPath: String?,
        sizeBytes: Int64,
        projectIDs: [String] = [],
        observedAt: Date,
        discoveredAt: Date? = nil,
        isGapDiscovery: Bool = false,
        note: String? = nil
    ) {
        self.id = id
        self.scopeID = scopeID
        self.volumeID = volumeID
        self.identityKey = identityKey
        self.kind = kind
        self.previousPath = previousPath
        self.currentPath = currentPath
        self.sizeBytes = sizeBytes
        self.projectIDs = projectIDs
        self.observedAt = observedAt
        self.discoveredAt = discoveredAt ?? observedAt
        self.isGapDiscovery = isGapDiscovery
        self.note = note
    }
}

/// Distinguishes historical user reports, illustrative demo previews, real measured telemetry, and native test fixtures (EX17).
public enum ProvenanceClassification: String, Codable, Hashable, Sendable {
    case historicalSnapshot
    case illustrativePreview
    case currentMeasured
    case nativeFixtureTest
}

/// Configured local-day reporting window using explicit timezone & DST-safe boundaries (EX02).
public struct LocalDayWindow: Codable, Hashable, Sendable {
    public var profileID: String
    public var localDateString: String
    public var timeZoneID: String
    public var startUTC: Date
    public var endUTC: Date

    public init(profileID: String, date: Date, timeZone: TimeZone = .current) {
        self.profileID = profileID
        self.timeZoneID = timeZone.identifier
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let start = cal.startOfDay(for: date)
        let nextDay = cal.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        self.startUTC = start
        self.endUTC = nextDay
        let comps = cal.dateComponents([.year, .month, .day], from: start)
        self.localDateString = String(format: "%04d-%02d-%02d", comps.year ?? 1970, comps.month ?? 1, comps.day ?? 1)
    }
}

/// Quiet-day delivery preference.
public enum QuietDayBehavior: String, Codable, Hashable, Sendable {
    case silent
    case briefAllClearStatus
}

/// Consolidated daily digest keyed uniquely by `(profileID, localDateString, ownerID)`.
public struct DailyDigestSummary: Codable, Hashable, Sendable, Identifiable {
    public var id: String { deliveryID }
    public var deliveryID: String
    public var ownerID: String
    public var window: LocalDayWindow
    public var provenance: ProvenanceClassification
    public var scopeStates: [String: CustodianCoverageState]
    public var gaps: [CoverageInterval]
    public var totalUniqueChangedFiles: Int
    public var countsByKind: [FileDeltaKind: Int]
    public var projectBreakdown: [String: Int]
    public var unassignedCount: Int
    public var pendingProposalIDs: [String]
    public var isQuietDay: Bool
    public var shouldNotify: Bool
    public var generatedAt: Date

    public init(
        deliveryID: String,
        ownerID: String,
        window: LocalDayWindow,
        provenance: ProvenanceClassification,
        scopeStates: [String: CustodianCoverageState],
        gaps: [CoverageInterval],
        totalUniqueChangedFiles: Int,
        countsByKind: [FileDeltaKind: Int],
        projectBreakdown: [String: Int],
        unassignedCount: Int,
        pendingProposalIDs: [String],
        isQuietDay: Bool,
        shouldNotify: Bool,
        generatedAt: Date
    ) {
        self.deliveryID = deliveryID
        self.ownerID = ownerID
        self.window = window
        self.provenance = provenance
        self.scopeStates = scopeStates
        self.gaps = gaps
        self.totalUniqueChangedFiles = totalUniqueChangedFiles
        self.countsByKind = countsByKind
        self.projectBreakdown = projectBreakdown
        self.unassignedCount = unassignedCount
        self.pendingProposalIDs = pendingProposalIDs
        self.isQuietDay = isQuietDay
        self.shouldNotify = shouldNotify
        self.generatedAt = generatedAt
    }
}

/// Reconciles endpoint inventory snapshots to identity-keyed net deltas without inventing missing gap history (EX01, EX02).
public enum DeltaReconciler {
    public static func reconcile(
        previous: [ObservedFileSnapshot],
        current: [ObservedFileSnapshot],
        isGapRecovery: Bool,
        discoveredAt: Date = Date()
    ) -> [FileDeltaRecord] {
        let prevByID = Dictionary(previous.map { ($0.identityKey, $0) }, uniquingKeysWith: { a, _ in a })
        let currByID = Dictionary(current.map { ($0.identityKey, $0) }, uniquingKeysWith: { a, _ in a })
        var deltas: [FileDeltaRecord] = []

        for (idKey, curr) in currByID {
            let projects = curr.projectTag.map { [$0] } ?? []
            if let prev = prevByID[idKey] {
                if prev.scopeID == curr.scopeID && prev.relativePath != curr.relativePath {
                    deltas.append(FileDeltaRecord(
                        scopeID: curr.scopeID,
                        volumeID: curr.volumeID,
                        identityKey: idKey,
                        kind: isGapRecovery ? .discoveredAfterGap : .moved,
                        previousPath: prev.relativePath,
                        currentPath: curr.relativePath,
                        sizeBytes: curr.sizeBytes,
                        projectIDs: projects,
                        observedAt: curr.observedAt,
                        discoveredAt: discoveredAt,
                        isGapDiscovery: isGapRecovery,
                        note: isGapRecovery ? "Reconciled path change after observation gap." : nil
                    ))
                } else if prev.sizeBytes != curr.sizeBytes || prev.modifiedNanos != curr.modifiedNanos {
                    deltas.append(FileDeltaRecord(
                        scopeID: curr.scopeID,
                        volumeID: curr.volumeID,
                        identityKey: idKey,
                        kind: isGapRecovery ? .discoveredAfterGap : .modified,
                        previousPath: prev.relativePath,
                        currentPath: curr.relativePath,
                        sizeBytes: curr.sizeBytes,
                        projectIDs: projects,
                        observedAt: curr.observedAt,
                        discoveredAt: discoveredAt,
                        isGapDiscovery: isGapRecovery,
                        note: isGapRecovery ? "Modified state discovered during catch-up." : nil
                    ))
                }
            } else {
                deltas.append(FileDeltaRecord(
                    scopeID: curr.scopeID,
                    volumeID: curr.volumeID,
                    identityKey: idKey,
                    kind: isGapRecovery ? .discoveredAfterGap : .added,
                    previousPath: nil,
                    currentPath: curr.relativePath,
                    sizeBytes: curr.sizeBytes,
                    projectIDs: projects,
                    observedAt: curr.observedAt,
                    discoveredAt: discoveredAt,
                    isGapDiscovery: isGapRecovery,
                    note: isGapRecovery ? "Present after gap; intermediate event history was not observed." : nil
                ))
            }
        }

        for (idKey, prev) in prevByID where currByID[idKey] == nil {
            deltas.append(FileDeltaRecord(
                scopeID: prev.scopeID,
                volumeID: prev.volumeID,
                identityKey: idKey,
                kind: isGapRecovery ? .uncertain : .removed,
                previousPath: prev.relativePath,
                currentPath: nil,
                sizeBytes: prev.sizeBytes,
                projectIDs: prev.projectTag.map { [$0] } ?? [],
                observedAt: discoveredAt,
                discoveredAt: discoveredAt,
                isGapDiscovery: isGapRecovery,
                note: isGapRecovery ? "No longer present after gap (removed or moved outside scope)." : "Left approved scope."
            ))
        }

        return deltas.sorted { ($0.currentPath ?? $0.previousPath ?? "") < ($1.currentPath ?? $1.previousPath ?? "") }
    }
}

/// Builds deterministic idempotent daily digests.
public enum DailyDigestBuilder {
    public static func deliveryID(profileID: String, localDateString: String, ownerID: String) -> String {
        "\(profileID)|\(localDateString)|\(ownerID)"
    }

    public static func build(
        window: LocalDayWindow,
        ownerID: String = "fileroom.custodian",
        provenance: ProvenanceClassification,
        scopeStates: [String: CustodianCoverageState],
        intervals: [CoverageInterval],
        deltas: [FileDeltaRecord],
        pendingProposalIDs: [String],
        quietBehavior: QuietDayBehavior = .silent,
        notificationsEnabled: Bool = true,
        alreadyDeliveredIDs: Set<String> = [],
        generatedAt: Date = Date()
    ) -> DailyDigestSummary {
        let id = deliveryID(profileID: window.profileID, localDateString: window.localDateString, ownerID: ownerID)
        var uniqueByIdentity: [String: FileDeltaRecord] = [:]
        for d in deltas where d.discoveredAt >= window.startUTC && d.discoveredAt < window.endUTC {
            uniqueByIdentity[d.identityKey] = d
        }
        var byKind: [FileDeltaKind: Int] = [:]
        var byProject: [String: Int] = [:]
        var unassigned = 0
        for d in uniqueByIdentity.values {
            byKind[d.kind, default: 0] += 1
            if d.projectIDs.isEmpty {
                unassigned += 1
            } else {
                for p in Set(d.projectIDs) {
                    byProject[p, default: 0] += 1
                }
            }
        }
        let gaps = intervals.filter { $0.isGap }
        let total = uniqueByIdentity.count
        let isQuiet = total == 0 && pendingProposalIDs.isEmpty
        let canNotify = notificationsEnabled && !alreadyDeliveredIDs.contains(id) && (!isQuiet || quietBehavior == .briefAllClearStatus)
        return DailyDigestSummary(
            deliveryID: id,
            ownerID: ownerID,
            window: window,
            provenance: provenance,
            scopeStates: scopeStates,
            gaps: gaps,
            totalUniqueChangedFiles: total,
            countsByKind: byKind,
            projectBreakdown: byProject,
            unassignedCount: unassigned,
            pendingProposalIDs: pendingProposalIDs,
            isQuietDay: isQuiet,
            shouldNotify: canNotify,
            generatedAt: generatedAt
        )
    }
}
