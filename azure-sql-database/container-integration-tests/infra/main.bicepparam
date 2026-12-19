using 'main.bicep'

param environmentName = readEnvironmentVariable('AZURE_ENV_NAME', 'sqltests')
param location = readEnvironmentVariable('AZURE_LOCATION', 'swedencentral')
