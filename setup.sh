#!/bin/sh
# Edith's adapted Krayin setup script.
# Unlike the upstream krayin-docker setup.sh, this does NOT git-clone the app
# inside the container — the app code is already bind-mounted from this
# directory (Jay's own fork), so we just build, boot, and install into it.
set -e

echo "Tearing down any previous containers/volumes..."
docker compose down -v

echo "Building and starting containers..."
docker compose build && docker compose up -d

apache_container_id=$(docker ps -aqf "name=krayin-php-apache")
db_container_id=$(docker ps -aqf "name=krayin-mysql")

echo "Waiting for MySQL connection..."
while ! docker exec "${db_container_id}" mysql --user=root --password=root -e "SELECT 1" >/dev/null 2>&1; do
    sleep 1
done

echo "Creating database..."
docker exec "${db_container_id}" mysql --user=root --password=root -e \
  "CREATE DATABASE IF NOT EXISTS edith CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"

echo "Installing composer dependencies..."
docker exec -i "${apache_container_id}" bash -c "composer install"

echo "Generating app key..."
docker exec -i "${apache_container_id}" bash -c "php artisan key:generate"

echo "Running migrations + seed..."
docker exec -i "${apache_container_id}" bash -c "php artisan migrate:fresh --seed"

echo "Finishing setup (storage link, vendor publish, cache clear)..."
docker exec -i "${apache_container_id}" bash -c "php artisan storage:link && php artisan vendor:publish --provider='Webkul\\Core\\Providers\\CoreServiceProvider' --force && php artisan optimize:clear"

echo ""
echo "Done. Admin panel: http://localhost:8080/admin/login"
echo "Default login: admin@example.com / admin123 -- CHANGE THIS IMMEDIATELY."
echo "phpMyAdmin: http://localhost:8081  Mailhog UI: http://localhost:8025"
