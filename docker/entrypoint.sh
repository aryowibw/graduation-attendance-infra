#!/bin/sh
set -e

role=${1:-app}

if [ "$role" = "app" ]; then
    php artisan config:cache
    php artisan route:cache
    php artisan view:cache
    php-fpm -D
    exec nginx -g "daemon off;"
elif [ "$role" = "worker-email" ]; then
    exec php artisan queue:work redis --queue=emails --sleep=3 --tries=3 --max-jobs=500
elif [ "$role" = "worker-checkin" ]; then
    exec php artisan queue:work redis --queue=high,default --sleep=1 --tries=3
elif [ "$role" = "reverb" ]; then
    exec php artisan reverb:start --host=0.0.0.0 --port=8081
else
    exec "$@"
fi
