import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/chat_message.dart';

class ChatService {
  static const String _collection = 'Logistics';
  static const String _document = 'Livechat';
  static const String _messagesField = 'messages';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  StreamSubscription<DocumentSnapshot>? _chatSubscription;

  // Stream controller for real-time chat updates
  final StreamController<List<ChatMessage>> _messagesController = 
      StreamController<List<ChatMessage>>.broadcast();

  Stream<List<ChatMessage>> get messagesStream => _messagesController.stream;

  // Initialize chat service and start listening
  void initialize() {
    print('ChatService: Initializing chat service...');
    _startListening();
  }

  // Start listening to chat messages
  void _startListening() {
    _chatSubscription = _firestore
        .collection(_collection)
        .doc(_document)
        .snapshots()
        .listen(
      (DocumentSnapshot snapshot) {
        print('ChatService: Received chat document update');
        
        if (snapshot.exists && snapshot.data() != null) {
          final data = snapshot.data() as Map<String, dynamic>;
          final messagesData = data[_messagesField] as List<dynamic>? ?? [];
          
          final messages = messagesData
              .map((messageData) => ChatMessage.fromMap(messageData as Map<String, dynamic>))
              .toList();
          
          // Sort messages by timestamp (newest first for display)
          messages.sort((a, b) => b.timestamp.compareTo(a.timestamp));
          
          print('ChatService: Loaded ${messages.length} messages');
          _messagesController.add(messages);
        } else {
          print('ChatService: Chat document does not exist, creating...');
          _initializeChatDocument();
          _messagesController.add([]);
        }
      },
      onError: (error) {
        print('ChatService: Error listening to chat messages: $error');
        _messagesController.addError(error);
      },
    );
  }

  // Initialize chat document if it doesn't exist
  Future<void> _initializeChatDocument() async {
    try {
      await _firestore
          .collection(_collection)
          .doc(_document)
          .set({
        _messagesField: [],
        'createdAt': FieldValue.serverTimestamp(),
        'lastUpdated': FieldValue.serverTimestamp(),
      });
      print('ChatService: Chat document initialized');
    } catch (e) {
      print('ChatService: Error initializing chat document: $e');
      rethrow;
    }
  }

  // Send a new message
  Future<void> sendMessage({
    required String message,
    required String senderId,
    required String senderName,
    required String senderRole,
    MessageType type = MessageType.text,
    String? replyToMessageId,
  }) async {
    try {
      print('ChatService: Sending message from $senderName ($senderRole): $message');

      final chatMessage = ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        message: message.trim(),
        senderId: senderId,
        senderName: senderName,
        senderRole: senderRole,
        timestamp: DateTime.now(),
        type: type,
        replyToMessageId: replyToMessageId,
      );

      // Add message to Firestore array
      await _firestore
          .collection(_collection)
          .doc(_document)
          .update({
        _messagesField: FieldValue.arrayUnion([chatMessage.toMap()]),
        'lastUpdated': FieldValue.serverTimestamp(),
      });

      print('ChatService: Message sent successfully');
    } catch (e) {
      print('ChatService: Error sending message: $e');
      
      // If document doesn't exist, initialize it first
      if (e.toString().contains('No document to update')) {
        await _initializeChatDocument();
        // Retry sending the message
        await sendMessage(
          message: message,
          senderId: senderId,
          senderName: senderName,
          senderRole: senderRole,
          type: type,
          replyToMessageId: replyToMessageId,
        );
      } else {
        rethrow;
      }
    }
  }

  // Mark messages as read by user
  Future<void> markMessagesAsRead(String userId) async {
    try {
      final doc = await _firestore
          .collection(_collection)
          .doc(_document)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        final messagesData = data[_messagesField] as List<dynamic>? ?? [];
        
        bool hasUpdates = false;
        final updatedMessages = messagesData.map((messageData) {
          final messageMap = messageData as Map<String, dynamic>;
          
          // Only update messages that are not from the current user and not already read
          if (messageMap['senderId'] != userId && messageMap['isRead'] == false) {
            messageMap['isRead'] = true;
            hasUpdates = true;
          }
          
          return messageMap;
        }).toList();

        // Only update if there were changes
        if (hasUpdates) {
          await _firestore
              .collection(_collection)
              .doc(_document)
              .update({
            _messagesField: updatedMessages,
            'lastUpdated': FieldValue.serverTimestamp(),
          });
          
          print('ChatService: Marked messages as read for user: $userId');
        }
      }
    } catch (e) {
      print('ChatService: Error marking messages as read: $e');
    }
  }

  // Get unread message count for user
  Future<int> getUnreadMessageCount(String userId) async {
    try {
      final doc = await _firestore
          .collection(_collection)
          .doc(_document)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        final messagesData = data[_messagesField] as List<dynamic>? ?? [];
        
        int unreadCount = 0;
        for (final messageData in messagesData) {
          final messageMap = messageData as Map<String, dynamic>;
          if (messageMap['senderId'] != userId && messageMap['isRead'] == false) {
            unreadCount++;
          }
        }
        
        return unreadCount;
      }
    } catch (e) {
      print('ChatService: Error getting unread message count: $e');
    }
    
    return 0;
  }

  // Delete a message (only by sender or admin)
  Future<void> deleteMessage(String messageId, String userId, String userRole) async {
    try {
      final doc = await _firestore
          .collection(_collection)
          .doc(_document)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        final messagesData = data[_messagesField] as List<dynamic>? ?? [];
        
        final updatedMessages = messagesData.where((messageData) {
          final messageMap = messageData as Map<String, dynamic>;
          final canDelete = messageMap['senderId'] == userId || 
                           userRole.toLowerCase() == 'admin';
          
          return !(messageMap['id'] == messageId && canDelete);
        }).toList();

        await _firestore
            .collection(_collection)
            .doc(_document)
            .update({
          _messagesField: updatedMessages,
          'lastUpdated': FieldValue.serverTimestamp(),
        });

        print('ChatService: Message deleted: $messageId');
      }
    } catch (e) {
      print('ChatService: Error deleting message: $e');
      rethrow;
    }
  }

  // Clear all messages (admin only)
  Future<void> clearAllMessages(String userRole) async {
    if (userRole.toLowerCase() != 'admin') {
      throw Exception('Only admin can clear all messages');
    }

    try {
      await _firestore
          .collection(_collection)
          .doc(_document)
          .update({
        _messagesField: [],
        'lastUpdated': FieldValue.serverTimestamp(),
        'clearedAt': FieldValue.serverTimestamp(),
      });

      print('ChatService: All messages cleared by admin');
    } catch (e) {
      print('ChatService: Error clearing messages: $e');
      rethrow;
    }
  }

  // Get chat statistics
  Future<Map<String, dynamic>> getChatStatistics() async {
    try {
      final doc = await _firestore
          .collection(_collection)
          .doc(_document)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        final messagesData = data[_messagesField] as List<dynamic>? ?? [];
        
        final Map<String, int> roleCount = {};
        final Map<String, int> dailyCount = {};
        int totalMessages = messagesData.length;
        
        for (final messageData in messagesData) {
          final messageMap = messageData as Map<String, dynamic>;
          final role = messageMap['senderRole'] as String;
          final timestamp = DateTime.fromMillisecondsSinceEpoch(messageMap['timestamp']);
          final dateKey = '${timestamp.year}-${timestamp.month.toString().padLeft(2, '0')}-${timestamp.day.toString().padLeft(2, '0')}';
          
          roleCount[role] = (roleCount[role] ?? 0) + 1;
          dailyCount[dateKey] = (dailyCount[dateKey] ?? 0) + 1;
        }

        return {
          'totalMessages': totalMessages,
          'messagesByRole': roleCount,
          'messagesByDay': dailyCount,
          'lastUpdated': data['lastUpdated'],
        };
      }
    } catch (e) {
      print('ChatService: Error getting chat statistics: $e');
    }
    
    return {
      'totalMessages': 0,
      'messagesByRole': <String, int>{},
      'messagesByDay': <String, int>{},
      'lastUpdated': null,
    };
  }

  // Stop listening and clean up
  void dispose() {
    print('ChatService: Disposing chat service...');
    _chatSubscription?.cancel();
    _messagesController.close();
  }
}