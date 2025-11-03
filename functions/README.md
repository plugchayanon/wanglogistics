# Cloud Functions for Logistics App

This directory contains Firebase Cloud Functions for the Logistics application, specifically designed to handle API synchronization from Wang Pharma and manage pickup data.

## 🚀 Features

### Route Management Functions
- **syncRouteData**: Sync route data from external API to Firestore
- **syncRouteDataHTTP**: HTTP endpoint for route sync (testing purposes)
- **getRouteSyncStatus**: Get current route sync status and statistics

### Pickup Management Functions  
- **syncPickupData**: Sync pickup data for a specific route from Wang Pharma API
- **syncAllPickupData**: Batch sync pickup data for all available routes
- **syncPickupDataHTTP**: HTTP endpoint for pickup sync (testing purposes)
- **getPickupSyncStatus**: Get pickup sync status for a specific route

## 🏗️ Architecture

### Data Flow
```
Wang Pharma API → Cloud Functions → Firebase Firestore → Flutter App
```

### Firestore Structure
```
Logistics/
├── routes/
│   ├── routes: [Route]
│   ├── last_sync: Timestamp
│   └── sync_by: String
├── pickup/
│   └── route/
│       └── [routeCode]/
│           ├── customers/
│           │   └── [memCode] → Pickup
│           ├── last_sync: Timestamp
│           └── total_pickups: Number
└── pickup_batch_sync/
    ├── last_sync: Timestamp
    ├── total_routes: Number
    └── sync_results: Array
```

## 🔧 Setup

### Prerequisites
- Node.js 18 or higher
- Firebase CLI installed globally
- Firebase project configured

### Installation
```bash
# Install dependencies
cd functions
npm install

# Login to Firebase (if not already logged in)
firebase login

# Set Firebase project
firebase use your-project-id
```

### Configuration
1. Update the API endpoints in `index.js`
2. Configure Firebase project settings
3. Set up appropriate IAM permissions

## 📦 Deployment

### Using PowerShell (Windows)
```powershell
.\deploy-functions.ps1
```

### Using Bash (Linux/Mac)
```bash
chmod +x deploy-functions.sh
./deploy-functions.sh
```

### Manual Deployment
```bash
cd functions
npm install
npm run build
firebase deploy --only functions
```

## 🧪 Testing

### HTTP Endpoints (for testing)
- **Route Sync**: `POST https://your-region-your-project.cloudfunctions.net/syncRouteDataHTTP`
- **Pickup Sync**: `POST https://your-region-your-project.cloudfunctions.net/syncPickupDataHTTP`
  ```json
  {
    "route": "R001"
  }
  ```

### Using Firebase Console
1. Go to Firebase Console → Functions
2. Select your function
3. Use the "Test" tab to invoke functions

### Using Flutter App
```dart
import 'services/cloud_functions_service.dart';

// Sync pickup data for a route
final result = await CloudFunctionsService.syncPickupData('R001');

// Sync all routes
final batchResult = await CloudFunctionsService.syncAllPickupData();

// Get sync status
final status = await CloudFunctionsService.getPickupSyncStatus('R001');
```

## 🔍 Monitoring

### Logs
- Check Firebase Console → Functions → Logs
- Use `firebase functions:log` command

### Performance
- Monitor execution time and memory usage
- Set up Cloud Monitoring alerts

### Error Handling
- Functions include comprehensive error handling
- Failed operations are logged with details
- Batch operations track success/failure rates

## 📊 API Integration

### Wang Pharma API
- **Endpoint**: `https://www.wangpharma.com/API/1061/pickup.php`
- **Parameters**: `?route={routeCode}`
- **Method**: GET
- **Response**: JSON array of pickup objects

### Data Transformation
The functions handle:
- Data validation and sanitization
- Type conversion (strings to numbers where needed)
- Timestamp management (created_at, updated_at)
- Incremental updates based on `lg_set` + `lg_box` changes

## 🔒 Security

### Authentication
- All callable functions require Firebase Authentication
- HTTP endpoints can be secured with API keys (optional)

### Data Access
- Functions run with Firebase Admin privileges
- Firestore security rules still apply for client access

### Rate Limiting
- Built-in delays between batch operations
- Respectful API usage patterns

## 🐛 Troubleshooting

### Common Issues

1. **Deployment Fails**
   - Check Node.js version (18+ required)
   - Ensure Firebase CLI is up to date
   - Verify project permissions

2. **Function Timeout**
   - Increase timeout in firebase.json
   - Optimize batch sizes for large datasets

3. **API Errors**
   - Check Wang Pharma API availability
   - Verify route parameters
   - Monitor network connectivity

4. **Authentication Errors**
   - Ensure user is signed in to Firebase Auth
   - Check IAM permissions
   - Verify project configuration

### Debug Mode
Enable debug logging by setting:
```bash
firebase functions:config:set debug.enabled=true
firebase deploy --only functions
```

## 🚀 Performance Optimization

### Best Practices
- Use batch operations for Firestore writes
- Implement proper error handling and retries
- Cache frequently accessed data
- Monitor and optimize cold starts

### Scaling
- Functions automatically scale with demand
- Consider using Firestore triggers for real-time updates
- Implement queue systems for heavy workloads

## 📝 Maintenance

### Regular Tasks
- Monitor function performance metrics
- Update dependencies regularly
- Review and optimize database queries
- Check API endpoint availability

### Updates
1. Test changes locally first
2. Deploy to staging environment
3. Run integration tests
4. Deploy to production with monitoring

## 🤝 Contributing

1. Follow the existing code structure
2. Add comprehensive error handling
3. Include logging for debugging
4. Test thoroughly before deployment
5. Update documentation as needed

## 📞 Support

For issues or questions:
1. Check the troubleshooting section
2. Review Firebase Console logs
3. Contact the development team

---

**Last Updated**: $(Get-Date -Format "yyyy-MM-dd")
**Version**: 1.0.0