# Local Docker Scripts

Compose files for local development or a personal cloud server. Each directory has its own `compose.yml` and, where settings vary, an `.env.example`.

## Services

- **[PostgreSQL 18](https://www.postgresql.org/)** (`postgres-18`) — Relational database for application data.
- **[Typesense](https://typesense.org/)** (`typesense`) — Search engine for fast, typo-tolerant search.
- **[Immich](https://immich.app/)** (`immich`) — Self-hosted photo and video library, with backups from the phone apps.
- **[Jellyfin](https://jellyfin.org/)** (`jellyfin`) — Media server for films and TV shows.
- **[Uptime Kuma](https://uptime.kuma.pet/)** (`uptime-kuma`) — Uptime monitoring for sites and services.
- **[Vaultwarden](https://github.com/dani-garcia/vaultwarden)** (`vaultwarden`) — Your own password manager server, in about 40 MB of RAM. Bitwarden-compatible password manager server.


## Hypervel
### Prod
The Dockerfile is as follows

```Dockerfile
# Stage 1: Build Inertia/Vite assets with Bun
FROM oven/bun:1-alpine AS frontend
WORKDIR /app
COPY package.json bun.lock ./
RUN bun install --frozen-lockfile
COPY . .
RUN bun run build

# Stage 2: Install PHP dependencies
FROM composer:2 AS vendor
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-interaction --prefer-dist --optimize-autoloader --ignore-platform-reqs

# Stage 3: Production Runtime (Pre-built Swoole + PHP)
FROM hypervel/php:8.4-swoole-v6.0-alpine
WORKDIR /var/www/html

COPY . .
COPY --from=vendor /app/vendor ./vendor
COPY --from=frontend /app/public/build ./public/build

RUN chown -R www-data:www-data storage bootstrap/cache

EXPOSE 9501
CMD ["php", "artisan", "serve", "--host=0.0.0.0", "--port=9501"]
```

(Note: Check Docker Hub hypervel/php for the latest 8.5 tag when available; 8.4-swoole-v6.0-alpine works out of the box today.)


#### docker-compose.yml (HTTP Server + Queue Worker + Scheduler)

This single file runs your HTTP server, background queue worker, and cron scheduler from the exact same image, keeping RAM usage tiny on your VPS:

```yaml
services:
  app:
    build: .
    restart: unless-stopped
    env_file: .env
    environment:
      SWOOLE_WORKER_NUM: 2
    volumes:
      - ./storage:/var/www/html/storage
    ports:
      - "127.0.0.1:9501:9501"
    healthcheck:
      test: ["CMD", "php", "artisan", "health:check"]
      interval: 15s
      timeout: 5s
      retries: 3

  worker:
    build: .
    restart: unless-stopped
    env_file: .env
    command: php artisan queue:work --sleep=3 --tries=3
    volumes:
      - ./storage:/var/www/html/storage

  scheduler:
    build: .
    restart: unless-stopped
    env_file: .env
    command: php artisan schedule:work
    volumes:
      - ./storage:/var/www/html/storage

```


###  New 5-Line Deploy Script
Forget managing NVM, Bun paths, pecl, or Supervisor configs on the host VPS. Your deploy script becomes:

```bash
#!/bin/bash
set -e

cd /var/www/app-path
git pull --ff

docker compose build
docker compose run --rm app php artisan migrate --force

# run any other commands you may wish, e.g.
docker compose run --rm app php artisan app:update-permissions

# finally deploy it
docker compose up -d --remove-orphans
```

### Hypervel PHP Development
Create a `docker-compose.dev.yml` (Per Project)

On Linux, Docker containers don't resolve `host.docker.internal` out of the box unless you add extra_hosts. Add this to each app's `docker-compose.dev.yml`:

```yml
services:
  app1:
    image: hypervel/php:8.4-swoole-v6.0-alpine
    working_dir: /var/www/html
    volumes:
      - .:/var/www/html
    extra_hosts:
      - "host.docker.internal:host-gateway"
    command: php artisan server:watch --host=0.0.0.0 --port=9501
    networks:
      - local-dev

networks:
  local-dev:
    external: true
```

```env
DB_CONNECTION=pgsql
DB_HOST=host.docker.internal
DB_PORT=5432
DB_DATABASE=app1_db
DB_USERNAME=postgres
DB_PASSWORD=your_password
```

#### Allow Docker Subnet in Host PostgreSQL (One-Time Setup)
By default, host PostgreSQL only listens on `127.0.0.1` (localhost), which blocks connections coming from the Docker bridge network (`172.17.0.0/16` or `172.18.0.0/16`).
1. Edit postgresql.conf (usually in `/etc/postgresql/16/main/postgresql.conf` or `/var/lib/postgres/data/postgresql.conf`):
Uncomment listen_addresses and set it to listen on all local interfaces (or specifically your Docker bridge IP):
```ini
listen_addresses = '*'
```
2. Edit `pg_hba.conf` (in the same directory):
Add a rule at the bottom allowing Docker's private IP range (`172.16.0.0/12` covers all Docker networks) to authenticate:
```text
host    all             all             172.16.0.0/12           scram-sha-256
```
3. Restart PostgreSQL:
```bash
sudo systemctl restart postgresql
```

(If you run UFW firewall locally, also run sudo ufw allow in on docker0 to any port `5432` or sudo ufw allow from `172.16.0.0/12` to any port `5432`.)
