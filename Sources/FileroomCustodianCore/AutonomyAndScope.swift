// SPDX-License-Identifier: MIT
// Copyright (c) 2026 James Au

import Foundation

/// Explicit autonomy tiers for File Room AI Custodian (K04).
/// These levels are independently scoped per executing host, volume identity, granted root,
/// allowed operation class, and policy revision — never an automatic escalation ladder.
public enum CustodianAutonomyLevel: Int, Codable, Hashable, Sendable, Comparable, CaseIterable {
    /// On-device metadata, change index, and scoped read-only inspection within explicit grants.
    case l0Observe = 0
    /// Actionable suggestions, explanations, notifications when enabled, daily digest, and previews.
    case l1Propose = 1
    /// Scoped organization: create folder, move, or explicitly permitted rename under explicit preview or recoverable rule.
    case l2Organize = 2
    /// Explicit itemized review & approval for Trash/quarantine cleanup with verified keeper proof.
    case l3Cleanup = 3

    public static func < (lhs: CustodianAutonomyLevel, rhs: CustodianAutonomyLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var label: String {
        switch self {
        case .l0Observe: return "L0 · Observe"
        case .l1Propose: return "L1 · Propose"
        case .l2Organize: return "L2 · Organize"
        case .l3Cleanup: return "L3 · Cleanup"
        }
    }
}

/// Operation classes separated at the grant boundary.
public enum CustodianOperation: String, Codable, Hashable, Sendable, CaseIterable {
    case observe
    case readContent
    case virtualOrganize
    case createFolder
    case move
    case rename
    case trash
    case archiveCopy
    case cloudAnalysis

    public var requiredLevel: CustodianAutonomyLevel {
        switch self {
        case .observe, .readContent: return .l0Observe
        case .virtualOrganize, .createFolder, .move, .rename, .archiveCopy: return .l2Organize
        case .trash: return .l3Cleanup
        case .cloudAnalysis: return .l1Propose
        }
    }

    public var isPhysicalMutation: Bool {
        switch self {
        case .createFolder, .move, .rename, .trash, .archiveCopy: return true
        case .observe, .readContent, .virtualOrganize, .cloudAnalysis: return false
        }
    }
}

/// Explicit trigger provenance for an authorization check.
public enum CustodianAuthorizationTrigger: String, Codable, Hashable, Sendable {
    case userExplicitReview
    case scheduledRule
    case voiceCommand
    case autoMode
    case lowDiskPressure
    case sharedSkillImport
}

/// Reason codes emitted when a request fails closed.
public enum CustodianHoldCode: String, Codable, Hashable, Sendable {
    case scopeInactive
    case scopeRevisionMismatch
    case volumeOffline
    case volumeIdentityMismatch
    case hostOfflineOrMismatch
    case operationNotPermitted
    case contentAnalysisDenied
    case missingJournalledRecoveryPath
    case missingExplicitReview
    case emptySelection
    case approvalHashMismatch
    case missingKeeperProof
    case keeperProofInvalid
    case noEscalationFromVoiceOrPressure
    case sharedSkillHasNoGrant
    case pathOutsideScopeOrExcluded
}

/// Framework-neutral scope grant projection bound to host, volume identity, root path, and revision.
public struct CustodianScopeDescriptor: Codable, Hashable, Sendable, Identifiable {
    public var id: String { scopeID }
    public var scopeID: String
    public var hostID: String
    public var volumeID: String
    public var volumeName: String
    public var rootPath: String
    public var grantRevision: Int
    public var allowedLevels: Set<CustodianAutonomyLevel>
    public var allowedOperations: Set<CustodianOperation>
    public var allowsContentAnalysis: Bool
    public var allowsCloudAnalysis: Bool
    public var isActive: Bool
    public var isOnline: Bool
    public var excludedSubtrees: [String]

    public init(
        scopeID: String,
        hostID: String,
        volumeID: String,
        volumeName: String,
        rootPath: String,
        grantRevision: Int,
        allowedLevels: Set<CustodianAutonomyLevel>,
        allowedOperations: Set<CustodianOperation>,
        allowsContentAnalysis: Bool,
        allowsCloudAnalysis: Bool = false,
        isActive: Bool = true,
        isOnline: Bool = true,
        excludedSubtrees: [String] = []
    ) {
        self.scopeID = scopeID
        self.hostID = hostID
        self.volumeID = volumeID
        self.volumeName = volumeName
        self.rootPath = rootPath
        self.grantRevision = grantRevision
        self.allowedLevels = allowedLevels
        self.allowedOperations = allowedOperations
        self.allowsContentAnalysis = allowsContentAnalysis
        self.allowsCloudAnalysis = allowsCloudAnalysis
        self.isActive = isActive
        self.isOnline = isOnline
        self.excludedSubtrees = excludedSubtrees
    }

    public func containsPath(_ path: String) -> Bool {
        let normPath = Self.normalizePath(path)
        let normRoot = Self.normalizePath(rootPath)
        guard normPath == normRoot || normPath.hasPrefix(normRoot + "/") else { return false }
        for ex in excludedSubtrees {
            let normEx = Self.normalizePath(ex)
            if normPath == normEx || normPath.hasPrefix(normEx + "/") {
                return false
            }
        }
        return true
    }

    private static func normalizePath(_ p: String) -> String {
        let parts = p.split(separator: "/", omittingEmptySubsequences: true).filter { $0 != "." }
        return "/" + parts.joined(separator: "/")
    }
}

/// Request evaluated by `CustodianAuthorizationGate` before observation, organization, or cleanup proceeds.
public struct CustodianAuthorizationRequest: Codable, Hashable, Sendable {
    public var requestedLevel: CustodianAutonomyLevel
    public var operation: CustodianOperation
    public var scope: CustodianScopeDescriptor
    public var executingHostID: String
    public var liveVolumeID: String?
    public var expectedScopeRevision: Int
    public var targetPaths: [String]
    public var proposalID: String?
    public var proposalRevision: Int?
    public var expectedApprovalHash: String?
    public var suppliedApprovalHash: String?
    public var explicitlySelectedItemIDs: [String]
    public var requiresKeeperProof: Bool
    public var keeperProof: KeeperProof?
    public var keeperVolumeOnlineAndVerified: Bool
    public var hasJournalledRecoveryPath: Bool
    public var trigger: CustodianAuthorizationTrigger

    public init(
        requestedLevel: CustodianAutonomyLevel,
        operation: CustodianOperation,
        scope: CustodianScopeDescriptor,
        executingHostID: String,
        liveVolumeID: String?,
        expectedScopeRevision: Int,
        targetPaths: [String],
        proposalID: String? = nil,
        proposalRevision: Int? = nil,
        expectedApprovalHash: String? = nil,
        suppliedApprovalHash: String? = nil,
        explicitlySelectedItemIDs: [String] = [],
        requiresKeeperProof: Bool = false,
        keeperProof: KeeperProof? = nil,
        keeperVolumeOnlineAndVerified: Bool = false,
        hasJournalledRecoveryPath: Bool = false,
        trigger: CustodianAuthorizationTrigger
    ) {
        self.requestedLevel = requestedLevel
        self.operation = operation
        self.scope = scope
        self.executingHostID = executingHostID
        self.liveVolumeID = liveVolumeID
        self.expectedScopeRevision = expectedScopeRevision
        self.targetPaths = targetPaths
        self.proposalID = proposalID
        self.proposalRevision = proposalRevision
        self.expectedApprovalHash = expectedApprovalHash
        self.suppliedApprovalHash = suppliedApprovalHash
        self.explicitlySelectedItemIDs = explicitlySelectedItemIDs
        self.requiresKeeperProof = requiresKeeperProof
        self.keeperProof = keeperProof
        self.keeperVolumeOnlineAndVerified = keeperVolumeOnlineAndVerified
        self.hasJournalledRecoveryPath = hasJournalledRecoveryPath
        self.trigger = trigger
    }
}

/// Fail-closed gate outcome.
public enum CustodianAuthorizationDecision: Codable, Hashable, Sendable {
    case authorized(level: CustodianAutonomyLevel, reason: String)
    case held(code: CustodianHoldCode, reason: String, recoveryNote: String?)

    public var isAuthorized: Bool {
        if case .authorized = self { return true }
        return false
    }
}

/// Deterministic, side-effect-free L0–L3 policy gate enforcing Edition 1.1 contracts (FR03, FR09, FR11–FR13, EX13).
public enum CustodianAuthorizationGate {
    public static func evaluate(_ req: CustodianAuthorizationRequest) -> CustodianAuthorizationDecision {
        if req.trigger == .sharedSkillImport {
            return .held(
                code: .sharedSkillHasNoGrant,
                reason: "Shared or imported workflow definitions carry no host, scope, or execution grant.",
                recoveryNote: "Assign an authorized local host, folder scopes, and explicit approval before previewing or running."
            )
        }
        guard req.scope.isActive else {
            return .held(code: .scopeInactive, reason: "Scope grant '\(req.scope.scopeID)' is revoked or paused.", recoveryNote: "Re-enable or re-grant access in Settings.")
        }
        guard req.scope.hostID == req.executingHostID else {
            return .held(code: .hostOfflineOrMismatch, reason: "Executing host '\(req.executingHostID)' does not match grant host '\(req.scope.hostID)'.", recoveryNote: "Execute only on the paired Mac holding the folder grant.")
        }
        guard req.scope.grantRevision == req.expectedScopeRevision else {
            return .held(code: .scopeRevisionMismatch, reason: "Scope grant revision changed (\(req.scope.grantRevision) vs expected \(req.expectedScopeRevision)).", recoveryNote: "Refresh the preview and obtain current approval.")
        }
        guard req.scope.isOnline, let liveVol = req.liveVolumeID else {
            return .held(code: .volumeOffline, reason: "Volume '\(req.scope.volumeName)' is offline or unmounted.", recoveryNote: "Reconnect the authorized disk to revalidate coverage.")
        }
        guard liveVol == req.scope.volumeID else {
            return .held(code: .volumeIdentityMismatch, reason: "Mounted volume ID '\(liveVol)' does not match granted volume ID '\(req.scope.volumeID)'.", recoveryNote: "Same-name replacement volumes cannot inherit existing grants.")
        }
        for path in req.targetPaths where !req.scope.containsPath(path) {
            return .held(code: .pathOutsideScopeOrExcluded, reason: "Target '\(path)' is outside granted scope or inside an excluded subtree.", recoveryNote: "Choose items inside an authorized non-excluded path.")
        }

        if req.operation == .readContent && !req.scope.allowsContentAnalysis {
            return .held(code: .contentAnalysisDenied, reason: "Content analysis is disabled for '\(req.scope.volumeName)'.", recoveryNote: "Metadata-only reporting remains active; enable local content reads if needed.")
        }
        if req.operation == .cloudAnalysis && !req.scope.allowsCloudAnalysis {
            return .held(code: .contentAnalysisDenied, reason: "Cloud analysis is disabled for this scope.", recoveryNote: "Use deterministic local analysis instead.")
        }
        guard req.scope.allowedLevels.contains(req.requestedLevel),
              req.scope.allowedLevels.contains(req.operation.requiredLevel),
              req.scope.allowedOperations.contains(req.operation) else {
            return .held(code: .operationNotPermitted, reason: "Operation '\(req.operation.rawValue)' at \(req.requestedLevel.label) is not permitted by this grant.", recoveryNote: nil)
        }

        // Voice, Auto, or disk-pressure triggers never bypass explicit approval or promote L2 into L3.
        if req.trigger == .voiceCommand || req.trigger == .autoMode || req.trigger == .lowDiskPressure {
            return .held(
                code: .noEscalationFromVoiceOrPressure,
                reason: "Trigger '\(req.trigger.rawValue)' may preview or request confirmation but cannot self-authorize physical effects.",
                recoveryNote: "Confirm the exact previewed selection explicitly."
            )
        }

        if req.requestedLevel == .l2Organize && req.operation.isPhysicalMutation {
            if req.trigger == .scheduledRule && !req.hasJournalledRecoveryPath {
                return .held(
                    code: .missingJournalledRecoveryPath,
                    reason: "Scheduled L2 organization requires a defined, durably journalled recovery path before mutation.",
                    recoveryNote: "Hold autonomous execution or present a separate one-time manual review disclosing recovery limits."
                )
            }
        }

        if req.requestedLevel == .l3Cleanup || req.operation == .trash {
            guard req.trigger == .userExplicitReview else {
                return .held(
                    code: .missingExplicitReview,
                    reason: "Personal cleanup (L3) requires explicit itemized user review; scheduled rules or hints cannot trigger Trash.",
                    recoveryNote: "Review and explicitly approve selected items."
                )
            }
            guard !req.explicitlySelectedItemIDs.isEmpty else {
                return .held(code: .emptySelection, reason: "No items were explicitly selected for cleanup.", recoveryNote: nil)
            }
            guard let expHash = req.expectedApprovalHash, let supHash = req.suppliedApprovalHash, !expHash.isEmpty, expHash == supHash else {
                return .held(code: .approvalHashMismatch, reason: "Approval hash does not match the current preview revision.", recoveryNote: "Review the refreshed plan before approving.")
            }
            if req.requiresKeeperProof {
                guard let keeper = req.keeperProof else {
                    return .held(code: .missingKeeperProof, reason: "Exact duplicate cleanup requires a bound surviving keeper proof.", recoveryNote: "Designate and verify a surviving copy.")
                }
                guard req.keeperVolumeOnlineAndVerified, !req.targetPaths.contains(keeper.keeperPath) else {
                    return .held(code: .keeperProofInvalid, reason: "Retained keeper '\(keeper.keeperPath)' is offline, modified, or overlaps the removal set.", recoveryNote: "Reconnect and re-verify the retained copy before acting.")
                }
            }
        }

        return .authorized(level: req.requestedLevel, reason: "Authorized at \(req.requestedLevel.label) for '\(req.operation.rawValue)'.")
    }
}
