# Entwickler

[English](../en/developer.md) | **Deutsch**

[Startseite](../../README.md) | [Übersicht](README.md) | [Administrator](administrator.md) | **Entwickler** | [Lizenzen](licenses.md)

- [Aufbau des Repositorys](#aufbau-des-repositorys)
- [Einrichtung auf GitHub](#einrichtung-auf-github)
- [Ablauf eines Builds](#ablauf-eines-builds)
- [Tests beim Build](#tests-beim-build)
- [Patch an eine neue OliveTin-Version anpassen](#patch-an-eine-neue-olivetin-version-anpassen)
- [Anderer Unterpfad](#anderer-unterpfad)
- [Lokaler Build](#lokaler-build)
- [Dokumentation pflegen](#dokumentation-pflegen)

## Aufbau des Repositorys

```text
.github/workflows/build.yml   Workflow: prüfen, bauen, testen, veröffentlichen
Dockerfile                    baut die Weboberfläche (Node.js) und ersetzt sie im offiziellen Image
patches/0001-base-path.patch  Unterpfad im Frontend (API, Router, <base href>, Themes, custom.js, OAuth-Link)
scripts/fetch-source.sh       holt OliveTin, wendet die Patches an, prüft auf absolute Pfade, erzeugt src/
scripts/test-image.sh         Tests vor dem Veröffentlichen
scripts/write-sources.sh      schreibt sources.tsv im Image
webui/vite.image.config.mjs   Build-Konfiguration: Upstream-Konfiguration plus Lizenzdatei
webui/npm-sources.mjs         npm-Pakete der Weboberfläche für sources.tsv
deploy/                       Vorlagen für Quadlet und Caddy
licenses/OliveTin.txt         Lizenz von OliveTin (AGPL-3.0)
```

Das Repository enthält nur das Rezept. Der Quellcode von OliveTin wird bei jedem Build von
[OliveTin/OliveTin](https://github.com/OliveTin/OliveTin) geholt und im Image abgelegt, siehe
[Lizenzen](licenses.md#quellcode). In dieses Repository gespiegelt wird er nicht: Die Release-Tags von OliveTin zeigen auf Commits
mit dessen eigenen Workflows, und GitHub nimmt diese von `GITHUB_TOKEN` nicht an.

## Einrichtung auf GitHub

Secrets sind nicht nötig: Der Workflow meldet sich mit dem automatisch bereitgestellten `GITHUB_TOKEN` an.

1. Das Repository auf GitHub pushen. Der erste Push auf `main` startet den Workflow **Build image**.
2. Nach dem ersten erfolgreichen Lauf das Paket öffentlich machen: Hauptseite der Organisation → **Packages** → `olivetin-image`
   → **Package settings** → **Change visibility** → **Public**.

Der Image-Name folgt dem Repository: `ghcr.io/<Besitzer>/<Repository>`.

GitHub schaltet zeitgesteuerte Workflows in öffentlichen Repositorys nach 60 Tagen ohne Aktivität im Repository ab. Im Reiter
**Actions** lassen sie sich wieder einschalten.

## Ablauf eines Builds

Der Workflow läuft täglich um 04:29 UTC, bei Änderungen am Rezept auf `main`, bei Pull Requests (nur bauen und testen) und von Hand
(**Actions** → **Build image** → **Run workflow**).

1. **Select OliveTin version**: der neueste Release-Tag von OliveTin 3k (z. B. `3000.24.3`) oder der in `upstream_tag`
   eingetragene. Vorabversionen und das ältere Versionsschema werden ignoriert.
2. **Get digest of the base image**: `ghcr.io/olivetin/olivetin:<Version>`. OliveTin veröffentlicht es einige Zeit nach dem Tag.
   Bis dahin endet der Lauf ohne Build, der nächste Lauf versucht es wieder.
3. **Compare with the published image**: Die Labels von `olivetin-image:<Version>` werden mit dem aktuellen Stand verglichen. Ohne
   Unterschied wird nichts gebaut, denn jeder neue Digest startet Container neu, die sich automatisch aktualisieren. `rebuild`
   erzwingt einen Build.
4. **Get and patch the sources**: `scripts/fetch-source.sh` holt den Tag, prüft seinen Commit, legt den vollständigen Quellcode als
   `src/source/olivetin-<Version>.tar.xz` ab, entpackt `frontend/` und `lang/generated/`, wendet `patches/` an und bricht ab, wenn
   im Frontend absolute Pfade übrig sind.
5. **Build**: Das Dockerfile baut die Weboberfläche mit `vite build --base=/olivetin/` (Node.js 22 wie im Upstream-CI) und ersetzt
   damit `/var/www/olivetin/` im offiziellen Image. Das Basis-Image wird mit genau dem Digest aus Schritt 2 verwendet.
6. **Test**: `scripts/test-image.sh`, siehe unten.
7. **Push**: Tag `<Version>`, dazu `latest`, wenn es die neueste Version ist. Ein Build einer älteren Version lässt `latest`
   unverändert.
8. **Attest build provenance**: signierte Attestierung für den gepushten Digest.

### Labels

| Label | Inhalt |
|---|---|
| `org.opencontainers.image.base.digest` | Digest des offiziellen Images |
| `io.github.open-streamserver.olivetin.version` | OliveTin-Version |
| `io.github.open-streamserver.olivetin.commit` | Commit des OliveTin-Tags |
| `io.github.open-streamserver.recipe.sha256` | Prüfsumme von `.dockerignore`, `Dockerfile`, `LICENSE`, `NOTICE`, `licenses/`, `patches/`, `scripts/`, `webui/` |
| `io.github.open-streamserver.base-path` | Eingebauter Unterpfad |

Eine Änderung an einem der ersten vier Werte löst einen neuen Build aus.

## Tests beim Build

`scripts/test-image.sh` läuft vor jedem Push. Schlägt eine Prüfung fehl, wird nichts veröffentlicht.

1. Der Container startet, `/readyz` antwortet mit 200, er läuft als UID 1000.
2. `index.html` enthält nur Pfade unter `/olivetin/` oder relative Pfade sowie `<base href="/olivetin/">`.
3. Die Bundles enthalten keine absoluten Pfade auf Server-Routen (API-Adresse, `custom-webui`, `theme.css`, `oauth`, `assets`).
   Die Prüfung hängt nicht davon ab, ob der Minifier `"`, `'` oder Backticks schreibt.
4. Caddy davor mit `handle_path` wie in `deploy/olivetin.caddyfile`: `GET /olivetin` (308), `GET /olivetin/`, ein Asset,
   `theme.css`, die Unterseite `/olivetin/logs` und `POST /olivetin/api/olivetin.api.v1.OliveTinApiService/Init` mit `{}`.
5. Lizenztexte, `sources.tsv`, das Quellarchiv und die Patches liegen im Image, im Web-Verzeichnis sind keine Reste des Builds.

Die HTTP-Prüfungen laufen per `docker exec` im Container. Caddy teilt sich das Netz des OliveTin-Containers.

## Patch an eine neue OliveTin-Version anpassen

Bricht ein Build mit „does not apply to OliveTin“ oder „absolute paths in the frontend after patching“ ab, hat sich das Frontend
geändert. Neue Stellen findet:

```bash
cd /tmp/olivetin/frontend
grep -rnE "['\"\`]/(api|custom-webui|theme|oauth|assets|webhooks|readyz)" \
  main.js js resources --include='*.js' --include='*.mjs' --include='*.vue' --exclude='*.test.*'
```

Jeden Treffer über `import.meta.env.BASE_URL` bilden (der Wert endet mit `/`), zum Beispiel wird aus `'/theme.css'`
`import.meta.env.BASE_URL + 'theme.css'`. Router-Pfade wie `router.push('/')` oder `<router-link to="/logs">` sind relativ zur
Router-Basis und bleiben, wie sie sind. So entsteht der Patch neu, zum Beispiel für Version `3000.25.0`:

```bash
git clone https://github.com/OliveTin/OliveTin.git /tmp/olivetin
cd /tmp/olivetin
git checkout 3000.25.0
git apply /pfad/zu/olivetin-image/patches/0001-base-path.patch   # passt er nur teilweise: git apply --reject

# Dateien von Hand anpassen, dann die Beschreibung behalten und den neuen Diff anhängen
P=/pfad/zu/olivetin-image/patches/0001-base-path.patch
sed '/^diff --git/,$d' "$P" > /tmp/new.patch
git diff >> /tmp/new.patch
mv /tmp/new.patch "$P"
```

Mit `scripts/fetch-source.sh 3000.25.0` prüfen und den Patch committen.

## Anderer Unterpfad

Der Unterpfad ist ein Build-Argument:

```bash
docker buildx build --build-arg OLIVETIN_BASE_PATH=/werkzeuge/olivetin/ ...
```

Er muss mit `/` beginnen und enden. Dazwischen sind Buchstaben, Ziffern und `. _ ~ -` erlaubt, auch mehrstufig. Das Image trägt den
Wert im Label `io.github.open-streamserver.base-path`, `scripts/test-image.sh` liest ihn von dort. Der Workflow baut immer mit dem
Standard `/olivetin/`.

## Lokaler Build

```bash
scripts/fetch-source.sh 3000.24.3

# Das Basis-Image muss DIESELBE Version haben wie die Quellen: Server und Weboberfläche gehören zusammen.
docker buildx build --load -t olivetin-image:test \
  --build-arg OLIVETIN_IMAGE=ghcr.io/olivetin/olivetin:3000.24.3 .

scripts/test-image.sh olivetin-image:test
```

Mit Podman funktionieren `podman build` und für den Test das Paket `podman-docker` ebenso. `src/` legt `fetch-source.sh` an, es
gehört nicht zum Repository.

## Dokumentation pflegen

- Jede Seite gibt es in `docs/de` und `docs/en` mit demselben Dateinamen. Änderungen gehören in beide Fassungen.
- Links bleiben innerhalb einer Sprache. Nur die erste Zeile jeder Seite führt zur anderen Sprache.
