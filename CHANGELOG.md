# Changelog

## [0.3.2](https://github.com/dever-labs/snaply/compare/v0.3.1...v0.3.2) (2026-12-23)


### Bug Fixes

* zones show on every desktop, not only the one they first appeared on ([#24](https://github.com/dever-labs/snaply/issues/24)) ([c120711](https://github.com/dever-labs/snaply/commit/c1207119d4d3403fa747383315db0a2747bc852e))

## [0.3.1](https://github.com/dever-labs/snaply/compare/v0.3.0...v0.3.1) (2026-12-23)


### Bug Fixes

* a window's old size is not forgotten when its app does not answer during a drag ([#22](https://github.com/dever-labs/snaply/issues/22)) ([c740f9f](https://github.com/dever-labs/snaply/commit/c740f9f84b5083eb4090ad819c48803f6630e768))

## [0.3.0](https://github.com/dever-labs/snaply/compare/v0.2.0...v0.3.0) (2026-12-22)


### Features

* lock a zone's height in points ([#14](https://github.com/dever-labs/snaply/issues/14)) ([c44c88a](https://github.com/dever-labs/snaply/commit/c44c88a91bfd78022707dcbc4ebda69aa28d2a48))
* opt-in diagnostic log and Copy Diagnostics ([#12](https://github.com/dever-labs/snaply/issues/12)) ([2beaf23](https://github.com/dever-labs/snaply/commit/2beaf235db0af7bce37fa27fa3347ecb7cf06b0d))
* record your own shortcuts, move windows between displays, switch layouts from the keyboard ([#13](https://github.com/dever-labs/snaply/issues/13)) ([6af8f2b](https://github.com/dever-labs/snaply/commit/6af8f2bc6c768c8adf2bdb0333a77e018f2354c1))
* remember layouts per combination of connected displays ([#16](https://github.com/dever-labs/snaply/issues/16)) ([64675ed](https://github.com/dever-labs/snaply/commit/64675edba95befc8ebddb2b531ca3a7ae5e8dee8))
* undo and exact numbers in the zone editor ([#15](https://github.com/dever-labs/snaply/issues/15)) ([f20ad9f](https://github.com/dever-labs/snaply/commit/f20ad9f21dc0510307509d9c9c3bcab6e56175c8))


### Bug Fixes

* a recorded shortcut takes its keys from the action that had them ([#20](https://github.com/dever-labs/snaply/issues/20)) ([7c1f51a](https://github.com/dever-labs/snaply/commit/7c1f51aa6bb8942d473069835f0eaff628055d78))

## [0.2.0](https://github.com/dever-labs/snaply/compare/v0.1.0...v0.2.0) (2026-12-22)


### Features

* larger drop targets that scale with their zone ([#11](https://github.com/dever-labs/snaply/issues/11)) ([53ddb15](https://github.com/dever-labs/snaply/commit/53ddb159f4b510dc64a00057e280c1fbbccc763f))
* snap without the trigger key using drop targets ([#9](https://github.com/dever-labs/snaply/issues/9)) ([e3b266a](https://github.com/dever-labs/snaply/commit/e3b266ac8d5e8a4c765ee3bf75d33d89a2f55599))


### Bug Fixes

* notice when Accessibility access stops working while Snaply runs ([#10](https://github.com/dever-labs/snaply/issues/10)) ([af04e80](https://github.com/dever-labs/snaply/commit/af04e80f23929d94acb387c6c4e4a09048cebe74))
* restore a window's size when it leaves a zone at the display edge ([#6](https://github.com/dever-labs/snaply/issues/6)) ([fc3bfad](https://github.com/dever-labs/snaply/commit/fc3bfad4e4ec0b252c9f03620fec2b60a0c3dc77))

## 0.1.0 (2026-12-21)


### Features

* faster zone display, zone swapping and safer editing ([e8a96b0](https://github.com/dever-labs/snaply/commit/e8a96b0dc28321de8cf6e2d3c24d1b4b775807be))
* initial Snaply menu bar window snapper ([42c5b7a](https://github.com/dever-labs/snaply/commit/42c5b7a717142a32fba0de4de65f211f7108769f))


### Bug Fixes

* keep snapped windows in their zone when macOS edge tiling also fires ([97a820a](https://github.com/dever-labs/snaply/commit/97a820a492c31acf483f02a152a99aa2d1212700))
* offer to turn off macOS drag tiling, which competes with zone snapping ([f152c8b](https://github.com/dever-labs/snaply/commit/f152c8b0e8660566c13f21f3263edc799c7c9438))
* recheck, config reload, config backup and notarization timestamp ([fc1cf13](https://github.com/dever-labs/snaply/commit/fc1cf13bfdf6378cb0c77a8d1ae991acab12420e))
