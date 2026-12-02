#!/bin/sh
set -e

export WEB_PORT="${WEB_PORT:-10803}"
export MEDIA_SERVER_PORT="${MEDIA_SERVER_PORT:-10800}"

if [ "$APP_ENV" = "dev" ]; then
    echo "APP_ENV=dev detected: starting Nginx in HTTP mode on port ${WEB_PORT}"
    TEMPLATE="/etc/nginx/nginx.http.conf"
elif [ -s /etc/certs/server.crt ] && [ -s /etc/certs/server.key ]; then
    echo "SSL certificates detected: starting Nginx in HTTPS mode on port ${WEB_PORT}"
    TEMPLATE="/etc/nginx/nginx.https.conf"
else
    echo "No valid SSL certificates found: falling back to HTTP mode on port ${WEB_PORT}"
    TEMPLATE="/etc/nginx/nginx.http.conf"
fi

envsubst '${WEB_PORT} ${MEDIA_SERVER_PORT}' < "$TEMPLATE" > /etc/nginx/conf.d/default.conf

exec nginx -g 'daemon off;'