// SPDX-License-Identifier: MIT
// Copyright (c) 2026 James Au

import Foundation
import CryptoKit

/// Synthetic, zero-PII acceptance fixtures exported for downstream builds and native verification.
public enum SyntheticCustodianFixtures {
    public static let waldsteinExactByteCount = 640_000

    public struct WaldsteinPaths: Sendable {
        public var downloadsRoot: URL
        public var studioSSDRoot: URL
        public var keeperSSDFile: URL
        public var duplicateDownloadsFile: URL
        public var annotatedDownloadsFile: URL
        public var teachingFolder: URL
        public var digestSHA256: String
    }

    /// Materializes the canonical 640,000-byte Waldstein fixture inside caller-provided temporary directories.
    public static func createWaldsteinFixture(downloadsRoot: URL, studioSSDRoot: URL) throws -> WaldsteinPaths {
        let fm = FileManager.default
        try fm.createDirectory(at: downloadsRoot, withIntermediateDirectories: true)
        try fm.createDirectory(at: studioSSDRoot, withIntermediateDirectories: true)

        var cleanBytes = Data(count: waldsteinExactByteCount)
        let header = Data("%PDF-1.4\n% Waldstein Sonata Op. 53 Clean Reference Score\n".utf8)
        cleanBytes.replaceSubrange(0..<header.count, with: header)
        for i in header.count..<waldsteinExactByteCount {
            cleanBytes[i] = UInt8((i * 31 + 17) & 0xFF)
        }

        let keeperURL = studioSSDRoot.appendingPathComponent("Waldstein.pdf")
        let dupURL = downloadsRoot.appendingPathComponent("Waldstein (1).pdf")
        try cleanBytes.write(to: keeperURL, options: .atomic)
        try cleanBytes.write(to: dupURL, options: .atomic)

        var annotatedBytes = cleanBytes
        let annotationPatch = Data("\n% Fingering annotations: mm.1-12 RH 1-3-5 LH 5-3-1\n".utf8)
        annotatedBytes.replaceSubrange(128..<(128 + annotationPatch.count), with: annotationPatch)
        let annotatedURL = downloadsRoot.appendingPathComponent("Waldstein - fingering.pdf")
        try annotatedBytes.write(to: annotatedURL, options: .atomic)

        let digest = SHA256.hash(data: cleanBytes).map { String(format: "%02x", $0) }.joined()
        return WaldsteinPaths(
            downloadsRoot: downloadsRoot,
            studioSSDRoot: studioSSDRoot,
            keeperSSDFile: keeperURL,
            duplicateDownloadsFile: dupURL,
            annotatedDownloadsFile: annotatedURL,
            teachingFolder: downloadsRoot.appendingPathComponent("Waldstein Teaching", isDirectory: true),
            digestSHA256: digest
        )
    }
}
