# CastSnipLAME

Dynamic [LAME](https://lame.sourceforge.io) **4.0** packaged as an Apple xcframework and a Swift package that exposes the same product name as [BB9z/LAME-xcframework](https://github.com/BB9z/LAME-xcframework): `LAME`.

CastSnip (macOS) will switch from BB9z’s 3.100 binary to this package. This repo is standalone — it is not the CastSnip app.

Owner: Eric Wuehler.

## Why 4.0, and why dynamic?

| | BB9z/LAME-xcframework | This package |
|---|---|---|
| LAME version | 3.100 (2017) | **4.0** (2026) |
| Linkage | Dynamic (LGPL) | Dynamic (LGPL) |
| Platforms | All Apple OSes | macOS arm64 + x86_64 required; iOS device + simulator arm64 when the build succeeds |

LAME is LGPL. Shipping it inside an app requires **dynamic** linking so the library can be replaced. This project never produces a static archive for distribution.

4.0 is a real upstream release after a long gap: it includes 3.101’s accumulated fixes plus additional compiler, bug, and security work. See [upstream history](https://svn.code.sf.net/p/lame/svn/trunk/lame/doc/html/history.html).

## License

LAME itself is GNU Library General Public License v2 (or later). The official `COPYING` and `LICENSE` files from the 4.0 tarball are in this repository.

If you ship this xcframework in an app:

1. Link it as a separate dynamic library / framework (this package already does).
2. Acknowledge LAME and link to https://lame.sourceforge.io/
3. Release any modifications to LAME under the LGPL.

## How to build

Requires macOS and Xcode (this tree was built with Xcode 27).

```bash
cd /Users/ewuehler/Code/CastSnipLAME
./scripts/build-xcframework.sh
```

That script is the source of truth. It:

1. Downloads the official tarball if needed and checks sha256.
2. Configures and compiles **per SDK / arch** (`--disable-frontend`, shared library only).
3. `lipo`s the macOS slices.
4. Wraps each slice as `LAME.framework` (headers + module map + `@rpath` install name).
5. Runs `xcodebuild -create-xcframework`.

macOS-only:

```bash
BUILD_IOS=0 ./scripts/build-xcframework.sh
```

After a successful run, `LAME.xcframework` sits at the package root. `Package.swift` points a `binaryTarget` at that path. For a local-first checkout the built xcframework is committed when size is reasonable; otherwise run the script before resolving the package.

### Official source pin

| | |
|---|---|
| URL | `https://downloads.sourceforge.net/project/lame/lame/4.0/lame-4.0.tar.gz` |
| sha256 | `3df5124d5ad3a98312ffd7ba6a9b36230e4f8a3e66d3ce0f425e336c32d216eb` |

Same URL and checksum as Homebrew’s `lame` formula and Debian’s `lame_4.0.orig.tar.gz`.

### Configure notes

- `--disable-frontend` — library only; no `lame` CLI.
- `--disable-decoder` — LAME 4.0 requires [libmpg123](https://www.mpg123.de/) for decode. Disabling it keeps the xcframework self-contained (encoder only; enough for CastSnip).
- `--enable-shared --disable-static` — dynamic `.dylib` only.
- `ac_cv_prog_cc_c23=no` and `-Wno-implicit-function-declaration` — LAME 4.0 still calls undeclared legacy ID3 APIs that fail as C23 ([upstream bug 517](https://sourceforge.net/p/lame/bugs/517/)).

## Swift package

```swift
// Product name matches BB9z so CastSnip keeps `import LAME`.
.library(name: "LAME", targets: ["LAME"])
```

Local path (development):

```swift
.package(path: "../CastSnipLAME")
```

or a `file://` URL:

```swift
.package(url: "file:///Users/ewuehler/Code/CastSnipLAME", branch: "main")
```

Then depend on `.product(name: "LAME", package: "LAME")` (Xcode may show the folder name `CastSnipLAME` as the package identity for a path dependency — the **product** is still `LAME`).

In application code the import does not change:

```swift
import LAME

let flags = lame_init()
```

CastSnip today (or a worktree) that points at `https://github.com/BB9z/LAME-xcframework.git` only needs the package URL/path changed. Keep the product name `LAME`.

A hosted release zip + checksum can replace the path `binaryTarget` later without renaming the product.

## Switching CastSnip off BB9z

1. Build this package (`./scripts/build-xcframework.sh`) so `LAME.xcframework` exists.
2. In CastSnip, replace the BB9z package reference with a local path or `file:///Users/ewuehler/Code/CastSnipLAME`.
3. Leave `import LAME` and `lame_*` calls as they are.
4. Confirm the app still **embeds** the dynamic framework (LGPL). Do not statically link.

Do not edit this package from inside the CastSnip app repo.

## Layout

```
Package.swift                 # binaryTarget → LAME.xcframework
scripts/build-xcframework.sh  # fetch, configure, lipo, create-xcframework
Support/module.modulemap      # framework module LAME
COPYING, LICENSE              # from official LAME 4.0
LAME.xcframework              # build output (usable by SPM)
vendor/                       # gitignored tarball + extract
build/                        # gitignored per-SDK objects
```
