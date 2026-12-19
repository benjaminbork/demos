targetScope = 'subscription'

@description('Short name used to derive all resource names.')
@minLength(3)
@maxLength(12)
param environmentName string

@description('Azure region for all resources.')
param location string

@description('Name of the database.')
param databaseName string = 'todos'

var tags = {
  'azd-env-name': environmentName
  sample: 'azure-sql-container-integration-tests'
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
    databaseName: databaseName
    // You, the person who runs azd up, become the server's Microsoft Entra admin.
    adminObjectId: deployer().objectId
    adminLogin: deployer().userPrincipalName
    tags: tags
  }
}

output AZURE_RESOURCE_GROUP string = rg.name
output AZURE_SQL_SERVER string = resources.outputs.sqlServerName
output AZURE_SQL_SERVER_FQDN string = resources.outputs.sqlServerFqdn
output AZURE_SQL_DATABASE string = resources.outputs.databaseName
output APP_NAME string = resources.outputs.appName
output APP_URL string = resources.outputs.appUrl
