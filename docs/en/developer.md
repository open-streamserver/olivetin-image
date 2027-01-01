# Developer

**English** | [Deutsch](../de/developer.md)

[Home](../../README.md) | [Overview](README.md) | [Administrator](administrator.md) | **Developer** | [Licenses](licenses.md)

- [Repository layout](#repository-layout)
- [Setup on GitHub](#setup-on-github)
- [How a build works](#how-a-build-works)
- [Tests during the build](#tests-during-the-build)
- [Adapting the patch to a new OliveTin version](#adapting-the-patch-to-a-new-olivetin-version)
- [Other subpath](#other-subpath)
- [Local build](#local-build)
- [Maintaining the documentation](#maintaining-the-documentation)

## Repository layout

```text
.github/workflows/build.yml   workflow: check, build, test, publish
Dockerfile                    builds the web interface (Node.js) and replaces it in the official image
patches/0001-base-path.patch  subpath in the frontend (API, router, <base href>, themes, custom.js, OAuth link)
scripts/fetch-source.sh       fetches OliveTin, applies the patches, checks for absolute paths, creates src/
scripts/test-image.sh         tests before publishing
scripts/write-sources.sh      writes sources.tsv in the image
webui/vite.image.config.mjs   build configuration: upstream configuration plus license file
webui/npm-sources.mjs         npm packages of the web interface for sources.tsv
deploy/                       Quadlet and Caddy templates
licenses/OliveTin.txt         license of OliveTin (AGPL-3.0)
```

The repository contains only the recipe. The source code of OliveTin is fetched from
[OliveTin/OliveTin](https://github.com/OliveTin/OliveTin) at every build and stored in the image, see
[Licenses](licenses.md#source-code). It is not mirrored into this repository: the release tags of OliveTin point to commits that
contain its own workflows, and GitHub does not accept them from `GITHUB_TOKEN`.

## Setup on GitHub

No secrets are needed: the workflow signs in with the automatically provided `GITHUB_TOKEN`.

1. Push the repository to GitHub. The first push to `main` starts the workflow **Build image**.
2. After the first successful run, make the package public: main page of the organization → **Packages** → `olivetin-image` →
   **Package settings** → **Change visibility** → **Public**.

The image name follows the repository: `ghcr.io/<owner>/<repository>`.

GitHub disables scheduled workflows in public repositories after 60 days without repository activity. They can be re-enabled on
the **Actions** tab.

## How a build works

The workflow runs daily at 04:29 UTC, on changes to the recipe on `main`, for pull requests (build and test only) and manually
(**Actions** → **Build image** → **Run workflow**).

1. **Select OliveTin version**: the newest release tag of OliveTin 3k (e.g. `3000.24.3`), or the one entered in `upstream_tag`.
   Pre-releases and the older version scheme are ignored.
2. **Get digest of the base image**: `ghcr.io/olivetin/olivetin:<version>`. OliveTin publishes it some time after the tag. Until
   then, the run ends without a build and the next run tries again.
3. **Compare with the published image**: the labels of `olivetin-image:<version>` are compared with the current state. Without a
   difference, nothing is built, because every new digest restarts containers that update automatically. `rebuild` forces a
   build.
4. **Get and patch the sources**: `scripts/fetch-source.sh` fetches the tag, checks its commit, stores the complete source code as
   `src/source/olivetin-<version>.tar.xz`, unpacks `frontend/` and `lang/generated/`, applies `patches/` and stops if absolute paths
   are left in the frontend.
5. **Build**: the Dockerfile builds the web interface with `vite build --base=/olivetin/` (Node.js 22, as in the upstream CI) and
   replaces `/var/www/olivetin/` in the official image. The base image is used with exactly the digest from step 2.
6. **Test**: `scripts/test-image.sh`, see below.
7. **Push**: tag `<version>`, and `latest` if it is the newest version. A build of an older version does not touch `latest`.
8. **Attest build provenance**: signed attestation for the pushed digest.

### Labels

| Label | Content |
|---|---|
| `org.opencontainers.image.base.digest` | Digest of the official image |
| `io.github.open-streamserver.olivetin.version` | OliveTin version |
| `io.github.open-streamserver.olivetin.commit` | Commit of the OliveTin tag |
| `io.github.open-streamserver.recipe.sha256` | Checksum of `.dockerignore`, `Dockerfile`, `LICENSE`, `NOTICE`, `licenses/`, `patches/`, `scripts/`, `webui/` |
| `io.github.open-streamserver.base-path` | Built-in subpath |

A change to one of the first four values triggers a new build.

## Tests during the build

`scripts/test-image.sh` runs before every push. If one check fails, nothing is published.

1. The container starts, `/readyz` answers with 200, it runs as UID 1000.
2. `index.html` only contains paths below `/olivetin/` or relative paths, and `<base href="/olivetin/">`.
3. The bundles contain no absolute paths to server routes (API address, `custom-webui`, `theme.css`, `oauth`, `assets`). The
   check does not depend on whether the minifier writes `"`, `'` or backticks.
4. Caddy in front with `handle_path`, as in `deploy/olivetin.caddyfile`: `GET /olivetin` (308), `GET /olivetin/`, an asset,
   `theme.css`, the sub page `/olivetin/logs` and `POST /olivetin/api/olivetin.api.v1.OliveTinApiService/Init` with `{}`.
5. License texts, `sources.tsv`, the source archive and the patches are in the image, and the web root contains no build
   leftovers.

The HTTP checks run with `docker exec` inside the container. Caddy shares the network of the OliveTin container.

## Adapting the patch to a new OliveTin version

If a build stops with "does not apply to OliveTin" or "absolute paths in the frontend after patching", the frontend has changed.
New places are found with:

```bash
cd /tmp/olivetin/frontend
grep -rnE "['\"\`]/(api|custom-webui|theme|oauth|assets|webhooks|readyz)" \
  main.js js resources --include='*.js' --include='*.mjs' --include='*.vue' --exclude='*.test.*'
```

Build every hit from `import.meta.env.BASE_URL` (the value ends with `/`), for example `'/theme.css'` becomes
`import.meta.env.BASE_URL + 'theme.css'`. Router paths such as `router.push('/')` or `<router-link to="/logs">` are relative to the
router base and stay as they are. Creating the patch again, for example for version `3000.25.0`:

```bash
git clone https://github.com/OliveTin/OliveTin.git /tmp/olivetin
cd /tmp/olivetin
git checkout 3000.25.0
git apply /path/to/olivetin-image/patches/0001-base-path.patch   # if it still applies partly: git apply --reject

# adjust the files by hand, then keep the description and append the new diff
P=/path/to/olivetin-image/patches/0001-base-path.patch
sed '/^diff --git/,$d' "$P" > /tmp/new.patch
git diff >> /tmp/new.patch
mv /tmp/new.patch "$P"
```

Check it with `scripts/fetch-source.sh 3000.25.0` and commit the patch.

## Other subpath

The subpath is a build argument:

```bash
docker buildx build --build-arg OLIVETIN_BASE_PATH=/tools/olivetin/ ...
```

It must start and end with `/`. Letters, digits and `. _ ~ -` are allowed in between, also several levels. The image stores the
value in the label `io.github.open-streamserver.base-path`, and `scripts/test-image.sh` reads it from there. The workflow always
builds with the default `/olivetin/`.

## Local build

```bash
scripts/fetch-source.sh 3000.24.3

# The base image must have the SAME version as the sources: server and web interface belong together.
docker buildx build --load -t olivetin-image:test \
  --build-arg OLIVETIN_IMAGE=ghcr.io/olivetin/olivetin:3000.24.3 .

scripts/test-image.sh olivetin-image:test
```

With Podman, `podman build` and the `podman-docker` package for the test work as well. `src/` is created by `fetch-source.sh`
and is not part of the repository.

## Maintaining the documentation

- Every page exists in `docs/de` and `docs/en` with the same file name. Changes belong in both versions.
- Links stay within one language. Only the first line of each page leads to the other language.
