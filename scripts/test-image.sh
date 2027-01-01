#!/usr/bin/env bash
# Tests a built image before it is published.
#
# Usage:
#   scripts/test-image.sh <image> [base-path]
#
#   <image>      local image, e.g. candidate:latest
#   [base-path]  subpath of the web interface, default: label
#                io.github.open-streamserver.base-path of the image
#
# Checks:
#   1. The container starts, /readyz answers with 200, it runs as UID 1000.
#   2. /var/www/olivetin/index.html only contains paths below the subpath or relative
#      paths, <base href> is the subpath.
#   3. The bundles in /var/www/olivetin/assets/ contain no absolute paths to server routes
#      (API address, custom-webui, theme.css, oauth, assets).
#   4. Caddy in front with prefix stripping (handle_path): start page, an asset, theme.css,
#      a sub page and the API call Init work below the subpath.
#   5. License texts, sources.tsv and the source archive are in the image, the web root
#      contains no build leftovers.
#
# Needs the Docker CLI (Docker or Podman), curl and jq. The HTTP checks run with
# "docker exec" inside the container, so the caller needs no network access to it.
#
# Environment:
#   CADDY_IMAGE    default docker.io/library/caddy:2-alpine
#   READY_TIMEOUT  seconds until /readyz must answer, default 60

# ok and bad always succeed, so "test && ok … || bad …" is safe in this script.
# shellcheck disable=SC2015
set -euo pipefail

image="${1:-}"
[[ -n "$image" ]] || { echo "Usage: $0 <image> [base-path]" >&2; exit 2; }
CADDY_IMAGE="${CADDY_IMAGE:-docker.io/library/caddy:2-alpine}"
READY_TIMEOUT="${READY_TIMEOUT:-60}"
readonly DOC=/usr/share/doc/olivetin-image

base="${2:-}"
if [[ -z "$base" ]]; then
  base="$(docker image inspect -f '{{ index .Config.Labels "io.github.open-streamserver.base-path" }}' "$image")"
fi
[[ "$base" == /* && "$base" == */ ]] \
  || { echo "ERROR: base path '$base' is invalid (must start and end with /)." >&2; exit 2; }

name="olivetin-test-$$-$RANDOM"
work="$(mktemp -d)"
cleanup() {
  docker rm -f "$name-caddy" "$name" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

failures=0
ok() { echo "  ok:    $*"; }
bad() { echo "  ERROR: $*" >&2; failures=$((failures + 1)); }
section() { echo; echo "== $*"; }
indent() { sed 's/^/         /'; }

in_ct() { docker exec "$name" "$@"; }
# http_status URL [curl options …] -> HTTP status (000 = no connection);
# body in $work/body, headers in $work/headers. curl runs inside the OliveTin container.
http_status() {
  local url="$1" status; shift
  status="$(in_ct curl -sS -o /tmp/test-body -D /tmp/test-headers -w '%{http_code}' "$@" "$url" 2>/dev/null || true)"
  in_ct cat /tmp/test-body >"$work/body" 2>/dev/null || : >"$work/body"
  { in_ct cat /tmp/test-headers 2>/dev/null || true; } | tr -d '\r' >"$work/headers"
  echo "${status:-000}"
}

# ---------------------------------------------------------------- 1. Start

section "1. Start and /readyz"
docker run -d --name "$name" "$image" >/dev/null

ready=false
for ((i = 0; i < READY_TIMEOUT; i++)); do
  if [[ "$(docker inspect -f '{{.State.Running}}' "$name" 2>/dev/null)" != true ]]; then
    break
  fi
  if in_ct curl -fsS -o /dev/null http://127.0.0.1:1337/readyz 2>/dev/null; then
    ready=true
    break
  fi
  sleep 1
done
if [[ "$ready" != true ]]; then
  bad "/readyz does not answer with 200 (after $READY_TIMEOUT s, or the container stopped). Log:"
  docker logs "$name" 2>&1 | tail -n 50 >&2 || true
  exit 1
fi
ok "/readyz answers with 200"

uid="$(in_ct id -u)"
[[ "$uid" == 1000 ]] && ok "runs as UID 1000" || bad "runs as UID $uid, expected 1000"

# ---------------------------------------------------------------- 2. index.html

section "2. index.html"
in_ct cat /var/www/olivetin/index.html >"$work/index.html"

base_href="$(grep -oE '<base[^>]*>' "$work/index.html" | sed -nE 's/.*href\s*=\s*"([^"]*)".*/\1/p' | head -n1)"
[[ "$base_href" == "$base" ]] && ok "<base href=\"$base\">" || bad "<base href=\"$base_href\">, expected \"$base\""

refs=0
while read -r value; do
  refs=$((refs + 1))
  case "$value" in
    "$base"*) ;;
    /* | *://*) bad "index.html refers to $value (not below $base)" ;;
    *) ;; # relative
  esac
done < <(grep -oE '(src|href)\s*=\s*"[^"]*"' "$work/index.html" | sed -E 's/^[a-z]+\s*=\s*"(.*)"$/\1/')
((refs > 0)) && ok "$refs paths in index.html checked" || bad "no src/href found in index.html"

script_src="$(grep -oE '<script[^>]*type="module"[^>]*src="[^"]*"' "$work/index.html" | sed -E 's/.*src="([^"]*)"/\1/' | head -n1)"
[[ "$script_src" == "$base"assets/*.js ]] && ok "main bundle $script_src" || bad "main bundle '$script_src' is not below ${base}assets/"

# ---------------------------------------------------------------- 3. Bundles

section "3. Bundles"
in_ct sh -c 'cat /var/www/olivetin/assets/*.js' >"$work/bundles.js"
in_ct sh -c 'cat /var/www/olivetin/assets/*.css' >"$work/bundles.css"

# The minifier often writes strings with backticks, so all three quote characters count.
if grep -qE "location\.host\s*\+\s*[\"'\`]/api/" "$work/bundles.js"; then
  bad "API address location.host + \"/api/\" is still in the bundle"
else
  ok "no API address location.host + \"/api/\""
fi
if hits="$(grep -oE "[\"'\`]/(api|custom-webui|theme\.css|oauth|assets)[/\"'\`?]" "$work/bundles.js" | sort | uniq -c)"; then
  bad "absolute paths in the bundles:"; indent <<<"$hits" >&2
else
  ok "no absolute paths to server routes in the bundles"
fi
grep -qF "${base}api/" "$work/bundles.js" && ok "API address ${base}api/ in the bundle" || bad "API address ${base}api/ missing in the bundle"

css_bad="$(grep -oE 'url\(\s*["'\'']?/[^)]*\)' "$work/bundles.css" | grep -vF "url($base" | grep -vF "url(\"$base" | grep -vF "url('$base" || true)"
[[ -z "$css_bad" ]] && ok "no absolute url() outside $base in the CSS" || { bad "absolute url() in the CSS:"; indent <<<"$css_bad" >&2; }

# ---------------------------------------------------------------- 4. Reverse proxy

section "4. Caddy with prefix stripping"
if [[ "$base" == / ]]; then
  ok "skipped (no subpath)"
else
  caddyfile="$(cat <<EOF
{
	admin off
	auto_https off
}
:8080 {
	handle ${base%/} {
		redir * $base 308
	}
	handle_path $base* {
		reverse_proxy 127.0.0.1:1337
	}
}
EOF
)"
  # Caddy shares the network with the OliveTin container (like localhost on a server).
  docker run -d --name "$name-caddy" --network "container:$name" -e "CADDYFILE=$caddyfile" \
    "$CADDY_IMAGE" sh -c 'printf "%s\n" "$CADDYFILE" >/tmp/Caddyfile && exec caddy run --config /tmp/Caddyfile --adapter caddyfile' >/dev/null

  proxy="http://127.0.0.1:8080"
  up=false
  for ((i = 0; i < 30; i++)); do
    if in_ct curl -sS -o /dev/null "$proxy/" 2>/dev/null; then up=true; break; fi
    sleep 1
  done
  if [[ "$up" != true ]]; then
    bad "Caddy does not answer. Log:"
    docker logs "$name-caddy" 2>&1 | tail -n 30 >&2 || true
  else
    status="$(http_status "$proxy${base%/}")"
    location="$(sed -n 's/^[Ll]ocation: *//p' "$work/headers")"
    [[ "$status" == 308 && "$location" == "$base" ]] && ok "GET ${base%/} -> 308 $base" \
      || bad "GET ${base%/} -> $status $location"

    status="$(http_status "$proxy$base")"
    if [[ "$status" == 200 ]] && grep -qE "<base[^>]*href\s*=\s*\"$base\"" "$work/body"; then
      ok "GET $base -> 200, web interface with <base href=\"$base\">"
    else
      bad "GET $base -> $status"
    fi

    status="$(http_status "$proxy$script_src")"
    ctype="$(sed -n 's/^[Cc]ontent-[Tt]ype: *//p' "$work/headers")"
    [[ "$status" == 200 && "$ctype" == *javascript* ]] && ok "GET $script_src -> 200 ($ctype)" \
      || bad "GET $script_src -> $status ($ctype)"

    status="$(http_status "$proxy${base}theme.css")"
    [[ "$status" == 200 ]] && ok "GET ${base}theme.css -> 200" || bad "GET ${base}theme.css -> $status"

    status="$(http_status "$proxy${base}logs")"
    if [[ "$status" == 200 ]] && grep -qF "$script_src" "$work/body"; then
      ok "GET ${base}logs -> 200, web interface"
    else
      bad "GET ${base}logs -> $status"
    fi

    init="${base}api/olivetin.api.v1.OliveTinApiService/Init"
    status="$(http_status "$proxy$init" -X POST -H 'Content-Type: application/json' --data '{}')"
    if [[ "$status" == 200 ]] && jq -e 'type == "object"' "$work/body" >/dev/null 2>&1; then
      ok "POST $init -> 200, JSON"
    else
      bad "POST $init -> $status: $(head -c 300 "$work/body")"
    fi
  fi
fi

# ---------------------------------------------------------------- 5. Licenses and sources

section "5. Licenses and sources"
for f in LICENSE NOTICE licenses/OliveTin.txt webui-licenses.md sources.tsv; do
  in_ct test -s "$DOC/$f" && ok "$DOC/$f" || bad "$DOC/$f is missing or empty"
done
archives="$(in_ct sh -c "ls $DOC/source/olivetin-*.tar.xz 2>/dev/null" || true)"
[[ -n "$archives" ]] && ok "source archive $archives" || bad "source archive missing in $DOC/source/"
patches="$(in_ct sh -c "ls $DOC/source/patches/*.patch 2>/dev/null | wc -l" || echo 0)"
((patches > 0)) && ok "$patches patch(es) in $DOC/source/patches/" || bad "patches missing in $DOC/source/patches/"

in_ct cat "$DOC/sources.tsv" >"$work/sources.tsv" 2>/dev/null || : >"$work/sources.tsv"
rows=$(($(wc -l <"$work/sources.tsv") - 1))
grep -q $'^olivetin\t' "$work/sources.tsv" && grep -q $'^npm:vue\t' "$work/sources.tsv" \
  && ok "sources.tsv with $rows components" || bad "sources.tsv lacks olivetin or npm:vue ($rows components)"

if in_ct test -e /var/www/olivetin/.vite; then
  bad "/var/www/olivetin/.vite exists (build leftover in the web root)"
else
  ok "no build leftovers in the web root"
fi

echo
if ((failures > 0)); then
  echo "$failures check(s) failed, the image is not published." >&2
  exit 1
fi
echo "All checks passed."
