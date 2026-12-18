# PHP with Oracle OCI8 / PDO_OCI support (multi-version)
ARG PHP_VERSION=8.5
ARG ORACLE_VERSION=21
# Empty = derived from ORACLE_VERSION (19 -> 19.23.0.0.0, 21 -> 21.13.0.0.0)
ARG ORACLE_RELEASE=

# ---------------------------------------------------------------------------
# Stage 1: download and unpack the Oracle Instant Client
# ---------------------------------------------------------------------------
FROM alpine:3.21 AS instantclient

ARG ORACLE_VERSION
ARG ORACLE_RELEASE

RUN apk add --no-cache wget unzip

RUN set -eux; \
    release="$ORACLE_RELEASE"; \
    if [ -z "$release" ]; then \
        case "$ORACLE_VERSION" in \
            19) release=19.23.0.0.0 ;; \
            21) release=21.13.0.0.0 ;; \
            *) echo "Unsupported Oracle version: $ORACLE_VERSION" >&2; exit 1 ;; \
        esac; \
    fi; \
    code=$(echo "$release" | tr -d .); \
    base="https://download.oracle.com/otn_software/linux/instantclient/${code}"; \
    mkdir -p /opt/oracle; \
    cd /opt/oracle; \
    for pkg in basic sdk; do \
        wget -q "${base}/instantclient-${pkg}-linux.x64-${release}dbru.zip"; \
        unzip -qo "instantclient-${pkg}-linux.x64-${release}dbru.zip"; \
    done; \
    rm -f -- *.zip; \
    dir=$(ls -d instantclient_* | head -1); \
    # Stable path whatever the Instant Client version
    ln -s "$dir" instantclient; \
    cd "$dir"; \
    for lib in libclntsh libclntshcore libocci; do \
        versioned=$(ls ${lib}.so.* 2>/dev/null | head -1 || true); \
        [ -n "$versioned" ] && ln -sf "$versioned" "${lib}.so"; \
    done

# ---------------------------------------------------------------------------
# Stage 2: final image
# ---------------------------------------------------------------------------
FROM php:${PHP_VERSION}-cli

ARG PHP_VERSION
ARG ORACLE_VERSION

LABEL maintainer="docker-php-oci8"
LABEL php.version="${PHP_VERSION}"
LABEL oracle.version="${ORACLE_VERSION}"

# Runtime dependencies (libaio for Instant Client, git/unzip for Composer)
# Debian 11 (bullseye, PHP 7.4 / 8.0 images) is EOL: its repositories moved to archive.debian.org
RUN if grep -q 'VERSION_CODENAME=bullseye' /etc/os-release; then \
        sed -i 's|deb.debian.org|archive.debian.org|g; s|security.debian.org|archive.debian.org|g; /bullseye-updates/d' /etc/apt/sources.list; \
        echo 'Acquire::Check-Valid-Until "false";' > /etc/apt/apt.conf.d/99archive; \
    fi \
    && apt-get update \
    && apt-get install -y --no-install-recommends git unzip \
    && (apt-get install -y --no-install-recommends libaio1t64 || apt-get install -y --no-install-recommends libaio1) \
    && rm -rf /var/lib/apt/lists/* \
    && if [ -f /usr/lib/x86_64-linux-gnu/libaio.so.1t64 ] && [ ! -f /usr/lib/x86_64-linux-gnu/libaio.so.1 ]; then \
        ln -s /usr/lib/x86_64-linux-gnu/libaio.so.1t64 /usr/lib/x86_64-linux-gnu/libaio.so.1; \
    fi

COPY --from=instantclient /opt/oracle /opt/oracle

# Register the Instant Client libraries with the dynamic linker
# (no LD_LIBRARY_PATH needed, and no hard-coded version)
RUN echo /opt/oracle/instantclient > /etc/ld.so.conf.d/oracle-instantclient.conf \
    && ldconfig

COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer

# OCI8 and PDO_OCI.
# Built from the PECL tarballs instead of `pecl install`: the PHP 8.6 images
# no longer ship pecl/PEAR. Same procedure for every PHP version.
RUN set -eux; \
    php_version=$(php -r 'echo PHP_MAJOR_VERSION . "." . PHP_MINOR_VERSION;'); \
    instant=/opt/oracle/instantclient; \
    \
    pecl_build() { \
        name=$1; url=$2; configure_opt=$3; \
        mkdir -p "/tmp/$name"; \
        curl -fsSL "$url" | tar -xz -C "/tmp/$name" --strip-components=1; \
        (cd "/tmp/$name" && phpize && ./configure "$configure_opt" && make -j"$(nproc)" && make install); \
        rm -rf "/tmp/$name"; \
        docker-php-ext-enable "$name"; \
    }; \
    \
    case "$php_version" in \
        7.*) oci8=2.2.0 ;; \
        8.0) oci8=3.0.1 ;; \
        8.1) oci8=3.2.1 ;; \
        8.2) oci8=3.3.0 ;; \
        8.3) oci8=3.4.0 ;; \
        *)   oci8=3.4.1 ;; \
    esac; \
    echo "PHP $php_version: oci8 $oci8"; \
    pecl_build oci8 "https://pecl.php.net/get/oci8-$oci8.tgz" "--with-oci8=instantclient,$instant"; \
    \
    case "$php_version" in \
        7.*|8.0|8.1|8.2|8.3) \
            # bundled with PHP until 8.3 \
            instant_version=$(basename "$(readlink -f $instant)" | sed 's/^instantclient_//; s/_/./'); \
            docker-php-ext-configure pdo_oci --with-pdo-oci="instantclient,$instant,$instant_version"; \
            docker-php-ext-install pdo_oci ;; \
        8.4|8.5) \
            # PECL only from 8.4 \
            pecl_build pdo_oci "https://pecl.php.net/get/pdo_oci-1.2.0.tgz" "--with-pdo-oci=instantclient,$instant" ;; \
        *) \
            # pdo_oci 1.2.0 does not build on PHP 8.6 (EMPTY_SWITCH_DEFAULT_CASE removed): \
            # use the upstream commit that fixes it, until a release is published \
            pecl_build pdo_oci "https://github.com/php/pecl-database-pdo_oci/archive/950e4238e8c9bb0cc88aa4f4bd2d4813e4ef22ce.tar.gz" "--with-pdo-oci=instantclient,$instant" ;; \
    esac

COPY test-oci8.php /usr/local/bin/test-oci8.php
RUN chmod +x /usr/local/bin/test-oci8.php

# Verify installation
RUN php -m | grep -i oci8 && php -m | grep -i pdo_oci

WORKDIR /app

CMD ["php", "-a"]
