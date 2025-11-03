<?php

header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

// Handle OPTIONS request
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit();
}

// Only allow POST
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405);
    echo json_encode(['success' => false, 'error' => 'Method not allowed']);
    exit();
}

// Get request data
$input = file_get_contents('php://input');
$data = json_decode($input, true);

if (!$data) {
    http_response_code(400);
    echo json_encode(['success' => false, 'error' => 'Invalid JSON']);
    exit();
}

// Validate required fields
$title = $data['title'] ?? '';
$body = $data['body'] ?? '';
$target = $data['target'] ?? 'all';

if (empty($title) || empty($body)) {
    http_response_code(400);
    echo json_encode(['success' => false, 'error' => 'Title and body are required']);
    exit();
}

// ✅ Path to Service Account JSON file
$serviceAccountPath = __DIR__ . '/inventorywang-firebase-adminsdk.json';

if (!file_exists($serviceAccountPath)) {
    http_response_code(500);
    echo json_encode([
        'success' => false,
        'error' => 'Service Account file not found',
        'path' => $serviceAccountPath,
        'info' => 'Please place inventorywang-firebase-adminsdk.json in the same directory'
    ]);
    exit();
}

// ✅ Your Firebase Project ID
$projectId = 'inventorywang';

// Get FCM tokens based on target
$tokens = [];

if ($target === 'user' && !empty($data['userId'])) {
    $userId = $data['userId'];
    $token = getUserFCMToken($userId);
    if ($token) {
        $tokens[] = $token;
    }
} elseif ($target === 'route' && !empty($data['routeCode'])) {
    $routeCode = $data['routeCode'];
    $tokens = getRouteUserTokens($routeCode);
} elseif ($target === 'topic') {
    // Send to topic instead of specific tokens
    $topic = $data['topic'] ?? 'logistics_all';
    $result = sendToTopic($serviceAccountPath, $projectId, $title, $body, $topic, $data['data'] ?? []);
    echo json_encode($result);
    exit();
} elseif ($target === 'all') {
    $tokens = getAllUserTokens();
} elseif (!empty($data['tokens'])) {
    $tokens = $data['tokens'];
}

if (empty($tokens)) {
    http_response_code(404);
    echo json_encode([
        'success' => false, 
        'error' => 'No FCM tokens found',
        'target' => $target
    ]);
    exit();
}

// ✅ Send notifications to multiple tokens
$results = [];
$successCount = 0;
$failureCount = 0;

foreach ($tokens as $token) {
    $result = sendNotificationV1($serviceAccountPath, $projectId, $title, $body, $token, $data['data'] ?? []);
    
    if ($result['success']) {
        $successCount++;
    } else {
        $failureCount++;
    }
    
    $results[] = [
        'token' => substr($token, 0, 20) . '...',
        'success' => $result['success'],
        'error' => $result['error'] ?? null,
    ];
}

echo json_encode([
    'success' => $successCount > 0,
    'total_tokens' => count($tokens),
    'success_count' => $successCount,
    'failure_count' => $failureCount,
    'details' => $results,
]);

/**
 * ✅ Get OAuth 2.0 Access Token from Service Account
 */
function getAccessToken($serviceAccountPath) {
    $serviceAccount = json_decode(file_get_contents($serviceAccountPath), true);
    
    $now = time();
    $exp = $now + 3600; // Token expires in 1 hour
    
    // Create JWT
    $header = json_encode(['alg' => 'RS256', 'typ' => 'JWT']);
    $payload = json_encode([
        'iss' => $serviceAccount['client_email'],
        'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
        'aud' => 'https://oauth2.googleapis.com/token',
        'iat' => $now,
        'exp' => $exp,
    ]);
    
    $base64UrlHeader = str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($header));
    $base64UrlPayload = str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($payload));
    
    $signatureInput = $base64UrlHeader . '.' . $base64UrlPayload;
    
    // Sign with private key
    $privateKey = openssl_pkey_get_private($serviceAccount['private_key']);
    openssl_sign($signatureInput, $signature, $privateKey, OPENSSL_ALGO_SHA256);
    openssl_free_key($privateKey);
    
    $base64UrlSignature = str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($signature));
    $jwt = $signatureInput . '.' . $base64UrlSignature;
    
    // Exchange JWT for Access Token
    $ch = curl_init();
    curl_setopt($ch, CURLOPT_URL, 'https://oauth2.googleapis.com/token');
    curl_setopt($ch, CURLOPT_POST, true);
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_POSTFIELDS, http_build_query([
        'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        'assertion' => $jwt,
    ]));
    
    $result = curl_exec($ch);
    curl_close($ch);
    
    $response = json_decode($result, true);
    return $response['access_token'] ?? null;
}

/**
 * ✅ Send notification using FCM HTTP v1 API
 */
function sendNotificationV1($serviceAccountPath, $projectId, $title, $body, $token, $customData = []) {
    $accessToken = getAccessToken($serviceAccountPath);
    
    if (!$accessToken) {
        return [
            'success' => false,
            'error' => 'Failed to get access token',
        ];
    }
    
    $url = "https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send";
    
    $message = [
        'message' => [
            'token' => $token,
            'notification' => [
                'title' => $title,
                'body' => $body,
            ],
            'data' => array_merge([
                'timestamp' => (string)time(),
                'click_action' => 'FLUTTER_NOTIFICATION_CLICK',
            ], $customData),
            'android' => [
                'priority' => 'high',
                'notification' => [
                    'sound' => 'default',
                    'click_action' => 'FLUTTER_NOTIFICATION_CLICK',
                ],
            ],
            'apns' => [
                'payload' => [
                    'aps' => [
                        'sound' => 'default',
                        'badge' => 1,
                    ],
                ],
            ],
        ],
    ];
    
    $headers = [
        'Authorization: Bearer ' . $accessToken,
        'Content-Type: application/json',
    ];
    
    $ch = curl_init();
    curl_setopt($ch, CURLOPT_URL, $url);
    curl_setopt($ch, CURLOPT_POST, true);
    curl_setopt($ch, CURLOPT_HTTPHEADER, $headers);
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, false);
    curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($message));
    
    $result = curl_exec($ch);
    $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
    
    if (curl_errno($ch)) {
        $error = curl_error($ch);
        curl_close($ch);
        return [
            'success' => false,
            'error' => $error,
        ];
    }
    
    curl_close($ch);
    
    $response = json_decode($result, true);
    
    return [
        'success' => $httpCode === 200,
        'http_code' => $httpCode,
        'response' => $response,
        'error' => $httpCode !== 200 ? ($response['error']['message'] ?? 'Unknown error') : null,
    ];
}

/**
 * ✅ Send to topic using FCM HTTP v1 API
 */
function sendToTopic($serviceAccountPath, $projectId, $title, $body, $topic, $customData = []) {
    $accessToken = getAccessToken($serviceAccountPath);
    
    if (!$accessToken) {
        return [
            'success' => false,
            'error' => 'Failed to get access token',
        ];
    }
    
    $url = "https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send";
    
    $message = [
        'message' => [
            'topic' => $topic,
            'notification' => [
                'title' => $title,
                'body' => $body,
            ],
            'data' => array_merge(['timestamp' => (string)time()], $customData),
            'android' => [
                'priority' => 'high',
            ],
        ],
    ];
    
    $headers = [
        'Authorization: Bearer ' . $accessToken,
        'Content-Type: application/json',
    ];
    
    $ch = curl_init();
    curl_setopt($ch, CURLOPT_URL, $url);
    curl_setopt($ch, CURLOPT_POST, true);
    curl_setopt($ch, CURLOPT_HTTPHEADER, $headers);
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, false);
    curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($message));
    
    $result = curl_exec($ch);
    $httpCode = curl_getinfo($ch, CURLOPT_HTTP_CODE);
    curl_close($ch);
    
    $response = json_decode($result, true);
    
    return [
        'success' => $httpCode === 200,
        'http_code' => $httpCode,
        'response' => $response,
        'topic' => $topic,
    ];
}

/**
 * Get FCM token for specific user
 * TODO: Replace with your actual database query
 */
function getUserFCMToken($userId) {
    // Example using Firebase Realtime Database REST API
    $firebaseUrl = "https://inventorywang-default-rtdb.asia-southeast1.firebasedatabase.app";
    $path = "/users/{$userId}/fcmToken/token.json";
    
    $ch = curl_init();
    curl_setopt($ch, CURLOPT_URL, $firebaseUrl . $path);
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, false);
    
    $result = curl_exec($ch);
    curl_close($ch);
    
    $token = json_decode($result, true);
    return is_string($token) ? $token : null;
}

/**
 * Get FCM tokens for all users in a route
 * TODO: Replace with your actual database query
 */
function getRouteUserTokens($routeCode) {
    // Example: Query your database for users assigned to this route
    // Return array of FCM tokens
    return [];
}

/**
 * Get all active user FCM tokens
 * TODO: Replace with your actual database query
 */
function getAllUserTokens() {
    // Example: Query Firebase Realtime Database for all tokens
    $firebaseUrl = "https://inventorywang-default-rtdb.asia-southeast1.firebasedatabase.app";
    $path = "/users.json";
    
    $ch = curl_init();
    curl_setopt($ch, CURLOPT_URL, $firebaseUrl . $path);
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, false);
    
    $result = curl_exec($ch);
    curl_close($ch);
    
    $users = json_decode($result, true);
    $tokens = [];
    
    if (is_array($users)) {
        foreach ($users as $userId => $userData) {
            if (isset($userData['fcmToken']['token'])) {
                $tokens[] = $userData['fcmToken']['token'];
            }
        }
    }
    
    return $tokens;
}
?>
