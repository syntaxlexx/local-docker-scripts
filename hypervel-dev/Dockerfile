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
