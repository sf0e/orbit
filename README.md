# Orbit

Orbit is the community package repository for SPK, the package manager of
Silen Linux. It hosts `SPKBUILD` recipes for software outside the official
Silen packages repository. It is not an official Silen repository and recipes
here are not trusted until reviewed and published by an Orbit maintainer.

To add or update a package, read [AGENTS.md](AGENTS.md) and the
[SPKBUILD guide](docs/SPKBUILD.md), choose a category, verify the upstream
source and checksum, and open a pull request. Include the source verification
and test results. Mark every step you could not run.

```text
Read AGENTS.md and create an Orbit SPKBUILD recipe for [PACKAGE NAME].
Use the official upstream source and verify its checksum against an official
published checksum or signature. List runtime and build dependencies
separately. Follow the upstream build instructions. If an independent SPK
build environment is available, run spk build and test the resulting archive.
Report which steps ran and what is pending.
```

Contributor checks:

```bash
bash -n extra/NAME/SPKBUILD
scripts/lint.sh extra/NAME/SPKBUILD
```

Maintainer checks for a signed published index:

```bash
ORBIT_INDEX_URL=https://.../index.signed \
ORBIT_PUBLIC_KEY=... \
scripts/audit.sh
```

The public key and index URL are supplied by the Orbit maintainers. Never put
a private signing key in this repository.
