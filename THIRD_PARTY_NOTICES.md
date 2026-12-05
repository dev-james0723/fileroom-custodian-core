# Third-Party Notices

`FileroomCustodianCore` (K04) depends exclusively on Apple system frameworks (`Foundation` and `CryptoKit`).
It has zero third-party Swift package, Rust, C, or Homebrew dependencies.

## Optional Accelerator Qualification Note

Upstream exact-duplicate discovery candidates (such as `pkolaczk/fclones` v0.35.0, commit `a74f90d293e05856d19a4c0ac2b29b46ef16cf23`) are intentionally **not** bundled or linked inside `FileroomCustodianCore`. Host consumers wishing to integrate an external read-only candidate behind `DuplicateCandidateBatch` must independently verify its complete direct and transitive license closure, confinement, and native fallback path before distribution.
