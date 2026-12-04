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

### Local Dev
You can run multiple isolated Hypervel apps using Docker Compose so each project gets its own clean PHP/Swoole container and unique local port without touching your host machine.

#### 1. Organize Your Workspace

Create a parent folder on your computer to hold all your Hypervel projects alongside a single shared Docker setup.
Show Code
Download diagram SVG

```
hypervel-workspace/
├── docker-compose.yml
├── app-one/
└── app-two/
```


#### 2. Create the docker-compose.yml File

Inside` hypervel-workspace/`, create a `docker-compose.yml` file using the official image recommended in the Hypervel docs (`hyperf/hyperf:8.3-alpine-v3.19-swoole-v6`). Map each app to a different host port (`9501`, `9502`, etc.) so they can run at the exact same time:

```yml
services:
  app-one:
    image: hyperf/hyperf:8.3-alpine-v3.19-swoole-v6
    container_name: hypervel_app_one
    working_dir: /data/project
    volumes:
      - ./app-one:/data/project
    ports:
      - "9501:9501"
    tty: true
    stdin_open: true
    entrypoint: /bin/sh

  app-two:
    image: hyperf/hyperf:8.3-alpine-v3.19-swoole-v6
    container_name: hypervel_app_two
    working_dir: /data/project
    volumes:
      - ./app-two:/data/project
    ports:
      - "9502:9501"
    tty: true
    stdin_open: true
    entrypoint: /bin/sh
```
> (Note: If you are on Linux with SELinux enabled, add privileged: true and user: root under each service.)


#### 3. Start the Containers & Create Your Apps

1. Spin up the containers in the background from your hypervel-workspace/ terminal:

```bash
docker compose up -d
```

2. Enter your first container (app-one):
```bash
docker exec -it hypervel_app_one /bin/sh
```

3. Scaffold the Hypervel project inside the container 
(the `.` installs it directly into your mounted `./app-one` folder)

```bash
composer create-project hypervel/hypervel .
```

4. Configure `php.ini` *(Optional but Recommended)*: 
Set `swoole.use_shortname=Off` inside the container's PHP config if you plan to use global coroutine helpers like go, co, or defer:

```bash
echo "swoole.use_shortname = Off" >> /etc/php83/conf.d/00_swoole.ini
```

5. Start the hot-reload server so changes you make in your local code editor apply automatically:

```bash
php artisan watch
```
Repeat steps 2–5 for app-two using `docker exec -it hypervel_app_two /bin/sh`.

Create a `docker-compose.dev.yml` (Per Project)

On Linux, Docker containers don't resolve `host.docker.internal` out of the box unless you add extra_hosts. Add this to each app's `docker-compose.dev.yml`:

#### Access Both Apps Simultaneously
- App One: http://localhost:9501
- App Two: http://localhost:9502

Whenever you want to add a third app later, simply copy-paste a new service block in docker-compose.yml with port "9503:9501".

##### Working with Postgres
Find Your Postgres Container's Network
```bash
docker inspect <your-postgres-container-name> --format '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}'
```

Then update `docker-compose.dev.yml` accordingly.
Apply Changes & Configure `.env`
1. Restart your workspace containers so Redis spins up and the network attaches:
```bash
docker compose up -d
```

2.  **Update each app's `.env` file** (`app-one/.env` and `app-two/.env`) to point to the Redis service name (`redis`) and your Postgres container name:

```env
DB_CONNECTION=pgsql
DB_HOST=your-postgres-container-name
DB_PORT=5432
DB_DATABASE=app_one_db
DB_USERNAME=postgres
DB_PASSWORD=your_password

REDIS_HOST=redis
REDIS_PASSWORD=null
REDIS_PORT=6379
```

(Tip: Give app-one and app-two separate database names like app_one_db and app_two_db in Postgres, and different REDIS_DB numbers like 0 and 1 so their cache and queues stay isolated.)

##### How to Split the Processes
1. Inside Docker (docker exec -it hypervel_app_one /bin/sh):
- Server & Hot-Reload: Run `php artisan watch` in one tab.
- Queues: Run `php artisan queue:work` (or `php artisan horizon` if using Redis queues) in a second container tab.
- Logs: Run `tail -f storage/logs/hypervel.log` in a third tab (or open the log file directly in VS Code).
2. On Your Host Machine (Local Terminal):
- Vite / Frontend: Run `npm install && npm run dev` directly inside your local `app-one/` folder using your host machine's Node installation.

**Why This Split Works Cleanly?**
Because your local `./app-one` folder is volume-mounted into `/data/project` inside the container, Vite compiles your CSS/JS assets directly onto your hard drive and Hypervel immediately serves those compiled assets—no port forwarding (`5173`) or Docker `0.0.0.0` host tweaks needed.
