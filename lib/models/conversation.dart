import 'package:uuid/uuid.dart';

class Message {
  final String role;
  String content;
  List<Map<String, dynamic>>? contentParts;
  String thinking;      // 新增：存储思考过程
  final DateTime timestamp;

  Message({
    required this.role,
    this.content = '',
    this.contentParts,
    this.thinking = '', // 默认空
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'role': role,
        'content': content,
        'contentParts': contentParts,
        'thinking': thinking,   // 持久化
        'timestamp': timestamp.toIso8601String(),
      };

  factory Message.fromJson(Map<String, dynamic> json) => Message(
        role: json['role'],
        content: json['content'] ?? '',
        contentParts: (json['contentParts'] as List<dynamic>?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        thinking: json['thinking'] ?? '',
        timestamp: DateTime.parse(json['timestamp']),
      );
}
class Conversation {
  final String id;
  String name;
  String apiKey;
  String baseUrl;
  String model;
  List<Message> messages;
  bool isLoading = false;

  Conversation({
    String? id,
    String? name,
    this.apiKey = '',
    this.baseUrl = 'https://api.openai.com/v1',
    this.model = 'gpt-3.5-turbo',
    List<Message>? messages,
    this.isLoading = false,
  })  : id = id ?? const Uuid().v4(),
        name = name ?? '新对话',
        messages = messages ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'apiKey': apiKey,
        'baseUrl': baseUrl,
        'model': model,
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
        id: json['id'],
        name: json['name'],
        apiKey: json['apiKey'] ?? '',
        baseUrl: json['baseUrl'] ?? 'https://api.openai.com/v1',
        model: json['model'] ?? 'gpt-3.5-turbo',
        messages: (json['messages'] as List<dynamic>?)
                ?.map((m) => Message.fromJson(m))
                .toList() ??
            [],
      );
}