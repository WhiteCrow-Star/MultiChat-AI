import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/conversation.dart';
import '../providers/chat_provider.dart';

class SettingsDialog extends StatefulWidget {
  final Conversation? conversation; // 为 null 表示新建模式
  final bool isNew;                 // 是否为新建对话
  const SettingsDialog({super.key, this.conversation, this.isNew = false});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late TextEditingController _nameController;
  late TextEditingController _apiKeyController;
  late TextEditingController _baseUrlController;
  String _selectedModel = '';
  final GlobalKey _modelInputKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final conv = widget.conversation;
    _nameController = TextEditingController(text: conv?.name ?? '');
    _apiKeyController = TextEditingController(text: conv?.apiKey ?? '');
    _baseUrlController = TextEditingController(text: conv?.baseUrl ?? 'https://api.openai.com/v1');

    final provider = context.read<ChatProvider>();
    final model = conv?.model ?? '';
    _selectedModel = provider.availableModels.contains(model)
        ? model
        : (provider.availableModels.isNotEmpty ? provider.availableModels.first : '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _apiKeyController.dispose();
    _baseUrlController.dispose();
    super.dispose();
  }

  // 弹出添加模型的对话框
  Future<void> _showAddModelDialog() async {
    if (!mounted) return;
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('添加模型'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '输入模型名称',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('添加'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (result != null && result.isNotEmpty) {
      context.read<ChatProvider>().addModel(result);
      setState(() {
        _selectedModel = result; // 自动选中新模型
      });
    }
  }

  // 删除模型（菜单保持打开，列表动态刷新）
  void _deleteModel(String model) {
    final provider = context.read<ChatProvider>();
    if (provider.availableModels.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('至少保留一个模型')),
      );
      return;
    }
    provider.removeModel(model);
    setState(() {
      if (_selectedModel == model) {
        _selectedModel = provider.availableModels.isNotEmpty
            ? provider.availableModels.first
            : '';
      }
    });
    // 关闭当前菜单并立即重新打开，实现实时刷新
    Navigator.pop(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showModelMenu();
    });
  }

  // 显示模型下拉菜单
  Future<void> _showModelMenu() async {
    if (!mounted) return;
    final colorScheme = Theme.of(context).colorScheme;
    final provider = context.read<ChatProvider>();
    final models = provider.availableModels;

    final RenderBox renderBox = _modelInputKey.currentContext!.findRenderObject() as RenderBox;
    final offset = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        offset.dx,
        offset.dy + size.height,
        offset.dx + size.width,
        offset.dy + size.height,
      ),
      items: [
        ...models.map((model) => PopupMenuItem<String>(
              value: model,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      model,
                      style: TextStyle(
                        fontWeight: model == _selectedModel
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                  if (models.length > 1)
                    IconButton(
                      icon: Icon(Icons.close, size: 18, color: colorScheme.error),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                      onPressed: () {
                        _deleteModel(model);
                      },
                    ),
                ],
              ),
            )),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          enabled: false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Navigator.pop(context); // 关闭菜单
              _showAddModelDialog();
            },
            child: Row(
              children: [
                Icon(Icons.add, size: 18, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text('添加模型', style: TextStyle(color: colorScheme.primary)),
              ],
            ),
          ),
        ),
      ],
    );
    if (selected != null && mounted) {
      setState(() {
        _selectedModel = selected;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final provider = context.watch<ChatProvider>();
    final models = provider.availableModels;

    // 确保选中模型在列表中
    if (!models.contains(_selectedModel) && models.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _selectedModel = models.first;
          });
        }
      });
    }

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Icon(Icons.tune_rounded, color: colorScheme.primary),
          const SizedBox(width: 10),
          Text(widget.isNew ? '新建对话' : '对话设置'),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: '对话名称',
                prefixIcon: const Icon(Icons.label_outline),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _apiKeyController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'API 密钥',
                prefixIcon: const Icon(Icons.key),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _baseUrlController,
              decoration: InputDecoration(
                labelText: 'API 端点',
                hintText: 'https://api.openai.com/v1',
                prefixIcon: const Icon(Icons.link),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 20),
            // 自定义模型选择器
            InkWell(
              key: _modelInputKey,
              onTap: _showModelMenu,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: '模型',
                  prefixIcon: const Icon(Icons.smart_toy_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        _selectedModel.isNotEmpty ? _selectedModel : '选择模型',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: _selectedModel.isNotEmpty
                              ? colorScheme.onSurface
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Icon(Icons.arrow_drop_down, color: colorScheme.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton.icon(
          onPressed: () {
            if (_selectedModel.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('请选择一个模型')),
              );
              return;
            }
            final name = _nameController.text.trim();
            final apiKey = _apiKeyController.text.trim();
            final baseUrl = _baseUrlController.text.trim();
            final model = _selectedModel;

            if (widget.isNew) {
              Provider.of<ChatProvider>(context, listen: false)
                  .createConversationWithSettings(name, apiKey, baseUrl, model);
            } else {
              Provider.of<ChatProvider>(context, listen: false)
                  .updateConversationSettings(
                    widget.conversation!.id,
                    name,
                    apiKey,
                    baseUrl,
                    model,
                  );
            }
            Navigator.pop(context);
          },
          icon: const Icon(Icons.save),
          label: Text(widget.isNew ? '创建' : '保存'),
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }
}