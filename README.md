# Contoso Customer Support API

A Flask-based REST API for managing customer support tickets, deployed on Azure Container Apps.

## Prerequisites

- [Azure CLI](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli) installed
- [Docker](https://www.docker.com/get-started) installed
- An active Azure subscription

## Deployment Guide

### Step 1: Login to Azure

```bash
az login
```

### Step 2: Set Variables

Set these variables to use throughout the deployment. Replace the values as needed:

```bash
# Set your subscription (optional if you only have one)
az account set --subscription "<your-subscription-id>"

# Define variables
$RESOURCE_GROUP="rg-contoso-support"
$LOCATION="swedencentral"
```

### Step 3: Create Resource Group

```bash
az group create --name $RESOURCE_GROUP --location $LOCATION
```

### Step 4: Deploy Infrastructure

This deploys the Azure Container Registry, Container Apps Environment, and User Assigned Managed Identity:

```bash
az deployment group create `
  --resource-group $RESOURCE_GROUP `
  --template-file infra.bicep
```

### Step 5: Get Container Registry Name

After the infrastructure is deployed, get the registry name:

```bash
$ACR_NAME=$(az acr list --resource-group $RESOURCE_GROUP --query "[0].name" -o tsv)
echo "Container Registry: $ACR_NAME"
```

### Step 6: Build and Push Docker Image

Login to the container registry and build/push the image:

```bash
# Login to ACR
az acr login --name $ACR_NAME

# Build and push image directly to ACR
az acr build --registry $ACR_NAME --image contoso-support:v1 .
```

### Step 7: Deploy the Application

Deploy the Container App with the image:

```bash
az deployment group create `
  --resource-group $RESOURCE_GROUP `
  --template-file deploy-app.bicep `
  --parameters image="contoso-support:v1"
```

### Step 8: Get the Application URL

```bash
az containerapp list --resource-group $RESOURCE_GROUP --query "[0].properties.configuration.ingress.fqdn" -o tsv
```

## Quick Deploy (All-in-One)

Copy and paste this entire script to deploy everything at once:

```powershell
# Variables - UPDATE THESE
$RESOURCE_GROUP="rg-contoso-support"
$LOCATION="swedencentral"

# Create resource group
az group create --name $RESOURCE_GROUP --location $LOCATION

# Deploy infrastructure
az deployment group create --resource-group $RESOURCE_GROUP --template-file infra.bicep

# Get ACR name
$ACR_NAME=$(az acr list --resource-group $RESOURCE_GROUP --query "[0].name" -o tsv)

# Build and push image
az acr build --registry $ACR_NAME --image contoso-support:v1 .

# Deploy app
az deployment group create --resource-group $RESOURCE_GROUP --template-file deploy-app.bicep --parameters image="contoso-support:v1"

# Get app URL
$APP_URL=$(az containerapp list --resource-group $RESOURCE_GROUP --query "[0].properties.configuration.ingress.fqdn" -o tsv)
echo "Application deployed at: https://$APP_URL"
```

## API Endpoints

Once deployed, the API exposes the following endpoints:

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/` | API information |
| GET | `/api/docs` | Swagger UI documentation |
| GET | `/openapi.json` | OpenAPI specification |
| GET | `/tickets` | Get all tickets |
| GET | `/tickets/{id}` | Get a specific ticket |
| POST | `/tickets` | Create a new ticket |

## Test the API

Create a new ticket:

```bash
curl -X POST "https://<your-app-url>/tickets" `
  -H "Content-Type: application/json" `
  -d '{"customer_name": "John Doe", "subject": "Login Issue", "description": "Cannot login to my account"}'
```

Get all tickets:

```bash
curl "https://<your-app-url>/tickets"
```

## Cleanup

To delete all resources:

```bash
az group delete --name $RESOURCE_GROUP --yes --no-wait
```
