# Changelog

## [0.3.2](https://github.com/hasirciogluhq/xl-window/compare/v0.3.1...v0.3.2) (2026-12-29)


### Bug Fixes

* name the package by its address, with a description and the Apache-2.0 license ([83b7dec](https://github.com/hasirciogluhq/xl-window/commit/83b7dec8f09591eaaa0928c4514a1ff318f4fdc8))

## [0.3.1](https://github.com/hasirciogluhq/xl-window/compare/v0.3.0...v0.3.1) (2026-12-29)


### Bug Fixes

* **ci:** publish release tags to the package index ([2dcc5f0](https://github.com/hasirciogluhq/xl-window/commit/2dcc5f0d3bc01c85788caa2f984fdfe8882cbf92))

## [0.3.0](https://github.com/hasirciogluhq/xl-window/compare/v0.2.0...v0.3.0) (2026-12-29)


### ⚠ BREAKING CHANGES

* add OLE drops, pen, per-mouse raw input, gamepads, exclusive fullscreen and sleep events on Windows
* event payloads, attributes, menus, dialogs and errors hold a String. A function that only reads text takes *String, one that keeps it takes String. imageFromRgba takes a Vec<u8>.

### Features

* add OLE drops, pen, per-mouse raw input, gamepads, exclusive fullscreen and sleep events on Windows ([efeaf20](https://github.com/hasirciogluhq/xl-window/commit/efeaf20410dc7178f51c71e20f38bf32d82e8a54))
* build with std v2.3.4 ([#9](https://github.com/hasirciogluhq/xl-window/issues/9)) ([846919d](https://github.com/hasirciogluhq/xl-window/commit/846919debd4a05817340e019bad1427b46145ca4))
* take events with EventLoop.pollEvent and waitEvent ([dc2460e](https://github.com/hasirciogluhq/xl-window/commit/dc2460e8e0ecc360548b5375c7bc0f251bc50874))
* use String for all text in the public API ([0ca6828](https://github.com/hasirciogluhq/xl-window/commit/0ca6828d5dec4d2abfe2b841691eccfbf7bf2225))


### Bug Fixes

* **windows:** a posted key release no longer types the character again ([d1ed8b1](https://github.com/hasirciogluhq/xl-window/commit/d1ed8b1b85337b983eeeee178e36301261982838))

## [0.2.0](https://github.com/hasirciogluhq/xl-window/compare/v0.1.0...v0.2.0) (2026-12-25)


### Features

* split the library into feature modules and add desktop integration ([da93ac9](https://github.com/hasirciogluhq/xl-window/commit/da93ac9795e16c63674deab9efe2714200f2c462))
* split the library into feature modules and add desktop integration ([a4012b8](https://github.com/hasirciogluhq/xl-window/commit/a4012b89f01c466e6b1ba4545822ed80ba3a4583))

## 0.1.0 (2026-12-25)


### Bug Fixes

* **linux:** clear a released modifier with `~`, not `!` ([872da8b](https://github.com/hasirciogluhq/xl-window/commit/872da8bc4aa3340363562f04e548518890543fa9))
* **linux:** clear a released modifier with `~`, not `!` ([df55dee](https://github.com/hasirciogluhq/xl-window/commit/df55dee6e93a76c10aec19b9e38f5500cf2b4eb8))
* **linux:** give XGetWindowAttributes a buffer of its full size ([160b465](https://github.com/hasirciogluhq/xl-window/commit/160b4652718847f16970475f38252b9a02ea710e))
