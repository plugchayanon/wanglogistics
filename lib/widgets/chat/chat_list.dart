import 'package:flutter/material.dart';
import '../../models/chat_message.dart';
import '../../services/chat_service.dart';
import 'chat_bubble.dart';

class ChatList extends StatefulWidget {
  final String currentUserId;
  final String currentUserName;
  final String currentUserRole;
  final VoidCallback? onMessagesRead;

  const ChatList({
    super.key,
    required this.currentUserId,
    required this.currentUserName,
    required this.currentUserRole,
    this.onMessagesRead,
  });

  @override
  State<ChatList> createState() => _ChatListState();
}

class _ChatListState extends State<ChatList> {
  final ScrollController _scrollController = ScrollController();
  final ChatService _chatService = ChatService();
  List<ChatMessage> _messages = [];
  bool _isLoading = true;
  bool _hasError = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initializeChat();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _chatService.dispose();
    super.dispose();
  }

  void _initializeChat() {
    _chatService.initialize();
    _chatService.messagesStream.listen(
      (messages) {
        if (mounted) {
          setState(() {
            _messages = messages;
            _isLoading = false;
            _hasError = false;
          });
          
          // Mark messages as read after a short delay
          Future.delayed(const Duration(milliseconds: 100), () {
            _markVisibleMessagesAsRead();
          });
          
          // Auto-scroll to bottom for new messages
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _scrollToBottom();
          });

          // Notify parent about messages being read
          if (widget.onMessagesRead != null) {
            widget.onMessagesRead!();
          }
        }
      },
      onError: (error) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _hasError = true;
            _errorMessage = error.toString();
          });
        }
      },
    );
  }

  void _onScroll() {
    // Mark messages as read when scrolling
    _markVisibleMessagesAsRead();
  }

  void _markVisibleMessagesAsRead() {
    final hasUnreadMessages = _messages.any((msg) => 
        msg.senderId != widget.currentUserId && !msg.isRead);

    if (hasUnreadMessages) {
      _chatService.markMessagesAsRead(widget.currentUserId);
    }
  }

  void _scrollToBottom({bool animated = true}) {
    if (_scrollController.hasClients) {
      if (animated) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(
          _scrollController.position.maxScrollExtent,
        );
      }
    }
  }

  void _refreshChat() {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    _initializeChat();
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final messageDate = DateTime(date.year, date.month, date.day);

    if (messageDate == today) {
      return 'วันนี้';
    } else if (messageDate == yesterday) {
      return 'เมื่อวาน';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  List<Widget> _buildMessageWidgets() {
    final widgets = <Widget>[];
    DateTime? lastDate;

    for (int i = 0; i < _messages.length; i++) {
      final message = _messages[i];
      final messageDate = DateTime(
        message.timestamp.year,
        message.timestamp.month,
        message.timestamp.day,
      );

      // Add date header if date changed
      if (lastDate == null || messageDate != lastDate) {
        widgets.add(_buildDateHeader(messageDate));
        lastDate = messageDate;
      }

      // Check if this message is part of a group (same sender, within 5 minutes)
      final isGroupStart = i == 0 ||
          _messages[i - 1].senderId != message.senderId ||
          message.timestamp.difference(_messages[i - 1].timestamp).inMinutes > 5;

      final isGroupEnd = i == _messages.length - 1 ||
          _messages[i + 1].senderId != message.senderId ||
          _messages[i + 1].timestamp.difference(message.timestamp).inMinutes > 5;

      widgets.add(
        Padding(
          padding: EdgeInsets.only(
            top: isGroupStart ? 8.0 : 2.0,
            bottom: isGroupEnd ? 8.0 : 2.0,
            left: 12.0,
            right: 12.0,
          ),
          child: ChatBubble(
            message: message,
            isCurrentUser: message.senderId == widget.currentUserId,
            onLongPress: () {
              // TODO: Implement long press menu
            },
            onDoubleTap: () {
              // TODO: Implement double tap actions
            },
          ),
        ),
      );
    }

    return widgets;
  }

  Widget _buildDateHeader(DateTime date) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16.0),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.3),
            borderRadius: BorderRadius.circular(12.0),
            border: Border.all(
              color: Colors.white.withOpacity(0.1),
              width: 1,
            ),
          ),
          child: Text(
            _formatDateHeader(date),
            style: TextStyle(
              color: Colors.white.withOpacity(0.8),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(50.0),
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Icon(
              Icons.chat_bubble_outline,
              size: 48,
              color: Colors.white.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'ยังไม่มีข้อความ',
            style: TextStyle(
              color: Colors.white.withOpacity(0.8),
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'เริ่มการสนทนาโดยการส่งข้อความแรก',
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.1),
              borderRadius: BorderRadius.circular(50.0),
              border: Border.all(
                color: Colors.red.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Icon(
              Icons.error_outline,
              size: 48,
              color: Colors.red.withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'เกิดข้อผิดพลาด',
            style: TextStyle(
              color: Colors.white.withOpacity(0.8),
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _errorMessage ?? 'ไม่สามารถโหลดข้อความได้',
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _refreshChat,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white.withOpacity(0.1),
              foregroundColor: Colors.white,
              side: BorderSide(
                color: Colors.white.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: const Text('ลองใหม่'),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(
              Colors.white.withOpacity(0.8),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'กำลังโหลดข้อความ...',
            style: TextStyle(
              color: Colors.white.withOpacity(0.8),
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return _buildLoadingState();
    }

    if (_hasError) {
      return _buildErrorState();
    }

    if (_messages.isEmpty) {
      return _buildEmptyState();
    }

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.only(top: 8.0, bottom: 8.0),
      children: _buildMessageWidgets(),
    );
  }
}