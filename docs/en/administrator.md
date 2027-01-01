# Administrator

**English** | [Deutsch](../de/administrator.md)

[Home](../../README.md) | [Overview](README.md) | **Administrator** | [Developer](developer.md) | [Licenses](licenses.md)

This page describes how to run the image on a Linux server with Podman and systemd (Quadlet). The templates are in the
[deploy](../../deploy) folder.

- [Requirements](#requirements)
- [Installation](#installation)
- [Access and reverse proxy](#access-and-reverse-proxy)
- [Configuration](#configuration)
- [Updates](#updates)
- [Troubleshooting](#troubleshooting)
- [Known limitations](#known-limitations)

## Requirements

- Linux on x86_64 with Podman (Quadlet) and systemd
- Reverse proxy with TLS, for example Caddy

The examples use `server.example.org` for the server and the subpath `/olivetin/` that is built into the image.

## Installation

1. Create the folder for the configuration: `sudo install -d -m 0750 -o 1000 -g 1000 /srv/olivetin/config`
2. Create `/srv/olivetin/config/config.yaml`, see [Configuration](#configuration). The folder replaces `/config` of the image, so
   the example configuration of the image is not used.
3. Copy `deploy/olivetin.container` to `/etc/containers/systemd/olivetin.container`.
4. Start: `sudo systemctl daemon-reload && sudo systemctl start olivetin.service`
5. Set up the reverse proxy, see [Access and reverse proxy](#access-and-reverse-proxy).
6. Open `https://server.example.org/olivetin/`.

## Access and reverse proxy

| Port in the container | Service | Note |
|---|---|---|
| 1337 | Web interface, API, `/readyz`, `/webhooks` | only expose through the reverse proxy |

The Quadlet template publishes the port on `127.0.0.1` only. TLS and reachability via IPv4 and IPv6 are handled by the reverse
proxy. OliveTin has no login of its own in this setup. Protect the path in the reverse proxy, for example with `forward_auth` to an
identity provider.

The reverse proxy must:

1. remove the subpath before forwarding (OliveTin itself runs at `/`),
2. redirect the address without a trailing slash.

Example for Caddy, identical to `deploy/olivetin.caddyfile`:

```caddy
handle /olivetin {
	redir * /olivetin/ 308
}

handle_path /olivetin/* {
	reverse_proxy 127.0.0.1:1337
}
```

Notes:

- The web interface only works below the built-in subpath. Opened directly at `http://<host>:1337/`, it does not load, because
  it looks for its files and the API below `/olivetin/`. Server endpoints such as `/readyz`, `/webhooks` and `/api/...` remain
  reachable without the subpath at the container port.
- With `handle_path`, `/olivetin/webhooks` and `/olivetin/api/...` are also reachable, with the same protection as the web
  interface. Webhooks that have to work without a login get a separate, targeted route to `/webhooks` of the container.
- The output of running actions arrives as a Connect stream over normal HTTP. OliveTin 3k does not need websockets.

## Configuration

OliveTin reads `/config/config.yaml`. All options are described in the [OliveTin documentation](https://docs.olivetin.app/). A
minimal example:

```yaml
actions:
  - title: Say hello
    shell: echo "Hello"
```

Restart the service after a change: `sudo systemctl restart olivetin.service`.

Write your own paths in the configuration **relative**, without a leading `/`. For example, an icon is written as
`<img src = "custom-webui/icons/backup.png" />`. The web interface sets `<base href="/olivetin/">`, so relative paths end up below
the subpath. Absolute paths such as `/custom-webui/...` bypass it.

## Updates

- With `AutoUpdate=registry` in the Quadlet, `podman auto-update` picks up new images and restarts the container.
- A new image is only published when something has changed: a new OliveTin version, a new official image of the same version
  or a change to the recipe of this repository.
- To pin a version, enter a tag such as `3000.24.3` instead of `latest` in the Quadlet.
- Every published image has a signed attestation. It proves which workflow and which commit the image was built from. It can be
  checked with the [GitHub CLI](https://cli.github.com/):

  ```bash
  gh attestation verify oci://ghcr.io/open-streamserver/olivetin-image:latest --repo open-streamserver/olivetin-image
  ```

## Troubleshooting

| Symptom | Cause and solution |
|---|---|
| Blank page or only the logo | The reverse proxy does not remove the subpath, or the page was opened at a different path. Use `handle_path`, not `handle`, and open `https://server.example.org/olivetin/`. |
| 404 at `/olivetin` without a slash | The redirect to `/olivetin/` is missing in the reverse proxy. |
| Icons or own files are missing | The configuration uses absolute paths such as `/custom-webui/...`. Write them relative, see [Configuration](#configuration). |
| Container does not start | Check `sudo journalctl -u olivetin.service`. The usual cause is an error in `config.yaml` or a folder that UID 1000 cannot read. |

Show the version and the subpath of an image:

```bash
sudo podman image inspect ghcr.io/open-streamserver/olivetin-image:latest \
  --format '{{ index .Labels "io.github.open-streamserver.olivetin.version" }} {{ index .Labels "io.github.open-streamserver.base-path" }}'
```

## Known limitations

- The subpath is fixed in the image. Another subpath requires an own build, see
  [Developer: Other subpath](developer.md#other-subpath).
- Login via OAuth2 in OliveTin itself does not fit the subpath: after the login, the OliveTin server redirects to `/`. The link to
  the login page is adjusted, the redirect of the server is not.
