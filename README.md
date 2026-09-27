# LAME

[LAME](https://lame.sourceforge.io) **4.0** as a dynamic Apple xcframework, published as a Swift package.

The product name is `LAME`, so existing `import LAME` call sites keep working.

## Install

```swift
dependencies: [
    .package(url: "https://github.com/ciretose-code/LAME.git", from: "4.0.0"),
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

| | |
|---|---|
| macOS | Apple Silicon (arm64) |
| iOS | Device arm64, Simulator arm64 |

There is no Intel slice.

## Why 4.0, and why dynamic?

LAME 4.0 is the current upstream release (2026). It includes the 3.101 accumulated fixes plus later compiler, bug, and security work. See [upstream history](https://svn.code.sf.net/p/lame/svn/trunk/lame/doc/html/history.html).

LAME is LGPL. Shipping it inside an app requires **dynamic** linking so the library can be replaced. This project never produces a static archive for distribution.

## License

LAME itself is GNU Library General Public License v2 (or later). The official `COPYING` and `LICENSE` files from the 4.0 tarball are in this repository.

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
| URL | `https://downloads.sourceforge.net/project/lame/lame/4.0/lame-4.0.tar.gz` |
| sha256 | `3df5124d5ad3a98312ffd7ba6a9b36230e4f8a3e66d3ce0f425e336c32d216eb` |

Same URL and checksum as Homebrew’s `lame` formula and Debian’s `lame_4.0.orig.tar.gz`.

### Configure notes

- `--disable-frontend` — library only; no `lame` CLI.
- `--disable-decoder` — LAME 4.0 requires [libmpg123](https://www.mpg123.de/) for decode. Disabling it keeps the xcframework self-contained (encoder only).
- `--enable-shared --disable-static` — dynamic `.dylib` only.
- `ac_cv_prog_cc_c23=no` and `-Wno-implicit-function-declaration` — LAME 4.0 still calls undeclared legacy ID3 APIs that fail as C23 ([upstream bug 517](https://sourceforge.net/p/lame/bugs/517/)).

## Layout

```
Package.swift                 # binaryTarget → GitHub release zip
scripts/build-xcframework.sh  # fetch, configure, create-xcframework
Support/module.modulemap      # framework module LAME
COPYING, LICENSE              # from official LAME 4.0
```
