# Using an official PHP image as base image
FROM php:8.6-fpm-alpine

# Set working directory
WORKDIR /var/www/html

# Install runtime utilities (mysql-client for CLI, git & unzip for Composer)
RUN apk add --no-cache \
    mysql-client \
    git \
    unzip

# Install PHP extensions using docker-php-extension-installer
# (PECL was removed from official PHP 8.6+ images; this also cleans up build deps)
# Note: opcache is already built into PHP 8.5+
COPY --from=mlocati/php-extension-installer:latest /usr/bin/install-php-extensions /usr/local/bin/

# phpredis 6.3.0 fails on PHP 8.6 (XtOffsetOf removed); use 6.4.0RC1 until 6.4.0 stable is released
RUN install-php-extensions \
    mysqli \
    pdo_mysql \
    zip \
    intl \
    gd \
    mbstring \
    exif \
    pcntl \
    bcmath \
    redis-6.4.0RC1

# Install Composer globally
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# Clear Composer cache before trying to create the project
# (Might be useful if we use composer create-project later)
RUN composer clear-cache


# Expose port 9000 and start php-fpm server
EXPOSE 9000
CMD ["php-fpm"]