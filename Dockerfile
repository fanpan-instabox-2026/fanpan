FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive \
    HOME=/app \
    APACHE_RUN_USER=www-data \
    APACHE_RUN_GROUP=www-data \
    APACHE_LOG_DIR=/var/log/apache2 \
    APACHE_PID_FILE=/var/run/apache2/apache2.pid \
    APACHE_RUN_DIR=/var/run/apache2 \
    APACHE_LOCK_DIR=/var/lock/apache2

RUN apt-get update && apt-get install -y --no-install-recommends \
      apache2 libapache2-mod-php \
      mariadb-server mariadb-client \
      php php-cli php-fpm php-mysql php-gd php-curl php-zip php-mbstring \
      php-xml php-intl php-bcmath php-soap php-ldap php-imap php-redis \
      unzip curl wget ca-certificates openssl procps psmisc netcat-openbsd iproute2 \
    && a2enmod rewrite php8.2 || a2enmod rewrite \
    && rm -rf /var/lib/apt/lists/* /var/lib/mysql/*

RUN printf '[mysqld]\ninnodb_buffer_pool_size=64M\ninnodb_log_buffer_size=8M\nkey_buffer_size=8M\nmax_connections=30\ntable_open_cache=64\nperformance_schema=OFF\nthread_cache_size=4\n' > /etc/mysql/mariadb.conf.d/99-small.cnf \
    && printf 'memory_limit=128M\nupload_max_filesize=32M\npost_max_size=32M\n' > /etc/php/8.2/apache2/conf.d/99-small.ini \
    && cp /etc/php/8.2/apache2/conf.d/99-small.ini /etc/php/8.2/cli/conf.d/99-small.ini || true

RUN usermod -o -u 1000 mysql || true; \
    groupmod -o -g 1000 mysql || true; \
    usermod -o -u 1000 www-data || true; \
    groupmod -o -g 1000 www-data || true; \
    useradd -m -o -u 1000 -g 1000 appuser || true

WORKDIR /app
RUN mkdir -p /app /run/mysqld /var/lib/mysql /var/log/mysql \
      /var/log/apache2 /var/run/apache2 /var/lock/apache2 \
    && curl -fL --retry 3 -o /tmp/hf-kawang.zip \
      https://huggingface.co/spaces/fanpan-instabox-2026/fanpan/resolve/main/hf-kawang.zip \
    && unzip -o /tmp/hf-kawang.zip -d /app \
    && rm -f /tmp/hf-kawang.zip \
    && find /app -maxdepth 3 -name 'entrypoint.sh' -exec chmod +x {} \; \
    && ls -la /app \
    && chown -R 1000:1000 /app /run/mysqld /var/lib/mysql /var/log/mysql \
         /var/log/apache2 /var/run/apache2 /var/lock/apache2 /etc/apache2 \
    && chmod 750 /var/lib/mysql \
    && chmod 755 /run/mysqld \
    && chmod -R a+rwX /app /var/log/apache2 /var/run/apache2 /var/lock/apache2

EXPOSE 7860 10000
USER 1000
CMD ["/bin/bash", "-c", "set -x; export PORT=${PORT:-7860}; mkdir -p /run/mysqld /var/run/apache2 /var/lock/apache2 /var/log/apache2 2>/dev/null || true; ENTRY=$(find /app -maxdepth 3 -name entrypoint.sh | head -n 1); if [ -n \"$ENTRY\" ]; then sed -i \"s/7860/$PORT/g\" \"$ENTRY\"; find /app -maxdepth 2 \\( -name '*.conf' -o -name '*.sh' \\) -exec sed -i \"s/7860/$PORT/g\" {} + 2>/dev/null || true; cd \"$(dirname \"$ENTRY\")\" && exec /bin/bash \"$ENTRY\"; else cd /app && exec php -S 0.0.0.0:$PORT -t /app; fi"]
