targetScope = 'resourceGroup'

param environmentName string
param location string
param databaseName string

@description('Object ID of the server\'s Microsoft Entra admin: the person who runs azd up.')
param adminObjectId string

@description('Sign-in name of that admin, shown as the admin login on the server.')
param adminLogin string

param tags object

var suffix = uniqueString(resourceGroup().id, environmentName)

// --- Azure SQL ----------------------------------------------------------

resource sqlServer 'Microsoft.Sql/servers@2023-08-01' = {
  name: toLower('sql-${environmentName}-${suffix}')
  location: location
  tags: tags
  properties: {
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Enabled'
    // No administratorLogin and no password: the only admin is you, signed in with Microsoft Entra ID.
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'User'
      login: adminLogin
      sid: adminObjectId
      tenantId: tenant().tenantId
      azureADOnlyAuthentication: true // SQL logins disabled
    }
  }
}

// Lets the App Service reach the server. Demo shortcut: use private endpoints in production.
resource allowAzureServices 'Microsoft.Sql/servers/firewallRules@2023-08-01' = {
  parent: sqlServer
  name: 'AllowAllWindowsAzureIps'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// Basic, 5 DTU: the cheapest DTU tier, about 5 USD a month while it exists.
resource database 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: sqlServer
  name: databaseName
  location: location
  tags: tags
  sku: {
    name: 'Basic'
    tier: 'Basic'
    capacity: 5
  }
}

// --- App Service --------------------------------------------------------

resource plan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: 'asp-${environmentName}-${suffix}'
  location: location
  tags: tags
  kind: 'linux'
  sku: {
    name: 'F1' // Free tier: needs no VM quota. The app sleeps when idle.
  }
  properties: {
    reserved: true
  }
}

resource app 'Microsoft.Web/sites@2024-04-01' = {
  name: 'app-${environmentName}-${suffix}'
  location: location
  tags: union(tags, { 'azd-service-name': 'api' })
  kind: 'app,linux'
  identity: {
    type: 'SystemAssigned' // The app signs in to the database with this identity.
  }
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'DOTNET|11'
      alwaysOn: false // not available on the Free tier
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      connectionStrings: [
        {
          // No user name, no password: in App Service, "Active Directory Default"
          // is the app's managed identity. The tests set their own connection string
          // to the container instead.
          name: 'Todos'
          type: 'SQLAzure'
          connectionString: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Database=${database.name};Authentication=Active Directory Default;Encrypt=True;Connect Timeout=60'
        }
      ]
    }
  }
}

output sqlServerName string = sqlServer.name
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output databaseName string = database.name
output appName string = app.name
output appUrl string = 'https://${app.properties.defaultHostName}'
