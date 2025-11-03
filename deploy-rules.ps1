# PowerShell script for deploying Firebase Firestore Security Rules

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Firebase Firestore Rules Deployment  " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Check if Firebase CLI is installed
Write-Host "Checking Firebase CLI..." -ForegroundColor Yellow
$firebaseVersion = firebase --version 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Firebase CLI not found!" -ForegroundColor Red
    Write-Host "Please install Firebase CLI: npm install -g firebase-tools" -ForegroundColor Yellow
    exit 1
}
Write-Host "✅ Firebase CLI version: $firebaseVersion" -ForegroundColor Green
Write-Host ""

# Check if firestore.rules exists
Write-Host "Checking firestore.rules file..." -ForegroundColor Yellow
if (-not (Test-Path "firestore.rules")) {
    Write-Host "ERROR: firestore.rules file not found!" -ForegroundColor Red
    exit 1
}
Write-Host "✅ firestore.rules file found" -ForegroundColor Green
Write-Host ""

# Show current rules content
Write-Host "Current firestore.rules content:" -ForegroundColor Yellow
Write-Host "----------------------------------------" -ForegroundColor Gray
Get-Content "firestore.rules" | ForEach-Object { Write-Host $_ -ForegroundColor White }
Write-Host "----------------------------------------" -ForegroundColor Gray
Write-Host ""

# Ask for confirmation
$confirmation = Read-Host "Deploy these rules to Firebase? (y/n)"
if ($confirmation -ne 'y' -and $confirmation -ne 'Y') {
    Write-Host "Deployment cancelled." -ForegroundColor Yellow
    exit 0
}

Write-Host ""
Write-Host "Deploying Firebase Firestore Security Rules..." -ForegroundColor Green

# Deploy Firestore rules
firebase deploy --only firestore:rules

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "  ✅ Deployment Successful!            " -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Green
    Write-Host ""
    Write-Host "Firestore Security Rules have been updated!" -ForegroundColor Green
    Write-Host ""
    Write-Host "Key rules deployed:" -ForegroundColor Yellow
    Write-Host "  • vehicle_selections: Read (all), Write (owner only)" -ForegroundColor White
    Write-Host "  • Logistics/shipping: Read (all), Write (owner only)" -ForegroundColor White
    Write-Host "  • transfer_logs: Read (all), Write (authenticated users)" -ForegroundColor White
    Write-Host ""
} else {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Red
    Write-Host "  ❌ Deployment Failed!                " -ForegroundColor Red
    Write-Host "========================================" -ForegroundColor Red
    Write-Host ""
    Write-Host "Please check the error messages above." -ForegroundColor Red
    Write-Host ""
    exit 1
}
