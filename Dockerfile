# syntax=docker/dockerfile:1

ARG PHP_VERSION=8.5
ARG PHP_VARIANT=cli

FROM php:${PHP_VERSION}-${PHP_VARIANT}-trixie

ENV LC_ALL=C.UTF-8

ENV COMPOSER_HOME=/composer
ENV PATH="${PATH}:${COMPOSER_HOME}/vendor/bin"

RUN <<EOF
    set -eux
    apt-get update
    apt-get install -y --no-install-recommends \
        make \
        git \
        unzip
    rm -rf /var/lib/apt/lists/*
    # Mounted projects are often owned by a host user with a different UID
    git config --system --add safe.directory '*'
EOF

COPY --from=mlocati/php-extension-installer:2 /usr/bin/install-php-extensions /usr/local/bin/

ARG XDEBUG

RUN <<EOF
    set -eux
    # opcache is enabled in all base images, mbstring is missing from 8.6.
    # The installer builds sockets first, compiles event with sockets support
    # and names its ini xx-php-ext-event.ini, so event is loaded after sockets.
    install-php-extensions \
        @composer \
        mbstring \
        uv \
        pcntl \
        shmop \
        sysvsem \
        sockets \
        intl \
        bcmath \
        pgsql \
        pdo_pgsql \
        event \
        "${XDEBUG:-xdebug}"
    ln -s /usr/local/bin/composer /usr/local/bin/c
EOF

# Loaded first, so any user .ini in conf.d/ can override these defaults
COPY <<EOF /usr/local/etc/php/conf.d/00-xdebug.ini
xdebug.mode=off
xdebug.client_host=host.docker.internal
xdebug.log=/xdebug.log
EOF

RUN <<EOF
    set -eux
    groupadd -g 1000 dev
    useradd -m -u 1000 -g dev -s /bin/bash dev
    # The Composer installer has already written its public keys as root.
    chown -R dev:dev ${COMPOSER_HOME}
    # Writable for any user, so the image can run with --user matching the host UID
    touch /xdebug.log
    chmod 666 /xdebug.log
EOF

USER 1000:1000

# Weekly rebuilds install the latest Composer tools, checked by the smoke test.
# hadolint ignore=DL3069
RUN <<EOF
    set -eux
    composer global config allow-plugins.ergebnis/composer-normalize true
    composer global require --no-cache \
        friendsofphp/php-cs-fixer \
        phpyh/coding-standard \
        phpstan/phpstan \
        phpstan/phpstan-strict-rules \
        phpstan/phpstan-phpunit \
        rector/rector \
        shipmonk/composer-dependency-analyser \
        ergebnis/composer-normalize
    # PHPStan ships its turbo extension for every OS (~55 MB), keep only this platform's.
    # If this platform's directory is not found (layout changed), keep everything.
    turbo=${COMPOSER_HOME}/vendor/phpstan/phpstan/turbo-ext
    case $(uname -m) in
        aarch64) platform=linux-gnu-arm64 ;;
        *) platform=linux-gnu-$(uname -m) ;;
    esac
    if [ -d "${turbo}/${platform}" ]; then
        find "${turbo}" -mindepth 1 -maxdepth 1 -type d ! -name "${platform}" -exec rm -rf {} +
    fi
    # Writable for any user, so the image can run with --user matching the host UID
    mkdir -p ${COMPOSER_HOME}/cache
    chmod -R a+rwX ${COMPOSER_HOME}
EOF
