# syntax=docker/dockerfile:1
#
# OliveTin (https://github.com/OliveTin/OliveTin) with the web interface built in below a
# fixed subpath.
#
# The Go server is not rebuilt: the base is the official image of the same version. Only
# the web interface is rebuilt, from the patched sources in ./src, which
# scripts/fetch-source.sh prepares before the build.
#
# The workflow passes OLIVETIN_IMAGE with a fixed digest (…:<version>@sha256:…), so that
# exactly the base image is built that was checked before.

ARG OLIVETIN_IMAGE=ghcr.io/olivetin/olivetin:latest
# Same Node.js version as the upstream CI
ARG NODE_IMAGE=docker.io/library/node:22-alpine

# --------------------------------------------------------------------------- web interface
FROM ${NODE_IMAGE} AS webui

# Subpath of the web interface in the browser. Must start and end with "/". Fixed in the
# image, it cannot be changed at runtime.
ARG OLIVETIN_BASE_PATH=/olivetin/

RUN set -eu; \
    if ! printf '%s' "${OLIVETIN_BASE_PATH}" | grep -Eqx '/([A-Za-z0-9._~-]+/)*'; then \
      echo "ERROR: OLIVETIN_BASE_PATH='${OLIVETIN_BASE_PATH}' is invalid." >&2; \
      echo "       It must start and end with /, with letters, digits and . _ ~ - in between" >&2; \
      echo "       (e.g. /olivetin/ or /tools/olivetin/)." >&2; \
      exit 1; \
    fi

WORKDIR /build/frontend

# Dependencies first (own layer as long as package*.json do not change).
# --ignore-scripts: install scripts of third-party packages are not needed for the build.
COPY src/frontend/package.json src/frontend/package-lock.json ./
RUN npm ci --ignore-scripts --no-audit --no-fund \
 && npm cache clean --force

# The frontend imports the translations from ../lang/generated (committed upstream).
COPY src/lang/generated/ /build/lang/generated/
COPY src/frontend/ ./
COPY webui/ /build/webui/

# Same as "make webui-dist" upstream, with --base. The wrapper configuration adds the
# license texts of the bundled packages, which are moved out of the web root afterwards.
RUN npx vite build --config /build/webui/vite.image.config.mjs --base="${OLIVETIN_BASE_PATH}" \
 && mkdir -p /build/doc /build/sources \
 && mv dist/.vite/license.md /build/doc/webui-licenses.md \
 && rm -rf dist/.vite \
 && node /build/webui/npm-sources.mjs package-lock.json > /build/sources/npm.tsv

# --------------------------------------------------------------------------- runtime
FROM ${OLIVETIN_IMAGE}

ARG OLIVETIN_BASE_PATH=/olivetin/

# Replace the bundled web interface completely. User (olivetin, UID 1000), entrypoint,
# EXPOSE 1337, VOLUME /config and HEALTHCHECK (/readyz) stay as in the base image.
USER root
RUN find /var/www/olivetin -mindepth 1 -delete
COPY --from=webui /build/frontend/dist/ /var/www/olivetin/

# Licenses and source code, see NOTICE
COPY LICENSE NOTICE /usr/share/doc/olivetin-image/
COPY licenses/ /usr/share/doc/olivetin-image/licenses/
COPY patches/ /usr/share/doc/olivetin-image/source/patches/
COPY src/source/ /usr/share/doc/olivetin-image/source/
COPY --from=webui /build/doc/ /usr/share/doc/olivetin-image/
RUN --mount=type=bind,source=scripts/write-sources.sh,target=/tmp/write-sources.sh \
    --mount=type=bind,source=src/sources,target=/tmp/sources/olivetin \
    --mount=type=bind,from=webui,source=/build/sources,target=/tmp/sources/webui \
    bash /tmp/write-sources.sh /tmp/sources

USER olivetin

LABEL io.github.open-streamserver.base-path="${OLIVETIN_BASE_PATH}"
