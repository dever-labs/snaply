# Deployment: Homebrew

## Install, update, remove

```bash
brew install dever-labs/tap/snaply
```

```bash
brew upgrade snaply
```

```bash
brew uninstall --zap snaply
```

After installing, start Snaply once from Applications and grant Accessibility access. Turn on **Launch at login** in Settings to keep it running.

## The cask

`scripts/generate-cask.sh <version> <sha256>` prints `Casks/snaply.rb`; the release workflow commits it to `dever-labs/homebrew-tap`.

| Stanza | Value | Why |
|---|---|---|
| `url` | `https://github.com/dever-labs/snaply/releases/download/v#{version}/Snaply-#{version}.zip` | One universal zip, so no `on_arm` / `on_intel` split |
| `depends_on macos:` | `>= :ventura` | Minimum macOS 13 |
| `app` | `Snaply.app` | Installed into `/Applications` |
| `postflight` | `xattr -rd com.apple.quarantine` | Lets a non-notarized build start. No-op once builds are notarized |
| `uninstall quit:` | `com.deverlabs.snaply` | Stops the running agent before replacing or removing it |
| `zap trash:` | Config folder and preferences plist | Clean removal |
| `caveats` | Reminder about Accessibility | Shown after install |

## Differences from the Postly cask

- No `codesign --deep --force --sign -` in `postflight`. Postly needs it because of the bundled Electron framework; for Snaply it would *replace* a stable signature with an ad-hoc one and throw away the Accessibility grant on every upgrade.
- No `sudo`: the app lives in the user-writable `/Applications`.

## Prerequisite

Homebrew downloads the zip without credentials, so the release assets must be public. While `dever-labs/snaply` is a private repository the cask cannot be installed.
