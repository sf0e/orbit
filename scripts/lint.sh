#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: scripts/lint.sh SPKBUILD [SPKBUILD...]

Check SPKBUILD files against Orbit's recipe rules. This validates structure
only; it does not prove that versions, URLs, checksums or dependencies are
correct.
USAGE
}

(( $# > 0 )) || { usage >&2; exit 2; }
case $1 in
    -h|--help) usage; exit 0 ;;
esac

repo_root=$(cd "$(dirname "$0")/.." && pwd)
status=0

for recipe in "$@"; do
    [[ -f $recipe ]] || { echo "lint: no such file: $recipe" >&2; status=1; continue; }
    relative=${recipe#"$repo_root"/}
    errors=()

    if ! bash -n "$recipe" 2>/dev/null; then
        echo "lint: $relative: bash syntax error" >&2
        status=1
        continue
    fi

    for field in name version release arch description license upstream_url; do
        count=$(grep -c "^${field}=" "$recipe" || true)
        [[ $count -eq 1 ]] || errors+=("expected exactly one ${field}= assignment (found $count)")
    done

    mapfile -t names < <(sed -n 's/^name=//p' "$recipe" | tr -d "\"'" || true)
    mapfile -t versions < <(sed -n 's/^version=//p' "$recipe" | tr -d "\"'" || true)
    mapfile -t releases < <(sed -n 's/^release=//p' "$recipe" | tr -d "\"'" || true)
    mapfile -t arches < <(sed -n 's/^arch=//p' "$recipe" | tr -d "\"'" || true)
    mapfile -t descriptions < <(sed -n 's/^description=//p' "$recipe" | tr -d "\"'" || true)
    mapfile -t licenses < <(sed -n 's/^license=//p' "$recipe" | tr -d "\"'" || true)
    mapfile -t urls < <(sed -n 's/^upstream_url=//p' "$recipe" | tr -d "\"'" || true)

    for value in "${names[@]}" "${versions[@]}" "${releases[@]}" "${arches[@]}" "${descriptions[@]}" "${licenses[@]}" "${urls[@]}"; do
        [[ -n $value ]] || errors+=("required metadata field is empty")
    done

    [[ ${names[0]:-} =~ ^[a-z0-9][a-z0-9+._-]*$ ]] || errors+=("name must be lowercase and recipe-safe")
    [[ ${releases[0]:-} =~ ^[1-9][0-9]*$ ]] || errors+=("release must be a positive integer")
    [[ ${arches[0]:-} == x86_64 ]] || errors+=("arch must be x86_64")
    [[ ${urls[0]:-} == https://* ]] || errors+=("upstream_url must use https://")

    folder=$(basename "$(dirname "$recipe")")
    [[ $folder == "${names[0]:-}" ]] || errors+=("folder name must match package name")

    local_source=$(sed -n 's/^local_source=//p' "$recipe" | head -n 1 | tr -d "\"'" || true)
    source_count=$(grep -c '^source=' "$recipe" || true)
    sum_count=$(grep -c '^sha256sums=' "$recipe" || true)

    if [[ $local_source == src ]]; then
        [[ $source_count -le 1 ]] || errors+=("expected at most one source= assignment (found $source_count)")
        [[ $sum_count -le 1 ]] || errors+=("expected at most one sha256sums= assignment (found $sum_count)")
        if [[ $source_count -eq 1 ]]; then
            source_items=$(awk '/^source=/{f=1} f{c+=gsub(/"[^"]+"/, "")} f && /\)/{print c+0; exit} END{if(!f) print 0}' "$recipe")
            [[ $source_items -eq 0 ]] || errors+=("local_source recipes must not declare remote sources")
        fi
        if [[ $sum_count -eq 1 ]]; then
            sum_items=$(awk '/^sha256sums=/{f=1} f{c+=gsub(/"[^"]+"/, "")} f && /\)/{print c+0; exit} END{if(!f) print 0}' "$recipe")
            [[ $sum_items -eq 0 ]] || errors+=("local_source recipes must not declare checksums")
        fi
    else
        [[ $source_count -eq 1 ]] || errors+=("expected exactly one source= assignment (found $source_count)")
        [[ $sum_count -eq 1 ]] || errors+=("expected exactly one sha256sums= assignment (found $sum_count)")
        if [[ $source_count -eq 1 && $sum_count -eq 1 ]]; then
            source_items=$(awk '/^source=/{f=1} f{c+=gsub(/"[^"]+"/, "")} f && /\)/{print c+0; exit} END{if(!f) print 0}' "$recipe")
            sum_items=$(awk '/^sha256sums=/{f=1} f{c+=gsub(/"[^"]+"/, "")} f && /\)/{print c+0; exit} END{if(!f) print 0}' "$recipe")
            [[ $source_items -gt 0 ]] || errors+=("at least one source is required")
            [[ $source_items -eq $sum_items ]] || errors+=("source and sha256sums counts differ")
        fi
    fi

    grep -q '^build()' "$recipe" || errors+=("missing build()")
    grep -q '^package()' "$recipe" || errors+=("missing package()")

    if (( ${#errors[@]} )); then
        for message in "${errors[@]}"; do
            echo "lint: $relative: $message" >&2
        done
        status=1
    else
        echo "lint: $relative: ok"
    fi
done

exit "$status"
