var name = substring(uniqueString(resourceGroup().id), 0, 5)
param appName string = 'contoso-support-app'
param image string
param location string = resourceGroup().location
param targetPort int = 8080
param external bool = true

// Use existing Container Apps environment and user-assigned identity from the same resource group
resource env 'Microsoft.App/managedEnvironments@2024-03-01' existing = {
  name: 'aca-env-${name}'
}

resource uami 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = {
  name: 'uami-pull-${name}'
}

var registryServer = toLower('acr${name}.azurecr.io')
var appFullName = toLower('aca-${appName}-${name}')
var fullImage = '${registryServer}/${image}'

resource app 'Microsoft.App/containerApps@2024-03-01' = {
  name: take(appFullName, 31)
  location: location
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${uami.id}': {}
    }
  }
  properties: {
    managedEnvironmentId: env.id
    configuration: {
      ingress: {
        external: external
        targetPort: targetPort
      }
      registries: [
        {
          server: registryServer
          identity: uami.id
        }
      ]
    }
    template: {
      containers: [
        {
          name: '${appName}-container'
          image: fullImage
          probes: []
        }
      ]
      scale: {
        minReplicas: 1
        maxReplicas: 1
      }
    }
  }
}

output containerAppId string = app.id
output containerAppName string = app.name
