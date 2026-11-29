targetScope = 'subscription'

@description('Short name used to derive all resource names.')
@minLength(3)
@maxLength(12)
param environmentName string

@description('Azure region for all resources.')
param location string

@description('Object ID of the person who runs azd up. Becomes a member of the Admins group.')
param deployerPrincipalId string = deployer().objectId

@description('Object IDs of developers to add to the Devs group.')
param developerPrincipalIds array = []

@description('Name of the database.')
param databaseName string = 'todo'

var tags = {
  'azd-env-name': environmentName
  sample: 'azure-sql-passwordless'
}

resource rg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: 'rg-${environmentName}'
  location: location
  tags: tags
}

module resources 'resources.bicep' = {
  name: 'resources'
  scope: rg
  params: {
    environmentName: environmentName
    location: location
    deployerPrincipalId: deployerPrincipalId
    developerPrincipalIds: developerPrincipalIds
    databaseName: databaseName
    tags: tags
  }
}

output AZURE_RESOURCE_GROUP string = rg.name
output AZURE_SQL_SERVER string = resources.outputs.sqlServerName
output AZURE_SQL_SERVER_FQDN string = resources.outputs.sqlServerFqdn
output AZURE_SQL_DATABASE string = resources.outputs.databaseName
output AZURE_SQL_CONNECTION_STRING string = resources.outputs.sqlConnectionString
output SQL_ADMINS_GROUP string = resources.outputs.adminsGroupName
output SQL_DEVS_GROUP string = resources.outputs.devsGroupName
output SQL_APP_GROUP string = resources.outputs.appGroupName
output APP_C_NAME string = resources.outputs.appCName
output APP_A_URL string = resources.outputs.appAUrl
output APP_B_URL string = resources.outputs.appBUrl
output APP_C_URL string = resources.outputs.appCUrl
