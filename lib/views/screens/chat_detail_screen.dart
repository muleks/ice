import 'package:flutter/material.dart';
import 'package:farm_gate_app/utils/responsive_text.dart';

class ChatDetailScreen extends StatefulWidget {
  final String name;
  final String status;

  const ChatDetailScreen({super.key, required this.name, required this.status});

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final TextEditingController _messageController = TextEditingController();
  final List<_ChatMessage> _messages = [
    _ChatMessage(text: 'Hello! How is your harvest looking today?', time: '9:02 AM', isMine: false),
    _ChatMessage(text: 'The crops are doing well. We expect a good yield.', time: '9:06 AM', isMine: true),
    _ChatMessage(text: 'Perfect, I will send the transport details shortly.', time: '9:08 AM', isMine: false),
  ];

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _messages.add(_ChatMessage(text: text, time: 'Now', isMine: true));
      _messageController.clear();
    });
  }

  void _openAttachmentOptions() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Attachment options: image, voice note, or video (max 10 MB)')),
    );
  }

  void _selectImage() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Select an image to send')),
    );
  }

  void _selectVideo() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Select a video to send (max 10 MB)')),
    );
  }

  void _startVoiceNote() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Voice note recording not implemented yet')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFECECEC),
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: Colors.green.shade100,
              child: Text(
                widget.name.split(' ').map((part) => part[0]).take(2).join().toUpperCase(),
                style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(widget.status, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green.shade700,
        actions: [
          IconButton(
            icon: const Icon(Icons.call),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Start voice call')),
              );
            },
            tooltip: 'Voice call',
          ),
          IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Chat settings coming soon')),
              );
            },
            tooltip: 'More',
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                return _buildMessageBubble(message, context);
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: _openAttachmentOptions,
                    icon: const Icon(Icons.add_circle_outline, color: Colors.green),
                    tooltip: 'Add media',
                  ),
                  const SizedBox(width: 0),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: InputDecoration(
                        hintText: 'Type a message',
                        filled: true,
                        fillColor: Colors.grey[100],
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      textCapitalization: TextCapitalization.sentences,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _sendMessage,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.green.shade700,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.send, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: _startVoiceNote,
                    icon: const Icon(Icons.mic, color: Colors.green),
                    label: const Text('Voice note'),
                  ),
                  TextButton.icon(
                    onPressed: _selectImage,
                    icon: const Icon(Icons.image, color: Colors.green),
                    label: const Text('Image'),
                  ),
                  TextButton.icon(
                    onPressed: _selectVideo,
                    icon: const Icon(Icons.videocam, color: Colors.green),
                    label: const Text('Video'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: const [
                  Icon(Icons.info_outline, size: 16, color: Colors.grey),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Video uploads must be 10 MB or smaller.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(_ChatMessage message, BuildContext context) {
    final isMine = message.isMine;
    final bubbleColor = isMine ? Colors.green.shade700 : Colors.white;
    final textColor = isMine ? Colors.white : Colors.black87;
    final align = isMine ? Alignment.centerRight : Alignment.centerLeft;
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: Radius.circular(isMine ? 18 : 4),
      bottomRight: Radius.circular(isMine ? 4 : 18),
    );

    return Align(
      alignment: align,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: radius,
        ),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              message.text,
              style: TextStyle(color: textColor, fontSize: context.responsiveBodyMedium),
            ),
            const SizedBox(height: 6),
            Text(
              message.time,
              style: TextStyle(color: textColor.withValues(alpha: 0.7), fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatMessage {
  final String text;
  final String time;
  final bool isMine;

  _ChatMessage({required this.text, required this.time, required this.isMine});
}
