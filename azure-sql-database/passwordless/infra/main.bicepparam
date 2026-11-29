using 'main.bicep'

param environmentName = readEnvironmentVariable('AZURE_ENV_NAME', 'passwordless')
param location = readEnvironmentVariable('AZURE_LOCATION', 'swedencentral')
