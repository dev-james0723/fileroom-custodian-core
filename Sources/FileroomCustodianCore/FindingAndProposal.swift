// SPDX-License-Identifier: MIT
// Copyright (c) 2026 James Au

import Foundation
import CryptoKit

/// Authoritative executor namespace per physical or virtual operation (FR02, FR08, EX16).
public enum CustodianOwner: Codable, Hashable, Sendable {
    case fileroomStorage
    case smartClean
    case storageGuardian
    case externalBroker(name: String)

    public var identifier: String {
        switch self {
        case .fileroomStorage: return "fileroom.storage"
        case .smartClean: return "fileroom.smartclean"
        case .storageGuardian: return "fileroom.guardian"
        case .externalBroker(let name): return "external.\(name)"
        }
    }
}

/// Category of Custodian finding.
public enum FindingFamily: String, Codable, Hashable, Sendable {
    case exactDuplicate
    case similarityGroup
    case organizeInbox
    case projectFiles
    case junkCandidate
    case agentArtifact
    case storageGrowth
    case coldArchive
}

/// Bound surviving-copy proof required before exact duplicate removal (FR09, EX03, EX18).
public struct KeeperProof: Codable, Hashable, Sendable {
    public var keeperPath: String
    public var keeperScopeID: String
    public var keeperScopeRevision: Int
    public var keeperVolumeID: String
    public var keeperVolumeName: String
    public var keeperInode: UInt64
    public var keeperSizeBytes: Int64
    public var keeperModifiedNanos: Int64
    public var keeperDigestSHA256: String
    public var verifiedAt: Date

    public init(
        keeperPath: String,
        keeperScopeID: String,
        keeperScopeRevision: Int,
        keeperVolumeID: String,
        keeperVolumeName: String,
        keeperInode: UInt64,
        keeperSizeBytes: Int64,
        keeperModifiedNanos: Int64,
        keeperDigestSHA256: String,
        verifiedAt: Date
    ) {
        self.keeperPath = keeperPath
        self.keeperScopeID = keeperScopeID
        self.keeperScopeRevision = keeperScopeRevision
        self.keeperVolumeID = keeperVolumeID
        self.keeperVolumeName = keeperVolumeName
        self.keeperInode = keeperInode
        self.keeperSizeBytes = keeperSizeBytes
        self.keeperModifiedNanos = keeperModifiedNanos
        self.keeperDigestSHA256 = keeperDigestSHA256
        self.verifiedAt = verifiedAt
    }
}

/// Typed evidentiary signal supporting a finding without granting deletion permission.
public struct EvidenceItem: Codable, Hashable, Sendable, Identifiable {
    public enum Kind: String, Codable, Hashable, Sendable {
        case exactContent
        case sampleOnly
        case perceptualImage
        case videoKeyframe
        case textOverlap
        case documentVersion
        case metadataRule
        case worktreePredicate
        case archiveManifest
        case unavailable
    }

    public var id: String
    public var kind: Kind
    public var summary: String
    public var confidence: Double
    public var sourcePath: String?
    public var method: String
    public var observedAt: Date

    public init(
        id: String = UUID().uuidString,
        kind: Kind,
        summary: String,
        confidence: Double,
        sourcePath: String? = nil,
        method: String,
        observedAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.summary = summary
        self.confidence = confidence
        self.sourcePath = sourcePath
        self.method = method
        self.observedAt = observedAt
    }
}

/// Stable durable finding deduplicated across surfaces via `dedupKey`.
public struct CustodianFinding: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var dedupKey: String
    public var owner: CustodianOwner
    public var family: FindingFamily
    public var title: String
    public var scopeIDs: [String]
    public var memberIdentityKeys: [String]
    public var evidence: [EvidenceItem]
    public var keeperProof: KeeperProof?
    public var firstSeen: Date
    public var lastSeen: Date
    public var revision: Int
    public var suppressed: Bool
    public var provenance: ProvenanceClassification

    public init(
        id: String,
        owner: CustodianOwner,
        family: FindingFamily,
        title: String,
        scopeIDs: [String],
        memberIdentityKeys: [String],
        evidence: [EvidenceItem],
        keeperProof: KeeperProof? = nil,
        firstSeen: Date,
        lastSeen: Date,
        revision: Int = 1,
        suppressed: Bool = false,
        provenance: ProvenanceClassification = .currentMeasured
    ) {
        self.id = id
        let canonicalMembers = memberIdentityKeys.sorted().joined(separator: ",")
        self.dedupKey = "\(owner.identifier)|\(family.rawValue)|\(canonicalMembers)"
        self.owner = owner
        self.family = family
        self.title = title
        self.scopeIDs = scopeIDs
        self.memberIdentityKeys = memberIdentityKeys.sorted()
        self.evidence = evidence
        self.keeperProof = keeperProof
        self.firstSeen = firstSeen
        self.lastSeen = lastSeen
        self.revision = revision
        self.suppressed = suppressed
        self.provenance = provenance
    }
}

/// Kind of planned step inside a reviewable Custodian proposal.
public enum ProposalStepKind: String, Codable, Hashable, Sendable {
    case createFolder
    case move
    case rename
    case trash
    case addToCollection
    case archiveCopy
    case guardianCollect
    case hold
}

/// One selectable step within a proposal. Destructive `.trash` steps always default to unselected unless explicitly checked.
public struct ProposalStep: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var kind: ProposalStepKind
    public var owner: CustodianOwner
    public var scopeID: String
    public var scopeRevision: Int
    public var sourcePath: String
    public var sourceIdentityKey: String
    public var sourceSizeBytes: Int64
    public var sourceModifiedNanos: Int64
    public var destinationPath: String?
    public var collectionName: String?
    public var expectedDigestSHA256: String?
    public var keeperProof: KeeperProof?
    public var selectedByDefault: Bool
    public var recoverable: Bool
    public var recoveryDescription: String
    public var reason: String
    public var holdReason: String?

    public init(
        id: String,
        kind: ProposalStepKind,
        owner: CustodianOwner,
        scopeID: String,
        scopeRevision: Int,
        sourcePath: String,
        sourceIdentityKey: String,
        sourceSizeBytes: Int64,
        sourceModifiedNanos: Int64,
        destinationPath: String? = nil,
        collectionName: String? = nil,
        expectedDigestSHA256: String? = nil,
        keeperProof: KeeperProof? = nil,
        selectedByDefault: Bool,
        recoverable: Bool,
        recoveryDescription: String,
        reason: String,
        holdReason: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.owner = owner
        self.scopeID = scopeID
        self.scopeRevision = scopeRevision
        self.sourcePath = sourcePath
        self.sourceIdentityKey = sourceIdentityKey
        self.sourceSizeBytes = sourceSizeBytes
        self.sourceModifiedNanos = sourceModifiedNanos
        self.destinationPath = destinationPath
        self.collectionName = collectionName
        self.expectedDigestSHA256 = expectedDigestSHA256
        self.keeperProof = keeperProof
        // Trash steps never pre-select silently.
        self.selectedByDefault = (kind == .trash) ? false : selectedByDefault
        self.recoverable = recoverable
        self.recoveryDescription = recoveryDescription
        self.reason = reason
        self.holdReason = holdReason
    }
}

/// Immutable revisioned proposal shared by Overview, Suggestions, Notifications, Companion, and History (FR07).
public struct CustodianProposal: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var findingID: String
    public var revision: Int
    public var title: String
    public var hostID: String
    public var hostName: String
    public var roomID: String?
    public var owner: CustodianOwner
    public var steps: [ProposalStep]
    public var createdAt: Date
    public var expiresAt: Date

    public init(
        id: String,
        findingID: String,
        revision: Int,
        title: String,
        hostID: String,
        hostName: String,
        roomID: String? = nil,
        owner: CustodianOwner,
        steps: [ProposalStep],
        createdAt: Date,
        expiresAt: Date
    ) {
        self.id = id
        self.findingID = findingID
        self.revision = revision
        self.title = title
        self.hostID = hostID
        self.hostName = hostName
        self.roomID = roomID
        self.owner = owner
        self.steps = steps
        self.createdAt = createdAt
        self.expiresAt = expiresAt
    }

    /// Deterministic SHA-256 hash binding approval to exact revision, host, steps, destinations, keeper proofs, and scopes.
    public var approvalHash: String {
        struct CanonicalPayload: Encodable {
            var id: String
            var revision: Int
            var hostID: String
            var steps: [ProposalStep]
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        let payload = CanonicalPayload(id: id, revision: revision, hostID: hostID, steps: steps)
        let data = (try? encoder.encode(payload)) ?? Data()
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// Ownership arbitration claim covering a root path and active broker state.
public struct OwnerClaim: Codable, Hashable, Sendable {
    public var owner: CustodianOwner
    public var rootPath: String
    public var isBrokerAvailable: Bool
    public var isActiveJobOrMigration: Bool
    public var claimDescription: String

    public init(owner: CustodianOwner, rootPath: String, isBrokerAvailable: Bool = true, isActiveJobOrMigration: Bool = false, claimDescription: String) {
        self.owner = owner
        self.rootPath = rootPath
        self.isBrokerAvailable = isBrokerAvailable
        self.isActiveJobOrMigration = isActiveJobOrMigration
        self.claimDescription = claimDescription
    }
}

public enum OwnerArbitrationResult: Equatable, Sendable {
    case assigned(owner: CustodianOwner, reason: String)
    case held(owner: CustodianOwner, reason: String)
}

/// Enforces single executor per physical target (including ancestor/descendant overlap) across Storage, Smart Clean, Guardian, and external brokers (FR08, EX08, EX16).
public enum OwnerArbitrator {
    public static func arbitrate(targetPath: String, claims: [OwnerClaim], defaultOwner: CustodianOwner = .fileroomStorage) -> OwnerArbitrationResult {
        let normTarget = normalize(targetPath)
        let matching = claims.filter { overlaps(normTarget, normalize($0.rootPath)) }
        if matching.isEmpty {
            return .assigned(owner: defaultOwner, reason: "No conflicting owner claim; assigned to \(defaultOwner.identifier).")
        }
        // External active migration / external broker always takes precedence or holds.
        if let ext = matching.first(where: {
            if case .externalBroker = $0.owner { return true }
            return $0.isActiveJobOrMigration
        }) {
            return .held(owner: ext.owner, reason: "Held by \(ext.owner.identifier): \(ext.claimDescription).")
        }
        if let guardian = matching.first(where: { $0.owner == .storageGuardian }) {
            if !guardian.isBrokerAvailable {
                return .held(owner: .storageGuardian, reason: "Storage Guardian broker is unavailable; item remains held without fallback cleanup.")
            }
            return .assigned(owner: .storageGuardian, reason: "Managed root routed exclusively to Storage Guardian.")
        }
        let first = matching[0]
        if !first.isBrokerAvailable {
            return .held(owner: first.owner, reason: "Owner \(first.owner.identifier) is unavailable.")
        }
        return .assigned(owner: first.owner, reason: "Assigned exclusively to \(first.owner.identifier).")
    }

    private static func normalize(_ p: String) -> String {
        let parts = p.split(separator: "/", omittingEmptySubsequences: true).filter { $0 != "." }
        return "/" + parts.joined(separator: "/")
    }

    private static func overlaps(_ a: String, _ b: String) -> Bool {
        a == b || a.hasPrefix(b + "/") || b.hasPrefix(a + "/")
    }
}
