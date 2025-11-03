class ChatMessage {
  final String id;
  final String message;
  final String senderId;
  final String senderName;
  final String senderRole; // 'admin', 'driver', 'manager', etc.
  final DateTime timestamp;
  final bool isRead;
  final String? replyToMessageId; // สำหรับการตอบกลับข้อความ
  final MessageType type; // text, image, file, etc.

  ChatMessage({
    required this.id,
    required this.message,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.timestamp,
    this.isRead = false,
    this.replyToMessageId,
    this.type = MessageType.text,
  });

  // Convert to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'message': message,
      'senderId': senderId,
      'senderName': senderName,
      'senderRole': senderRole,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'isRead': isRead,
      if (replyToMessageId != null) 'replyToMessageId': replyToMessageId,
      'type': type.name,
    };
  }

  // Create from Firestore Map
  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: map['id'] ?? '',
      message: map['message'] ?? '',
      senderId: map['senderId'] ?? '',
      senderName: map['senderName'] ?? '',
      senderRole: map['senderRole'] ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
      isRead: map['isRead'] ?? false,
      replyToMessageId: map['replyToMessageId'],
      type: MessageType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => MessageType.text,
      ),
    );
  }

  // Create copy with updated fields
  ChatMessage copyWith({
    String? id,
    String? message,
    String? senderId,
    String? senderName,
    String? senderRole,
    DateTime? timestamp,
    bool? isRead,
    String? replyToMessageId,
    MessageType? type,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      message: message ?? this.message,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderRole: senderRole ?? this.senderRole,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      replyToMessageId: replyToMessageId ?? this.replyToMessageId,
      type: type ?? this.type,
    );
  }

  // Check if message is from current user
  bool isFromUser(String currentUserId) {
    return senderId == currentUserId;
  }

  // Get formatted timestamp
  String get formattedTime {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inDays > 0) {
      return '${timestamp.day}/${timestamp.month} ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    } else {
      return '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    }
  }

  // Get role display name in Thai
  String get roleDisplayName {
    switch (senderRole.toLowerCase()) {
      case 'admin':
        return 'แอดมิน';
      case 'manager':
        return 'ผู้จัดการ';
      case 'driver':
        return 'คนขับ';
      case 'mechanic':
        return 'ช่างซ่อม';
      case 'office':
        return 'สำนักงาน';
      default:
        return senderRole;
    }
  }

  @override
  String toString() {
    return 'ChatMessage{id: $id, message: $message, senderId: $senderId, senderName: $senderName, senderRole: $senderRole, timestamp: $timestamp}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatMessage && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

// Enum for message types
enum MessageType {
  text,
  image,
  file,
  system, // for system messages like "User joined", "User left"
}

// Extension for MessageType display
extension MessageTypeExtension on MessageType {
  String get displayName {
    switch (this) {
      case MessageType.text:
        return 'ข้อความ';
      case MessageType.image:
        return 'รูปภาพ';
      case MessageType.file:
        return 'ไฟล์';
      case MessageType.system:
        return 'ระบบ';
    }
  }
}