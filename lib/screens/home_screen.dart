import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/conversation.dart';
import '../providers/chat_provider.dart';
import '../widgets/settings_dialog.dart';
import '../widgets/sidebar.dart';
import '../widgets/chat_area.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isSidebarVisible = true;

  void _toggleSidebar() {
    setState(() {
      _isSidebarVisible = !_isSidebarVisible;
    });
  }

  void _showNewConversationDialog() {
    final provider = context.read<ChatProvider>();
    final topConv = provider.conversations.isNotEmpty
        ? provider.conversations.first
        : null;
    final presetConv = topConv != null
        ? Conversation(
            name: '', // 名称不预设
            apiKey: topConv.apiKey,
            baseUrl: topConv.baseUrl,
            model: topConv.model,
          )
        : Conversation();

    showDialog(
      context: context,
      builder: (_) => SettingsDialog(
        conversation: presetConv,
        isNew: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const double buttonLeft = 12.0;
    const double buttonWidth = 36.0;
    const double gap = 8.0;
    const double dividerWidth = 1.0;
    const double dividerLeft = buttonLeft + buttonWidth + gap;
    const double collapsedLeftPadding = dividerLeft + dividerWidth + gap;

    return Scaffold(
      body: Row(
        children: [
          ClipRect(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: _isSidebarVisible ? 280 : 0,
                child: _isSidebarVisible
                    ? Sidebar(onClose: _toggleSidebar)
                    : const SizedBox.shrink(),
              ),
            ),
          ),
          if (_isSidebarVisible)
            const VerticalDivider(width: 1, thickness: 0.5),
          Expanded(
            child: Stack(
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    left: _isSidebarVisible ? 0 : collapsedLeftPadding,
                  ),
                  child: const ChatArea(),
                ),
                if (!_isSidebarVisible)
                  Positioned(
                    left: buttonLeft,
                    top: 12,
                    child: Column(
                      children: [
                        _FloatingButton(
                          icon: Icons.menu_rounded,
                          tooltip: '打开侧边栏',
                          onTap: _toggleSidebar,
                          colorScheme: colorScheme,
                        ),
                        const SizedBox(height: 8),
                        _FloatingButton(
                          icon: Icons.add_rounded,
                          tooltip: '开启新对话',
                          onTap: _showNewConversationDialog,
                          colorScheme: colorScheme,
                        ),
                      ],
                    ),
                  ),
                if (!_isSidebarVisible)
                  Positioned(
                    left: dividerLeft,
                    top: 0,
                    bottom: 0,
                    child: VerticalDivider(
                      width: dividerWidth,
                      thickness: 0.5,
                      color: colorScheme.outlineVariant.withOpacity(0.4),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final ColorScheme colorScheme;

  const _FloatingButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colorScheme.surface.withOpacity(0.85),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, size: 20, color: colorScheme.primary),
          ),
        ),
      ),
    );
  }
}