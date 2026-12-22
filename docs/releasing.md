# Releasing

Snaply cannot be sandboxed, so the Mac App Store is out. It ships as a universal zip on GitHub releases, installed through a cask in [`dever-labs/homebrew-tap`](https://github.com/dever-labs/homebrew-tap). Homebrew is also the update channel; there is no in-app updater.

## Pipeline

```mermaid
flowchart LR
    push[Push to main<br/>Conventional Commits] --> rp[release-please.yml<br/>keeps a release PR up to date]
    rp -- "merge the release PR" --> rel[GitHub release vX.Y.Z]
    rel --> build[release.yml: build<br/>test, build, sign, notarize, upload, attest]
    build --> cask[release.yml: publish-cask<br/>writes Casks/snaply.rb in the tap]
```

| Workflow | Runs on | Does |
|---|---|---|
| `ci.yml` | Push to `main`, pull requests | Tests, builds the bundle, syntax-checks the cask |
| `release-please.yml` | Push to `main` | Opens or updates the release PR with version and changelog |
| `release.yml` | Release published | `build` produces and uploads the zip; `publish-cask` points the cask at it |

To release: merge the release PR. Nothing else is done by hand.

The repository must be public for a release to be installable: Homebrew downloads the zip without credentials.

## Signing

Snaply needs an Accessibility permission, and **macOS ties that permission to the code signature.** How a release is signed therefore decides what an update costs the user:

| Signature | Opens when installed by Homebrew | Permission after `brew upgrade` |
|---|---|---|
| **Ad-hoc** (no certificate; the default) | Yes — the cask removes the quarantine flag | **Lost every time.** The switch still shows on; the user must click *Reset Entry* and grant again |
| **Self-signed certificate** | Yes, same way | **Kept** |
| **Developer ID + notarization** | Yes, and from a direct download too | Kept |

A Developer ID is not required to ship. A stable certificate of either kind is what keeps the permission across updates. A self-signed certificate must be kept safe: replacing it resets every user's permission once.

The workflow picks this up from repository secrets, all optional:

| Secret | Purpose |
|---|---|
| `CSC_LINK`, `CSC_KEY_PASSWORD` | Base64 `.p12` certificate (Developer ID or self-signed) and its password |
| `APPLE_ID`, `APPLE_APP_SPECIFIC_PASSWORD`, `APPLE_TEAM_ID` | Notarization; needs a Developer ID certificate |

The cask deliberately does **not** re-sign the app after installing, so a stable signature survives.

## GitHub tokens

No GitHub token is stored as a secret. Two steps need more than the default `GITHUB_TOKEN`: release-please (a release created with `GITHUB_TOKEN` would not trigger `release.yml`) and the cask update (another repository). Both mint a one-hour token of the org's `dever-labs-release` GitHub App:

1. The job logs in to OpenBao with its GitHub OIDC identity.
2. `scripts/gh-app-token.py` asks OpenBao to sign the App's JWT. The private key never leaves OpenBao.
3. GitHub exchanges the JWT for a token scoped to one repository.

| Job | OpenBao role | Accepted from | Token scope |
|---|---|---|---|
| `release-please.yml` | `cd-release-snaply` | That workflow on `main` | `snaply` |
| `release.yml` → `publish-cask` | `cd-publish-snaply` | That workflow on `v*` tags, in the `release-publish` environment | `homebrew-tap` |

The roles are declared in `dever-labs/homelab`. `scripts/gh-app-token.py` is shared with the other dever-labs repositories; keep it in step with theirs.

## The cask

`scripts/generate-cask.sh <version> <sha256>` prints `Casks/snaply.rb`.

| Stanza | Why |
|---|---|
| `url` → `Snaply-#{version}.zip` on the release | One universal zip, no per-architecture split |
| `sha256` | Pins the archive |
| `postflight`: remove the quarantine flag | Lets a build that is not notarized start. No effect on notarized builds |
| `uninstall quit:` | Stops the running agent before replacing or removing it |
| `zap trash:` | Removes the config folder and preferences on `brew uninstall --zap` |

## What gets installed

`/Applications/Snaply.app` (a single universal binary and an icon), `~/Library/Application Support/Snaply/config.json`, an Accessibility entry and, if switched on, a login item and a diagnostic log in `~/Library/Logs/Snaply`. No system extensions, daemons or helper tools.
