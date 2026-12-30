# Convex
This folder starts a private Convex backend on your computer. Convex is the database and server for a Convex app: it stores data, runs your backend functions, and updates the app in real time.

You do **not** need a Convex cloud account for this. After setup you will have:

- a **dashboard** in the browser, to inspect data and logs
- a **backend API** that your app talks to
- **HTTP actions** for webhooks and custom HTTP endpoints


## What you need

1. A terminal (the app where you type commands).
2. **Podman** or **Docker**, plus Compose v2.
3. This repository, cloned onto your machine.

On Debian or Ubuntu, these two commands should print a version:

```bash
podman --version
podman compose version
```

If you use Docker instead of Podman, replace `podman compose` with `docker compose` in every command below.

You also need a Convex app project if you want to deploy code. Creating that project is a separate step at the end. You can start the backend first and connect the app later.

## 1. Open this folder

```bash
cd /path/to/local-docker-scripts/convex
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

Leave `.env` as it is for a first local run. The example already points the dashboard and API at `127.0.0.1`. Do not commit `.env`; git is set to ignore it.

## 3. Start Convex

```bash
podman compose up -d
```

What this does:

- downloads the Convex backend and dashboard images the first time (this can take a few minutes)
- starts both containers in the background (`-d` means “detached”)
- keeps your data in a volume named `convex_data`, so stopping the containers does not wipe the database

Wait until the backend is healthy:

```bash
podman compose ps
```

You want the backend status to include `healthy`. The dashboard starts after that.

Check that the API answers:

```bash
curl -f http://127.0.0.1:3210/version
```

A short version string means the backend is up.

## 4. Create an admin key

The dashboard and the Convex CLI need an admin key. Generate one from the running backend:

```bash
podman compose exec backend ./generate_admin_key.sh
```

Copy the whole line it prints. It looks like:

```text
convex-self-hosted|01c046ab...
```

Keep this key private. Anyone with it can deploy code and read data on this backend.

You can run the same command again later if you lose the key. The same instance secret produces the same key.

## 5. Open the dashboard

In your browser, go to:

**http://127.0.0.1:6791**

Paste the admin key when asked. You should see an empty Convex deployment, ready for your app.

The other local addresses:

| What | Address | Used for |
| :--- | :--- | :--- |
| Dashboard | http://127.0.0.1:6791 | Inspect data, logs, and functions |
| Backend API | http://127.0.0.1:3210 | App queries, mutations, and live updates |
| HTTP actions | http://127.0.0.1:3211 | Webhooks and HTTP endpoints |

## 6. Connect a Convex app

In your **app** project (not this folder), create a file named `.env.local`:

```bash
CONVEX_SELF_HOSTED_URL='http://127.0.0.1:3210'
CONVEX_SELF_HOSTED_ADMIN_KEY='paste-the-admin-key-here'
```

Then, from the app project:

```bash
npm install convex@latest
npx convex dev
```

`npx convex dev` pushes your backend functions to this local server and watches for changes. Leave it running while you develop.

Your frontend should use `http://127.0.0.1:3210` as the Convex URL. In many templates that value is `NEXT_PUBLIC_CONVEX_URL` or `VITE_CONVEX_URL`.

## Everyday commands

Run these from this `convex` folder.

| Goal | Command |
| :--- | :--- |
| Start | `podman compose up -d` |
| See status | `podman compose ps` |
| Follow logs | `podman compose logs -f` |
| Stop, keep data | `podman compose down` |
| Start again later | `podman compose up -d` |
| Print a new copy of the admin key | `podman compose exec backend ./generate_admin_key.sh` |

Stopping with `podman compose down` keeps the `convex_data` volume. Your tables, functions, and instance secret stay in place.

## If something goes wrong

**`podman compose` is not found.** Install Compose as described in the [parent README](../README.md), then open a new terminal.

**Port already in use.** Another program is using 3210, 3211, or 6791. Stop that program, or change `CONVEX_PORT`, `CONVEX_SITE_PROXY_PORT`, or `CONVEX_DASHBOARD_PORT` in `.env`, then run `podman compose up -d` again. If you change the API port, also update `CONVEX_CLOUD_ORIGIN` and `NEXT_PUBLIC_DEPLOYMENT_URL` to match.

**Dashboard stays on the login screen.** Confirm the backend is healthy, generate the admin key again, and paste the full key, including the `convex-self-hosted|` prefix.

**`curl` to port 3210 fails.** Give the backend a few more seconds, then run `podman compose logs backend`. The first start can take longer while images download.

**You want a clean slate.** This deletes the local Convex database and files:

```bash
podman compose down -v
podman compose up -d
```

Then generate the admin key again. The old key will no longer work, because a new instance secret is created with the new volume.


## Caddyfile Block
Add a matching block in your Caddyfile for each app:
```caddyfile
https://convex.yourdomain.com {
    reverse_proxy 127.0.0.1:3210
}

https://convex-actions.yourdomain.com {
    reverse_proxy 127.0.0.1:3211
}

https://convex-dashboard.yourdomain.com {
    reverse_proxy 127.0.0.1:6791
}
```

## Next steps

- Build your first Convex app with the [official tutorial](https://docs.convex.dev/tutorial/).
- When you want custom ports, Postgres, S3, or a public hostname, continue with the [experienced guide](README.experienced.md).

## Upstream references

- [Self-hosted README](https://github.com/get-convex/convex-backend/blob/main/self-hosted/README.md)
- [Postgres or MySQL](https://github.com/get-convex/convex-backend/blob/main/self-hosted/advanced/postgres_or_mysql.md)
- [S3 storage](https://github.com/get-convex/convex-backend/blob/main/self-hosted/advanced/s3_storage.md)
- [Hosting on your own infrastructure](https://github.com/get-convex/convex-backend/blob/main/self-hosted/advanced/hosting_on_own_infra.md)

## Backup and Restore
Download the backup as a `.zip` snapshot from Convex Cloud (or export it via CLI) and restore it into your self-hosted instance using `npx convex import`.

The **Backup & Restore** tab in the dashboard UI relies on Convex Cloud's managed storage infrastructure, which is why it stays greyed out on self-hosted deployments. However, the underlying backup archive (`snapshot_{ts}.zip`) is 100% compatible with self-hosted Convex via the CLI.


### Step 1: Get Your Convex Cloud Backup .zip

Choose whichever method is easier for your project:
- From the [Convex Cloud Dashboard](https://docs.convex.dev/dashboard/overview): Go to your cloud project's **Settings -> Backup & Restore** tab, trigger a manual backup (or pick an existing one), click the menu icon (...), and Download the `snapshot_*.zip` file.
- **Via the Convex CLI**: Temporarily point your local project to Convex Cloud (or pass `--prod` if your cloud key is configured) and run:

```bash
npx convex export --include-file-storage --path ./cloud-backup.zip
```
*(Omit --include-file-storage if you don't store user-uploaded files in Convex Storage).*

### Step 2: Deploy Your Schema & Functions First

A backup ZIP only contains table documents and `_storage` files—it does **not** include your backend code, schema, indexes, or environment variables.
1. Make sure your frontend project's .env.local points to your self-hosted backend:
```.env
CONVEX_SELF_HOSTED_URL='https://api-myapp.test'
CONVEX_SELF_HOSTED_ADMIN_KEY='<your-self-hosted-admin-key>'
```
2. Push your functions and schema to the self-hosted deployment:
```bash
npx convex deploy
```
*(Or run npx convex dev --once if you are testing locally).*


### Step 3: Import the Backup `.zip` into Self-Hosted Convex
Run the import command from your project directory:

```bash
npx convex import --replace ./cloud-backup.zip
```

- **Preserves everything**: Restoring a backup `.zip` preserves original `_id` values, `_creationTime` timestamps, relational table references, and _storage file IDs.
- **`--replace` flag**: Required if your self-hosted tables already exist or have seed data; otherwise, npx convex import aborts when it sees non-empty tables.
- **Environment variables**: Remember to manually copy over any environment variables (like `AUTH_SECRET`, Stripe keys, or OAuth secrets) into your self-hosted dashboard under **Settings -> Environment Variables**, since backups exclude them.
