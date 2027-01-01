#!/bin/bash
# Writes /usr/share/doc/olivetin-image/sources.tsv: every component of the image with its
# exact version and the address of the corresponding source code. Runs at the end of the
# image build, in the finished image, as root.
#
#   RPM packages of the base image      from the RPM database
#   Docker CLI and Compose plugin       from their version output (the base image copies
#                                       the binaries without their packages)
#   OliveTin, npm packages of the       from the *.tsv files that scripts/fetch-source.sh
#   web interface                       and the build stage put into the given folder
#
# Usage: write-sources.sh <folder with *.tsv files>
# DOC_DIR can be overridden for tests.
set -euo pipefail
export LC_ALL=C.UTF-8

extra="${1:?Usage: $0 <folder with *.tsv files>}"
DOC_DIR="${DOC_DIR:-/usr/share/doc/olivetin-image}"
mkdir -p "$DOC_DIR"
out="$DOC_DIR/sources.tsv"

# Fedora keeps the source package of every build on its build server:
# packages/<name>/<version>/<release>/src/<name>-<version>-<release>.src.rpm
rpm_sources() {
    local name version srpm vendor url s release rest srcname srcversion
    while IFS=$'\t' read -r name version srpm vendor url; do
        [[ $name == gpg-pubkey* ]] && continue
        if [[ $srpm == *.src.rpm && $vendor == *"Fedora Project"* ]]; then
            s="${srpm%.src.rpm}"
            release="${s##*-}"
            rest="${s%-*}"
            srcversion="${rest##*-}"
            srcname="${rest%-*}"
            url="https://kojipkgs.fedoraproject.org/packages/$srcname/$srcversion/$release/src/$srpm"
        fi
        printf '%s\t%s\t%s\n' "$name" "$version" "$url"
    done < <(rpm -qa --qf '%{NAME}.%{ARCH}\t%{VERSION}-%{RELEASE}\t%{SOURCERPM}\t%{VENDOR}\t%{URL}\n' | sort)
}

docker_sources() {
    local v
    if [[ -x /usr/bin/docker ]]; then
        v="$(/usr/bin/docker --version 2>/dev/null || true)"
        if [[ $v =~ version\ ([0-9]+\.[0-9]+\.[0-9]+) ]]; then
            printf 'docker-cli\t%s\thttps://github.com/docker/cli/tree/v%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[1]}"
        else
            echo "ERROR: version of /usr/bin/docker not found (got '$v')" >&2
            return 1
        fi
    fi
    if [[ -x /usr/libexec/docker/cli-plugins/docker-compose ]]; then
        v="$(/usr/libexec/docker/cli-plugins/docker-compose version 2>/dev/null || true)"
        if [[ $v =~ v?([0-9]+\.[0-9]+\.[0-9]+) ]]; then
            printf 'docker-compose\t%s\thttps://github.com/docker/compose/tree/v%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[1]}"
        else
            echo "ERROR: version of docker-compose not found (got '$v')" >&2
            return 1
        fi
    fi
}

command -v rpm >/dev/null || { echo "ERROR: rpm not found in the base image" >&2; exit 1; }

shopt -s nullglob globstar
tsv_files=("$extra"/**/*.tsv)
((${#tsv_files[@]} > 0)) || { echo "ERROR: no *.tsv files in $extra" >&2; exit 1; }

{
    printf 'component\tversion\tsource\n'
    rpm_sources
    docker_sources
    cat "${tsv_files[@]}"
} > "$out"

echo "sources.tsv: $(($(wc -l < "$out") - 1)) components"

# Every component needs an address (https://…) or a file in this image (/usr/share/doc/…).
bad=0
while IFS=$'\t' read -r component version source; do
    [[ $source == http://* || $source == https://* || $source == /usr/share/doc/olivetin-image/* ]] && continue
    echo "  $component $version" >&2
    bad=1
done < <(tail -n +2 "$out")
if ((bad)); then
    echo "ERROR: no source address for the components above" >&2
    exit 1
fi
