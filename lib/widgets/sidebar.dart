import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/chat_provider.dart';
import '../models/conversation.dart';
import 'settings_dialog.dart';

class Sidebar extends StatefulWidget {
  final VoidCallback onClose;
  const Sidebar({super.key, required this.onClose});

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  bool _isSearching = false;
  late TextEditingController _searchController;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        _searchController.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Consumer<ChatProvider>(
      builder: (context, provider, _) {
        // 根据搜索过滤对话
        final allConversations = provider.conversations;
        final filteredConversations = _searchQuery.isEmpty
            ? allConversations
            : allConversations
                .where((c) =>
                    c.name.toLowerCase().contains(_searchQuery) ||
                    c.model.toLowerCase().contains(_searchQuery))
                .toList();

        return Container(
          color: colorScheme.surfaceVariant.withOpacity(0.25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 标题栏与搜索栏切换
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _isSearching
                    ? _buildSearchBar(colorScheme)
                    : _buildTitleBar(colorScheme, provider),
              ),
              // 开启新对话按钮（仅在非搜索状态显示）
              if (!_isSearching)
                _buildNewConversationButton(colorScheme, provider),
              // 对话列表
              Expanded(
                child: filteredConversations.isEmpty
                    ? Center(
                        child: Text(
                          _isSearching ? '没有匹配的对话' : '暂无对话',
                          style: TextStyle(color: colorScheme.onSurfaceVariant),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                            vertical: 4, horizontal: 8),
                        itemCount: filteredConversations.length,
                        itemBuilder: (context, index) {
                          final conv = filteredConversations[index];
                          final isSelected =
                              conv.id == provider.currentConversation?.id;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Material(
                              color: isSelected
                                  ? colorScheme.secondaryContainer
                                      .withOpacity(0.7)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  provider.switchConversation(conv.id);
                                  if (_isSearching) {
                                    _toggleSearch(); // 选择后退出搜索
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundColor: isSelected
                                            ? colorScheme.primary
                                            : colorScheme.surfaceVariant,
                                        child: Icon(
                                          Icons.chat_bubble_outline_rounded,
                                          size: 16,
                                          color: isSelected
                                              ? colorScheme.onPrimary
                                              : colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              conv.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontWeight: isSelected
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                                fontSize: 14,
                                                color: colorScheme.onSurface,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              conv.model,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                    fontSize: 12,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      _HoverActions(
                                        conversation: conv,
                                        isSelected: isSelected,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  // 标题栏
  Widget _buildTitleBar(ColorScheme colorScheme, ChatProvider provider) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 4, 4),
      child: Row(
        children: [
          Text(
            '对话',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.search, size: 22),
            tooltip: '搜索',
            onPressed: _toggleSearch,
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 22),
            tooltip: '关闭侧边栏',
            onPressed: widget.onClose,
          ),
        ],
      ),
    );
  }

  // 搜索栏
  Widget _buildSearchBar(ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: '搜索对话...',
                filled: true,
                fillColor: colorScheme.surfaceVariant,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                    vertical: 10, horizontal: 12),
                prefixIcon: Icon(Icons.search,
                    size: 20, color: colorScheme.onSurfaceVariant),
                suffixIcon: IconButton(
                  icon: Icon(Icons.clear,
                      size: 18, color: colorScheme.onSurfaceVariant),
                  onPressed: () {
                    _searchController.clear();
                  },
                ),
              ),
              style: const TextStyle(fontSize: 14),
            ),
          ),
          const SizedBox(width: 4),
          TextButton(
            onPressed: _toggleSearch,
            child: const Text('取消'),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
          ),
        ],
      ),
    );
  }

  // 开启新对话按钮
  Widget _buildNewConversationButton(
      ColorScheme colorScheme, ChatProvider provider) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          // 获取顶部对话作为预设
          final topConv = provider.conversations.isNotEmpty
              ? provider.conversations.first
              : null;
          final presetConv = topConv != null
              ? Conversation(
                  name: '',
                  apiKey: topConv.apiKey,
                  baseUrl: topConv.baseUrl,
                  model: topConv.model,
                )
              : Conversation(); // 无对话时使用默认值

          showDialog(
            context: context,
            builder: (_) => SettingsDialog(
              conversation: presetConv,
              isNew: true,
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(
              color: colorScheme.outlineVariant.withOpacity(0.4),
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(Icons.add_rounded, size: 20, color: colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                '开启新对话',
                style: TextStyle(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// 悬停显示操作按钮的组件
class _HoverActions extends StatefulWidget {
  final Conversation conversation;
  final bool isSelected;
  const _HoverActions(
      {required this.conversation, required this.isSelected});

  @override
  State<_HoverActions> createState() => _HoverActionsState();
}

class _HoverActionsState extends State<_HoverActions> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: _isHovered || widget.isSelected ? 1.0 : 0.0,
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.settings_outlined, size: 18),
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              splashRadius: 16,
              color: colorScheme.onSurfaceVariant,
              onPressed: () => _showSettings(context, widget.conversation),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18),
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              splashRadius: 16,
              color: colorScheme.error,
              onPressed: () {
                Provider.of<ChatProvider>(context, listen: false)
                    .deleteConversation(widget.conversation.id);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showSettings(BuildContext context, Conversation conv) {
    showDialog(
      context: context,
      builder: (_) => SettingsDialog(conversation: conv),
    );
  }
}