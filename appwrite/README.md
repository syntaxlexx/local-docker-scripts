# Appwrite
This folder starts a private Appwrite backend on your computer. Appwrite is the database, auth, storage, and functions server for an Appwrite app.

You do **not** need an Appwrite cloud account for this. After setup you will have:

- a **Console** in the browser, to create projects and inspect data
- a **backend API** that your app talks to
- **Realtime**, **Functions**, and **Sites** on the same local instance

This stack follows the official Appwrite 2.8.2 self-hosting files, with PostgreSQL and the combined worker.

## What you need

1. A terminal (the app where you type commands).
2. **Podman** or **Docker**, plus Compose v2.
3. About 4 GB of free RAM and a few GB of disk for the images.
4. This repository, cloned onto your machine.

On Debian or Ubuntu, these two commands should print a version:

```bash
podman --version
podman compose version
```

If you use Docker instead of Podman, replace `podman compose` with `docker compose` in every command below.

Appwrite talks to the container engine through a socket mounted into Traefik, the executor, and the orchestrator. Docker uses `/var/run/docker.sock`. Rootless Podman uses your user socket, usually `/run/user/1000/podman/podman.sock`.

## 1. Open this folder

```bash
cd /path/to/local-docker-scripts/appwrite
```

Use the real path on your machine. You should see `compose.yml` and `.env.example` if you list the files:

```bash
ls
```

## 2. Create your settings file

Compose reads settings from a file named `.env`. Copy the example:

```bash
cp .env.example .env
```

If you use rootless Podman, set `DOCKER_SOCK` in `.env` to your user socket. Print the path with:

```bash
echo "${XDG_RUNTIME_DIR}/podman/podman.sock"
```

Then put that value in `.env`, for example `DOCKER_SOCK=/run/user/1000/podman/podman.sock`.

Leave the rest of `.env` as it is for a first local run. The example already:

- publishes the Console and API on `127.0.0.1:8080`, because ports 80 and 443 are often already in use
- keeps MariaDB and MongoDB stopped
- enables Node 22 functions and static / Node 22 sites

Replace every `change-me` secret, plus `_APP_DB_PASS`, `_APP_DB_ROOT_PASS`, and `_APP_USAGE_PASS`, before you put this instance on a network. If you change `_APP_USAGE_PASS`, also update the password inside `_APP_CONNECTIONS_DB_USAGE` and `_APP_CONNECTIONS_DB_EXECUTIONS`.

Do not commit `.env`; git is set to ignore it.

## 3. Start Appwrite

```bash
podman compose up -d
```

What this does:

- downloads the Appwrite images the first time (this can take several minutes)
- starts the stack in the background (`-d` means “detached”)
- keeps your data in named volumes, so stopping the containers does not wipe projects or files

Wait until the API is healthy:

```bash
podman compose ps
```

You want the `appwrite` service status to include `healthy`. The first start can take a couple of minutes while the database schema is created.

Check that the API answers:

```bash
curl -f -H "Host: localhost" http://127.0.0.1:8080/v1/health/version
```

A JSON body with a version string means the backend is up.

## 4. Open the Console

In your browser, go to:

**http://localhost:8080**

Use `localhost`, not `127.0.0.1`. The Console is routed by hostname.

Create the first account. That account becomes the instance owner. After that, new Console sign-ups stay closed unless you invite people.

The other local addresses:

| What | Address | Used for |
| :--- | :--- | :--- |
| Console and API | http://localhost:8080 | Browser Console, REST, GraphQL, Realtime |
| HTTPS | https://localhost:8443 | Same stack over TLS, with a local certificate |
| MQTT | localhost:8883 | MQTT clients |
| MQTT over WebSocket | localhost:8084 | Browser MQTT |

Your app should use `http://localhost:8080/v1` as the Appwrite endpoint.

## 5. Connect an Appwrite app

In your **app** project, point the SDK at this instance. For the Web SDK:

```js
import { Client } from "appwrite";

const client = new Client()
  .setEndpoint("http://localhost:8080/v1")
  .setProject("your-project-id");
```

Create the project in the Console first, then copy its project ID. Add `localhost` as a Web platform hostname on that project.

## Everyday commands

Run these from this `appwrite` folder.

| Goal | Command |
| :--- | :--- |
| Start | `podman compose up -d` |
| See status | `podman compose ps` |
| Follow logs | `podman compose logs -f` |
| Stop, keep data | `podman compose down` |
| Start again later | `podman compose up -d` |
| Print the settings the API sees | `podman compose exec appwrite vars` |

Stopping with `podman compose down` keeps the named volumes. Your projects, users, files, and database stay in place.

## If something goes wrong

**`podman compose` is not found.** Install Compose as described in the [parent README](../README.md), then open a new terminal.

**Port already in use.** Another program is using 8080, 8443, 8883, or 8084. Change `_APP_HTTP_PORT`, `_APP_HTTPS_PORT`, `_APP_MQTT_PORT`, or `_APP_MQTT_WSS_PORT` in `.env`, then run `podman compose up -d` again. Keep the `127.0.0.1:` prefix if you only want local access.

**Console stays blank or shows the API.** Open `http://localhost:8080`. A request to `http://127.0.0.1:8080` uses a different hostname, so Traefik sends it to the API.

**`curl` to port 8080 fails.** Give the stack a few more seconds, then run `podman compose logs appwrite`. The first start can take longer while images download and the schema is created.

**Containers fail with `statfs /var/run/docker.sock: permission denied`.** Rootless Podman cannot read the system socket. Set `DOCKER_SOCK` to `${XDG_RUNTIME_DIR}/podman/podman.sock`, then run `podman compose up -d` again.

**Functions or sites fail to build.** Confirm `DOCKER_SOCK` points at a socket this user can read, and that `_APP_EXECUTOR_IMAGES` lists the runtime images you enabled.

**Executor logs `Failed to pull image`.** On Podman the executor can fail the automatic pull even when the engine itself can fetch the image. Pull the runtime images listed in `_APP_EXECUTOR_IMAGES`, then restart the executor:

```bash
podman pull docker.io/openruntimes/node:v5-22
podman pull docker.io/openruntimes/static:v5-1
podman compose restart openruntimes-executor
```

**You want a clean slate.** This deletes the local Appwrite database, files, and certificates:

```bash
podman compose down -v
podman compose up -d
```

Then create the Console account again.

## Optional extras

MariaDB, MongoDB, embeddings, pull-request reviews, and one-container-per-queue workers stay off by default. Turn them on in `.env`:

```bash
COMPOSE_PROFILES=embedding
```

Available profiles: `mariadb`, `mongodb`, `embedding`, `reviews`, `separate`.

If you switch the main database to MariaDB or MongoDB, also set `_APP_DB_ADAPTER`, `_APP_DB_HOST`, and `_APP_DB_PORT`, and enable the matching profile. PostgreSQL still needs to stay available for vector storage.

To send local mail through Mailpit, start the `mailpit` stack and set:

```bash
_APP_SMTP_HOST=host.docker.internal
_APP_SMTP_PORT=1025
```

## Caddyfile Block
Add a matching block in your Caddyfile:

```caddyfile
https://appwrite.yourdomain.com {
    reverse_proxy 127.0.0.1:8080
}
```

Then set `_APP_DOMAIN` and `_APP_CONSOLE_DOMAIN` to `appwrite.yourdomain.com`, and set `_APP_CONSOLE_URL` to `https://appwrite.yourdomain.com`. Recreate the stack with `podman compose up -d`.

## Next steps

- Create a project and follow an [Appwrite quick start](https://appwrite.io/docs/quick-starts).
- Change SMTP, storage, or function settings with the [environment variables docs](https://appwrite.io/docs/advanced/self-hosting/environment-variables).

## Upstream references

- [Installation](https://appwrite.io/docs/advanced/self-hosting/installation)
- [Environment variables](https://appwrite.io/docs/advanced/self-hosting/environment-variables)
- [Appwrite 2.8.2](https://github.com/appwrite/appwrite/releases/tag/2.8.2)
