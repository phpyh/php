# Changelog

All notable changes to the images will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Image tags are moving, so changes are listed by the date (UTC) they were published.
Check when your local image was built with `docker image inspect --format '{{.Created}}' ghcr.io/phpyh/php:8.5`.

## 2026-12-16

### Changed

- Set Bash as the login shell for `dev`.
- **BC Break:** Switch all images from Alpine (musl) to Debian 13 Trixie (glibc). Replace `apk` commands with `apt-get` and Debian package names, and rebuild custom native extensions for glibc. On PHP 8.6 this enables `epoll_pwait2` for `Io\Poll` on Linux 5.11 and newer.

## 2026-12-15

### Added

- Add `shmop` and `sysvsem` extensions.

### Fixed

- Build Xdebug separately on PHP 8.2–8.5 to avoid a crash when debug logging starts.

## 2026-12-12

### Changed

- **BC Break:** Switch PHP 8.6 from ZTS to NTS using `php:8.6-nts-alpine`. Rebuild custom PHP extensions for NTS. If you need ZTS, pin a previous ZTS image by digest.

## 2026-11-20

### Changed

- Build `8.6` from the PHP 8.6.0 GA release instead of release candidates. Like the official `php:8.6` images, it is built with thread safety (ZTS), unlike 8.2–8.5. Xdebug stays at 3.6.0alpha1 until 3.6 is stable. The last release candidate stays available as `ghcr.io/phpyh/php:8.6-rc7`.

### Removed

- **BC Break:** Remove the `ev` extension. If you need it, install it in your own image: `USER root`, `RUN install-php-extensions ev`, `USER 1000:1000` on top of `FROM ghcr.io/phpyh/php:<version>`.

## 2026-11-18

### Added

- Tag release candidates with the RC number, e.g. `ghcr.io/phpyh/php:8.6-rc7`, to pin a specific RC.

## 2026-11-16

### Added

- Add `ev` and `event` extensions. `event` is built with `sockets` support.

## 2026-11-11

### Added

- Tag each image with the full PHP version as well, e.g. `ghcr.io/phpyh/php:8.5.12`.
- Add OCI labels and annotations (source, revision, creation date, license).
- Add `c` alias for `composer`.
- Trust all Git directories (`safe.directory=*`), so Git works in mounted repositories owned by another user.
- Support running the image as any user (`--user`): Composer home, Composer cache and the Xdebug log are writable by any user.

### Changed

- **BC Break:** The `dev` user has UID/GID `1000` instead of `10001`, matching the host user on most Linux systems. Files created in your projects by the old image (`vendor/`, `var/`, even `composer.json`) stay owned by `10001` and can't be modified, e.g. `composer require` fails with `./composer.json is not writable`. Fix the ownership once per project: `sudo chown -R "$(id -u):$(id -g)" .` on Linux, `xattr -rd user.containers.override_stat .` on macOS, or delete the generated directories and reinstall dependencies.
- Move Xdebug defaults to `00-xdebug.ini`, so any `.ini` in `conf.d/` overrides them.
- Append Composer global bin to `PATH` instead of prepending it, so global packages no longer shadow system binaries.
- Keep only this platform's PHPStan turbo extension, the image is ~50 MB smaller.

### Removed

- **BC Break:** Remove the `UID` and `GID` build arguments. Run the container with `--user` to use another UID.
- **BC Break:** Remove global Infection. Install it per project with `composer require --dev infection/infection`, not with `composer global require`: a global copy sees only global test framework adapters, and its `infection/extension-installer` registers the project's adapters in the global copy instead of the project.
