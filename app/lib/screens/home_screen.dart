import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/conversation.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/chat_input.dart';
import '../widgets/message_bubble.dart';
import '../widgets/sidebar.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scrollController = ScrollController();
  bool _desktopSidebarOpen = true;
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      final chat = context.read<ChatProvider>();
      chat.attachApi(auth.api);
      chat.loadConversations(selectFirst: true);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _showRenameDialog(ConversationModel conv) async {
    final controller = TextEditingController(text: conv.title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ganti Judul Percakapan'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Judul baru'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newTitle != null && newTitle.isNotEmpty && mounted) {
      await context.read<ChatProvider>().renameConversation(conv.id, newTitle);
    }
  }

  Future<void> _confirmDelete(ConversationModel conv) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Percakapan?'),
        content: Text('Percakapan "${conv.title}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<ChatProvider>().deleteConversation(conv.id);
    }
  }

  Widget _buildSidebar({required bool closeDrawerOnTap}) {
    final auth = context.watch<AuthProvider>();
    final chat = context.watch<ChatProvider>();

    return ChatSidebar(
      user: auth.user,
      conversations: chat.conversations,
      activeConversationId: chat.activeConversation?.id,
      isLoading: chat.isLoadingList,
      onNewChat: () async {
        await chat.createConversation();
        if (closeDrawerOnTap && mounted) {
          Navigator.of(context).pop();
        }
      },
      onSelectConversation: (id) async {
        await chat.selectConversation(id);
        if (closeDrawerOnTap && mounted) {
          Navigator.of(context).pop();
        }
      },
      onRenameConversation: _showRenameDialog,
      onDeleteConversation: _confirmDelete,
      onOpenSettings: () {
        if (closeDrawerOnTap) {
          Navigator.of(context).pop();
        }
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const SettingsScreen()),
        );
      },
      onLogout: () async {
        chat.clear();
        await auth.logout();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();

    if (chat.messages.length != _lastMessageCount || chat.isStreaming) {
      _lastMessageCount = chat.messages.length;
      _scrollToBottom();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 768;

        return Scaffold(
          appBar: AppBar(
            leading: isDesktop
                ? IconButton(
                    tooltip: _desktopSidebarOpen ? 'Tutup Sidebar' : 'Buka Sidebar',
                    icon: const Icon(Icons.menu),
                    onPressed: () {
                      setState(() {
                        _desktopSidebarOpen = !_desktopSidebarOpen;
                      });
                    },
                  )
                : null,
            title: Text(
              chat.activeConversation?.title ?? 'AI Chat',
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                tooltip: 'Percakapan Baru',
                icon: const Icon(Icons.add_comment_outlined),
                onPressed: () => chat.createConversation(),
              ),
              IconButton(
                tooltip: 'Muat Ulang Riwayat',
                icon: const Icon(Icons.refresh),
                onPressed: () => chat.loadConversations(),
              ),
            ],
          ),
          drawer: isDesktop ? null : Drawer(child: _buildSidebar(closeDrawerOnTap: true)),
          body: Row(
            children: [
              if (isDesktop && _desktopSidebarOpen)
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      right: BorderSide(color: Colors.white.withOpacity(0.06)),
                    ),
                  ),
                  child: _buildSidebar(closeDrawerOnTap: false),
                ),
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: chat.isLoadingMessages
                          ? const Center(child: CircularProgressIndicator())
                          : chat.messages.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.auto_awesome,
                                          size: 48,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary
                                              .withOpacity(0.8),
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'Mulai Percakapan',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge,
                                        ),
                                        const SizedBox(height: 6),
                                        const Text(
                                          'Tanyakan apa saja. Semua sesi Anda tersimpan aman di database backend.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(color: Colors.white54),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  controller: _scrollController,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  itemCount: chat.messages.length,
                                  itemBuilder: (context, index) {
                                    final msg = chat.messages[index];
                                    final isLast = index == chat.messages.length - 1;
                                    return MessageBubble(
                                      message: msg,
                                      streamingStatus: isLast ? chat.statusText : null,
                                      onRetry: isLast && msg.isError && msg.retryable
                                          ? () => chat.retryLastMessage()
                                          : null,
                                    );
                                  },
                                ),
                    ),
                    ChatInput(
                      enabled: true,
                      isStreaming: chat.isStreaming,
                      onSend: (text) => chat.sendMessage(text),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
