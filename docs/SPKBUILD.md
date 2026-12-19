# SPKBUILD

SPKBUILD is the Bash recipe format used by SPK to build `.spk` packages for
Silen Linux. Orbit uses the same draft format as the official Silen packages
repository. Recipes are source recipes; Orbit does not store binaries.

## Layout

```text
orbit/
├── core/       base system, toolchain and basic runtime
├── extra/      optional user packages
└── desktop/    graphical stack packages
```

These are categories, not release channels. Each recipe lives in its own
folder named after the package.

## Metadata

```bash
name="example"
version="1.0.0"
release=1
arch="x86_64"
description="One-line description"
license="MIT"
upstream_url="https://example.org/project"
```

- `name`: lowercase package name, matching the folder name
- `version`: upstream version
- `release`: positive integer, incremented on rebuilds
- `arch`: `x86_64`
- `description`: one line
- `license`: SPDX expression
- `upstream_url`: official project URL

## Dependencies

```bash
depends=("glibc")
makedepends=("gcc" "make")
```

Dependencies are package names, not file paths. This draft has no version
constraints. Keep runtime dependencies in `depends` and build-only tools and
libraries in `makedepends`.

## Sources

```bash
source=("https://example.org/project-${version}.tar.gz")
sha256sums=("MATCHING_SHA256_FROM_UPSTREAM")
```

Every remote source needs a matching checksum. Obtain the checksum from an
official published checksum file or signature. Do not copy checksums from
unrelated mirrors or generate them from a file you do not trust. `lint.sh`
checks that the counts match but cannot verify authenticity.

Use `local_source=src` only for recipes whose source is kept in an adjacent
`src/` directory. Do not commit vendored source trees unless maintainers have
approved them.

## Build and package

```bash
build() {
    cd "${srcdir}/example-${version}"
    ./configure --prefix=/usr
    make -j"${JOBS:-$(nproc)}"
}

package() {
    cd "${srcdir}/example-${version}"
    make DESTDIR="${pkgdir}" install
    install -Dm644 LICENSE "${pkgdir}/usr/share/licenses/example/LICENSE"
}
```

- `$srcdir` contains extracted sources.
- `$builddir` is the working directory for build output.
- `$pkgdir` is the staging root for the package.
- `package()` must only write below `$pkgdir`.
- Do not hide errors or disable safety checks to make a build pass.

## Tests

Run local syntax and metadata checks:

```bash
bash -n SPKBUILD
scripts/lint.sh SPKBUILD
```

With an independent SPK build environment:

```bash
SPK_BUILD_IMAGE=<verified-digest> spk build
spk verify out/NAME-VERSION-RELEASE-x86_64.spk
spk --root /tmp/spk-test-root get ./out/NAME-VERSION-RELEASE-x86_64.spk
```

Record every command you ran and any step you could not test.

## New recipe

```bash
scripts/new-recipe.sh extra example
```

The scaffold contains placeholders. Replace them with verified upstream
values before opening a pull request.

## Audit

Maintainers can compare recipes with a signed Orbit index:

```bash
ORBIT_INDEX_URL=https://.../index.signed \
ORBIT_PUBLIC_KEY=<64-hex-ed25519-public-key> \
scripts/audit.sh
```

The audit verifies the Ed25519 signature, compares recipe `name`, `version`
and `release` with the index, and exits nonzero on missing or outdated
recipes. Extra index records are informational.
