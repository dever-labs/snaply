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
| `.github/workflows/release.yml` | Release published | `build`: builds, signs, uploads. `publish-cask`: updates the cask in the tap |

## Secrets

| Secret | Needed | Purpose |
|---|---|---|
| `CSC_LINK`, `CSC_KEY_PASSWORD` | Recommended | Base64 `.p12` certificate and its password. Developer ID or self-signed. Without them: ad-hoc signature. |
| `APPLE_ID`, `APPLE_APP_SPECIFIC_PASSWORD`, `APPLE_TEAM_ID` | Optional | Notarization. Requires a Developer ID certificate. |

When the Apple secrets are present the build also sets `SECURE_TIMESTAMP=1`, because Apple only notarizes signatures carrying a secure timestamp; otherwise signing needs no network.

The names match the Postly repository so organization-level secrets can be shared.

## GitHub tokens

No GitHub token is stored as a secret. Two steps need more than the default `GITHUB_TOKEN`: release-please (a release created with `GITHUB_TOKEN` does not trigger `release.yml`) and the cask update (another repository). Both mint a one-hour token of the org's **`dever-labs-release`** GitHub App:

1. The job logs in to OpenBao (`vault.dever.dk`) with its GitHub OIDC identity.
2. `scripts/gh-app-token.py` asks OpenBao to sign the App's JWT. The private key stays in OpenBao.
3. GitHub exchanges the JWT for an installation token scoped to one repository.

| Job | OpenBao role | Accepted from | Token scope |
|---|---|---|---|
| `release-please.yml` | `cd-release-snaply` | that workflow file on `main` | `snaply` |
| `release.yml` → `publish-cask` | `cd-publish-snaply` | that workflow file on `v*` tags, in the `release-publish` environment | `homebrew-tap` |

The roles are declared in `dever-labs/homelab` under `clusters/minas-tirith/configs/openbao/auth/`. The `release-publish` environment in this repository only deploys from `v*` tags.

`scripts/gh-app-token.py` is the same script the other dever-labs repositories use; keep it in step with theirs.

## Signing levels

| Level | Gatekeeper | Accessibility grant after an update |
|---|---|---|
| **Ad-hoc** (no secrets) | Blocked unless quarantine is removed (the cask does that) | **Lost every time** — the signature differs per build |
| **Self-signed certificate** | As above | **Kept** — the designated requirement names the certificate, which stays the same |
| **Developer ID + notarization** | Passes | Kept |

See [ADR-006](../09-architecture-decisions/adr-006-signing-and-distribution.md).

## Version numbers

The release tag is the single source of truth. `release.yml` passes `VERSION=${TAG#v}` to `build-app.sh`, which writes it into `Info.plist`; `CFBundleVersion` is the workflow run number. Nothing in the repository has to be bumped by hand.
