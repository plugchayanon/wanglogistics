import 'package:flutter/material.dart';
import '../../themes/app_theme.dart';
import '../../screens/chat/chat_screen.dart';
import '../../services/chat_service.dart';

class ChatIconWidget extends StatefulWidget {
  final String currentUserId;
  final String currentUserName;
  final String currentUserRole;

  const ChatIconWidget({
    super.key,
    required this.currentUserId,
    required this.currentUserName,
    required this.currentUserRole,
  });

  @override
  State<ChatIconWidget> createState() => _ChatIconWidgetState();
}

class _ChatIconWidgetState extends State<ChatIconWidget>
    with SingleTickerProviderStateMixin {
  final ChatService _chatService = ChatService();
  int _unreadCount = 0;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    
    _pulseController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    );
    
    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    _initializeChat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _chatService.dispose();
    super.dispose();
  }

  void _initializeChat() {
    _chatService.initialize();
    _chatService.messagesStream.listen((messages) {
      final unreadCount = messages
          .where((msg) => msg.senderId != widget.currentUserId && !msg.isRead)
          .length;
      
      if (mounted && unreadCount != _unreadCount) {
        setState(() {
          _unreadCount = unreadCount;
        });
        
        // Pulse animation for new messages
        if (unreadCount > _unreadCount) {
          _pulseController.forward().then((_) {
            _pulseController.reverse();
          });
        }
      }
    });
  }

  void _openChat() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          currentUserId: widget.currentUserId,
          currentUserName: widget.currentUserName,
          currentUserRole: widget.currentUserRole,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _unreadCount > 0 ? _pulseAnimation.value : 1.0,
          child: Container(
            margin: const EdgeInsets.only(right: 8),
            child: Stack(
              children: [
                // Chat icon button
                Container(
                  decoration: BoxDecoration(
                    color: _unreadCount > 0
                        ? AppTheme.primaryColor.withOpacity(0.2)
                        : Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _unreadCount > 0
                          ? AppTheme.primaryColor.withOpacity(0.4)
                          : Colors.white.withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _openChat,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        child: Icon(
                          Icons.chat_bubble_outline,
                          color: _unreadCount > 0
                              ? AppTheme.primaryColor
                              : Colors.white.withOpacity(0.8),
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),

                // Unread count badge
                if (_unreadCount > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Text(
                        _unreadCount > 99 ? '99+' : _unreadCount.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Helper extension to easily add chat icon to any AppBar
extension AppBarWithChat on AppBar {
  static AppBar withChat({
    required String currentUserId,
    required String currentUserName,
    required String currentUserRole,
    String? title,
    Widget? leading,
    List<Widget>? actions,
    Color? backgroundColor,
    double? elevation,
    bool automaticallyImplyLeading = true,
  }) {
    final chatIcon = ChatIconWidget(
      currentUserId: currentUserId,
      currentUserName: currentUserName,
      currentUserRole: currentUserRole,
    );

    return AppBar(
      title: title != null ? Text(title) : null,
      leading: leading,
      backgroundColor: backgroundColor ?? Colors.black.withOpacity(0.3),
      elevation: elevation ?? 0,
      automaticallyImplyLeading: automaticallyImplyLeading,
      actions: [
        ...?actions,
        chatIcon,
        const SizedBox(width: 12),
      ],
    );
  }
}