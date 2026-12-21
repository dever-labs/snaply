# ADR-006: Homebrew cask from GitHub releases; signing optional but recommended

## Context

Snaply cannot be sandboxed, so the Mac App Store is out. Dever Labs already distributes Postly through `dever-labs/homebrew-tap` with an unsigned build whose cask removes the quarantine attribute.

Snaply differs from Postly in one important way: it needs an **Accessibility grant, which macOS binds to the code signature**.

| Signature | Identity macOS records | After `brew upgrade` |
|---|---|---|
| Ad-hoc | Hash of this exact binary | Grant is void. The switch still shows on; the user must remove and re-add the app. |
| Self-signed certificate | Bundle id + that certificate | Grant persists |
| Developer ID | Bundle id + team | Grant persists; can also be notarized |

Losing the permission on every update is precisely the kind of "bad state" Snaply is meant to avoid.

## Decision

- Distribute a universal zip via GitHub releases and a cask in the existing tap, updated automatically by the release workflow.
- The workflow signs with whatever certificate is in `CSC_LINK` (Developer ID or self-signed), and falls back to ad-hoc when none is configured. Notarization runs when the Apple secrets are present.
- The cask does **not** re-sign the app (unlike Postly's), so a stable signature survives installation.
- The app ships a *Reset Entry* button for the stale-grant case, so even ad-hoc builds have a one-click recovery.

## Consequences

- The pipeline works today with no Apple account.
- Until a certificate is configured, every update costs the user a trip to System Settings. **Configuring at least a self-signed certificate before the first public release is strongly recommended**; a Developer ID with notarization is the proper long-term answer.
- A self-signed certificate must be kept safe and never rotated casually: changing it voids every user's grant once.
- No in-app updater; Homebrew is the update channel.

## Open

Which identity to use is not decided yet.
