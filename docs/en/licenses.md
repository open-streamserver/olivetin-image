# Licenses

**English** | [Deutsch](../de/licenses.md)

[Home](../../README.md) | [Overview](README.md) | [Administrator](administrator.md) | [Developer](developer.md) | **Licenses**

## Files of this repository

The Dockerfile, scripts, workflows and documentation are licensed under the [MIT License](../../LICENSE).

Exception: the files in `patches/` are changes to OliveTin. They are licensed under the GNU Affero General Public License version 3
like OliveTin itself, see [licenses/OliveTin.txt](../../licenses/OliveTin.txt).

## Programs in the image

The image consists of the official OliveTin image of the same version and a rebuilt web interface. Each program keeps its own
license, the MIT License of this repository does not apply to them.

| Component | License |
|---|---|
| OliveTin (server and web interface) | AGPL-3.0 |
| npm packages bundled into the web interface (Vue, Connect, protobuf and others) | MIT, Apache-2.0, BSD, ISC |
| femtocrank (style framework of the web interface) | AGPL-3.0 |
| Fedora base system and packages of the official image (OpenSSH, Git, jq, kubectl, Apprise and others) | Mostly GPL, LGPL, MIT, BSD and Apache-2.0 |
| Docker CLI and Compose plugin (copied by the official image) | Apache-2.0 |

This table is an overview. The license texts in the image are authoritative:

| Path in the image | Content |
|---|---|
| `/usr/share/doc/olivetin-image/licenses/OliveTin.txt` | License of OliveTin |
| `/usr/share/doc/olivetin-image/webui-licenses.md` | Licenses of the npm packages bundled into the web interface |
| `/usr/share/licenses/<package>/` | Licenses of the Fedora packages |
| `/usr/share/doc/olivetin-image/` | `LICENSE`, `NOTICE` and `sources.tsv` of this image |

## Source code

The image contains the complete, unmodified source code of its OliveTin version and the patches applied to the web interface:

```bash
docker create --name olivetin-source ghcr.io/open-streamserver/olivetin-image:latest
docker cp olivetin-source:/usr/share/doc/olivetin-image/source ./olivetin-source
docker rm olivetin-source
```

`olivetin-<version>.tar.xz` is the source code of the OliveTin release tag, `patches/` contains the changes. The web interface in
the image is built from both with the commands in the [Dockerfile](../../Dockerfile). The OliveTin server in the image is built by
the OliveTin project from the same source code; its Go modules are listed in `service/go.mod`.

In addition, the image contains a list of all components with their exact version and the address of the corresponding source
code:

```bash
docker run --rm --entrypoint cat ghcr.io/open-streamserver/olivetin-image:latest \
  /usr/share/doc/olivetin-image/sources.tsv
```

The source packages of Fedora are available on the build server of the Fedora Project, the npm packages in the npm registry, the
Docker CLI and Compose on GitHub. If a source is not available at the given address, please open an
[issue](https://github.com/open-streamserver/olivetin-image/issues).

## Changes to third-party programs

The official OliveTin image is used unchanged, with one exception: the web interface in `/var/www/olivetin/` is removed and replaced
by a build from the source code of the same version. `patches/0001-base-path.patch` changes the API address, the router base,
`<base href>` and the paths to themes and `custom-webui`, so that the web interface works below a fixed subpath.

## Trademarks

OliveTin is the name of the OliveTin project by James Read. Fedora is a trademark of Red Hat, LLC. Docker is a trademark of Docker,
Inc. All other trademarks belong to their respective owners.

This is an independent community project. It is not affiliated with, endorsed by or sponsored by the OliveTin project or any of these
companies. Official OliveTin images are available at [github.com/OliveTin/OliveTin](https://github.com/OliveTin/OliveTin).
