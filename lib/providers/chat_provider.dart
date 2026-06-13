import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/conversation.dart';

class ChatProvider extends ChangeNotifier {
  List<Conversation> _conversations = [];
  String? _currentConversationId;
  List<String> _modelList = [];

  List<Conversation> get conversations => _conversations;
  Conversation? get currentConversation {
    if (_currentConversationId == null) return null;
    try {
      return _conversations.firstWhere((c) => c.id == _currentConversationId);
    } catch (_) {
      return null;
    }
  }

  List<String> get availableModels => _modelList;

  ChatProvider() {
    _init();
  }

  Future<void> _init() async {
    await _loadConversationsFromDisk();
    await _loadModelsFromDisk();
    if (_conversations.isNotEmpty && _currentConversationId == null) {
      _currentConversationId = _conversations.first.id;
    }
    notifyListeners();
  }

  // ---------- 对话持久化 ----------
  Future<File> _getConversationsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/conversations.json');
  }

  Future<void> _loadConversationsFromDisk() async {
    final file = await _getConversationsFile();
    if (await file.exists()) {
      final content = await file.readAsString();
      final list = jsonDecode(content) as List<dynamic>;
      _conversations = list.map((e) => Conversation.fromJson(e)).toList();
    }
  }

  Future<void> _saveConversationsToDisk() async {
    final file = await _getConversationsFile();
    final data = _conversations.map((c) => c.toJson()).toList();
    await file.writeAsString(jsonEncode(data));
  }

  // ---------- 模型列表持久化 ----------
  final List<String> _defaultModels = [
    'gpt-3.5-turbo',
    'gpt-4',
    'gpt-4-turbo',
    'gpt-4o',
    'deepseek-chat',
    'deepseek-reasoner',
    'qwen-turbo',
    'qwen-plus',
    'qwen-max',
    'glm-4',
    'glm-4-flash',
    'moonshot-v1-8k',
    'moonshot-v1-32k',
    'moonshot-v1-128k',
    'ernie-3.5-8k',
    'ernie-4.0-8k',
  ];

  Future<File> _getModelsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/models.json');
  }

  Future<void> _loadModelsFromDisk() async {
    final file = await _getModelsFile();
    if (await file.exists()) {
      final content = await file.readAsString();
      final list = jsonDecode(content) as List<dynamic>;
      _modelList = list.cast<String>();
    } else {
      _modelList = List<String>.from(_defaultModels);
      await _saveModelsToDisk();
    }
  }

  Future<void> _saveModelsToDisk() async {
    final file = await _getModelsFile();
    await file.writeAsString(jsonEncode(_modelList));
  }

  void addModel(String model) {
    final trimmed = model.trim();
    if (trimmed.isEmpty || _modelList.contains(trimmed)) return;
    _modelList.add(trimmed);
    _saveModelsToDisk();
    notifyListeners();
  }

  void removeModel(String model) {
    if (_modelList.length <= 1) return;
    _modelList.remove(model);
    _saveModelsToDisk();
    notifyListeners();
  }

  // ---------- 对话操作 ----------
  void createNewConversation() {
    final newConv = Conversation();
    _conversations.insert(0, newConv);
    _currentConversationId = newConv.id;
    _saveConversationsToDisk();
    notifyListeners();
  }

  void createConversationWithSettings(String name, String apiKey, String baseUrl, String model) {
    final newConv = Conversation(
      name: name.isNotEmpty ? name : '新对话',
      apiKey: apiKey,
      baseUrl: baseUrl.isNotEmpty ? baseUrl : 'https://api.openai.com/v1',
      model: model.isNotEmpty ? model : (availableModels.isNotEmpty ? availableModels.first : 'gpt-3.5-turbo'),
    );
    _conversations.insert(0, newConv);
    _currentConversationId = newConv.id;
    _saveConversationsToDisk();
    notifyListeners();
  }

  void switchConversation(String id) {
    _currentConversationId = id;
    notifyListeners();
  }

  void deleteConversation(String id) {
    _conversations.removeWhere((c) => c.id == id);
    if (_currentConversationId == id) {
      _currentConversationId = _conversations.isNotEmpty ? _conversations.first.id : null;
    }
    _saveConversationsToDisk();
    notifyListeners();
  }

  void updateConversationSettings(String id, String name, String apiKey, String baseUrl, String model) {
    final conv = _conversations.firstWhere((c) => c.id == id);
    conv.name = name;
    conv.apiKey = apiKey;
    conv.baseUrl = baseUrl;
    conv.model = model;
    _saveConversationsToDisk();
    notifyListeners();
  }

  Future<void> sendMessage(String content) async {
    await sendMessageWithAttachments(content, []);
  }

  // 流式发送（支持附件 + 思考过程）
  Future<void> sendMessageWithAttachments(String text, List<Map<String, dynamic>> attachments) async {
    final conv = currentConversation;
    if (conv == null) return;
    if (text.trim().isEmpty && attachments.isEmpty) return;

    // 构建用户消息的 contentParts
    List<Map<String, dynamic>> contentParts = [];
    if (text.trim().isNotEmpty) {
      contentParts.add({'type': 'text', 'text': text.trim()});
    }
    for (var att in attachments) {
      if (att['type'] == 'image') {
        contentParts.add({
          'type': 'image_url',
          'image_url': {'url': att['data']}
        });
      } else if (att['type'] == 'file') {
        contentParts.add({'type': 'text', 'text': att['data'] ?? ''});
      }
    }

    final userMsg = Message(
      role: 'user',
      content: text.trim(),
      contentParts: contentParts.isNotEmpty ? contentParts : null,
      timestamp: DateTime.now(),
    );
    conv.messages.add(userMsg);
    _saveConversationsToDisk();

    // 创建空的助理消息，用于流式填充
    final assistantMsg = Message(
      role: 'assistant',
      content: '',
      thinking: '',
      timestamp: DateTime.now(),
    );
    conv.messages.add(assistantMsg);
    final conversationId = conv.id;
    conv.isLoading = true;
    notifyListeners();   // 立即刷新 UI，显示加载态气泡

    try {
      // 构建 API 消息列表（不包含未完成的 assistantMsg）
      List<Map<String, dynamic>> apiMessages = [];
      for (var m in conv.messages) {
        if (m == assistantMsg) break;
        if (m.contentParts != null && m.contentParts!.isNotEmpty) {
          apiMessages.add({'role': m.role, 'content': m.contentParts});
        } else {
          apiMessages.add({'role': m.role, 'content': m.content});
        }
      }

      final client = http.Client();
      final request = http.Request('POST', Uri.parse('${conv.baseUrl}/chat/completions'));
      request.headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${conv.apiKey}',
      });
      request.body = jsonEncode({
        'model': conv.model,
        'messages': apiMessages,
        'stream': true,
      });

      final response = await client.send(request);
      if (response.statusCode != 200) {
        assistantMsg.content = '请求失败: ${response.statusCode}';
        conv.isLoading = false;
        _saveConversationsToDisk();
        notifyListeners();
        return;
      }

      StringBuffer contentBuffer = StringBuffer();
      StringBuffer thinkingBuffer = StringBuffer();   // 思考过程缓存

      await for (final chunk in response.stream.transform(utf8.decoder)) {
        final lines = chunk.split('\n');
        for (final line in lines) {
          if (line.startsWith('data: ')) {
            final data = line.substring(6).trim();
            if (data == '[DONE]') break;
            try {
              final json = jsonDecode(data);
              final delta = json['choices']?[0]?['delta'];
              if (delta != null) {
                // 收集思考过程
                if (delta.containsKey('reasoning_content')) {
                  thinkingBuffer.write(delta['reasoning_content'] ?? '');
                  assistantMsg.thinking = thinkingBuffer.toString();
                }
                // 收集正式内容
                if (delta.containsKey('content')) {
                  contentBuffer.write(delta['content'] ?? '');
                  assistantMsg.content = contentBuffer.toString();
                }
                // 实时刷新 UI
                if (conv.id == conversationId) {
                  notifyListeners();
                }
              }
            } catch (_) {}
          }
        }
      }

      assistantMsg.content = contentBuffer.toString();
      assistantMsg.thinking = thinkingBuffer.toString();
      conv.isLoading = false;
      _saveConversationsToDisk();
      notifyListeners();

      // 自动标题更新（仅默认名称时）
      if (conv.name == '新对话' && conv.messages.isNotEmpty) {
        final firstUserMsg = conv.messages.firstWhere(
          (m) => m.role == 'user',
          orElse: () => conv.messages.first,
        );
        final rawTitle = firstUserMsg.content.trim();
        conv.name = rawTitle.length > 30 ? '${rawTitle.substring(0, 30)}...' : rawTitle;
        _saveConversationsToDisk();
        notifyListeners();
      }
    } catch (e) {
      assistantMsg.content = '网络错误: $e';
      conv.isLoading = false;
      _saveConversationsToDisk();
      notifyListeners();
    } finally {
      conv.isLoading = false;
      _saveConversationsToDisk();
      notifyListeners();
    }
  }
}