#!/bin/bash
set -e

cd /var/www/app-path
git pull --ff

docker compose build
docker compose run --rm app php artisan migrate --force

# run other commands, e.g.
docker compose run --rm app php artisan app:update-permissions

# finally deploy it
docker compose up -d --remove-orphans
