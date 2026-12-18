# docker-php-oci8

[![Docker Build and Test](https://github.com/vitoo/docker-php-oci8/actions/workflows/test.yml/badge.svg)](https://github.com/vitoo/docker-php-oci8/actions/workflows/test.yml)

Docker images with PHP, OCI8, PDO_OCI, and Oracle Instant Client - supporting multiple PHP and Oracle versions.

## Features

- ✅ **Multiple PHP versions**: 7.4, 8.0, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6
- ✅ **Oracle Instant Client**: 21c (compatible with Oracle DB 11g-23c)
- ✅ **OCI8 and PDO_OCI**: Both extensions included and working

## Supported Combinations

| PHP Version | Oracle Instant Client | Image Tag |
|-------------|----------------------|-----------|
| 8.6 | 21c | `php-oci8:8.6`  |
| 8.5 | 21c | `php-oci8:8.5`  |
| 8.4 | 21c | `php-oci8:8.4`  |
| 8.3 | 21c | `php-oci8:8.3`  |
| 8.2 | 21c | `php-oci8:8.2`  |
| 8.1 | 21c | `php-oci8:8.1`  |
| 8.0 | 21c | `php-oci8:8.0`  |
| 7.4 | 21c | `php-oci8:7.4`  |

**Note:** All versions use Oracle 21c Instant Client, which is compatible with Oracle Database 11g, 12c, 18c, 19c, 21c, and 23c.

## Quick Start

### Option 1: Pull from Docker Hub (Recommended)

```bash
# Latest version (PHP 8.5 + Oracle 21c)
docker pull donvito/php-oci8:latest

# Specific version
docker pull donvito/php-oci8:8.6
docker pull donvito/php-oci8:8.5
docker pull donvito/php-oci8:8.4
docker pull donvito/php-oci8:8.3
docker pull donvito/php-oci8:8.2
```

### Option 2: Build Locally

```bash
# Build with default versions (PHP 8.5 + Oracle 21c)
docker build -t php-oci8 .

# Build with specific versions
docker build --build-arg PHP_VERSION=8.3 --build-arg ORACLE_VERSION=21 -t php-oci8:8.3 .
docker build --build-arg PHP_VERSION=8.6 -t php-oci8:8.6 .

# With Oracle Instant Client 19
docker build --build-arg ORACLE_VERSION=19 -t php-oci8:8.5-oracle19 .
```

## Usage

### Interactive PHP shell

```bash
docker run -it --rm donvito/php-oci8:8.5 php -a
```

### List installed PHP modules

```bash
docker run --rm donvito/php-oci8:8.5 php -m
```

You'll see `oci8` and `pdo_oci` in the output.

### Run a PHP script

```bash
docker run --rm -v $(pwd):/app donvito/php-oci8:8.5 php /app/your-script.php
```

### Run the test suite

```bash
docker run --rm donvito/php-oci8:8.5 php /usr/local/bin/test-oci8.php
```

### Using in your own Dockerfile

```dockerfile
FROM donvito/php-oci8:8.5

COPY . /app
WORKDIR /app

RUN composer install

CMD ["php", "index.php"]
```


## Connecting to Oracle Database

### Using OCI8

```php
<?php
$conn = oci_connect('username', 'password', 'localhost:1521/XEPDB1');
if (!$conn) {
    $e = oci_error();
    trigger_error(htmlentities($e['message'], ENT_QUOTES), E_USER_ERROR);
}

$stid = oci_parse($conn, 'SELECT * FROM your_table');
oci_execute($stid);

while ($row = oci_fetch_array($stid, OCI_ASSOC+OCI_RETURN_NULLS)) {
    print_r($row);
}

oci_free_statement($stid);
oci_close($conn);
?>
```

### Using PDO_OCI

```php
<?php
try {
    $pdo = new PDO('oci:dbname=localhost:1521/XEPDB1', 'username', 'password');
    $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);

    $stmt = $pdo->query('SELECT * FROM your_table');
    while ($row = $stmt->fetch(PDO::FETCH_ASSOC)) {
        print_r($row);
    }
} catch (PDOException $e) {
    echo 'Connection failed: ' . $e->getMessage();
}
?>
```

## Build Arguments

| Argument | Default | Description |
|----------|---------|-------------|
| `PHP_VERSION` | `8.5` | PHP version to use (7.4, 8.0, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6) |
| `ORACLE_VERSION` | `21` | Oracle Instant Client version (19, 21) |
| `ORACLE_RELEASE` | *(empty)* | Specific Oracle release, e.g. `19.28.0.0.0`. Empty = derived from `ORACLE_VERSION` (19 → 19.23.0.0.0, 21 → 21.13.0.0.0) |


## Notes

- OCI8 and PDO_OCI are built from the PECL sources (the PHP 8.6 images no longer ship `pecl`). PDO_OCI on PHP 8.6 uses the upstream commit that fixes the build, since release 1.2.0 does not compile there.
- PHP 8.6 images are ZTS (thread-safe) builds, as published by the official `php` image.
- PHP 7.4 and 8.0 images are based on Debian 11, which is EOL: apt is pointed at `archive.debian.org`.
- x86_64 only.

## Links

- [PHP OCI8 Documentation](https://www.php.net/manual/en/book.oci8.php)
- [Oracle Instant Client Downloads](https://www.oracle.com/database/technologies/instant-client/downloads.html)


