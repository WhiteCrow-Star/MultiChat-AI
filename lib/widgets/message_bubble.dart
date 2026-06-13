import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/conversation.dart';

class MessageBubble extends StatefulWidget {
  final Message message;
  final String timestamp;
  final bool isLastAssistant;
  final bool isLoading;

  const MessageBubble({
    super.key,
    required this.message,
    required this.timestamp,
    this.isLastAssistant = false,
    this.isLoading = false,
  });

  @override
  State<MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<MessageBubble> {
  final Map<String, Uint8List> _imageCache = {};

  Uint8List? _getCachedImage(String base64Data) {
    final key = base64Data.length > 100 ? base64Data.substring(0, 100) : base64Data;
    if (_imageCache.containsKey(key)) return _imageCache[key];
    try {
      final bytes = base64Decode(base64Data.split(',').last);
      _imageCache[key] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isUser = widget.message.role == 'user';
    final showCursor = !isUser && widget.isLoading;
    final bubbleColor = isUser ? colorScheme.primaryContainer : colorScheme.surfaceVariant;
    final maxWidth = (MediaQuery.of(context).size.width * 0.5).clamp(0.0, 600.0);

    final bubbleContent = _buildContent(showCursor);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: colorScheme.tertiaryContainer,
              child: Icon(Icons.auto_awesome, size: 16, color: colorScheme.onTertiaryContainer),
            ),
            const SizedBox(width: 8),
          ],
          if (isUser)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(4),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: bubbleContent,
              ),
            )
          else
            Flexible(
              child: Container(
                constraints: BoxConstraints(maxWidth: maxWidth),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(4),
                    bottomRight: Radius.circular(18),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  // 加载态边框
                  border: showCursor
                      ? Border.all(color: colorScheme.primary.withOpacity(0.3), width: 1)
                      : null,
                ),
                child: bubbleContent,
              ),
            ),
          if (isUser) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: colorScheme.primary,
              child: Icon(Icons.person, size: 16, color: colorScheme.onPrimary),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContent(bool showCursor) {
    final msg = widget.message;
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (msg.role == 'assistant' && msg.thinking.isNotEmpty)
          _ThinkingBlock(thinking: msg.thinking),
        if (msg.contentParts != null && msg.contentParts!.isNotEmpty)
          ...msg.contentParts!.map((part) {
            if (part['type'] == 'text') {
              return _buildText(part['text'] ?? '', showCursor);
            } else if (part['type'] == 'image_url') {
              final base64 = part['image_url']['url'] as String?;
              if (base64 != null && base64.startsWith('data:image')) {
                final bytes = _getCachedImage(base64);
                if (bytes != null) {
                  return GestureDetector(
                    onTap: () => _showImageFullScreen(context, bytes),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(bytes, width: 200, fit: BoxFit.cover),
                      ),
                    ),
                  );
                }
              }
              return const SizedBox.shrink();
            }
            return const SizedBox.shrink();
          })
        else
          _buildText(msg.content, showCursor),
        const SizedBox(height: 6),
        Text(
          widget.timestamp,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant.withOpacity(0.7),
              ),
        ),
      ],
    );
  }

  Widget _buildText(String text, bool showCursor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SelectableText(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                  height: 1.4,
                ),
          ),
        ),
        if (showCursor) ...[
          const SizedBox(width: 2),
          _CursorBlink(),
        ],
      ],
    );
  }

  void _showImageFullScreen(BuildContext context, Uint8List bytes) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Image.memory(bytes),
        ),
      ),
    );
  }
}

// 思考过程块（默认展开，静态缓存防闪烁）
class _ThinkingBlock extends StatefulWidget {
  final String thinking;
  const _ThinkingBlock({required this.thinking});

  @override
  State<_ThinkingBlock> createState() => _ThinkingBlockState();
}

class _ThinkingBlockState extends State<_ThinkingBlock> {
  static final Map<String, bool> _expandCache = {};

  String get _cacheKey => widget.thinking.length > 200
      ? widget.thinking.substring(0, 200)
      : widget.thinking;

  bool get _expanded => _expandCache[_cacheKey] ?? true;

  set _expanded(bool value) {
    _expandCache[_cacheKey] = value;
  }

  @override
  Widget build(BuildContext context) {
    const thinkingBgColor = Color(0xFFFFF7E6);
    const thinkingTextColor = Color(0xFF5D4037);
    const thinkingIconColor = Color(0xFF8D6E63);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Row(
            children: [
              Icon(Icons.psychology, size: 18, color: thinkingIconColor),
              const SizedBox(width: 6),
              Text(
                '思考过程',
                style: TextStyle(
                  color: thinkingIconColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Icon(
                _expanded ? Icons.expand_less : Icons.expand_more,
                size: 18,
                color: thinkingIconColor,
              ),
            ],
          ),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: thinkingBgColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                widget.thinking,
                style: TextStyle(
                  fontSize: 13,
                  color: thinkingTextColor,
                  height: 1.5,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CursorBlink extends StatefulWidget {
  @override
  State<_CursorBlink> createState() => _CursorBlinkState();
}

class _CursorBlinkState extends State<_CursorBlink>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(_controller);
    _controller.repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) => Opacity(
        opacity: _opacity.value,
        child: Text('|',
            style: TextStyle(color: Theme.of(context).colorScheme.primary)),
      ),
    );
  }
}