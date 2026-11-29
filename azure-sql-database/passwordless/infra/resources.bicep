targetScope = 'resourceGroup'

param environmentName string
param location string
param deployerPrincipalId string
param developerPrincipalIds array
param databaseName string
param tags object

var suffix = uniqueString(resourceGroup().id, environmentName)

// --- Entra groups -------------------------------------------------------

module adminsGroup 'modules/entra-group.bicep' = {
  name: 'group-admins'
  params: {
    displayName: 'SQL Admins (${environmentName})'
    uniqueName: 'sql-admins-${environmentName}'
    memberIds: [deployerPrincipalId]
  }
}

module devsGroup 'modules/entra-group.bicep' = {
  name: 'group-devs'
  params: {
    displayName: 'SQL Devs (${environmentName})'
    uniqueName: 'sql-devs-${environmentName}'
    memberIds: developerPrincipalIds
  }
}

// --- Azure SQL ----------------------------------------------------------

module sql 'modules/sql.bicep' = {
  name: 'sql'
  params: {
    serverName: 'sql-${environmentName}-${suffix}'
    databaseName: databaseName
    location: location
    adminGroupName: adminsGroup.outputs.displayName
    adminGroupId: adminsGroup.outputs.id
    tags: tags
  }
}

// No user name, no password: the app signs in with its managed identity,
// locally with your az login.
var sqlConnectionString = 'Server=tcp:${sql.outputs.fqdn},1433;Database=${sql.outputs.databaseName};Authentication=Active Directory Default;Encrypt=True;Connect Timeout=60'

// --- App Services -------------------------------------------------------

resource plan 'Microsoft.Web/serverfarms@2024-04-01' = {
  name: 'asp-${environmentName}-${suffix}'
  location: location
  tags: tags
  kind: 'linux'
  sku: {
    name: 'F1' // Free tier: needs no VM quota. Apps sleep when idle.
  }
  properties: {
    reserved: true
  }
}

var apps = [
  { service: 'app-a', label: 'App Service A' }
  { service: 'app-b', label: 'App Service B' }
  { service: 'app-c', label: 'App Service C' }
]

module app 'modules/app-service.bicep' = [
  for a in apps: {
    name: a.service
    params: {
      appName: '${a.service}-${environmentName}-${suffix}'
      serviceName: a.service
      displayLabel: a.label
      location: location
      planId: plan.id
      sqlConnectionString: sqlConnectionString
      tags: tags
    }
  }
]

// App Service A and B share their database permissions through this group.
// App Service C is not a member: it gets its own database user with fewer permissions.
module appGroup 'modules/entra-group.bicep' = {
  name: 'group-apps'
  params: {
    displayName: 'SQL Apps (${environmentName})'
    uniqueName: 'sql-apps-${environmentName}'
    memberIds: [
      app[0].outputs.principalId
      app[1].outputs.principalId
    ]
  }
}

output sqlServerName string = sql.outputs.serverName
output sqlServerFqdn string = sql.outputs.fqdn
output databaseName string = sql.outputs.databaseName
output sqlConnectionString string = sqlConnectionString
output adminsGroupName string = adminsGroup.outputs.displayName
output devsGroupName string = devsGroup.outputs.displayName
output appGroupName string = appGroup.outputs.displayName
output appCName string = app[2].outputs.name
output appAUrl string = app[0].outputs.url
output appBUrl string = app[1].outputs.url
output appCUrl string = app[2].outputs.url
