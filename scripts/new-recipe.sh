#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: scripts/new-recipe.sh CATEGORY NAME

Create a placeholder SPKBUILD under CATEGORY/NAME. Replace all TODO values
with verified upstream metadata before opening a pull request.
USAGE
}

(( $# == 2 )) || { usage >&2; exit 2; }
case $1 in
    -h|--help) usage; exit 0 ;;
esac

category=$1
name=$2
[[ $category == core || $category == extra || $category == desktop ]] || {
    echo "new-recipe: category must be core, extra or desktop" >&2
    exit 2
}
[[ $name =~ ^[a-z0-9][a-z0-9+._-]*$ ]] || {
    echo "new-recipe: invalid package name" >&2
    exit 2
}

repo_root=$(cd "$(dirname "$0")/.." && pwd)
recipe_dir="$repo_root/$category/$name"
[[ ! -e $recipe_dir ]] || { echo "new-recipe: $recipe_dir already exists" >&2; exit 1; }
mkdir -p "$recipe_dir"

cat > "$recipe_dir/SPKBUILD" <<'EOF'
name="TODO"
version="TODO"
release=1
arch="x86_64"
description="TODO"
license="TODO"
upstream_url="https://TODO"

depends=()
makedepends=()

source=("https://TODO/TODO-${version}.tar.gz")
sha256sums=("TODO")

build() {
    cd "${srcdir}/TODO-${version}"
    ./configure --prefix=/usr
    make -j"${JOBS:-$(nproc)}"
}

package() {
    cd "${srcdir}/TODO-${version}"
    make DESTDIR="${pkgdir}" install
}
EOF
sed -i "s/^name=.*/name=\"$name\"/" "$recipe_dir/SPKBUILD"

echo "new-recipe: created ${recipe_dir#"$repo_root"/}/SPKBUILD"
