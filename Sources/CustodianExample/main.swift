// SPDX-License-Identifier: MIT
// Copyright (c) 2026 James Au

import Foundation
import CryptoKit
import FileroomCustodianCore

@main
struct CustodianExampleCLI {
    static func main() throws {
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory.appendingPathComponent("k04-example-\(UUID().uuidString.prefix(8))", isDirectory: true)
        defer { try? fm.removeItem(at: tempRoot) }

        let downloads = tempRoot.appendingPathComponent("Downloads", isDirectory: true)
        let studioSSD = tempRoot.appendingPathComponent("StudioSSD", isDirectory: true)
        let fixture = try SyntheticCustodianFixtures.createWaldsteinFixture(downloadsRoot: downloads, studioSSDRoot: studioSSD)

        let now = Date()
        let hostID = "mac-example-host"
        let downloadsScope = CustodianScopeDescriptor(
            scopeID: "scope-downloads",
            hostID: hostID,
            volumeID: "vol-internal-demo",
            volumeName: "Macintosh HD",
            rootPath: downloads.path,
            grantRevision: 1,
            allowedLevels: [.l0Observe, .l1Propose, .l2Organize, .l3Cleanup],
            allowedOperations: [.observe, .readContent, .virtualOrganize, .createFolder, .move, .trash],
            allowsContentAnalysis: true
        )
        let ssdScope = CustodianScopeDescriptor(
            scopeID: "scope-studio-ssd",
            hostID: hostID,
            volumeID: "vol-studio-ssd-demo",
            volumeName: "Studio SSD",
            rootPath: studioSSD.path,
            grantRevision: 1,
            allowedLevels: [.l0Observe, .l1Propose],
            allowedOperations: [.observe, .readContent],
            allowsContentAnalysis: true
        )

        // 1. Baseline + Closed-app catch-up reconciliation
        let baseline: [ObservedFileSnapshot] = [
            ObservedFileSnapshot(
                itemID: "ssd-keeper",
                scopeID: ssdScope.scopeID,
                volumeID: ssdScope.volumeID,
                inode: 1001,
                relativePath: "Waldstein.pdf",
                sizeBytes: Int64(SyntheticCustodianFixtures.waldsteinExactByteCount),
                modifiedNanos: 1_700_000_000_000_000_000,
                observedAt: now.addingTimeInterval(-3600)
            )
        ]
        let current: [ObservedFileSnapshot] = baseline + [
            ObservedFileSnapshot(
                itemID: "dl-dup",
                scopeID: downloadsScope.scopeID,
                volumeID: downloadsScope.volumeID,
                inode: 2001,
                relativePath: "Waldstein (1).pdf",
                sizeBytes: Int64(SyntheticCustodianFixtures.waldsteinExactByteCount),
                modifiedNanos: 1_700_000_100_000_000_000,
                observedAt: now
            ),
            ObservedFileSnapshot(
                itemID: "dl-annotated",
                scopeID: downloadsScope.scopeID,
                volumeID: downloadsScope.volumeID,
                inode: 2002,
                relativePath: "Waldstein - fingering.pdf",
                sizeBytes: Int64(SyntheticCustodianFixtures.waldsteinExactByteCount),
                modifiedNanos: 1_700_000_200_000_000_000,
                observedAt: now
            )
        ]

        let interval = CoverageInterval(
            scopeID: downloadsScope.scopeID,
            volumeID: downloadsScope.volumeID,
            grantRevision: 1,
            startedAt: now.addingTimeInterval(-3600),
            endedAt: now,
            state: .catchingUp,
            isGap: true,
            reconciledDiffCount: 2,
            note: "App reopened; reconciled gap."
        )
        let deltas = DeltaReconciler.reconcile(previous: baseline, current: current, isGapRecovery: true, discoveredAt: now)
        let dayWindow = LocalDayWindow(profileID: "demo-profile", date: now)
        let digest = DailyDigestBuilder.build(
            window: dayWindow,
            provenance: .nativeFixtureTest,
            scopeStates: [downloadsScope.scopeID: .current, ssdScope.scopeID: .current],
            intervals: [interval],
            deltas: deltas,
            pendingProposalIDs: ["wal-01"],
            generatedAt: now
        )

        // 2. Build Keeper Proof & Proposal (Trash unchecked by default)
        let keeperProof = KeeperProof(
            keeperPath: fixture.keeperSSDFile.path,
            keeperScopeID: ssdScope.scopeID,
            keeperScopeRevision: ssdScope.grantRevision,
            keeperVolumeID: ssdScope.volumeID,
            keeperVolumeName: ssdScope.volumeName,
            keeperInode: 1001,
            keeperSizeBytes: Int64(SyntheticCustodianFixtures.waldsteinExactByteCount),
            keeperModifiedNanos: 1_700_000_000_000_000_000,
            keeperDigestSHA256: fixture.digestSHA256,
            verifiedAt: now
        )

        let moveStep = ProposalStep(
            id: "step-move-annotated",
            kind: .move,
            owner: .fileroomStorage,
            scopeID: downloadsScope.scopeID,
            scopeRevision: downloadsScope.grantRevision,
            sourcePath: fixture.annotatedDownloadsFile.path,
            sourceIdentityKey: "\(downloadsScope.volumeID):2002",
            sourceSizeBytes: Int64(SyntheticCustodianFixtures.waldsteinExactByteCount),
            sourceModifiedNanos: 1_700_000_200_000_000_000,
            destinationPath: fixture.teachingFolder.appendingPathComponent("Waldstein - fingering.pdf").path,
            selectedByDefault: true,
            recoverable: true,
            recoveryDescription: "Undo restores original path in Downloads.",
            reason: "Distinct annotated edition belongs in Waldstein Teaching."
        )
        let trashStep = ProposalStep(
            id: "step-trash-dup",
            kind: .trash,
            owner: .fileroomStorage,
            scopeID: downloadsScope.scopeID,
            scopeRevision: downloadsScope.grantRevision,
            sourcePath: fixture.duplicateDownloadsFile.path,
            sourceIdentityKey: "\(downloadsScope.volumeID):2001",
            sourceSizeBytes: Int64(SyntheticCustodianFixtures.waldsteinExactByteCount),
            sourceModifiedNanos: 1_700_000_100_000_000_000,
            expectedDigestSHA256: fixture.digestSHA256,
            keeperProof: keeperProof,
            selectedByDefault: false,
            recoverable: true,
            recoveryDescription: "Moves duplicate to Trash; Studio SSD keeper remains intact.",
            reason: "Byte-identical 640,000-byte copy of Waldstein.pdf."
        )

        let proposal = CustodianProposal(
            id: "wal-01",
            findingID: "finding-waldstein",
            revision: 1,
            title: "Waldstein teaching materials",
            hostID: hostID,
            hostName: "Demo Mac",
            owner: .fileroomStorage,
            steps: [moveStep, trashStep],
            createdAt: now,
            expiresAt: now.addingTimeInterval(3600)
        )

        // 3. Branch A: Move annotated score only (L2 explicit preview)
        let moveAuth = CustodianAuthorizationGate.evaluate(
            CustodianAuthorizationRequest(
                requestedLevel: .l2Organize,
                operation: .move,
                scope: downloadsScope,
                executingHostID: hostID,
                liveVolumeID: downloadsScope.volumeID,
                expectedScopeRevision: downloadsScope.grantRevision,
                targetPaths: [moveStep.sourcePath, moveStep.destinationPath!],
                proposalID: proposal.id,
                proposalRevision: proposal.revision,
                expectedApprovalHash: proposal.approvalHash,
                suppliedApprovalHash: proposal.approvalHash,
                explicitlySelectedItemIDs: [moveStep.id],
                hasJournalledRecoveryPath: true,
                trigger: .userExplicitReview
            )
        )

        // 4. Branch B: Explicit Trash held when keeper SSD offline, allowed when verified
        let heldOffline = CustodianAuthorizationGate.evaluate(
            CustodianAuthorizationRequest(
                requestedLevel: .l3Cleanup,
                operation: .trash,
                scope: downloadsScope,
                executingHostID: hostID,
                liveVolumeID: downloadsScope.volumeID,
                expectedScopeRevision: downloadsScope.grantRevision,
                targetPaths: [trashStep.sourcePath],
                proposalID: proposal.id,
                proposalRevision: proposal.revision,
                expectedApprovalHash: proposal.approvalHash,
                suppliedApprovalHash: proposal.approvalHash,
                explicitlySelectedItemIDs: [trashStep.id],
                requiresKeeperProof: true,
                keeperProof: keeperProof,
                keeperVolumeOnlineAndVerified: false,
                trigger: .userExplicitReview
            )
        )
        let allowedOnline = CustodianAuthorizationGate.evaluate(
            CustodianAuthorizationRequest(
                requestedLevel: .l3Cleanup,
                operation: .trash,
                scope: downloadsScope,
                executingHostID: hostID,
                liveVolumeID: downloadsScope.volumeID,
                expectedScopeRevision: downloadsScope.grantRevision,
                targetPaths: [trashStep.sourcePath],
                proposalID: proposal.id,
                proposalRevision: proposal.revision,
                expectedApprovalHash: proposal.approvalHash,
                suppliedApprovalHash: proposal.approvalHash,
                explicitlySelectedItemIDs: [trashStep.id],
                requiresKeeperProof: true,
                keeperProof: keeperProof,
                keeperVolumeOnlineAndVerified: true,
                trigger: .userExplicitReview
            )
        )

        print("FileroomCustodianCore (K04) Example Run")
        print("  Digest ID: \(digest.deliveryID) | Changed files: \(digest.totalUniqueChangedFiles) | Gaps: \(digest.gaps.count)")
        print("  Proposal: \(proposal.id) rev \(proposal.revision) | Trash preselected: \(trashStep.selectedByDefault)")
        print("  Move-only authorization: \(moveAuth.isAuthorized ? "AUTHORIZED" : "HELD")")
        print("  Trash (keeper offline): \(heldOffline.isAuthorized ? "AUTHORIZED" : "HELD")")
        print("  Trash (keeper verified): \(allowedOnline.isAuthorized ? "AUTHORIZED" : "HELD")")
    }
}
