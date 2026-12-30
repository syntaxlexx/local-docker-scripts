# Local Docker Scripts

Compose files for local development or a personal cloud server. Each directory has its own `compose.yml` and, where settings vary, an `.env.example`.

## Services

- **[PostgreSQL 18](https://www.postgresql.org/)** (`postgres-18`) — Relational database for application data.
- **[MySQL 8](https://www.mysql.com/)** (`mysql-8`) — Relational database for application data.
- **[Typesense](https://typesense.org/)** (`typesense`) — Search engine for fast, typo-tolerant search.
- **[Convex](https://www.convex.dev/)** (`convex`) — Self-hosted reactive backend with a dashboard, API on port 3210, and HTTP actions on 3211.
- **[Appwrite](https://appwrite.io/)** (`appwrite`) — Self-hosted backend with a Console, API, Auth, Databases, Storage, Functions, and Realtime on port 8080.
- **[Immich](https://immich.app/)** (`immich`) — Self-hosted photo and video library, with backups from the phone apps.
- **[Jellyfin](https://jellyfin.org/)** (`jellyfin`) — Media server for films and TV shows.
- **[Uptime Kuma](https://uptime.kuma.pet/)** (`uptime-kuma`) — Uptime monitoring for sites and services.
- **[Vaultwarden](https://github.com/dani-garcia/vaultwarden)** (`vaultwarden`) — Your own password manager server, in about 40 MB of RAM. Bitwarden-compatible password manager server.
- **[Mailpit](https://mailpit.axllent.org/)** (`mailpit`) — Local SMTP catcher with a web UI for viewing emails during development.


# Setting Up Podman with Docker Compose v2 (Debian / Ubuntu)

Using the official `docker-compose` v2 binary as Podman's backend provider gives you full compatibility with standard Compose syntax (including `${VAR:-default}` variable fallbacks, healthchecks, and profiles) instead of relying on older `podman-compose` releases.

---

## 1. Install Podman & Docker Compose v2

### On Debian (Trixie / Bookworm)
```bash
sudo apt update
sudo apt install -y podman docker-compose
```

### On Ubuntu
```bash
sudo apt update
sudo apt install -y podman docker-compose-v2
```

---

## 2. Enable the Podman Socket

`docker-compose` communicates with Podman via its REST API socket. Enable the rootless user socket:

```bash
systemctl --user enable --now podman.socket
```

*(If running rootful Podman with `sudo`, run `sudo systemctl enable --now podman.socket` instead).*

### Verify Socket Status
```bash
systemctl --user status podman.socket
```

---

## 3. Configure Podman to Use `docker-compose`

Podman 5 automatically prioritizes `docker-compose` over `podman-compose`. Verify the active provider:

```bash
podman compose version
# Expected: Docker Compose version v2.x.x
```

### Force Provider (If Needed)
If Podman still defaults to `podman-compose`, explicitly set the provider in `~/.config/containers/containers.conf`:

```toml
[engine]
compose_providers = ["docker-compose"]
```

---

## 4. Shell Quality-of-Life Tweaks (`.zshrc` / `.bashrc`)

Add these exports to your shell profile to silence the external provider banner and ensure tools like `lazydocker` or standalone `docker-compose` find the rootless Podman socket:

```bash
# Silence the "Executing external compose provider" message
export PODMAN_COMPOSE_WARNING_LOGS=false

# Point Docker CLI / Lazydocker to the rootless Podman socket
export DOCKER_HOST="unix://\${XDG_RUNTIME_DIR}/podman/podman.sock"
```

Reload your shell configuration:
```bash
source ~/.zshrc
```

---

## 5. Migrating Existing Stacks from `podman-compose`

`docker-compose` v2 tracks resources using `com.docker.compose.*` labels. Resources previously created by `podman-compose` lack these labels and will trigger conflicts.

To migrate an existing stack cleanly:

1. **Force-remove old containers:**
   ```bash
   podman rm -f <container_name>
   ```
2. **Remove old networks:**
   ```bash
   podman network rm <network_name>
   ```
3. **Remove old volumes (Warning: wipes data—back up first if needed):**
   ```bash
   podman volume rm -f <volume_name>
   ```
4. **Recreate the stack with the new provider:**
   ```bash
   podman compose up -d
   ```

---

## Quick Command Reference

| Action | Command |
| :--- | :--- |
| Start stack in background | `podman compose up -d` |
| Force immediate stop & remove | `podman compose down -t 0` |
| Full reset (wipe volumes & orphans) | `podman compose down -t 0 -v --remove-orphans` |
| View interpolated Compose config | `podman compose config` |
| Check active Compose provider | `podman compose version` |
