# Packaging for Orbit

Orbit is the community package repository for SPK, the package manager of
Silen Linux. It is not the official Silen repository. Recipes here are
community-submitted and are not trusted until a maintainer has reviewed,
built and published them in a signed SPK index.

Use `core/` for a base system and toolchain, `extra/` for optional user
packages, and `desktop/` for graphical stack packages. These folders are
categories in one rolling repository, not separate channels. All packages use
`arch=x86_64`.

Put a Bash file named `SPKBUILD` in the package folder. Set `name`, `version`,
`release`, `arch`, `description`, `license` and `upstream_url`. Increase
`release` for a rebuild of the same upstream version. Put runtime package
names in `depends` and build-only package names in `makedepends`.

Use verified official upstream URLs in `source` and matching SHA-256 values in
`sha256sums`. Verify each checksum from an official published checksum or
signature. Never invent versions, URLs, checksums or dependencies. The
maintainers will reject recipes with unverifiable sources.

The builder unpacks sources into `srcdir` and provides `builddir` for build
output. Set `local_source=src` to use an adjacent source directory.
`build()` compiles the software and `package()` installs into `pkgdir`,
normally with `DESTDIR="$pkgdir"` and prefix `/usr`. Keep all writes in
`package()` below `$pkgdir`.

Before opening a pull request, run `bash -n SPKBUILD` and
`scripts/lint.sh path/to/SPKBUILD`. If an independent SPK build environment is
available, run `spk build` from the recipe folder with `SPK_BUILD_IMAGE` set to
a verified build image digest. Check the archive with `spk verify`, and
install, run and remove it in a disposable Silen root. Record what ran and
mark untested steps clearly. Maintainers will repeat these checks before
publishing.

Orbit only stores recipes. Publish binaries and the signed index in a separate
repository controlled by the maintainers. Never commit signing keys, signed
indexes, `.spk` archives, build output or generated artifacts.

## Git workflow

- Check `git status` and fetch the target branch before committing. Review
  incoming changes before pushing. Preserve unrelated work.
- Commit completed, reviewed changes with a short message. Push directly to
  the existing branch used for the work. Routine pushes need no separate
  confirmation, pull request or new branch.
- External contributors submit pull requests from a fork.
- Force-push only with explicit instructions from the repository owner.
- Keep handoffs, internal reports, generated artifacts and credentials out
  of Git.
