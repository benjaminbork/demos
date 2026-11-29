# Creates what Bicep can't: the todo table, the database users and their roles.
# Runs after azd provision, signed in as you (a member of the Admins group).
$ErrorActionPreference = 'Stop'

# 1. Find go-sqlcmd. The older ODBC sqlcmd can't sign in with your az login.
$candidates = @(Get-Command sqlcmd -All -ErrorAction SilentlyContinue | ForEach-Object Source) +
    @("$env:ProgramFiles\SqlCmd\sqlcmd.exe")
$sqlcmd = $candidates | Where-Object { $_ -and (Test-Path $_) } | Where-Object {
    & $_ --version *> $null
    $LASTEXITCODE -eq 0
} | Select-Object -First 1
if (-not $sqlcmd) {
    throw 'go-sqlcmd not found. Install it with "winget install sqlcmd" and run "azd hooks run postprovision".'
}

# 2. Allow your current IP through the server firewall.
$ip = if ($env:CLIENT_IP) { $env:CLIENT_IP } else { (Invoke-RestMethod -Uri 'https://api.ipify.org').Trim() }
Write-Host "Adding firewall rule for $ip"
az sql server firewall-rule create `
    --resource-group $env:AZURE_RESOURCE_GROUP `
    --server $env:AZURE_SQL_SERVER `
    --name 'deployer' `
    --start-ip-address $ip `
    --end-ip-address $ip `
    --output none
if ($LASTEXITCODE -ne 0) { throw 'Could not add the firewall rule.' }

# 3. Run setup.sql with your Entra sign-in. Retries while the firewall rule
#    and your new Admins group membership take effect.
$setupSql = Join-Path $PSScriptRoot '..\sql\setup.sql'
for ($attempt = 1; $attempt -le 5; $attempt++) {
    & $sqlcmd -S $env:AZURE_SQL_SERVER_FQDN -d $env:AZURE_SQL_DATABASE `
        --authentication-method ActiveDirectoryDefault `
        -b -i $setupSql `
        -v "AppGroup=$env:SQL_APP_GROUP" "DevsGroup=$env:SQL_DEVS_GROUP" "AppC=$env:APP_C_NAME"
    if ($LASTEXITCODE -eq 0) {
        Write-Host 'Database users and roles are ready.'
        exit 0
    }
    Write-Host "Attempt $attempt failed, retrying in 30 seconds..."
    Start-Sleep -Seconds 30
}

throw @'
setup.sql failed. If the error is "Login failed", your cached token was issued before
you joined the Admins group. Run "az logout", "az login" and then "azd hooks run postprovision".
'@
