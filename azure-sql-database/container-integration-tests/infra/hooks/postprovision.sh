#!/bin/sh
# Creates what Bicep can't: the App Service's database user.
# The todo table comes from the app itself: it applies its EF Core migrations at startup.
# Runs after azd provision, signed in as you (the server's Microsoft Entra admin).
set -e

# 1. go-sqlcmd is needed. The older ODBC sqlcmd can't sign in with your az login.
if ! sqlcmd --version >/dev/null 2>&1; then
  echo 'go-sqlcmd not found. Install it (https://aka.ms/go-sqlcmd) and run "azd hooks run postprovision".' >&2
  exit 1
fi

# 2. Allow your current IP through the server firewall.
ip="${CLIENT_IP:-$(curl -s https://api.ipify.org)}"
echo "Adding firewall rule for $ip"
az sql server firewall-rule create \
  --resource-group "$AZURE_RESOURCE_GROUP" \
  --server "$AZURE_SQL_SERVER" \
  --name deployer \
  --start-ip-address "$ip" \
  --end-ip-address "$ip" \
  --output none

# 3. Run users.sql with your Entra sign-in. Retries while the firewall rule takes effect.
users_sql="$(dirname "$0")/../sql/users.sql"
attempt=1
while [ "$attempt" -le 5 ]; do
  if sqlcmd -S "$AZURE_SQL_SERVER_FQDN" -d "$AZURE_SQL_DATABASE" \
      --authentication-method ActiveDirectoryDefault -b -i "$users_sql" \
      -v "AppName=$APP_NAME"; then
    echo "The app's database user is ready."
    exit 0
  fi
  echo "Attempt $attempt failed, retrying in 30 seconds..."
  attempt=$((attempt + 1))
  sleep 30
done

echo 'The database setup failed. If the error is "Login failed", sign in again with' >&2
echo '"az logout" and "az login", then run "azd hooks run postprovision".' >&2
exit 1
