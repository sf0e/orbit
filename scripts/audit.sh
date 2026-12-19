#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: scripts/audit.sh [INDEX.signed]

Compare Orbit recipes with a signed SPK index. ORBIT_INDEX_URL must be set
unless a local index is supplied. ORBIT_PUBLIC_KEY must be a 64-character hex
Ed25519 public key.

Reports missing and outdated recipes and exits nonzero when coverage is
incomplete. Extra index records without a recipe are informational.
USAGE
}

(( $# <= 1 )) || { usage >&2; exit 2; }
case ${1:-} in
    -h|--help) usage; exit 0 ;;
esac

index_url=${ORBIT_INDEX_URL:-}
public_key=${ORBIT_PUBLIC_KEY:-}
[[ -n $public_key ]] || { echo 'audit: set ORBIT_PUBLIC_KEY' >&2; exit 2; }
[[ $public_key =~ ^[0-9a-fA-F]{64}$ ]] || {
    echo 'audit: ORBIT_PUBLIC_KEY must be a 64-character hex Ed25519 key' >&2
    exit 2
}

repo_root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if (( $# == 1 )); then
    index=$1
else
    [[ -n $index_url ]] || { echo 'audit: set ORBIT_INDEX_URL' >&2; exit 2; }
    command -v curl >/dev/null || { echo 'audit: curl is required to fetch the index' >&2; exit 2; }
    index=$work/index.signed
    curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 "$index_url" -o "$index"
fi
[[ -f $index ]] || { echo "audit: no such index: $index" >&2; exit 2; }

for tool in openssl xxd awk sed find sort tr; do
    command -v "$tool" >/dev/null || { echo "audit: $tool is required" >&2; exit 2; }
done

printf '302a300506032b6570032100' | xxd -r -p > "$work/pub.der"
printf '%s' "$public_key" | xxd -r -p >> "$work/pub.der"
openssl pkey -pubin -inform DER -in "$work/pub.der" -out "$work/pub.pem" 2>/dev/null
head -n 1 "$index" | xxd -r -p > "$work/sig"
tail -n +2 "$index" > "$work/content"
if ! openssl pkeyutl -verify -pubin -inkey "$work/pub.pem" -rawin \
    -in "$work/content" -sigfile "$work/sig" >/dev/null 2>&1; then
    echo 'audit: signed index verification failed' >&2
    exit 1
fi

awk '
    /^name=/    { name = substr($0, 6) }
    /^version=/ { version = substr($0, 9) }
    /^release=/ { release = substr($0, 9) }
    /^$/        { if (name != "") print name "\t" version "\t" release; name = version = release = "" }
    END         { if (name != "") print name "\t" version "\t" release }
' "$index" | tr -d '"' > "$work/index.tsv"

declare -A indexed_version=() indexed_release=()
while IFS=$'\t' read -r name version release; do
    [[ -n $name ]] || continue
    indexed_version[$name]=$version
    indexed_release[$name]=$release
done < "$work/index.tsv"

declare -A recipe_names=()
missing=()
outdated=()
duplicates=()
total=0
covered=0

while IFS= read -r -d '' recipe; do
    relative=${recipe#"$repo_root"/}
    name=$(sed -n 's/^name=//p' "$recipe" | head -n 1 | tr -d "\"'")
    version=$(sed -n 's/^version=//p' "$recipe" | head -n 1 | tr -d "\"'")
    release=$(sed -n 's/^release=//p' "$recipe" | head -n 1 | tr -d "\"'")
    if [[ -z $name || -z $version || -z $release ]]; then
        echo "audit: warning: cannot read metadata from $relative" >&2
        continue
    fi
    (( total += 1 ))
    if [[ -n ${recipe_names[$name]:-} ]]; then
        duplicates+=("$name ($relative and ${recipe_names[$name]})")
        continue
    fi
    recipe_names[$name]=$relative
    if [[ -z ${indexed_version[$name]:-} ]]; then
        missing+=("$name $version-$release ($relative)")
    elif [[ ${indexed_version[$name]} != "$version" || ${indexed_release[$name]} != "$release" ]]; then
        outdated+=("$name recipe=$version-$release index=${indexed_version[$name]}-${indexed_release[$name]} ($relative)")
    else
        (( covered += 1 ))
    fi
done < <(for category in core desktop extra; do
    [[ -d $repo_root/$category ]] && find "$repo_root/$category" -type f -name SPKBUILD -print0
done | sort -z)

extra=()
for name in "${!indexed_version[@]}"; do
    [[ -n ${recipe_names[$name]:-} ]] || extra+=("$name ${indexed_version[$name]}-${indexed_release[$name]}")
done
if (( ${#extra[@]} )); then
    mapfile -t extra < <(printf '%s\n' "${extra[@]}" | sort)
fi

printf 'Recipes: %d\n' "$total"
printf 'Index records: %d\n' "${#indexed_version[@]}"
printf 'Covered: %d\n' "$covered"
printf 'Missing: %d\n' "${#missing[@]}"
printf 'Outdated: %d\n' "${#outdated[@]}"
printf 'Extra index records: %d\n' "${#extra[@]}"

for message in "${duplicates[@]}"; do
    printf 'duplicate: %s\n' "$message"
done
for message in "${missing[@]}"; do
    printf 'missing: %s\n' "$message"
done
for message in "${outdated[@]}"; do
    printf 'outdated: %s\n' "$message"
done
for message in "${extra[@]}"; do
    printf 'extra: %s\n' "$message"
done

(( ${#duplicates[@]} == 0 && ${#missing[@]} == 0 && ${#outdated[@]} == 0 ))
