# Documentation

**English** | [Deutsch](../de/README.md)

[Home](../../README.md) | **Overview** | [Administrator](administrator.md) | [Developer](developer.md) | [Licenses](licenses.md)

The documentation is divided by role:

| Page | For | Contents |
|---|---|---|
| [Administrator](administrator.md) | People who run the container on a server | Installation, reverse proxy, configuration, updates, troubleshooting |
| [Developer](developer.md) | People who maintain the repository and build the image | Structure, workflow, patch, tests, other subpath |
| [Licenses](licenses.md) | People who use or redistribute the image | Licenses, source code, trademarks |

## Why this image

OliveTin 3k no longer supports subpaths. The API address, the router, `<base href>` and the paths to themes and `custom-webui`
are hard-coded to `/` in the web interface. Behind a reverse proxy, OliveTin therefore needs a domain of its own.

This image builds the web interface with a fixed subpath. The OliveTin server stays unchanged and keeps running at its root: the
reverse proxy removes the subpath before forwarding.

## Contents of the image

The image is published at `ghcr.io/open-streamserver/olivetin-image` and can be pulled without signing in. It is built for
`linux/amd64`.

| Component | Details |
|---|---|
| Base | Official OliveTin image of the same version (`ghcr.io/olivetin/olivetin:<version>`), unchanged: server, tools, user, entrypoint, health check |
| Web interface | Built from the source code of the same version with `patches/0001-base-path.patch`, subpath `/olivetin/` |
| Port | `1337/tcp` |
| User | `olivetin` (UID 1000) |
| Configuration | `/config/config.yaml`, as in the [OliveTin documentation](https://docs.olivetin.app/) |
| Licenses and source code | `/usr/share/doc/olivetin-image/`, see [Licenses](licenses.md) |

| Tag | Meaning |
|---|---|
| `latest` | Newest OliveTin version |
| `<version>`, e.g. `3000.24.3` | Exactly this OliveTin version. It is rebuilt when the official image of that version or the recipe of this repository changes. |
