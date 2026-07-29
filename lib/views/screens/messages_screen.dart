import 'package:flutter/material.dart';
import 'package:farm_gate_app/utils/responsive_text.dart';
import 'package:farm_gate_app/views/screens/chat_detail_screen.dart';

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  static final List<_ChatPreview> _chatPreviews = [
    _ChatPreview(
      name: 'Moses Okoro',
      lastMessage: 'Good news! Market price increased today.',
      time: '9:12 AM',
      unreadCount: 2,
      status: 'Online',
    ),
    _ChatPreview(
      name: 'Grace Farm Supplies',
      lastMessage: 'Your delivery is ready for pickup.',
      time: 'Yesterday',
      unreadCount: 0,
      status: 'Last seen 1h ago',
    ),
    _ChatPreview(
      name: 'Field Agent',
      lastMessage: 'Can you share the harvest report?',
      time: 'Mon',
      unreadCount: 3,
      status: 'Typing...',
    ),
    _ChatPreview(
      name: 'Finance Team',
      lastMessage: 'Invoice has been approved.',
      time: 'Sun',
      unreadCount: 0,
      status: 'Last seen 2d ago',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F2),
      appBar: AppBar(
        title: const Text('Messages'),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Search chats feature not implemented yet')),
              );
            },
            tooltip: 'Search chats',
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$value selected')),
              );
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'New group', child: Text('New group')),
              const PopupMenuItem(value: 'Broadcast', child: Text('Broadcast')),
              const PopupMenuItem(value: 'Settings', child: Text('Settings')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              elevation: 1,
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search or start new chat',
                  prefixIcon: const Icon(Icons.search, color: Colors.grey),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
                readOnly: true,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Search chats feature not implemented yet')),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'CHATS',
                  style: TextStyle(
                    fontSize: context.responsiveCaption,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey[700],
                    letterSpacing: 1.5,
                  ),
                ),
                Text(
                  '${_chatPreviews.length} active',
                  style: TextStyle(
                    fontSize: context.responsiveCaption,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              itemCount: _chatPreviews.length,
              separatorBuilder: (context, index) => const Divider(height: 1, indent: 88),
              itemBuilder: (context, index) {
                final chat = _chatPreviews[index];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                    radius: 26,
                    backgroundColor: Colors.green.shade100,
                    child: Text(
                      _initials(chat.name),
                      style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.black87),
                    ),
                  ),
                  title: Text(
                    chat.name,
                    style: TextStyle(
                      fontSize: context.responsiveBodyLarge,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    chat.lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black87),
                  ),
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        chat.time,
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      if (chat.unreadCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green.shade700,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            '${chat.unreadCount}',
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatDetailScreen(
                          name: chat.name,
                          status: chat.status,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Start a new chat')),
          );
        },
        backgroundColor: Colors.green.shade700,
        tooltip: 'New chat',
        child: const Icon(Icons.chat),
      ),
    );
  }

  static String _initials(String name) {
    final parts = name.split(' ');
    if (parts.length == 1) {
      final initials = parts.first.characters.take(2).toList().join();
      return initials.toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class _ChatPreview {
  final String name;
  final String lastMessage;
  final String time;
  final int unreadCount;
  final String status;

  const _ChatPreview({
    required this.name,
    required this.lastMessage,
    required this.time,
    required this.unreadCount,
    required this.status,
  });
}
