extension microsoftGraphV1

@description('Display name of the security group. Azure SQL uses it as the database user name.')
param displayName string

@description('Client-provided key that makes the deployment idempotent. Cannot be changed once set.')
param uniqueName string

@description('Object IDs of users, groups or managed identities to add as members.')
param memberIds array = []

resource group 'Microsoft.Graph/groups@v1.0' = {
  uniqueName: uniqueName
  displayName: displayName
  mailEnabled: false
  mailNickname: uniqueName
  securityEnabled: true
  members: {
    relationshipSemantics: 'append'
    relationships: memberIds
  }
}

output id string = group.id
output displayName string = group.displayName
