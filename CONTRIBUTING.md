# Contributing to Snaply

Thank you for taking the time to contribute!

## Getting Started

1. [Fork](https://github.com/dever-labs/snaply/fork) the repository
2. Clone your fork: `git clone https://github.com/<your-name>/snaply.git`
3. Create a branch: `git checkout -b feat/my-feature`

You need macOS 13 or later and Xcode or the Swift toolchain (Swift 5.9+). There are no dependencies to install.

## Development Workflow

```bash
swift test                          # run the unit tests
ARCHS=arm64 scripts/build-app.sh    # build dist/Snaply.app (drop ARCHS for a universal build)
open dist/Snaply.app                # run it
```

Before opening a PR, make sure `swift test` passes and `scripts/build-app.sh` succeeds. GitHub Actions runs both on every pull request, plus the end-to-end tests on each supported macOS version; `scripts/e2e.sh` runs those locally (see [development](docs/development.md#tests)).

**The Accessibility permission during development.** macOS ties the permission to the app's signature, and an ad-hoc signed build gets a new one every time. After each rebuild, click *Reset Entry* in Snaply's permission window and switch Snaply on again — or sign with a stable local certificate so the grant survives. Both are explained in [development](docs/development.md#the-accessibility-permission-while-developing).

## Where things go

| If you are changing… | Look in |
|---|---|
| Zone maths, hit testing, config loading, templates | `Sources/SnaplyCore` — pure logic, no AppKit |
| Anything that talks to macOS (windows, events, shortcuts, UI) | `Sources/Snaply` |
| Unit tests | `Tests/SnaplyCoreTests` |
| End-to-end tests (real windows), and tests of the menu, Settings and editor (`AppLogicTests`) | `Tests/SnaplyAppTests` |
| Build, packaging, cask | `scripts/`, `.github/workflows/` |

The rule of thumb: **if it can be written without importing AppKit, it belongs in `SnaplyCore` and gets a unit test.** Code that talks to macOS is covered by the end-to-end tests in `Tests/SnaplyAppTests`, which drive a real window; they are slower and cover less, so keeping decisions in the core is what keeps Snaply reliable.

Start with [how it works](docs/how-it-works.md); it covers the modules and the drag-to-snap flow.

## Pull Request Guidelines

- **One concern per PR** — don't bundle unrelated changes
- **Describe the change** — what and why, not just how
- **Add tests** for anything in `SnaplyCore`
- **For changes to the app target,** say what you tried by hand; the [manual checklist](docs/development.md#manual-test-checklist) lists the cases worth covering
- **Update the docs** in `docs/` when behaviour, configuration or architecture changes
- **Give the PR a Conventional Commit title** — PRs are squash-merged, so the title becomes the commit

### Design principles to keep

These are what Snaply is for; a change that breaks one needs a very good reason.

- **Observe input, never intercept it.** No event taps in the input path.
- **No private APIs, no third-party dependencies, no network access.**
- **Use Accessibility only to read and set window position and size.**
- **Fail soft.** A bad config, a busy app or a missing permission must not leave Snaply stuck.

### Commit message format (Conventional Commits — expected)

Every commit must follow [Conventional Commits](https://www.conventionalcommits.org/). It drives release automation and changelog generation through `release-please` (see `release-please-config.json`).

```
<type>(<optional scope>): <short description in lowercase, no trailing period>
```

| Type | Effect on version |
|------|-------------------|
| `feat` | minor bump (0.x.0) |
| `fix` / `security` / `perf` | patch bump (0.0.x) |
| `feat!` or `BREAKING CHANGE:` in footer | major bump (x.0.0) |
| `refactor`, `docs`, `test`, `chore`, `build`, `ci` | no bump |

**Good examples:**
```
feat(editor): add undo for zone changes
fix(drag): ignore windows that are being resized
docs: describe fixed-width zones
ci: pin checkout action
```

**Bad (won't version cleanly):**
```
Fixed bug                  # missing type
feat: Fixed bug            # capitalised subject
feat: add thing.           # trailing period
```

## Reporting Bugs

Open an [issue](https://github.com/dever-labs/snaply/issues/new) and include:

- Snaply version (bottom of the menu bar menu) and macOS version
- Which app's window was involved — behaviour often depends on the app
- Number of displays and their resolutions
- Steps to reproduce, and expected vs. actual behaviour
- Your `config.json` if the problem concerns a particular layout

## Suggesting Features

Open an issue describing the problem you want solved. Please discuss before building large features to avoid wasted effort; the [known gaps](docs/development.md#known-gaps) list shows what is already on the radar.

## Security Vulnerabilities

See [SECURITY.md](SECURITY.md) — do not open public issues for security reports.

## Code of Conduct

This project follows the [Contributor Covenant](CODE_OF_CONDUCT.md).
