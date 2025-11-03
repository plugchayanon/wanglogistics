import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Service for calling Cloud Functions
class CloudFunctionsService {
  static final FirebaseFunctions _functions = FirebaseFunctions.instanceFor(region: 'asia-southeast1');
  
  /// Sync route data using Cloud Functions
  static Future<Map<String, dynamic>> syncRouteData() async {
    try {
      // Ensure user is authenticated
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // debugPrint('CloudFunctions: Calling syncRouteData...');
      
      final HttpsCallable callable = _functions.httpsCallable('syncRouteData');
      final HttpsCallableResult result = await callable.call();
      
      // debugPrint('CloudFunctions: syncRouteData completed successfully');
      
      return {
        'success': true,
        'data': result.data,
      };
    } catch (error) {
      debugPrint('CloudFunctions: syncRouteData error: $error');
      
      return {
        'success': false,
        'error': error.toString(),
      };
    }
  }

  /// Get route sync status using Cloud Functions
  static Future<Map<String, dynamic>> getRouteSyncStatus() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      debugPrint('CloudFunctions: Calling getRouteSyncStatus...');
      
      final HttpsCallable callable = _functions.httpsCallable('getRouteSyncStatus');
      final HttpsCallableResult result = await callable.call();
      
      debugPrint('CloudFunctions: getRouteSyncStatus completed successfully');
      
      return {
        'success': true,
        'data': result.data['data'],
      };
    } catch (error) {
      debugPrint('CloudFunctions: getRouteSyncStatus error: $error');
      
      return {
        'success': false,
        'error': error.toString(),
      };
    }
  }

  /// Sync pickup data for a specific route using Cloud Functions
  static Future<Map<String, dynamic>> syncPickupData(String routeCode) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      debugPrint('CloudFunctions: Calling syncPickupData for route: $routeCode');
      
      final HttpsCallable callable = _functions.httpsCallable('syncPickupData');
      final HttpsCallableResult result = await callable.call({
        'routeCode': routeCode,
      });
      
      debugPrint('CloudFunctions: syncPickupData completed successfully for route: $routeCode');
      
      return {
        'success': true,
        'data': result.data,
      };
    } catch (error) {
      debugPrint('CloudFunctions: syncPickupData error for route $routeCode: $error');
      
      return {
        'success': false,
        'error': error.toString(),
      };
    }
  }

  /// Sync pickup data for all routes using Cloud Functions
  static Future<Map<String, dynamic>> syncAllPickupData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      debugPrint('CloudFunctions: Calling syncAllPickupData...');
      
      final HttpsCallable callable = _functions.httpsCallable('syncAllPickupData');
      final HttpsCallableResult result = await callable.call();
      
      debugPrint('CloudFunctions: syncAllPickupData completed successfully');
      
      return {
        'success': true,
        'data': result.data,
      };
    } catch (error) {
      debugPrint('CloudFunctions: syncAllPickupData error: $error');
      
      return {
        'success': false,
        'error': error.toString(),
      };
    }
  }

  /// Get pickup sync status for a specific route using Cloud Functions
  static Future<Map<String, dynamic>> getPickupSyncStatus(String routeCode) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      debugPrint('CloudFunctions: Calling getPickupSyncStatus for route: $routeCode');
      
      final HttpsCallable callable = _functions.httpsCallable('getPickupSyncStatus');
      final HttpsCallableResult result = await callable.call({
        'routeCode': routeCode,
      });
      
      debugPrint('CloudFunctions: getPickupSyncStatus completed successfully for route: $routeCode');
      
      return {
        'success': true,
        'data': result.data['data'],
      };
    } catch (error) {
      debugPrint('CloudFunctions: getPickupSyncStatus error for route $routeCode: $error');
      
      return {
        'success': false,
        'error': error.toString(),
      };
    }
  }

  /// Test Cloud Functions connectivity
  static Future<bool> testConnection() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        debugPrint('CloudFunctions: User not authenticated for test');
        return false;
      }

      // Try to get route sync status as a simple connectivity test
      final result = await getRouteSyncStatus();
      return result['success'] == true;
    } catch (error) {
      debugPrint('CloudFunctions: Connection test failed: $error');
      return false;
    }
  }

  /// Get batch pickup sync status
  static Future<Map<String, dynamic>> getBatchSyncStatus() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // This would call a Cloud Function to get batch sync status from Firestore
      // For now, we'll implement a simple version
      
      return {
        'success': true,
        'data': {
          'last_sync': null,
          'total_routes': 0,
          'successful_routes': 0,
          'failed_routes': 0,
        },
      };
    } catch (error) {
      debugPrint('CloudFunctions: getBatchSyncStatus error: $error');
      
      return {
        'success': false,
        'error': error.toString(),
      };
    }
  }
}