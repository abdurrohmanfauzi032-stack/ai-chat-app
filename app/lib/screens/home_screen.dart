import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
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

  static const _suggestions = [
    (
      icon: Icons.lightbulb_outline_rounded,
      title: 'Jelaskan konsep',
      prompt: 'Jelaskan perbedaan REST API dan SSE secara sederhana',
    ),
    (
      icon: Icons.code_rounded,
      title: 'Bantu ngoding',
      prompt: 'Buat contoh endpoint FastAPI CRUD sederhana dengan Python',
    ),
    (
      icon: Icons.school_outlined,
      title: 'Ringkas materi',
      prompt: 'Berikan ringkasan materi PostgreSQL dan relasi foreign key',
    ),
    (
      icon: Icons.edit_note_rounded,
      title: 'Susun ide',
      prompt: 'Bantu buatkan 3 poin kesimpulan laporan tugas aplikasi AI Chat',
    ),
  ];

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

  Widget _buildWelcomeState({
    required bool isDesktop,
    required String userName,
    required ChatProvider chat,
  }) {
    final firstName = userName.trim().split(' ').first;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: AppTheme.brandGradient,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withOpacity(0.35),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 32,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Halo, ${firstName.isEmpty ? 'Selamat Datang' : firstName}!',
                style: TextStyle(
                  fontSize: isDesktop ? 28 : 23,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Ada yang bisa saya bantu hari ini? Semua sesi tersimpan otomatis di Neon PostgreSQL.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.textMuted,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: _suggestions.map((item) {
                  return SizedBox(
                    width: isDesktop ? 340 : double.infinity,
                    child: Material(
                      color: AppTheme.card,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => chat.sendMessage(item.prompt),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppTheme.primary.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  item.icon,
                                  size: 18,
                                  color: AppTheme.accentCyan,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.prompt,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final chat = context.watch<ChatProvider>();

    if (chat.messages.length != _lastMessageCount || chat.isStreaming) {
      _lastMessageCount = chat.messages.length;
      _scrollToBottom();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 820;

        return Scaffold(
          appBar: AppBar(
            leading: isDesktop
                ? IconButton(
                    tooltip: _desktopSidebarOpen ? 'Tutup Sidebar' : 'Buka Sidebar',
                    icon: Icon(
                      _desktopSidebarOpen
                          ? Icons.menu_open_rounded
                          : Icons.menu_rounded,
                    ),
                    onPressed: () {
                      setState(() {
                        _desktopSidebarOpen = !_desktopSidebarOpen;
                      });
                    },
                  )
                : null,
            title: Row(
              children: [
                Flexible(
                  child: Text(
                    chat.activeConversation?.title ?? 'AI Chat Studio',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.success.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.success.withOpacity(0.35),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 6,
                        height: 6,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppTheme.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Online',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.success,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Percakapan Baru',
                icon: const Icon(Icons.add_comment_outlined),
                onPressed: () => chat.createConversation(),
              ),
              IconButton(
                tooltip: 'Muat Ulang Riwayat',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () => chat.loadConversations(),
              ),
              const SizedBox(width: 4),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppTheme.border),
            ),
          ),
          drawer: isDesktop
              ? null
              : Drawer(child: _buildSidebar(closeDrawerOnTap: true)),
          body: Row(
            children: [
              if (isDesktop && _desktopSidebarOpen)
                DecoratedBox(
                  decoration: const BoxDecoration(
                    border: Border(right: BorderSide(color: AppTheme.border)),
                  ),
                  child: _buildSidebar(closeDrawerOnTap: false),
                ),
              Expanded(
                child: Container(
                  color: AppTheme.bg,
                  child: Column(
                    children: [
                      Expanded(
                        child: chat.isLoadingMessages
                            ? const Center(child: CircularProgressIndicator())
                            : chat.messages.isEmpty
                                ? _buildWelcomeState(
                                    isDesktop: isDesktop,
                                    userName: auth.user?.name ?? '',
                                    chat: chat,
                                  )
                                : Center(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 860),
                                      child: ListView.builder(
                                        controller: _scrollController,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                          horizontal: 6,
                                        ),
                                        itemCount: chat.messages.length,
                                        itemBuilder: (context, index) {
                                          final msg = chat.messages[index];
                                          final isLast =
                                              index == chat.messages.length - 1;
                                          return MessageBubble(
                                            message: msg,
                                            streamingStatus:
                                                isLast ? chat.statusText : null,
                                            onRetry: isLast &&
                                                    msg.isError &&
                                                    msg.retryable
                                                ? () => chat.retryLastMessage()
                                                : null,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                      ),
                      ChatInput(
                        enabled: true,
                        isStreaming: chat.isStreaming,
                        isDesktop: isDesktop,
                        onSend: (text) => chat.sendMessage(text),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
