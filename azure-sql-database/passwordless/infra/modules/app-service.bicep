@description('Name of the Web App (globally unique). Also the name of its managed identity in Entra ID.')
param appName string

@description('azd service name from azure.yaml, e.g. app-a.')
param serviceName string

@description('Label the API shows in /whoami, e.g. App Service A.')
param displayLabel string

@description('Azure region.')
param location string

@description('Resource ID of the App Service plan.')
param planId string

@description('Connection string without credentials.')
param sqlConnectionString string

@description('Tags applied to the resources.')
param tags object = {}

resource app 'Microsoft.Web/sites@2024-04-01' = {
  name: appName
  location: location
  tags: union(tags, { 'azd-service-name': serviceName })
  kind: 'app,linux'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: planId
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'DOTNETCORE|10.0'
      alwaysOn: false // not available on the Free tier
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      healthCheckPath: '/health'
      appSettings: [
        {
          name: 'App__Name'
          value: displayLabel
        }
      ]
      connectionStrings: [
        {
          name: 'Todos'
          type: 'SQLAzure'
          connectionString: sqlConnectionString
        }
      ]
    }
  }
}

output name string = app.name
output principalId string = app.identity.principalId
output url string = 'https://${app.properties.defaultHostName}'
