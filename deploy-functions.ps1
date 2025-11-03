# Cloud Functions Deployment Script for Logistics App (Windows PowerShell)
# This script deploys all Cloud Functions for the Logistics application

Write-Host "🚀 Starting Cloud Functions deployment..." -ForegroundColor Green

# Check if Firebase CLI is installed
try {
    firebase --version | Out-Null
    Write-Host "✅ Firebase CLI is ready" -ForegroundColor Green
} catch {
    Write-Host "❌ Firebase CLI is not installed. Please install it first:" -ForegroundColor Red
    Write-Host "npm install -g firebase-tools"
    exit 1
}

# Check if user is logged in to Firebase
try {
    firebase projects:list | Out-Null
    Write-Host "✅ Firebase authentication is ready" -ForegroundColor Green
} catch {
    Write-Host "❌ You are not logged in to Firebase. Please login first:" -ForegroundColor Red
    Write-Host "firebase login"
    exit 1
}

# Navigate to functions directory
if (!(Test-Path "functions")) {
    Write-Host "❌ Functions directory not found. Please run this script from the project root." -ForegroundColor Red
    exit 1
}

Write-Host "📦 Installing dependencies..." -ForegroundColor Yellow
Set-Location functions

# Install dependencies
npm install
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Failed to install dependencies" -ForegroundColor Red
    exit 1
}

Write-Host "🔨 Building functions..." -ForegroundColor Yellow
npm run build
if ($LASTEXITCODE -ne 0) {
    Write-Host "⚠️ Build warnings or errors detected, but continuing..." -ForegroundColor Yellow
}

Write-Host "🌐 Deploying Cloud Functions to asia-southeast1..." -ForegroundColor Cyan

# Deploy all functions
firebase deploy --only functions
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Deployment failed" -ForegroundColor Red
    exit 1
}

Write-Host "✅ Deployment completed!" -ForegroundColor Green
Write-Host ""
Write-Host "📋 Deployed functions:" -ForegroundColor Cyan
Write-Host "  - syncRouteData: Sync route data from external API"
Write-Host "  - syncRouteDataHTTP: HTTP endpoint for route sync (testing)"
Write-Host "  - getRouteSyncStatus: Get route sync status"
Write-Host "  - syncPickupData: Sync pickup data for specific route"
Write-Host "  - syncAllPickupData: Sync pickup data for all routes"  
Write-Host "  - syncPickupDataHTTP: HTTP endpoint for pickup sync (testing)"
Write-Host "  - getPickupSyncStatus: Get pickup sync status"
Write-Host ""
Write-Host "📖 Usage in Flutter app:" -ForegroundColor Yellow
Write-Host "  - Use CloudFunctionsService.syncPickupData(routeCode)"
Write-Host "  - Use CloudFunctionsService.syncAllPickupData()"  
Write-Host "  - Use CloudFunctionsService.getPickupSyncStatus(routeCode)"
Write-Host ""
Write-Host "🎉 All functions deployed successfully!" -ForegroundColor Green

# Return to project root
Set-Location ..

Write-Host ""
Write-Host "🔧 Next steps:" -ForegroundColor Magenta
Write-Host "1. Test the functions using Firebase Console"
Write-Host "2. Update Flutter app to use Cloud Functions"
Write-Host "3. Test API synchronization in the app"
Write-Host ""