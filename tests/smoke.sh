#!/bin/sh
# Smoke test of a built image: tests/smoke.sh <image>
set -eu

image=${1:?Usage: $0 <image>}

docker run --rm -i "$image" sh -eux <<'SH'
    test "$(whoami)" = dev
    test "$(getent passwd dev | cut -d: -f7)" = /bin/bash
    test -x /bin/bash
    grep -qx 'VERSION_CODENAME=trixie' /etc/os-release
    php -v
    # PHP 8.6's native Io\Poll backend supports sub-millisecond epoll timeouts.
    if php -r 'exit(PHP_VERSION_ID >= 80600 ? 0 : 1);'; then
        grep -qx '#define HAVE_EPOLL_PWAIT2 1' "$(php-config --include-dir)/main/php_config.h"
    fi
    # Extensions load without startup warnings, e.g. event loaded before sockets
    test -z "$(php -r '' 2>&1)"
    php -r '
        !PHP_ZTS || throw new Error("PHP must be built without thread safety");
        foreach (["Zend OPcache", "xdebug", "mbstring", "uv", "pcntl", "shmop", "sysvsem", "sockets", "intl", "bcmath", "pgsql", "pdo_pgsql", "event"] as $ext) {
            extension_loaded($ext) || throw new Error("Extension {$ext} is not loaded");
        }
        method_exists("EventUtil", "getSocketFd") || throw new Error("Event is built without sockets support");
        xdebug_info("mode") === [] || throw new Error("Xdebug is not off by default");
    '
    make --version | head -n1
    git --version
    unzip -v | head -n1
    composer --version
    # Global tools share dependencies: none of them is held back below its latest version
    composer global outdated --direct --strict
    c --version
    php-cs-fixer --version
    phpstan --version
    # Turbo extension for this platform survived the pruning in the Dockerfile
    echo '<?php' > /tmp/turbo.php
    phpstan analyse -l 0 -vvv --no-progress /tmp/turbo.php 2>&1 | grep '^Turbo extension: enabled'
    rector --version
    composer-dependency-analyser --version
    composer normalize --help >/dev/null
SH

# Any user can use Composer, Xdebug log and Git in a repository owned by someone else
docker run --rm -i --user 12345:12345 "$image" sh -eux <<'SH'
    test -w /composer/cache
    test -w /composer/composer.json
    test -w /xdebug.log
    composer global show >/dev/null
    XDEBUG_MODE=debug php -r ''
    grep -q 'Log opened' /xdebug.log
    git -C /composer init -q
    git -C /composer status >/dev/null
SH
