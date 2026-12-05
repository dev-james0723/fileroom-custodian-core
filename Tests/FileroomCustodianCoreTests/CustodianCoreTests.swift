// SPDX-License-Identifier: MIT
// Copyright (c) 2026 James Au

import Foundation
import Testing
@testable import FileroomCustodianCore

@Suite("FileroomCustodianCore K04 Contracts")
struct CustodianCoreTests {
    func makeScope(
        levels: Set<CustodianAutonomyLevel> = [.l0Observe, .l1Propose, .l2Organize, .l3Cleanup],
        ops: Set<CustodianOperation> = [.observe, .readContent, .virtualOrganize, .createFolder, .move, .rename, .trash],
        allowsContent: Bool = true
    ) -> CustodianScopeDescriptor {
        CustodianScopeDescriptor(
            scopeID: "scope-dl",
            hostID: "host-a",
            volumeID: "vol-internal",
            volumeName: "Macintosh HD",
            rootPath: "/tmp/downloads",
            grantRevision: 1,
            allowedLevels: levels,
            allowedOperations: ops,
            allowsContentAnalysis: allowsContent,
            excludedSubtrees: ["/tmp/downloads/Excluded"]
        )
    }

    @Test("Scheduled L2 requires journalled recovery path; voice/auto/pressure/shared-skill never escalate")
    func testAutonomyBoundariesAndRecoveryGate() {
        let scope = makeScope()
        let scheduledWithoutRecovery = CustodianAuthorizationRequest(
            requestedLevel: .l2Organize,
            operation: .move,
            scope: scope,
            executingHostID: "host-a",
            liveVolumeID: "vol-internal",
            expectedScopeRevision: 1,
            targetPaths: ["/tmp/downloads/a.pdf", "/tmp/downloads/Out/a.pdf"],
            hasJournalledRecoveryPath: false,
            trigger: .scheduledRule
        )
        if case .held(let code, _, _) = CustodianAuthorizationGate.evaluate(scheduledWithoutRecovery) {
            #expect(code == .missingJournalledRecoveryPath)
        } else {
            Issue.record("Scheduled L2 move without recovery path must be held")
        }

        let voiceTrash = CustodianAuthorizationRequest(
            requestedLevel: .l3Cleanup,
            operation: .trash,
            scope: scope,
            executingHostID: "host-a",
            liveVolumeID: "vol-internal",
            expectedScopeRevision: 1,
            targetPaths: ["/tmp/downloads/dup.pdf"],
            explicitlySelectedItemIDs: ["s1"],
            trigger: .voiceCommand
        )
        if case .held(let code, _, _) = CustodianAuthorizationGate.evaluate(voiceTrash) {
            #expect(code == .noEscalationFromVoiceOrPressure)
        } else {
            Issue.record("Voice trigger must never self-authorize Trash")
        }

        let sharedSkill = CustodianAuthorizationRequest(
            requestedLevel: .l2Organize,
            operation: .move,
            scope: scope,
            executingHostID: "host-a",
            liveVolumeID: "vol-internal",
            expectedScopeRevision: 1,
            targetPaths: ["/tmp/downloads/a.pdf"],
            trigger: .sharedSkillImport
        )
        if case .held(let code, _, _) = CustodianAuthorizationGate.evaluate(sharedSkill) {
            #expect(code == .sharedSkillHasNoGrant)
        } else {
            Issue.record("Shared skill import must carry no grant")
        }
    }

    @Test("Volume identity mismatch blocks same-name substitute disk and excluded subtrees")
    func testVolumeIdentityAndExclusions() {
        let scope = makeScope()
        let imposterDisk = CustodianAuthorizationRequest(
            requestedLevel: .l0Observe,
            operation: .observe,
            scope: scope,
            executingHostID: "host-a",
            liveVolumeID: "vol-imposter-uuid",
            expectedScopeRevision: 1,
            targetPaths: ["/tmp/downloads/a.pdf"],
            trigger: .userExplicitReview
        )
        if case .held(let code, _, _) = CustodianAuthorizationGate.evaluate(imposterDisk) {
            #expect(code == .volumeIdentityMismatch)
        } else {
            Issue.record("Same-name different-UUID volume must be blocked")
        }

        let excludedPath = CustodianAuthorizationRequest(
            requestedLevel: .l0Observe,
            operation: .observe,
            scope: scope,
            executingHostID: "host-a",
            liveVolumeID: "vol-internal",
            expectedScopeRevision: 1,
            targetPaths: ["/tmp/downloads/Excluded/secret.pdf"],
            trigger: .userExplicitReview
        )
        if case .held(let code, _, _) = CustodianAuthorizationGate.evaluate(excludedPath) {
            #expect(code == .pathOutsideScopeOrExcluded)
        } else {
            Issue.record("Excluded subtree must be blocked")
        }
    }

    @Test("Delta reconciler preserves gap semantics and deduplicates multi-project totals")
    func testDeltaReconcilerAndDigestIdempotency() {
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        let t1 = t0.addingTimeInterval(1800)
        let prev = [
            ObservedFileSnapshot(itemID: "1", scopeID: "s", volumeID: "v", inode: 10, relativePath: "a.pdf", sizeBytes: 100, modifiedNanos: 1, projectTag: "Rafii", observedAt: t0),
            ObservedFileSnapshot(itemID: "2", scopeID: "s", volumeID: "v", inode: 20, relativePath: "b.pdf", sizeBytes: 200, modifiedNanos: 1, observedAt: t0)
        ]
        let curr = [
            ObservedFileSnapshot(itemID: "1", scopeID: "s", volumeID: "v", inode: 10, relativePath: "Sub/a.pdf", sizeBytes: 100, modifiedNanos: 1, projectTag: "Rafii", observedAt: t1),
            ObservedFileSnapshot(itemID: "3", scopeID: "s", volumeID: "v", inode: 30, relativePath: "c.pdf", sizeBytes: 640_000, modifiedNanos: 2, observedAt: t1)
        ]
        let deltas = DeltaReconciler.reconcile(previous: prev, current: curr, isGapRecovery: true, discoveredAt: t1)
        #expect(deltas.count == 3)
        #expect(deltas.allSatisfy { $0.isGapDiscovery })

        let window = LocalDayWindow(profileID: "p1", date: t1, timeZone: TimeZone(identifier: "Asia/Hong_Kong")!)
        let digest1 = DailyDigestBuilder.build(
            window: window,
            provenance: .nativeFixtureTest,
            scopeStates: ["s": .current],
            intervals: [],
            deltas: deltas,
            pendingProposalIDs: [],
            discoveredAt: t1
        )
        #expect(digest1.shouldNotify == true)

        let digest2 = DailyDigestBuilder.build(
            window: window,
            provenance: .nativeFixtureTest,
            scopeStates: ["s": .current],
            intervals: [],
            deltas: deltas,
            pendingProposalIDs: [],
            alreadyDeliveredIDs: [digest1.deliveryID],
            discoveredAt: t1
        )
        #expect(digest2.deliveryID == digest1.deliveryID)
        #expect(digest2.shouldNotify == false)
    }

    @Test("Owner arbitrator isolates Guardian, external migration, and Storage")
    func testOwnerArbitrationAndWorktree12Point() {
        let claims = [
            OwnerClaim(owner: .storageGuardian, rootPath: "/tmp/AgentScratch", isBrokerAvailable: true, claimDescription: "Managed scratch"),
            OwnerClaim(owner: .externalBroker(name: "MediaOffload"), rootPath: "/tmp/MediaStaging", isBrokerAvailable: true, isActiveJobOrMigration: true, claimDescription: "Active import")
        ]
        #expect(OwnerArbitrator.arbitrate(targetPath: "/tmp/AgentScratch/run1", claims: claims) == .assigned(owner: .storageGuardian, reason: "Managed root routed exclusively to Storage Guardian."))
        if case .held(let owner, _) = OwnerArbitrator.arbitrate(targetPath: "/tmp/MediaStaging/C001.MP4", claims: claims) {
            #expect(owner == .externalBroker(name: "MediaOffload"))
        } else {
            Issue.record("Active migration must hold")
        }

        let dirtyWT = WorktreePredicateInput(
            path: "/tmp/wt-dirty",
            isRegisteredWorktree: true,
            isPrimaryCheckout: false,
            hasDirtyTrackedFiles: true,
            hasStagedChanges: false,
            hasUntrackedFiles: false,
            hasStashes: false,
            hasUnpushedCommits: false,
            isMergedIntoTarget: true,
            hasActiveAgentLease: false,
            hasGitLocks: false,
            hasOpenProcessHandles: false
        ).evaluate()
        #expect(dirtyWT.eligibleForGuardian == false)

        let cleanWT = WorktreePredicateInput(
            path: "/tmp/wt-clean",
            isRegisteredWorktree: true,
            isPrimaryCheckout: false,
            hasDirtyTrackedFiles: false,
            hasStagedChanges: false,
            hasUntrackedFiles: false,
            hasStashes: false,
            hasUnpushedCommits: false,
            isMergedIntoTarget: true,
            hasActiveAgentLease: false,
            hasGitLocks: false,
            hasOpenProcessHandles: false
        ).evaluate()
        #expect(cleanWT.eligibleForGuardian == true)
    }

    @Test("Shared habit definition strips grants and disables schedule; Waldstein synthetic fixture verifies")
    func testHabitSanitizationAndWaldsteinFixture() throws {
        let habit = CustodianHabitDefinition(
            title: "Group annotated scores",
            summary: "Adds references to Waldstein Teaching",
            matchNameContains: "fingering",
            proposedActionKind: .addToCollection,
            scopeIDs: ["scope-dl"],
            hostID: "mac-local",
            scheduleEnabled: true,
            scheduleWindow: "08:00",
            allowedEffects: [.observe, .virtualOrganize, .move]
        )
        let shared = habit.sanitizedForSharing()
        #expect(shared.scopeIDs.isEmpty)
        #expect(shared.hostID == nil)
        #expect(shared.scheduleEnabled == false)
        #expect(shared.allowedEffects == [.observe])

        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("k04-test-\(UUID().uuidString.prefix(8))", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let fx = try SyntheticCustodianFixtures.createWaldsteinFixture(
            downloadsRoot: tmp.appendingPathComponent("Downloads"),
            studioSSDRoot: tmp.appendingPathComponent("StudioSSD")
        )
        let d1 = try Data(contentsOf: fx.keeperSSDFile)
        let d2 = try Data(contentsOf: fx.duplicateDownloadsFile)
        let d3 = try Data(contentsOf: fx.annotatedDownloadsFile)
        #expect(d1.count == 640_000)
        #expect(d1 == d2)
        #expect(d1 != d3)
    }
}

private extension DailyDigestBuilder {
    static func build(
        window: LocalDayWindow,
        provenance: ProvenanceClassification,
        scopeStates: [String: CustodianCoverageState],
        intervals: [CoverageInterval],
        deltas: [FileDeltaRecord],
        pendingProposalIDs: [String],
        alreadyDeliveredIDs: Set<String> = [],
        discoveredAt: Date
    ) -> DailyDigestSummary {
        build(
            window: window,
            ownerID: "fileroom.custodian",
            provenance: provenance,
            scopeStates: scopeStates,
            intervals: intervals,
            deltas: deltas,
            pendingProposalIDs: pendingProposalIDs,
            quietBehavior: .silent,
            notificationsEnabled: true,
            alreadyDeliveredIDs: alreadyDeliveredIDs,
            generatedAt: discoveredAt
        )
    }
}
