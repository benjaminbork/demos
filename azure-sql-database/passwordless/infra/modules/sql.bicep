@description('Name of the logical server (globally unique).')
param serverName string

@description('Name of the database.')
param databaseName string

@description('Azure region.')
param location string

@description('Display name of the Entra group that becomes the Microsoft Entra admin of the server.')
param adminGroupName string

@description('Object ID of that Entra group.')
param adminGroupId string

@description('Tags applied to the resources.')
param tags object = {}

resource server 'Microsoft.Sql/servers@2023-08-01' = {
  name: serverName
  location: location
  tags: tags
  properties: {
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Enabled'
    // No administratorLogin and no password: the only admin is an Entra group.
    administrators: {
      administratorType: 'ActiveDirectory'
      principalType: 'Group'
      login: adminGroupName
      sid: adminGroupId
      tenantId: tenant().tenantId
      azureADOnlyAuthentication: true // SQL logins disabled
    }
  }
}

// Lets the App Services reach the server. Demo shortcut: use private endpoints in production.
resource allowAzureServices 'Microsoft.Sql/servers/firewallRules@2023-08-01' = {
  parent: server
  name: 'AllowAllWindowsAzureIps'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// Serverless: pauses after 60 idle minutes, so a forgotten demo costs little.
resource database 'Microsoft.Sql/servers/databases@2023-08-01' = {
  parent: server
  name: databaseName
  location: location
  tags: tags
  sku: {
    name: 'GP_S_Gen5'
    tier: 'GeneralPurpose'
    family: 'Gen5'
    capacity: 1
  }
  properties: {
    autoPauseDelay: 60
    minCapacity: json('0.5')
  }
}

output serverName string = server.name
output fqdn string = server.properties.fullyQualifiedDomainName
output databaseName string = database.name
