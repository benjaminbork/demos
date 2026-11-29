#!/bin/sh
# Creates what Bicep can't: the todo table, the database users and their roles.
# Runs after azd provision, signed in as you (a member of the Admins group).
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

# 3. Run setup.sql with your Entra sign-in. Retries while the firewall rule
#    and your new Admins group membership take effect.
setup_sql="$(dirname "$0")/../sql/setup.sql"
attempt=1
while [ "$attempt" -le 5 ]; do
  if sqlcmd -S "$AZURE_SQL_SERVER_FQDN" -d "$AZURE_SQL_DATABASE" \
      --authentication-method ActiveDirectoryDefault \
      -b -i "$setup_sql" \
      -v "AppGroup=$SQL_APP_GROUP" "DevsGroup=$SQL_DEVS_GROUP" "AppC=$APP_C_NAME"; then
    echo 'Database users and roles are ready.'
    exit 0
  fi
  echo "Attempt $attempt failed, retrying in 30 seconds..."
  attempt=$((attempt + 1))
  sleep 30
done

echo 'setup.sql failed. If the error is "Login failed", your cached token was issued before' >&2
echo 'you joined the Admins group. Run "az logout", "az login" and then "azd hooks run postprovision".' >&2
exit 1
