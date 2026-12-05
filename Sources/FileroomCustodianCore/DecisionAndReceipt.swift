// SPDX-License-Identifier: MIT
// Copyright (c) 2026 James Au

import Foundation

public enum ProposalDecisionAction: String, Codable, Hashable, Sendable {
    case approveSelected
    case editSelection
    case keepAll
    case dismiss
    case snooze
    case undo
}

public enum CompanionExecutionMode: String, Codable, Hashable, Sendable {
    case guide
    case doIt
    case auto
}

/// User decision bound to a proposal revision and SHA-256 approval hash.
public struct ProposalDecision: Codable, Hashable, Sendable {
    public var proposalID: String
    public var proposalRevision: Int
    public var approvalHash: String
    public var selectedStepIDs: [String]
    public var chosenKeeperPath: String?
    public var action: ProposalDecisionAction
    public var mode: CompanionExecutionMode
    public var decidedAt: Date

    public init(
        proposalID: String,
        proposalRevision: Int,
        approvalHash: String,
        selectedStepIDs: [String],
        chosenKeeperPath: String? = nil,
        action: ProposalDecisionAction,
        mode: CompanionExecutionMode = .doIt,
        decidedAt: Date = Date()
    ) {
        self.proposalID = proposalID
        self.proposalRevision = proposalRevision
        self.approvalHash = approvalHash
        self.selectedStepIDs = selectedStepIDs
        self.chosenKeeperPath = chosenKeeperPath
        self.action = action
        self.mode = mode
        self.decidedAt = decidedAt
    }
}

public enum StepOutcomeStatus: String, Codable, Hashable, Sendable {
    case completed, skipped, blocked, stale, failed, uncertain, restored, undoBlocked
}

public enum BatchOverallStatus: String, Codable, Hashable, Sendable {
    case completed, partiallyCompleted, blocked, stale, needsReview, restored, partiallyRestored, undoBlocked
}

/// Per-effect authoritative receipt bound to idempotency key and owning executor.
public struct StepOutcomeReceipt: Codable, Hashable, Sendable, Identifiable {
    public var id: String { idempotencyKey }
    public var stepID: String
    public var idempotencyKey: String
    public var owner: CustodianOwner
    public var kind: ProposalStepKind
    public var sourcePath: String
    public var destinationPath: String?
    public var status: StepOutcomeStatus
    public var logicalBytes: Int64
    public var trashedBytes: Int64
    public var archivedBytes: Int64
    public var recoverable: Bool
    public var recoveryNote: String
    public var reason: String?

    public init(
        stepID: String,
        idempotencyKey: String,
        owner: CustodianOwner,
        kind: ProposalStepKind,
        sourcePath: String,
        destinationPath: String? = nil,
        status: StepOutcomeStatus,
        logicalBytes: Int64,
        trashedBytes: Int64 = 0,
        archivedBytes: Int64 = 0,
        recoverable: Bool,
        recoveryNote: String,
        reason: String? = nil
    ) {
        self.stepID = stepID
        self.idempotencyKey = idempotencyKey
        self.owner = owner
        self.kind = kind
        self.sourcePath = sourcePath
        self.destinationPath = destinationPath
        self.status = status
        self.logicalBytes = logicalBytes
        self.trashedBytes = trashedBytes
        self.archivedBytes = archivedBytes
        self.recoverable = recoverable
        self.recoveryNote = recoveryNote
        self.reason = reason
    }
}

/// Consolidated batch receipt shared across Storage History, Suggestions, and Companion.
public struct BatchExecutionReceipt: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var proposalID: String
    public var proposalRevision: Int
    public var approvalHash: String
    public var primaryOwner: CustodianOwner
    public var startedAt: Date
    public var finishedAt: Date
    public var stepReceipts: [StepOutcomeReceipt]
    public var accounting: PhysicalPoolAccounting
    public var overallStatus: BatchOverallStatus

    public init(
        id: String,
        proposalID: String,
        proposalRevision: Int,
        approvalHash: String,
        primaryOwner: CustodianOwner,
        startedAt: Date,
        finishedAt: Date,
        stepReceipts: [StepOutcomeReceipt],
        accounting: PhysicalPoolAccounting,
        overallStatus: BatchOverallStatus
    ) {
        self.id = id
        self.proposalID = proposalID
        self.proposalRevision = proposalRevision
        self.approvalHash = approvalHash
        self.primaryOwner = primaryOwner
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.stepReceipts = stepReceipts
        self.accounting = accounting
        self.overallStatus = overallStatus
    }
}

/// F05-compatible habit/skill definition derived from Rules or a verified Custodian receipt (FR12, EX11).
/// Saving or sharing a definition never carries host grants, personal paths, or active schedules.
public struct CustodianHabitDefinition: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var version: Int
    public var title: String
    public var summary: String
    public var matchNameContains: String?
    public var matchExtension: String?
    public var matchKind: String?
    public var proposedActionKind: ProposalStepKind
    public var destinationRelativeTemplate: String?
    public var scopeIDs: [String]
    public var hostID: String?
    public var scheduleEnabled: Bool
    public var scheduleWindow: String?
    public var allowedEffects: Set<CustodianOperation>
    public var rehearsalMatchCount: Int?

    public init(
        id: String = UUID().uuidString,
        version: Int = 1,
        title: String,
        summary: String,
        matchNameContains: String? = nil,
        matchExtension: String? = nil,
        matchKind: String? = nil,
        proposedActionKind: ProposalStepKind,
        destinationRelativeTemplate: String? = nil,
        scopeIDs: [String] = [],
        hostID: String? = nil,
        scheduleEnabled: Bool = false,
        scheduleWindow: String? = nil,
        allowedEffects: Set<CustodianOperation> = [.observe, .virtualOrganize],
        rehearsalMatchCount: Int? = nil
    ) {
        self.id = id
        self.version = version
        self.title = title
        self.summary = summary
        self.matchNameContains = matchNameContains
        self.matchExtension = matchExtension
        self.matchKind = matchKind
        self.proposedActionKind = proposedActionKind
        self.destinationRelativeTemplate = destinationRelativeTemplate
        self.scopeIDs = scopeIDs
        self.hostID = hostID
        self.scheduleEnabled = scheduleEnabled
        self.scheduleWindow = scheduleWindow
        self.allowedEffects = allowedEffects
        self.rehearsalMatchCount = rehearsalMatchCount
    }

    /// Returns a grant-free, schedule-disabled definition safe for export/remixing (FR12, EX11).
    public func sanitizedForSharing() -> CustodianHabitDefinition {
        var copy = self
        copy.scopeIDs = []
        copy.hostID = nil
        copy.scheduleEnabled = false
        copy.scheduleWindow = nil
        copy.allowedEffects = [.observe]
        return copy
    }
}

/// Shadow comparison between an incumbent read-only daily report and native Custodian digest over identical scopes/windows (EX17).
public struct ShadowComparisonReport: Codable, Hashable, Sendable {
    public var window: LocalDayWindow
    public var incumbentCandidateKeys: Set<String>
    public var nativeCandidateKeys: Set<String>
    public var matchedKeys: Set<String>
    public var incumbentOnlyKeys: Set<String>
    public var nativeOnlyKeys: Set<String>
    public var gapReasons: [String]

    public init(window: LocalDayWindow, incumbentCandidateKeys: Set<String>, nativeCandidateKeys: Set<String>, gapReasons: [String] = []) {
        self.window = window
        self.incumbentCandidateKeys = incumbentCandidateKeys
        self.nativeCandidateKeys = nativeCandidateKeys
        self.matchedKeys = incumbentCandidateKeys.intersection(nativeCandidateKeys)
        self.incumbentOnlyKeys = incumbentCandidateKeys.subtracting(nativeCandidateKeys)
        self.nativeOnlyKeys = nativeCandidateKeys.subtracting(incumbentCandidateKeys)
        self.gapReasons = gapReasons
    }
}
