# Dokumentation

[English](../en/README.md) | **Deutsch**

[Startseite](../../README.md) | **Übersicht** | [Administrator](administrator.md) | [Entwickler](developer.md) | [Lizenzen](licenses.md)

Die Dokumentation ist nach Aufgaben getrennt:

| Seite | Für wen | Inhalt |
|---|---|---|
| [Administrator](administrator.md) | Personen, die den Container auf einem Server betreiben | Installation, Reverse Proxy, Konfiguration, Updates, Fehlersuche |
| [Entwickler](developer.md) | Personen, die das Repository pflegen und das Image bauen | Aufbau, Workflow, Patch, Tests, anderer Unterpfad |
| [Lizenzen](licenses.md) | Personen, die das Image nutzen oder weitergeben | Lizenzen, Quellcode, Marken |

## Warum dieses Image

OliveTin 3k unterstützt keine Unterpfade mehr. API-Adresse, Router, `<base href>` und die Pfade zu Themes und `custom-webui` sind
in der Weboberfläche fest auf `/` geschrieben. Hinter einem Reverse Proxy braucht OliveTin deshalb eine eigene Domain.

Dieses Image baut die Weboberfläche mit einem festen Unterpfad. Der OliveTin-Server bleibt unverändert und läuft weiter an seiner
Wurzel: Der Reverse Proxy entfernt den Unterpfad vor dem Weiterleiten.

## Inhalt des Images

Das Image liegt unter `ghcr.io/open-streamserver/olivetin-image` und lässt sich ohne Anmeldung herunterladen. Es wird für
`linux/amd64` gebaut.

| Bestandteil | Details |
|---|---|
| Basis | Offizielles OliveTin-Image derselben Version (`ghcr.io/olivetin/olivetin:<Version>`), unverändert: Server, Werkzeuge, Benutzer, Entrypoint, Healthcheck |
| Weboberfläche | Aus dem Quellcode derselben Version gebaut, mit `patches/0001-base-path.patch`, Unterpfad `/olivetin/` |
| Port | `1337/tcp` |
| Benutzer | `olivetin` (UID 1000) |
| Konfiguration | `/config/config.yaml`, wie in der [OliveTin-Dokumentation](https://docs.olivetin.app/) |
| Lizenzen und Quellcode | `/usr/share/doc/olivetin-image/`, siehe [Lizenzen](licenses.md) |

| Tag | Bedeutung |
|---|---|
| `latest` | Neueste OliveTin-Version |
| `<Version>`, z. B. `3000.24.3` | Genau diese OliveTin-Version. Sie wird neu gebaut, wenn sich das offizielle Image dieser Version oder das Rezept dieses Repositorys ändert. |
