# Deployment: release pipeline

```mermaid
flowchart LR
    dev[Commit to main<br/>Conventional Commits] --> rp[release-please.yml<br/>maintains the release PR]
    rp -- "merge release PR" --> tag[Tag vX.Y.Z +<br/>GitHub release published]
    tag --> rel[release.yml on macos-latest]
    rel --> test[swift test]
    test --> cert[Import signing certificate<br/>if configured]
    cert --> build[scripts/build-app.sh<br/>universal build, bundle, codesign, zip]
    build --> notarize[Notarize + staple<br/>if configured]
    notarize --> upload[Upload Snaply-X.Y.Z.zip<br/>to the release]
    upload --> attest[Build provenance attestation]
    attest --> cask[Generate Casks/snaply.rb<br/>push to dever-labs/homebrew-tap]
```

## Workflows

| File | Trigger | Does |
|---|---|---|
| `.github/workflows/ci.yml` | Push to `main`, pull requests | `swift test`, builds the bundle, syntax-checks the generated cask |
| `.github/workflows/release-please.yml` | Push to `main` | Opens / updates the release PR; merging it publishes the release |
| `.github/workflows/release.yml` | Release published | Builds, signs, uploads, updates the cask |

## Secrets

| Secret | Needed | Purpose |
|---|---|---|
| `RELEASE_PLEASE_TOKEN` | Yes | PAT for release-please. Releases created with the default `GITHUB_TOKEN` do not trigger `release.yml`. |
| `TAP_GITHUB_TOKEN` | Yes | Push access to `dever-labs/homebrew-tap`. |
| `CSC_LINK`, `CSC_KEY_PASSWORD` | Recommended | Base64 `.p12` certificate and its password. Developer ID or self-signed. Without them: ad-hoc signature. |
| `APPLE_ID`, `APPLE_APP_SPECIFIC_PASSWORD`, `APPLE_TEAM_ID` | Optional | Notarization. Requires a Developer ID certificate. |

When the Apple secrets are present the build also sets `SECURE_TIMESTAMP=1`, because Apple only notarizes signatures carrying a secure timestamp; otherwise signing needs no network.

The names match the Postly repository so organization-level secrets can be shared.

## Signing levels

| Level | Gatekeeper | Accessibility grant after an update |
|---|---|---|
| **Ad-hoc** (no secrets) | Blocked unless quarantine is removed (the cask does that) | **Lost every time** — the signature differs per build |
| **Self-signed certificate** | As above | **Kept** — the designated requirement names the certificate, which stays the same |
| **Developer ID + notarization** | Passes | Kept |

See [ADR-006](../09-architecture-decisions/adr-006-signing-and-distribution.md).

## Version numbers

The release tag is the single source of truth. `release.yml` passes `VERSION=${TAG#v}` to `build-app.sh`, which writes it into `Info.plist`; `CFBundleVersion` is the workflow run number. Nothing in the repository has to be bumped by hand.
