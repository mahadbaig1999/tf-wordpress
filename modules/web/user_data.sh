#!/bin/bash
# First-boot WordPress install for Amazon Linux 2023. Log: /var/log/cloud-init-output.log
set -euo pipefail
trap 'echo "WordPress setup FAILED at line $LINENO"' ERR

export AWS_DEFAULT_REGION="${region}"

dnf install -y httpd php php-mysqlnd jq tar openssl

# WordPress database password: reuse it if this instance is a replacement
if ! WP_PASS=$(aws ssm get-parameter --name "${param_name}" --with-decryption \
      --query Parameter.Value --output text 2>/dev/null); then
  WP_PASS=$(openssl rand -hex 24)
  aws ssm put-parameter --name "${param_name}" --type SecureString --value "$WP_PASS" >/dev/null
fi

SECRET=$(aws secretsmanager get-secret-value --secret-id "${secret_arn}" \
  --query SecretString --output text)
ADMIN_USER=$(echo "$SECRET" | jq -r .username)
ADMIN_PASS=$(echo "$SECRET" | jq -r .password)
export ADMIN_USER ADMIN_PASS WP_PASS

# Create a limited database user (RDS MySQL 8.4 requires TLS)
php <<'PHP'
<?php
mysqli_report(MYSQLI_REPORT_ERROR | MYSQLI_REPORT_STRICT);
$db = mysqli_init();
$db->real_connect('${db_host}', getenv('ADMIN_USER'), getenv('ADMIN_PASS'), null, 3306, null, MYSQLI_CLIENT_SSL);
$pass = $db->real_escape_string(getenv('WP_PASS'));
$db->query("CREATE USER IF NOT EXISTS 'wordpress'@'%' IDENTIFIED BY '$pass'");
$db->query("ALTER USER 'wordpress'@'%' IDENTIFIED BY '$pass'");
$db->query("GRANT ALL PRIVILEGES ON wordpress.* TO 'wordpress'@'%'");
PHP

curl -fsSL https://wordpress.org/latest.tar.gz | tar -xz --strip-components=1 -C /var/www/html

# Write the WordPress config file
{
  echo "<?php"
  echo "define('DB_NAME', 'wordpress');"
  echo "define('DB_USER', 'wordpress');"
  echo "define('DB_PASSWORD', '$WP_PASS');"
  echo "define('DB_HOST', '${db_host}');"
  echo "define('MYSQL_CLIENT_FLAGS', MYSQLI_CLIENT_SSL);"
  for key in AUTH_KEY SECURE_AUTH_KEY LOGGED_IN_KEY NONCE_KEY AUTH_SALT SECURE_AUTH_SALT LOGGED_IN_SALT NONCE_SALT; do
    echo "define('$key', '$(openssl rand -hex 32)');"
  done
  echo '$table_prefix = "wp_";'
  echo "if (!defined('ABSPATH')) define('ABSPATH', __DIR__ . '/');"
  echo "require_once ABSPATH . 'wp-settings.php';"
} > /var/www/html/wp-config.php

chown -R apache:apache /var/www/html
chmod 640 /var/www/html/wp-config.php
systemctl enable --now php-fpm httpd

#Add certbot certificate to domain
if [ -n "${domain_name}" ]; then
  dnf install -y mod_ssl certbot python3-certbot-apache
  cat > /etc/httpd/conf.d/site.conf <<CONF
<VirtualHost *:80>
  ServerName ${domain_name}
  DocumentRoot /var/www/html
</VirtualHost>
CONF
  systemctl restart httpd

  # Wait up to about 10 minutes for the Elastic IP to attach
  for i in $(seq 1 60); do
    [ "$(curl -s https://checkip.amazonaws.com)" = "${eip}" ] && break
    sleep 10
  done

  certbot --apache -d "${domain_name}" --redirect --non-interactive \
    --agree-tos -m "${cert_email}" || echo "CERTBOT FAILED"
  systemctl enable --now certbot-renew.timer
fi
