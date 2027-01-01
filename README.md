# olivetin-image
[![Build image](https://github.com/open-streamserver/olivetin-image/actions/workflows/build.yml/badge.svg)](https://github.com/open-streamserver/olivetin-image/actions/workflows/build.yml)

**English** – A container image of [OliveTin](https://github.com/OliveTin/OliveTin) whose web interface runs below a fixed subpath, `/olivetin/` by default. OliveTin 3k itself only works at the root of a domain. The server is the unchanged official image; only the web interface is rebuilt with the subpath.
→ [Documentation in English](docs/en/README.md)

**Deutsch** – Ein Container-Image von [OliveTin](https://github.com/OliveTin/OliveTin), dessen Weboberfläche unter einem festen Unterpfad läuft, standardmäßig `/olivetin/`. OliveTin 3k selbst funktioniert nur an der Wurzel einer Domain. Der Server ist das unveränderte offizielle Image, nur die Weboberfläche wird mit dem Unterpfad neu gebaut.
→ [Dokumentation auf Deutsch](docs/de/README.md)

```caddy
handle /olivetin {
	redir * /olivetin/ 308
}

handle_path /olivetin/* {
	reverse_proxy 127.0.0.1:1337
}
```

| Image | Tags |
|---|---|
| `ghcr.io/open-streamserver/olivetin-image` | `latest`, `<OliveTin version>` (e.g. `3000.24.3`) |

## License / Lizenz

The files of this repository are licensed under the [MIT License](LICENSE), except for the patches in `patches/`, which are licensed under the AGPL-3.0 like OliveTin. The programs in the image keep their own licenses, see [Licenses](docs/en/licenses.md).

Die Dateien dieses Repositorys stehen unter der [MIT-Lizenz](LICENSE), ausgenommen die Patches in `patches/`, die wie OliveTin unter der AGPL-3.0 stehen. Die Programme im Image behalten ihre eigenen Lizenzen, siehe [Lizenzen](docs/de/licenses.md).

This is an independent community project, not affiliated with, endorsed by or sponsored by the OliveTin project.
