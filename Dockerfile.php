# Using an official PHP 8.6.1 image as base image
FROM php:8.6.1-fpm-alpine

# Set working directory
WORKDIR /var/www/html

# Install runtime utilities (mysql-client for CLI, git & unzip for Composer)
RUN apk add --no-cache \
    mysql-client \
    git \
    unzip

# Install bundled PHP extensions using docker-php-extension-installer
# (Automatically resolves runtime/build Alpine packages and cleans up build deps)
# Note: opcache is already built into PHP 8.5+
COPY --from=mlocati/php-extension-installer:latest /usr/bin/install-php-extensions /usr/local/bin/

RUN install-php-extensions \
    mysqli \
    pdo_mysql \
    zip \
    intl \
    gd \
    mbstring \
    exif \
    pcntl \
    bcmath

# Compile phpredis 6.4.0RC3 from source
# (PEAR/PECL is removed in official PHP 8.6+ images, and phpredis < 6.4.0 fails on PHP 8.6)
RUN apk add --no-cache --virtual .redis-build-deps $PHPIZE_DEPS \
    && docker-php-source extract \
    && mkdir -p /usr/src/php/ext/redis \
    && curl -fsSL https://github.com/phpredis/phpredis/archive/refs/tags/6.4.0RC3.tar.gz | tar xz -C /usr/src/php/ext/redis --strip-components=1 \
    && docker-php-ext-install -j"$(nproc)" redis \
    && docker-php-source delete \
    && apk del --no-network .redis-build-deps

# Configure PHP for development and apply custom settings
RUN mv "$PHP_INI_DIR/php.ini-development" "$PHP_INI_DIR/php.ini"
COPY docker/php/php.ini "$PHP_INI_DIR/conf.d/99-custom.ini"

# Install Composer globally
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# Ignore upper-bound PHP constraints (php+) in Composer while still enforcing minimum PHP versions
# (e.g. codeigniter4/framework v4.7.x locks laminas/laminas-escaper ~2.18.0 which caps PHP at ~8.5.0)
ENV COMPOSER_IGNORE_PLATFORM_REQ=php+

# Expose port 9000 and start php-fpm server
EXPOSE 9000
CMD ["php-fpm"]