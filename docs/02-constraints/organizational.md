# Organizational constraints

| Constraint | Consequence |
|---|---|
| **Distributed through `dever-labs/homebrew-tap`** | Releases must produce a downloadable artifact with a stable URL pattern and a cask file. Same model as Postly. |
| **Releases driven by release-please** | Commits follow [Conventional Commits](https://www.conventionalcommits.org). Merging the release PR tags `vX.Y.Z`, which triggers the build. |
| **GitHub Actions only** | Build, sign, notarize and cask update all run on `macos-latest` hosted runners. |
| **No paid Apple Developer account is assumed** | The pipeline works without one (ad-hoc signing, quarantine flag removed by the cask) and upgrades itself when signing secrets are added. |
| **MIT license** | Same as the other Dever Labs tools. |
| **Release assets must be publicly downloadable** | Homebrew fetches the zip anonymously. The GitHub repository (or at least its releases) has to be public before the cask can work. |
