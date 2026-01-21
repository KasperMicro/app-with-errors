var name = substring(uniqueString(resourceGroup().id), 0, 5)
param location string = resourceGroup().location

// Container registry
resource acr 'Microsoft.ContainerRegistry/registries@2023-11-01-preview' = {
  name: 'acr${name}'
  location: location
  sku: { name: 'Basic' }
  properties: {}
}

// Azure Container Apps managed environment
resource env 'Microsoft.App/managedEnvironments@2024-03-01' = {
  name: 'aca-env-${name}'
  location: location
  properties: {}
}

// User assigned managed identity
resource uami 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'uami-pull-${name}'
  location: location
}

// Role assignment for ACR pull
resource acrPullRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(acr.id, uami.id, '7f951dda-4ed3-4680-a7ca-43fe172d538d')
  scope: acr
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d')
    principalId: uami.properties.principalId
    principalType: 'ServicePrincipal'
  }
}
