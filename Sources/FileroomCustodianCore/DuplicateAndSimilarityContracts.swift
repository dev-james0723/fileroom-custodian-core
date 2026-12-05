// SPDX-License-Identifier: MIT
// Copyright (c) 2026 James Au

import Foundation

/// Read-only duplicate evidence provider identity (K17 / EX14).
public enum DuplicateProviderKind: String, Codable, Hashable, Sendable {
    case nativeK17
    case fclonesCandidate
    case unknown
}

/// Group of duplicate candidates or verified exact matches produced by a K17 provider.
public struct DuplicateCandidateGroup: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var provider: DuplicateProviderKind
    public var memberPaths: [String]
    public var byteSizeEach: Int64
    public var digestSHA256: String?
    public var verifiedFullContent: Bool
    public var isHardLinkGroup: Bool
    public var containsPlaceholder: Bool
    public var unverifiedMembers: [String]
    public var notes: [String]

    public init(
        id: String = UUID().uuidString,
        provider: DuplicateProviderKind,
        memberPaths: [String],
        byteSizeEach: Int64,
        digestSHA256: String? = nil,
        verifiedFullContent: Bool,
        isHardLinkGroup: Bool = false,
        containsPlaceholder: Bool = false,
        unverifiedMembers: [String] = [],
        notes: [String] = []
    ) {
        self.id = id
        self.provider = provider
        self.memberPaths = memberPaths.sorted()
        self.byteSizeEach = byteSizeEach
        self.digestSHA256 = digestSHA256
        self.verifiedFullContent = verifiedFullContent
        self.isHardLinkGroup = isHardLinkGroup
        self.containsPlaceholder = containsPlaceholder
        self.unverifiedMembers = unverifiedMembers.sorted()
        self.notes = notes
    }
}

/// Complete bounded read-only output from a K17 duplicate comparison pass.
public struct DuplicateCandidateBatch: Codable, Hashable, Sendable {
    public var requestID: String
    public var provider: DuplicateProviderKind
    public var groups: [DuplicateCandidateGroup]
    public var examinedBytes: Int64
    public var filesDeferredCount: Int
    public var isPartial: Bool
    public var fallbackUsed: Bool
    public var notes: [String]

    public init(
        requestID: String,
        provider: DuplicateProviderKind,
        groups: [DuplicateCandidateGroup],
        examinedBytes: Int64,
        filesDeferredCount: Int = 0,
        isPartial: Bool = false,
        fallbackUsed: Bool = false,
        notes: [String] = []
    ) {
        self.requestID = requestID
        self.provider = provider
        self.groups = groups
        self.examinedBytes = examinedBytes
        self.filesDeferredCount = filesDeferredCount
        self.isPartial = isPartial
        self.fallbackUsed = fallbackUsed
        self.notes = notes
    }
}

/// Media classification for non-identical similarity clusters (EX04).
public enum SimilarityMediaKind: String, Codable, Hashable, Sendable {
    case document, photo, video, scoreVersion, audioTake
}

public struct SimilarityMember: Codable, Hashable, Sendable {
    public var path: String
    public var identityKey: String
    public var mediaKind: SimilarityMediaKind
    public var isEditedVersion: Bool
    public var score: Double
    public var reason: String
    public var available: Bool

    public init(path: String, identityKey: String, mediaKind: SimilarityMediaKind, isEditedVersion: Bool, score: Double, reason: String, available: Bool = true) {
        self.path = path
        self.identityKey = identityKey
        self.mediaKind = mediaKind
        self.isEditedVersion = isEditedVersion
        self.score = score
        self.reason = reason
        self.available = available
    }
}

/// Virtual grouping proposal from similarity/version signals. Never authorizes disposal.
public struct SimilarityCluster: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var mediaKind: SimilarityMediaKind
    public var title: String
    public var members: [SimilarityMember]
    public var evidenceMethod: String
    public var suggestedCollectionName: String
    public var authorizesDisposal: Bool { false }

    public init(id: String = UUID().uuidString, mediaKind: SimilarityMediaKind, title: String, members: [SimilarityMember], evidenceMethod: String, suggestedCollectionName: String) {
        self.id = id
        self.mediaKind = mediaKind
        self.title = title
        self.members = members
        self.evidenceMethod = evidenceMethod
        self.suggestedCollectionName = suggestedCollectionName
    }
}

/// Junk candidate categories with hold/reproducibility evidence (EX07).
public enum JunkCategory: String, Codable, Hashable, Sendable {
    case installer, oldDownload, log, cache, temp, externalSubsystem
}

public struct JunkCandidateAssessment: Codable, Hashable, Sendable, Identifiable {
    public var id: String { path }
    public var path: String
    public var category: JunkCategory
    public var bytes: Int64
    public var lastUsedAt: Date?
    public var installedAppVersion: String?
    public var isHeld: Bool
    public var holdReason: String?
    public var recoverable: Bool
    public var recommendedOwner: CustodianOwner

    public init(path: String, category: JunkCategory, bytes: Int64, lastUsedAt: Date?, installedAppVersion: String?, isHeld: Bool, holdReason: String?, recoverable: Bool, recommendedOwner: CustodianOwner) {
        self.path = path
        self.category = category
        self.bytes = bytes
        self.lastUsedAt = lastUsedAt
        self.installedAppVersion = installedAppVersion
        self.isHeld = isHeld
        self.holdReason = holdReason
        self.recoverable = recoverable
        self.recommendedOwner = recommendedOwner
    }
}

/// 12-point Git worktree eligibility predicate (EX08).
public struct WorktreePredicateInput: Codable, Hashable, Sendable {
    public var path: String
    public var isRegisteredWorktree: Bool
    public var isPrimaryCheckout: Bool
    public var hasDirtyTrackedFiles: Bool
    public var hasStagedChanges: Bool
    public var hasUntrackedFiles: Bool
    public var hasStashes: Bool
    public var hasUnpushedCommits: Bool
    public var isMergedIntoTarget: Bool
    public var hasActiveAgentLease: Bool
    public var hasGitLocks: Bool
    public var hasOpenProcessHandles: Bool
    public var externalOwnerClaim: String?

    public init(
        path: String,
        isRegisteredWorktree: Bool,
        isPrimaryCheckout: Bool,
        hasDirtyTrackedFiles: Bool,
        hasStagedChanges: Bool,
        hasUntrackedFiles: Bool,
        hasStashes: Bool,
        hasUnpushedCommits: Bool,
        isMergedIntoTarget: Bool,
        hasActiveAgentLease: Bool,
        hasGitLocks: Bool,
        hasOpenProcessHandles: Bool,
        externalOwnerClaim: String? = nil
    ) {
        self.path = path
        self.isRegisteredWorktree = isRegisteredWorktree
        self.isPrimaryCheckout = isPrimaryCheckout
        self.hasDirtyTrackedFiles = hasDirtyTrackedFiles
        self.hasStagedChanges = hasStagedChanges
        self.hasUntrackedFiles = hasUntrackedFiles
        self.hasStashes = hasStashes
        self.hasUnpushedCommits = hasUnpushedCommits
        self.isMergedIntoTarget = isMergedIntoTarget
        self.hasActiveAgentLease = hasActiveAgentLease
        self.hasGitLocks = hasGitLocks
        self.hasOpenProcessHandles = hasOpenProcessHandles
        self.externalOwnerClaim = externalOwnerClaim
    }

    public func evaluate() -> WorktreeEligibilityAssessment {
        var reasons: [String] = []
        if !isRegisteredWorktree { reasons.append("Not a registered git worktree") }
        if isPrimaryCheckout { reasons.append("Primary repository checkout is always protected") }
        if hasDirtyTrackedFiles { reasons.append("Uncommitted tracked modifications") }
        if hasStagedChanges { reasons.append("Staged uncommitted changes") }
        if hasUntrackedFiles { reasons.append("Untracked files present") }
        if hasStashes { reasons.append("Git stashes present") }
        if hasUnpushedCommits { reasons.append("Unpushed local commits") }
        if !isMergedIntoTarget { reasons.append("Branch not verified merged into target") }
        if hasActiveAgentLease { reasons.append("Active agent lease held") }
        if hasGitLocks { reasons.append("Git lock file present") }
        if hasOpenProcessHandles { reasons.append("Active process handle / CWD inside worktree") }
        if let ext = externalOwnerClaim, !ext.isEmpty { reasons.append("Claimed by external owner: \(ext)") }
        if reasons.isEmpty {
            return WorktreeEligibilityAssessment(path: path, eligibleForGuardian: true, holdReasons: [])
        }
        return WorktreeEligibilityAssessment(path: path, eligibleForGuardian: false, holdReasons: reasons)
    }
}

public struct WorktreeEligibilityAssessment: Codable, Hashable, Sendable {
    public var path: String
    public var eligibleForGuardian: Bool
    public var holdReasons: [String]
}

/// Physical storage accounting separating logical estimates, Trash/quarantine, archives, and measured container delta (EX09, EX10, FR13).
public struct PhysicalPoolAccounting: Codable, Hashable, Sendable {
    public var volumeID: String
    public var containerID: String?
    public var topologyKnown: Bool
    public var examinedBytes: Int64
    public var logicalCandidateBytes: Int64
    public var reclaimableLowBytes: Int64
    public var reclaimableHighBytes: Int64
    public var trashedBytes: Int64
    public var archivedBytes: Int64
    public var beforeAvailableBytes: Int64?
    public var afterAvailableBytes: Int64?
    public var measuredAt: Date?
    public var concurrentWriterCaveat: String

    public init(
        volumeID: String,
        containerID: String? = nil,
        topologyKnown: Bool = false,
        examinedBytes: Int64 = 0,
        logicalCandidateBytes: Int64 = 0,
        reclaimableLowBytes: Int64 = 0,
        reclaimableHighBytes: Int64 = 0,
        trashedBytes: Int64 = 0,
        archivedBytes: Int64 = 0,
        beforeAvailableBytes: Int64? = nil,
        afterAvailableBytes: Int64? = nil,
        measuredAt: Date? = nil,
        concurrentWriterCaveat: String = "Measured container deltas include concurrent writers; Trash retains blocks until emptied."
    ) {
        self.volumeID = volumeID
        self.containerID = containerID
        self.topologyKnown = topologyKnown
        self.examinedBytes = examinedBytes
        self.logicalCandidateBytes = logicalCandidateBytes
        self.reclaimableLowBytes = reclaimableLowBytes
        self.reclaimableHighBytes = reclaimableHighBytes
        self.trashedBytes = trashedBytes
        self.archivedBytes = archivedBytes
        self.beforeAvailableBytes = beforeAvailableBytes
        self.afterAvailableBytes = afterAvailableBytes
        self.measuredAt = measuredAt
        self.concurrentWriterCaveat = concurrentWriterCaveat
    }

    public var measuredPoolDeltaBytes: Int64? {
        guard topologyKnown, let b = beforeAvailableBytes, let a = afterAvailableBytes else { return nil }
        return a - b
    }
}
