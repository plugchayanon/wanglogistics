# PowerShell script for deploying Firebase Firestore indexes

Write-Host "Deploying Firebase Firestore indexes..." -ForegroundColor Green

# Deploy Firestore indexes
firebase deploy --only firestore:indexes

Write-Host "Firestore indexes deployment completed!" -ForegroundColor Green

# Show current indexes status
Write-Host "Current indexes:" -ForegroundColor Yellow
firebase firestore:indexes