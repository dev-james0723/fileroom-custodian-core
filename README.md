# File Room Proactive AI Custodian Core (`FileroomCustodianCore` · K04)

**Maintainer:** `dev-james0723`  
**Issues:** https://github.com/dev-james0723/fileroom-custodian-core/issues  
**License:** MIT (see [`LICENSE`](LICENSE))  
**Dependencies:** Apple `Foundation` and `CryptoKit` only (zero third-party dependencies; see [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) and [`SBOM.spdx.json`](SBOM.spdx.json)).

`FileroomCustodianCore` provides the framework-neutral, open-source K04 core contracts for File Room Proactive AI Custodian:

- **L0–L3 Authorization & Recovery Gate** (`AutonomyAndScope.swift`): explicit per-host, per-volume, per-revision grant checks; mandatory journalled-recovery preflight before scheduled L2 organization; explicit itemized approval + SHA-256 proposal binding + surviving keeper proof for L3 Trash; zero escalation via voice triggers, Auto mode, disk pressure, or imported shared skills.
- **Scoped Observation, Gap Reconciliation & Daily Digest** (`ObservationAndDiff.swift`): identity-keyed `DeltaReconciler` preserving gap boundaries without fabricating missing history; DST/timezone-aware `LocalDayWindow`; deterministic idempotent `DailyDigestBuilder`.
- **Findings, Proposals & Single-Owner Arbitration** (`FindingAndProposal.swift`): stable deduplicated findings, unselected-by-default Trash steps, deterministic SHA-256 `approvalHash`, and `OwnerArbitrator` across Storage, Smart Clean, Guardian, and external brokers.
- **K17 & Cross-Media Contracts** (`DuplicateAndSimilarityContracts.swift`): read-only duplicate provider batches, virtual-only similarity clusters, 12-point worktree predicate, and `PhysicalPoolAccounting`.
- **Receipts, Habits & Shadow Comparison** (`DecisionAndReceipt.swift`): itemized `BatchExecutionReceipt`, grant-free `CustodianHabitDefinition.sanitizedForSharing()`, and `ShadowComparisonReport`.
- **Synthetic Fixtures** (`SyntheticFixtures.swift`): zero-PII 640,000-byte Waldstein fixture generator for reproducible local testing.

## Build & Test

Requires Swift 6.0+ (`macOS 15` / `iOS 18`). No Homebrew packages, private repositories, personal device identities, or cloud credentials are required.

```sh
swift test
swift run CustodianExample
```

## Downstream SwiftPM Integration

Add `fileroom-custodian-core` pinned to an immutable release tag or commit SHA in your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/dev-james0723/fileroom-custodian-core.git", exact: "1.1.0")
]
```

And add `.product(name: "FileroomCustodianCore", package: "fileroom-custodian-core")` to your target dependencies.
