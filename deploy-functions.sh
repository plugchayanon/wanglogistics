#!/bin/bash

# Cloud Functions Deployment Script for Logistics App
# This script deploys all Cloud Functions for the Logistics application

echo "🚀 Starting Cloud Functions deployment..."

# Check if Firebase CLI is installed
if ! command -v firebase &> /dev/null; then
    echo "❌ Firebase CLI is not installed. Please install it first:"
    echo "npm install -g firebase-tools"
    exit 1
fi

# Check if user is logged in to Firebase
if ! firebase projects:list &> /dev/null; then
    echo "❌ You are not logged in to Firebase. Please login first:"
    echo "firebase login"
    exit 1
fi

echo "✅ Firebase CLI is ready"

# Navigate to project root
cd "$(dirname "$0")"

# Check if functions directory exists
if [ ! -d "functions" ]; then
    echo "❌ Functions directory not found. Please run this script from the project root."
    exit 1
fi

echo "📦 Installing dependencies..."
cd functions
npm install

echo "🔨 Building functions..."
npm run build

echo "🌐 Deploying Cloud Functions to asia-southeast1..."

# Deploy all functions
firebase deploy --only functions --project logistics-app

echo "✅ Deployment completed!"
echo ""
echo "📋 Deployed functions:"
echo "  - syncRouteData: Sync route data from external API"
echo "  - syncRouteDataHTTP: HTTP endpoint for route sync (testing)"
echo "  - getRouteSyncStatus: Get route sync status"
echo "  - syncPickupData: Sync pickup data for specific route"
echo "  - syncAllPickupData: Sync pickup data for all routes"  
echo "  - syncPickupDataHTTP: HTTP endpoint for pickup sync (testing)"
echo "  - getPickupSyncStatus: Get pickup sync status"
echo ""
echo "🔗 Functions URLs:"
firebase functions:config:get --project logistics-app
echo ""
echo "📖 Usage in Flutter app:"
echo "  - Use CloudFunctionsService.syncPickupData(routeCode)"
echo "  - Use CloudFunctionsService.syncAllPickupData()"
echo "  - Use CloudFunctionsService.getPickupSyncStatus(routeCode)"
echo ""
echo "🎉 All functions deployed successfully!"