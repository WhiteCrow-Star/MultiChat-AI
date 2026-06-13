import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/conversation.dart';
import '../providers/chat_provider.dart';
import 'message_bubble.dart';

class ChatArea extends StatefulWidget {
  const ChatArea({super.key});

  @override
  State<ChatArea> createState() => _ChatAreaState();
}

class _ChatAreaState extends State<ChatArea> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  List<Map<String, dynamic>> _attachments = [];

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final provider = context.read<ChatProvider>();
    final text = _controller.text.trim();
    if ((text.isEmpty && _attachments.isEmpty) || provider.currentConversation == null) return;

    provider.sendMessageWithAttachments(text, _attachments);
    _controller.clear();
    setState(() {
      _attachments.clear();
    });
  }

  Future<void> _pickAttachment() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
    );
    if (result != null && result.files.isNotEmpty) {
      final file = result.files.first;
      if (file.path == null) return;

      final ext = file.extension?.toLowerCase() ?? '';
      final imageExts = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'];

      if (imageExts.contains(ext)) {
        final bytes = await File(file.path!).readAsBytes();
        final base64 = 'data:image/$ext;base64,${base64Encode(bytes)}';
        setState(() {
          _attachments.add({
            'type': 'image',
            'data': base64,
            'name': file.name,
            'path': file.path,
          });
        });
      } else {
        try {
          final content = await File(file.path!).readAsString();
          setState(() {
            _attachments.add({
              'type': 'file',
              'data': content,
              'name': file.name,
              'path': file.path,
            });
          });
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('无法读取该文件，仅支持图片和文本文件')),
            );
          }
        }
      }
    }
  }

  void _removeAttachment(int index) {
    setState(() {
      _attachments.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Consumer<ChatProvider>(
      builder: (context, provider, _) {
        final conv = provider.currentConversation;

        if (conv == null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.chat_rounded, size: 64, color: colorScheme.outline),
                const SizedBox(height: 16),
                Text(
                  '选择或创建一个对话开始聊天',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          );
        }

        // 自动滚动到底部（每次 build 都尝试）
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });

        final isLoading = conv.isLoading;

        return Column(
          children: [
            // 顶部信息栏
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: [
                  CircleAvatar(radius: 20, backgroundColor: colorScheme.primaryContainer,
                      child: Icon(Icons.smart_toy_rounded, color: colorScheme.onPrimaryContainer)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(conv.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        Text(conv.model, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  Chip(
                    label: Text(conv.model),
                    avatar: Icon(Icons.memory, size: 16, color: colorScheme.onPrimaryContainer),
                    backgroundColor: colorScheme.primaryContainer,
                    labelStyle: TextStyle(color: colorScheme.onPrimaryContainer),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: colorScheme.outlineVariant),
            // 消息列表
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                itemCount: conv.messages.length,
                itemBuilder: (context, index) {
                  final msg = conv.messages[index];
                  final isLast = index == conv.messages.length - 1;
                  final isAssistant = msg.role == 'assistant';
                  // 关键：加载态传递给气泡
                  final showLoading = isLoading && isLast && isAssistant;
                  final isLastAssistant = !isLoading && isLast && isAssistant;
                  return MessageBubble(
                    message: msg,
                    timestamp: DateFormat('HH:mm').format(msg.timestamp),
                    isLastAssistant: isLastAssistant,
                    isLoading: showLoading,
                  );
                },
              ),
            ),
            // 附件预览区域
            if (_attachments.isNotEmpty)
              Container(
                height: 80,
                margin: const EdgeInsets.symmetric(horizontal: 20),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _attachments.length,
                  itemBuilder: (context, index) {
                    final att = _attachments[index];
                    final isImage = att['type'] == 'image';
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: isImage
                                ? Image.memory(
                                    base64Decode(att['data'].toString().split(',').last),
                                    width: 70,
                                    height: 70,
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    width: 70,
                                    height: 70,
                                    color: colorScheme.surfaceVariant,
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.insert_drive_file, size: 28, color: colorScheme.primary),
                                        const SizedBox(height: 4),
                                        Text(att['name'] ?? '文件', maxLines: 1, style: const TextStyle(fontSize: 10)),
                                      ],
                                    ),
                                  ),
                          ),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: GestureDetector(
                              onTap: () => _removeAttachment(index),
                              child: Container(
                                decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                child: Icon(Icons.close, size: 16, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            // 输入区域（单行）
            Container(
              margin: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: colorScheme.outlineVariant.withOpacity(0.3)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 4)),
                  BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: IconButton(
                          icon: Icon(Icons.attach_file, color: colorScheme.primary, size: 24),
                          padding: const EdgeInsets.all(12),
                          onPressed: _pickAttachment,
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Focus(
                            focusNode: _focusNode,
                            onKeyEvent: (node, event) {
                              if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.enter) {
                                if (!HardwareKeyboard.instance.isControlPressed) {
                                  _sendMessage();
                                  return KeyEventResult.handled;
                                }
                              }
                              return KeyEventResult.ignored;
                            },
                            child: TextField(
                              controller: _controller,
                              maxLines: 1,
                              textInputAction: TextInputAction.newline,
                              enabled: !isLoading,
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: colorScheme.onSurface),
                              decoration: InputDecoration(
                                hintText: '发送消息... (Enter发送，Ctrl+Enter换行)',
                                hintStyle: TextStyle(color: colorScheme.onSurfaceVariant.withOpacity(0.5)),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              ),
                              onSubmitted: (_) => _sendMessage(),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            gradient: isLoading
                                ? LinearGradient(colors: [colorScheme.outline, colorScheme.outline.withOpacity(0.8)])
                                : LinearGradient(colors: [colorScheme.primary, colorScheme.primary.withOpacity(0.8)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: (isLoading ? colorScheme.outline : colorScheme.primary).withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 2))],
                          ),
                          child: IconButton(
                            onPressed: isLoading ? null : _sendMessage,
                            icon: isLoading
                                ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: colorScheme.onPrimary))
                                : Icon(Icons.send_rounded, color: colorScheme.onPrimary, size: 20),
                            padding: const EdgeInsets.all(10),
                            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}