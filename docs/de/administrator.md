# Administrator

[English](../en/administrator.md) | **Deutsch**

[Startseite](../../README.md) | [Übersicht](README.md) | **Administrator** | [Entwickler](developer.md) | [Lizenzen](licenses.md)

Diese Seite beschreibt den Betrieb des Images auf einem Linux-Server mit Podman und systemd (Quadlet). Die Vorlagen liegen im
Ordner [deploy](../../deploy).

- [Voraussetzungen](#voraussetzungen)
- [Installation](#installation)
- [Zugriff und Reverse Proxy](#zugriff-und-reverse-proxy)
- [Konfiguration](#konfiguration)
- [Updates](#updates)
- [Fehlersuche](#fehlersuche)
- [Bekannte Einschränkungen](#bekannte-einschränkungen)

## Voraussetzungen

- Linux auf x86_64 mit Podman (Quadlet) und systemd
- Reverse Proxy mit TLS, zum Beispiel Caddy

Die Beispiele verwenden `server.example.org` für den Server und den im Image eingebauten Unterpfad `/olivetin/`.

## Installation

1. Ordner für die Konfiguration anlegen: `sudo install -d -m 0750 -o 1000 -g 1000 /srv/olivetin/config`
2. `/srv/olivetin/config/config.yaml` anlegen, siehe [Konfiguration](#konfiguration). Der Ordner ersetzt `/config` des Images, die
   Beispielkonfiguration des Images wird also nicht verwendet.
3. `deploy/olivetin.container` nach `/etc/containers/systemd/olivetin.container` kopieren.
4. Starten: `sudo systemctl daemon-reload && sudo systemctl start olivetin.service`
5. Reverse Proxy einrichten, siehe [Zugriff und Reverse Proxy](#zugriff-und-reverse-proxy).
6. `https://server.example.org/olivetin/` öffnen.

## Zugriff und Reverse Proxy

| Port im Container | Dienst | Hinweis |
|---|---|---|
| 1337 | Weboberfläche, API, `/readyz`, `/webhooks` | nur über den Reverse Proxy freigeben |

Die Quadlet-Vorlage veröffentlicht den Port nur auf `127.0.0.1`. TLS und die Erreichbarkeit über IPv4 und IPv6 übernimmt der
Reverse Proxy. OliveTin hat in diesem Aufbau keine eigene Anmeldung. Den Pfad im Reverse Proxy schützen, zum Beispiel mit
`forward_auth` an einen Identity Provider.

Der Reverse Proxy muss:

1. den Unterpfad vor dem Weiterleiten entfernen (OliveTin selbst läuft unter `/`),
2. die Adresse ohne abschließenden Schrägstrich umleiten.

Beispiel für Caddy, identisch mit `deploy/olivetin.caddyfile`:

```caddy
handle /olivetin {
	redir * /olivetin/ 308
}

handle_path /olivetin/* {
	reverse_proxy 127.0.0.1:1337
}
```

Hinweise:

- Die Weboberfläche funktioniert nur unter dem eingebauten Unterpfad. Direkt unter `http://<host>:1337/` geöffnet, lädt sie nicht,
  weil sie ihre Dateien und die API unter `/olivetin/` sucht. Server-Endpunkte wie `/readyz`, `/webhooks` und `/api/...` sind am
  Container-Port weiterhin ohne Unterpfad erreichbar.
- Über `handle_path` sind auch `/olivetin/webhooks` und `/olivetin/api/...` erreichbar, mit demselben Schutz wie die
  Weboberfläche. Webhooks, die ohne Anmeldung funktionieren müssen, bekommen eine eigene, gezielte Route auf `/webhooks` des
  Containers.
- Die Ausgabe laufender Aktionen kommt als Connect-Stream über normales HTTP. OliveTin 3k braucht keine WebSockets.

## Konfiguration

OliveTin liest `/config/config.yaml`. Alle Optionen stehen in der [OliveTin-Dokumentation](https://docs.olivetin.app/). Ein
minimales Beispiel:

```yaml
actions:
  - title: Say hello
    shell: echo "Hello"
```

Nach einer Änderung den Dienst neu starten: `sudo systemctl restart olivetin.service`.

Eigene Pfade in der Konfiguration **relativ** schreiben, ohne führendes `/`. Ein Icon steht zum Beispiel als
`<img src = "custom-webui/icons/backup.png" />`. Die Weboberfläche setzt `<base href="/olivetin/">`, relative Pfade landen so unter
dem Unterpfad. Absolute Pfade wie `/custom-webui/...` gehen daran vorbei.

## Updates

- Mit `AutoUpdate=registry` im Quadlet holt `podman auto-update` neue Images und startet den Container neu.
- Ein neues Image erscheint nur bei einer echten Änderung: neue OliveTin-Version, neues offizielles Image derselben Version oder
  eine Änderung am Rezept dieses Repositorys.
- Um eine Version festzuhalten, im Quadlet statt `latest` einen Tag wie `3000.24.3` eintragen.
- Jedes veröffentlichte Image hat eine signierte Attestierung. Sie belegt, aus welchem Workflow und welchem Commit das Image
  gebaut wurde. Prüfen lässt sie sich mit der [GitHub CLI](https://cli.github.com/):

  ```bash
  gh attestation verify oci://ghcr.io/open-streamserver/olivetin-image:latest --repo open-streamserver/olivetin-image
  ```

## Fehlersuche

| Anzeichen | Ursache und Lösung |
|---|---|
| Leere Seite oder nur das Logo | Der Reverse Proxy entfernt den Unterpfad nicht, oder die Seite wurde unter einem anderen Pfad geöffnet. `handle_path` statt `handle` verwenden und `https://server.example.org/olivetin/` öffnen. |
| 404 unter `/olivetin` ohne Schrägstrich | Die Umleitung auf `/olivetin/` fehlt im Reverse Proxy. |
| Icons oder eigene Dateien fehlen | Die Konfiguration verwendet absolute Pfade wie `/custom-webui/...`. Relativ schreiben, siehe [Konfiguration](#konfiguration). |
| Container startet nicht | `sudo journalctl -u olivetin.service` prüfen. Meist ist ein Fehler in `config.yaml` die Ursache oder ein Ordner, den UID 1000 nicht lesen kann. |

Version und Unterpfad eines Images anzeigen:

```bash
sudo podman image inspect ghcr.io/open-streamserver/olivetin-image:latest \
  --format '{{ index .Labels "io.github.open-streamserver.olivetin.version" }} {{ index .Labels "io.github.open-streamserver.base-path" }}'
```

## Bekannte Einschränkungen

- Der Unterpfad ist im Image fest. Ein anderer Unterpfad braucht einen eigenen Build, siehe
  [Entwickler: Anderer Unterpfad](developer.md#anderer-unterpfad).
- Die Anmeldung per OAuth2 in OliveTin selbst passt nicht zum Unterpfad: Nach der Anmeldung leitet der OliveTin-Server auf `/`
  weiter. Der Link zur Anmeldeseite ist angepasst, die Weiterleitung des Servers nicht.
