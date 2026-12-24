# LAME

[![Release](https://img.shields.io/github/v/release/ciretose-code/LAME)](https://github.com/ciretose-code/LAME/releases/latest)
![macOS 26+](https://img.shields.io/badge/macOS-26%2B-blue)
![iOS 12+](https://img.shields.io/badge/iOS-12%2B-blue)
[![License: LGPL v2+](https://img.shields.io/badge/license-LGPL%20v2%2B-blue)](LICENSE)

[LAME](https://lame.sourceforge.io) **4.1** as a dynamic Apple xcframework, published as a Swift package.

The product name is `LAME`, so existing `import LAME` call sites keep working.

## Install

```swift
dependencies: [
    .package(url: "https://github.com/ciretose-code/LAME.git", from: "4.1.0"),
]
```

```swift
.product(name: "LAME", package: "LAME")
```

```swift
import LAME

let lame = lame_init()
```

App targets must **embed** `LAME.framework`. LAME is LGPL, so it has to stay a replaceable dynamic library — do not statically link it.

## Platforms

| | Minimum | Architectures |
|---|---|---|
| macOS | 26.0 | arm64 |
| iOS device | 12.0 | arm64 |
| iOS Simulator | 14.0 | arm64 |

arm64 only. `Package.swift` declares macOS 26 and iOS 12 (Swift tools 6.2), matching the macOS and device slices. The arm64 simulator slice is iOS 14 because that is the first simulator that runs on Apple Silicon.

## Why 4.1, and why dynamic?

LAME 4.1 is the current upstream release (December 2026). See [upstream history](https://svn.code.sf.net/p/lame/svn/trunk/lame/doc/html/history.html).

LAME is LGPL. Shipping it inside an app requires **dynamic** linking so the library can be replaced. This project never produces a static archive for distribution.

## License

LAME itself is GNU Library General Public License v2 (or later). The official `COPYING` and `LICENSE` files from the 4.1 tarball are in this repository.

If you ship this xcframework in an app:

1. Link it as a separate dynamic library / framework (this package already does).
2. Acknowledge LAME and link to https://lame.sourceforge.io/
3. Release any modifications to LAME under the LGPL.

## How to rebuild

Requires macOS and Xcode.

```bash
./scripts/build-xcframework.sh
```

That script:

1. Downloads the official tarball if needed and checks sha256.
2. Configures and compiles per SDK / arch (`--disable-frontend`, shared library only). macOS is arm64 only.
3. Wraps each slice as `LAME.framework` (headers + module map + `@rpath` install name).
4. Runs `xcodebuild -create-xcframework`.

macOS-only:

```bash
BUILD_IOS=0 ./scripts/build-xcframework.sh
```

To publish a new binary release:

```bash
ditto -c -k --keepParent LAME.xcframework LAME.xcframework.zip
swift package compute-checksum LAME.xcframework.zip
```

Put the checksum in `Package.swift`, tag the release, and attach `LAME.xcframework.zip`.

### Official source pin

| | |
|---|---|
| URL | `https://downloads.sourceforge.net/project/lame/lame/4.1/lame-4.1.tar.gz` |
| sha256 | `9e429838b6f7d222c1c8b13aba22adf51a3dbb5e85ef835a1a9dc3d17967bb11` |

Same URL and checksum as Homebrew’s `lame` formula.

### Configure notes

- `--disable-frontend` — library only; no `lame` CLI.
- `--disable-decoder` — LAME 4.1 requires [libmpg123](https://www.mpg123.de/) for decode. Disabling it keeps the xcframework self-contained (encoder only).
- `--enable-shared --disable-static` — dynamic `.dylib` only.
- `ac_cv_prog_cc_c23=no` and `-Wno-implicit-function-declaration` — LAME 4.1 still calls undeclared legacy ID3 APIs that fail as C23 ([upstream bug 517](https://sourceforge.net/p/lame/bugs/517/)).
- Security hardening stays on (the 4.1 default). Configure probes each flag and skips any the Apple toolchain rejects. `--enable-native` is not used; that flag ties the binary to the build machine.
- 4.1 removed the NASM assembler and the old `--disable-gtktest` switch. ARM NEON routines are built automatically when the compiler supports them.
- `lame_cv_export_list=yes` — the 4.1 export-list probe links with `-undefined dynamic_lookup`, which current Apple ld rejects. The real link uses `-no-undefined` and `-exported_symbols_list`, so the framework exports only `include/libmp3lame.sym`.

## Layout

```
Package.swift                 # binaryTarget → GitHub release zip
scripts/build-xcframework.sh  # fetch, configure, create-xcframework
Support/module.modulemap      # framework module LAME
COPYING, LICENSE              # from official LAME 4.1
```
