#!/bin/sh

# Check if APP_ENV is set to dev
if [ "$APP_ENV" = "dev" ]; then
    echo "APP_ENV=dev set. Forcing HTTP mode for local development."
    cp /etc/nginx/nginx.http.conf /etc/nginx/conf.d/default.conf

# Otherwise, check if certs exist AND are actual files
elif [ -f "/etc/certs/server.crt" ] && [ -f "/etc/certs/server.key" ]; then
    echo "SSL certificates found. Starting Vue frontend in HTTPS mode."
    cp /etc/nginx/nginx.https.conf /etc/nginx/conf.d/default.conf

# Fallback if no certs are found and not in dev mode
else
    echo "No valid SSL certificates found. Falling back to HTTP mode."
    cp /etc/nginx/nginx.http.conf /etc/nginx/conf.d/default.conf
fi

# Execute the default Docker command
exec "$@"