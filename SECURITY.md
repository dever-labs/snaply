# Security Policy

## Supported Versions

| Version | Supported |
|---|---|
| Latest release | ✅ |
| Previous minor | ✅ (critical fixes only) |
| Older | ❌ |

## Reporting a Vulnerability

**Please do not report security vulnerabilities through public GitHub issues.**

Instead, report them via [GitHub's private vulnerability reporting](https://github.com/dever-labs/snaply/security/advisories/new).

Include:
- Description of the vulnerability
- Steps to reproduce
- Affected version(s) and macOS version
- Potential impact

You'll receive a response within **5 business days**. If confirmed, a patch will be released as quickly as possible.

## Why this matters for Snaply

Snaply runs with **Accessibility access**, which macOS grants as a whole: an app holding it could read other apps' interfaces and drive them. Anything that lets another process or a crafted file steer Snaply is therefore in scope and taken seriously, for example:

- A `config.json` that makes Snaply do anything other than place windows
- A way to make Snaply read or act on window content beyond position and size
- A way to have Snaply run a program or reach the network
- Tampering with a release artifact or the Homebrew cask

## Security Posture

- **Minimal use of the permission.** Snaply reads a window's position, size, role and full-screen state, and sets position and size. It does not read titles, text or screen content. All Accessibility calls are in one file, `Sources/Snaply/Platform.swift`.
- **Input is observed, never intercepted.** Mouse and modifier events arrive as copies; Snaply cannot block or alter them. Shortcuts are registered with the system, so ordinary keystrokes are never delivered to Snaply.
- **No network access.** There is no update checker, telemetry or crash reporting.
- **Writes only its own data,** with one user-approved exception. Snaply writes its config file and its own preferences. If the user accepts the offer to turn off macOS' drag tiling, it also sets three keys in the `com.apple.WindowManager` preferences (`EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator`) to off; it never does so unasked.
- **No third-party dependencies.** Only Apple frameworks.
- **No elevated privileges.** Runs as the logged-in user, with hardened runtime, no entitlements, no helper tools.
- **Untrusted config.** `config.json` is decoded into fixed types and sanitized; it contains no paths, commands or code.
- **One subprocess,** started only when the user clicks *Reset Entry*: `/usr/bin/tccutil reset Accessibility com.deverlabs.snaply`, with a fixed path and arguments.

Details: [security and privacy](docs/08-crosscutting-concepts/security-and-privacy.md).

## Release Integrity

- Releases are built only by GitHub Actions from a tagged commit; third-party actions are pinned to commit SHAs.
- Every release archive has a build provenance attestation:

  ```bash
  gh attestation verify Snaply-<version>.zip --repo dever-labs/snaply
  ```

- The Homebrew cask pins the archive's SHA-256.
- How a build is signed (ad-hoc, self-signed or Developer ID) is described in [ADR-006](docs/09-architecture-decisions/adr-006-signing-and-distribution.md). A build that is not notarized by Apple relies on the cask checksum and the attestation for integrity.
