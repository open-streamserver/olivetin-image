# Lizenzen

[English](../en/licenses.md) | **Deutsch**

[Startseite](../../README.md) | [Übersicht](README.md) | [Administrator](administrator.md) | [Entwickler](developer.md) | **Lizenzen**

## Dateien dieses Repositorys

Dockerfile, Skripte, Workflows und Dokumentation stehen unter der [MIT-Lizenz](../../LICENSE).

Ausnahme: Die Dateien in `patches/` sind Änderungen an OliveTin. Sie stehen wie OliveTin selbst unter der GNU Affero General Public
License Version 3, siehe [licenses/OliveTin.txt](../../licenses/OliveTin.txt).

## Programme im Image

Das Image besteht aus dem offiziellen OliveTin-Image derselben Version und einer neu gebauten Weboberfläche. Jedes Programm behält
seine eigene Lizenz, die MIT-Lizenz dieses Repositorys gilt für sie nicht.

| Bestandteil | Lizenz |
|---|---|
| OliveTin (Server und Weboberfläche) | AGPL-3.0 |
| In die Weboberfläche gebündelte npm-Pakete (Vue, Connect, protobuf und weitere) | MIT, Apache-2.0, BSD, ISC |
| femtocrank (Style-Framework der Weboberfläche) | AGPL-3.0 |
| Fedora-Basissystem und Pakete des offiziellen Images (OpenSSH, Git, jq, kubectl, Apprise und weitere) | Überwiegend GPL, LGPL, MIT, BSD und Apache-2.0 |
| Docker-CLI und Compose-Plugin (vom offiziellen Image hineinkopiert) | Apache-2.0 |

Die Tabelle ist eine Übersicht. Maßgeblich sind die Lizenztexte im Image:

| Pfad im Image | Inhalt |
|---|---|
| `/usr/share/doc/olivetin-image/licenses/OliveTin.txt` | Lizenz von OliveTin |
| `/usr/share/doc/olivetin-image/webui-licenses.md` | Lizenzen der in die Weboberfläche gebündelten npm-Pakete |
| `/usr/share/licenses/<Paket>/` | Lizenzen der Fedora-Pakete |
| `/usr/share/doc/olivetin-image/` | `LICENSE`, `NOTICE` und `sources.tsv` dieses Images |

## Quellcode

Das Image enthält den vollständigen, unveränderten Quellcode seiner OliveTin-Version und die Patches für die Weboberfläche:

```bash
docker create --name olivetin-source ghcr.io/open-streamserver/olivetin-image:latest
docker cp olivetin-source:/usr/share/doc/olivetin-image/source ./olivetin-source
docker rm olivetin-source
```

`olivetin-<Version>.tar.xz` ist der Quellcode des OliveTin-Release-Tags, `patches/` enthält die Änderungen. Die Weboberfläche im
Image entsteht aus beidem mit den Befehlen im [Dockerfile](../../Dockerfile). Den OliveTin-Server im Image baut das OliveTin-Projekt
aus demselben Quellcode; seine Go-Module stehen in `service/go.mod`.

Zusätzlich enthält das Image eine Liste aller Bestandteile mit genauer Version und der Adresse des zugehörigen Quellcodes:

```bash
docker run --rm --entrypoint cat ghcr.io/open-streamserver/olivetin-image:latest \
  /usr/share/doc/olivetin-image/sources.tsv
```

Die Quellpakete von Fedora liegen auf dem Build-Server des Fedora Project, die npm-Pakete in der npm-Registry, Docker-CLI und
Compose auf GitHub. Ist eine Quelle unter der angegebenen Adresse nicht verfügbar, bitte ein
[Issue](https://github.com/open-streamserver/olivetin-image/issues) eröffnen.

## Änderungen an Programmen Dritter

Das offizielle OliveTin-Image wird unverändert verwendet, mit einer Ausnahme: Die Weboberfläche in `/var/www/olivetin/` wird entfernt
und durch einen Build aus dem Quellcode derselben Version ersetzt. `patches/0001-base-path.patch` ändert die API-Adresse, die
Router-Basis, `<base href>` und die Pfade zu Themes und `custom-webui`, damit die Weboberfläche unter einem festen Unterpfad
funktioniert.

## Marken

OliveTin ist der Name des OliveTin-Projekts von James Read. Fedora ist eine Marke von Red Hat, LLC. Docker ist eine Marke von
Docker, Inc. Alle anderen Marken gehören ihren jeweiligen Inhabern.

Dies ist ein unabhängiges Community-Projekt. Es steht in keiner Verbindung zum OliveTin-Projekt oder zu einem dieser Unternehmen und
wird von ihnen weder unterstützt noch gefördert. Offizielle OliveTin-Images gibt es unter
[github.com/OliveTin/OliveTin](https://github.com/OliveTin/OliveTin).
