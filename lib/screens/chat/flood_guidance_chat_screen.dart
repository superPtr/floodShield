import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

class FloodGuidanceChatScreen extends StatefulWidget {
  const FloodGuidanceChatScreen({super.key});

  @override
  State<FloodGuidanceChatScreen> createState() =>
      _FloodGuidanceChatScreenState();
}

class _FloodGuidanceChatScreenState extends State<FloodGuidanceChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<_ChatMessage> _messages = [
    _ChatMessage(
      text:
          'Hi, I am FloodShield Assistant. You can ask me about flood safety, preparation, emergency actions, evacuation tips, emergency kit, and post-flood recovery.',
      isUser: false,
    ),
  ];

  bool _isLoading = false;

  final List<String> _quickPrompts = const [
    'What should I prepare before a flood?',
    'What should I do during a flood?',
    'What should I do after a flood?',
    'What should I put in an emergency kit?',
    'When should I evacuate during a flood?',
    'What emergency contact should I call during flood?',
  ];

  bool _isFloodRelated(String input) {
    final text = input.toLowerCase();

    final floodKeywords = [
      'flood',
      'flooding',
      'rain',
      'heavy rain',
      'water level',
      'river',
      'drain',
      'evacuation',
      'evacuate',
      'emergency',
      'rescue',
      'relief',
      'relief center',
      'shelter',
      'safety',
      'safe',
      'danger',
      'disaster',
      'emergency kit',
      'first aid',
      'before flood',
      'during flood',
      'after flood',
      'banjir',
      'hujan',
      'pusat pemindahan',
      'bencana',
      'keselamatan',
    ];

    return floodKeywords.any((keyword) => text.contains(keyword));
  }

  Future<void> _sendMessage({String? customMessage}) async {
    final message = customMessage ?? _messageController.text.trim();

    if (message.isEmpty || _isLoading) {
      return;
    }

    if (!_isFloodRelated(message)) {
      setState(() {
        _messages.add(
          _ChatMessage(
            text:
                'Sorry, I can only answer questions related to flood awareness, safety guidance, emergency preparation, evacuation, relief centers, and post-flood recovery.',
            isUser: false,
          ),
        );
      });
      _messageController.clear();
      _scrollToBottom();
      return;
    }

    setState(() {
      _messages.add(_ChatMessage(text: message, isUser: true));
      _isLoading = true;
    });

    _messageController.clear();
    _scrollToBottom();

    try {
      final callable = FirebaseFunctions.instanceFor(
        region: 'asia-southeast1',
      ).httpsCallable('askFloodAssistant');

      final result = await callable.call({
        'question': message,
      });

      final data = Map<String, dynamic>.from(result.data as Map);

      final answer = data['answer']?.toString() ??
          'Sorry, I could not generate a response. Please try again.';

      setState(() {
        _messages.add(_ChatMessage(text: answer, isUser: false));
      });
    } on FirebaseFunctionsException catch (e) {
      setState(() {
        _messages.add(
          _ChatMessage(
            text: e.message ??
                'Failed to contact the AI assistant. Please try again later.',
            isUser: false,
          ),
        );
      });
    } catch (e) {
      setState(() {
        _messages.add(
          const _ChatMessage(
            text:
                'Something went wrong while contacting the AI assistant. Please try again.',
            isUser: false,
          ),
        );
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
      _scrollToBottom();
    }
  }

  void _clearChat() {
    setState(() {
      _messages.clear();
      _messages.add(
        _ChatMessage(
          text:
              'Hi, I am FloodShield Assistant. You can ask me about flood safety, preparation, emergency actions, evacuation tips, emergency kit, and post-flood recovery.',
          isUser: false,
        ),
      );
    });
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 150), () {
      if (!_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildQuickPrompt(String text) {
    return ActionChip(
      label: Text(
        text,
        style: const TextStyle(fontSize: 12),
      ),
      backgroundColor: Colors.blue.withOpacity(0.08),
      side: BorderSide(
        color: Colors.blue.withOpacity(0.25),
      ),
      onPressed: _isLoading
          ? null
          : () {
              _sendMessage(customMessage: text);
            },
    );
  }

  Widget _buildMessageBubble(_ChatMessage message) {
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        constraints: const BoxConstraints(maxWidth: 310),
        decoration: BoxDecoration(
          color: isUser ? Colors.blue : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Text(
          message.text,
          style: TextStyle(
            color: isUser ? Colors.white : Colors.black87,
            fontSize: 14,
            height: 1.35,
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: Colors.blue.withOpacity(0.12),
              child: const Icon(
                Icons.health_and_safety_rounded,
                color: Colors.blue,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Flood Guidance Assistant',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Ask about flood safety, preparation, evacuation, and recovery.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.black54,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Clear chat',
              onPressed: _clearChat,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDisclaimerCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.orange.withOpacity(0.25),
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: Colors.orange,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'This chatbot provides general flood safety guidance only. In life-threatening emergencies, contact official emergency services immediately.',
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.black87,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _messageController,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: 'Ask about flood safety...',
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 24,
              backgroundColor: _isLoading ? Colors.grey : Colors.blue,
              child: IconButton(
                onPressed: _isLoading ? null : _sendMessage,
                icon: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey.shade100,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              children: [
                _buildHeaderCard(),
                const SizedBox(height: 10),
                _buildDisclaimerCard(),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _quickPrompts
                      .map((prompt) => _buildQuickPrompt(prompt))
                      .toList(),
                ),
                const SizedBox(height: 18),
                ..._messages.map(_buildMessageBubble),
              ],
            ),
          ),
          _buildInputArea(),
        ],
      ),
    );
  }
}

class _ChatMessage {
  final String text;
  final bool isUser;

  const _ChatMessage({
    required this.text,
    required this.isUser,
  });
}