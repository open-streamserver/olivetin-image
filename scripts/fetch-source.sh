#!/usr/bin/env bash
# Prepares the build context in ./src for one OliveTin version:
#
#   src/frontend/, src/lang/generated/  patched sources of the web interface (build input)
#   src/source/olivetin-<version>.tar.xz  complete, unmodified source code of that version
#                                         (copied into the image, see NOTICE)
#   src/sources/olivetin.tsv            lines for sources.tsv in the image
#   src/source.env                      version and commit
#
# The patches in patches/ are applied in order. Afterwards the frontend must not contain
# absolute paths to server routes any more; otherwise the script stops, so that no image is
# published whose web interface partly misses the subpath.
#
# Usage:
#   scripts/fetch-source.sh <version> [commit]
#
#   <version>  OliveTin release tag, e.g. 3000.24.3
#   [commit]   expected commit of the tag; the script stops if the tag points elsewhere
#
# UPSTREAM_REPO can be overridden (default https://github.com/OliveTin/OliveTin.git).
set -euo pipefail

UPSTREAM_REPO="${UPSTREAM_REPO:-https://github.com/OliveTin/OliveTin.git}"
version="${1:-}"
expected_commit="${2:-}"
[[ -n "$version" ]] || { echo "Usage: $0 <version> [commit]" >&2; exit 2; }
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "ERROR: '$version' is not a release tag like 3000.24.3" >&2; exit 2; }

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo_root"

# Separate bare repository: works in a shallow checkout and does not touch the repository
# of this project.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
git init --quiet --bare "$work/git"
git_up() { git --git-dir="$work/git" "$@"; }

echo "Fetching OliveTin $version from $UPSTREAM_REPO ..."
git_up fetch --quiet --depth 1 --no-tags "$UPSTREAM_REPO" "refs/tags/$version:refs/tags/$version"
commit="$(git_up rev-parse "refs/tags/$version^{commit}")"
if [[ -n "$expected_commit" && "$commit" != "$expected_commit" ]]; then
  echo "ERROR: tag $version points to $commit, expected $expected_commit." >&2
  exit 1
fi

rm -rf src
mkdir -p src/source src/sources
git_up archive --format=tar "$commit" frontend lang/generated | tar -x -C src

[[ -f src/frontend/package.json && -f src/frontend/package-lock.json && -f src/frontend/main.js \
  && -f src/frontend/index.html && -f src/frontend/vite.config.mjs && -d src/lang/generated ]] \
  || { echo "ERROR: $version does not look like OliveTin 3k (frontend/ or lang/generated/ missing)." >&2; exit 1; }

archive="olivetin-$version.tar.xz"
git_up archive --format=tar --prefix="olivetin-$version/" "$commit" | xz -T0 -6 > "src/source/$archive"

shopt -s nullglob
for patch in patches/*.patch; do
  if ! git apply --directory=src --whitespace=nowarn "$patch"; then
    echo "ERROR: $patch does not apply to OliveTin $version ($commit)." >&2
    echo "       The patch has to be adapted to the new upstream version, see docs/en/developer.md." >&2
    exit 1
  fi
  echo "Applied: $patch"
done

readonly ABS_PATH_RE="['\"\`]/(api|custom-webui|theme|oauth|assets|webhooks|readyz)"
indent() { sed "s/^/       $1/"; }
fail=0
if hits="$(cd src/frontend && grep -rnE "$ABS_PATH_RE" main.js js resources \
  --include='*.js' --include='*.mjs' --include='*.vue' --exclude='*.test.*')"; then
  echo "ERROR: absolute paths in the frontend after patching:" >&2
  indent frontend/ <<<"$hits" >&2
  fail=1
fi
if hits="$(cd src/frontend && grep -rnE 'createWebHistory\(\s*\)' resources)"; then
  echo "ERROR: router without base (createWebHistory()):" >&2
  indent frontend/ <<<"$hits" >&2
  fail=1
fi
if hits="$(grep -nE '<base[^>]*href\s*=\s*"/"' src/frontend/index.html)"; then
  echo "ERROR: frontend/index.html sets <base href=\"/\">:" >&2
  indent '' <<<"$hits" >&2
  fail=1
fi
if ((fail)); then
  echo "       patches/0001-base-path.patch has to be extended, see docs/en/developer.md." >&2
  exit 1
fi
echo "No absolute paths left in the frontend."

doc=/usr/share/doc/olivetin-image/source
{
  printf 'olivetin\t%s\t%s/%s\n' "$version" "$doc" "$archive"
  printf 'olivetin-upstream\t%s\thttps://github.com/OliveTin/OliveTin/tree/%s\n' "$version" "$commit"
  printf 'olivetin-webui-patches\t%s\t%s/patches/\n' "$version" "$doc"
} > src/sources/olivetin.tsv

cat > src/source.env <<EOF
OLIVETIN_VERSION=$version
OLIVETIN_COMMIT=$commit
EOF

echo "OliveTin $version ($commit) prepared in src/."
