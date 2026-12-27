import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/conversation.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/chat_input.dart';
import '../widgets/message_bubble.dart';
import 'settings_screen.dart';

enum _WorkspaceTab { chat, library }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  _WorkspaceTab _activeTab = _WorkspaceTab.chat;
  String _searchQuery = '';
  int _lastMessageCount = 0;

  static const _quickTopics = [
    'Jelaskan perbedaan REST API dan SSE',
    'Contoh endpoint FastAPI CRUD sederhana',
    'Ringkasan relasi tabel PostgreSQL',
    'Tips membuat UI Flutter responsif',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      final chat = context.read<ChatProvider>();
      chat.attachApi(auth.api);
      chat.loadConversations(selectFirst: false);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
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
        title: const Text('Ganti Judul Sesi'),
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
        title: const Text('Hapus Sesi?'),
        content: Text('Sesi "${conv.title}" akan dihapus permanen.'),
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

  Widget _buildTopNav({
    required bool isDesktop,
    required AuthProvider auth,
    required ChatProvider chat,
  }) {
    final initial = (auth.user?.name.isNotEmpty == true)
        ? auth.user!.name[0].toUpperCase()
        : '?';

    return Container(
      height: 62,
      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 22 : 12),
      decoration: const BoxDecoration(
        color: AppTheme.sidebar,
        border: Border(bottom: BorderSide(color: AppTheme.border)),
      ),
      child: Row(
        children: [
          // Brand
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: AppTheme.brandGradient,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 17,
            ),
          ),
          if (isDesktop) ...[
            const SizedBox(width: 10),
            const Text(
              'AI Workspace',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ],

          const Spacer(),

          // Segmented Top Tabs: Workspace | Riwayat
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _navTab(
                  icon: Icons.forum_outlined,
                  label: 'Obrolan',
                  active: _activeTab == _WorkspaceTab.chat,
                  onTap: () => setState(() => _activeTab = _WorkspaceTab.chat),
                ),
                _navTab(
                  icon: Icons.grid_view_rounded,
                  label: isDesktop
                      ? 'Riwayat (${chat.conversations.length})'
                      : '${chat.conversations.length}',
                  active: _activeTab == _WorkspaceTab.library,
                  onTap: () {
                    setState(() => _activeTab = _WorkspaceTab.library);
                    chat.loadConversations();
                  },
                ),
              ],
            ),
          ),

          const Spacer(),

          // New Session button
          if (isDesktop)
            OutlinedButton.icon(
              onPressed: () async {
                await chat.createConversation();
                if (mounted) {
                  setState(() => _activeTab = _WorkspaceTab.chat);
                }
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Sesi Baru'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.textPrimary,
                side: const BorderSide(color: AppTheme.border),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Sesi Baru',
              icon: const Icon(Icons.add_box_outlined),
              onPressed: () async {
                await chat.createConversation();
                if (mounted) {
                  setState(() => _activeTab = _WorkspaceTab.chat);
                }
              },
            ),

          const SizedBox(width: 8),

          // Profile Popup Menu
          PopupMenuButton<String>(
            tooltip: auth.user?.email ?? 'Akun',
            onSelected: (value) async {
              if (value == 'settings') {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              } else if (value == 'logout') {
                chat.clear();
                await auth.logout();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      auth.user?.name ?? 'Pengguna',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      auth.user?.email ?? '',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined, size: 18),
                    SizedBox(width: 10),
                    Text('Pengaturan Server'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded, size: 18),
                    SizedBox(width: 10),
                    Text('Keluar'),
                  ],
                ),
              ),
            ],
            child: CircleAvatar(
              radius: 16,
              backgroundColor: AppTheme.accentCyan.withOpacity(0.18),
              child: Text(
                initial,
                style: const TextStyle(
                  color: AppTheme.accentCyan,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navTab({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppTheme.card : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: active ? Border.all(color: AppTheme.border) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? AppTheme.accentCyan : AppTheme.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? AppTheme.textPrimary : AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatView({
    required bool isDesktop,
    required AuthProvider auth,
    required ChatProvider chat,
  }) {
    if (chat.isLoadingMessages) {
      return const Center(child: CircularProgressIndicator());
    }

    // Center-stage hero composer when empty (Perplexity / Raycast style)
    if (chat.messages.isEmpty) {
      final firstName = (auth.user?.name ?? '').trim().split(' ').first;
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Apa yang ingin Anda bahas, ${firstName.isEmpty ? 'teman' : firstName}?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isDesktop ? 32 : 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tampilan baru fokus dokumen • Jawaban streaming Gemini & tersimpan di Neon PostgreSQL',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 26),
                ChatInput(
                  enabled: true,
                  isStreaming: chat.isStreaming,
                  isDesktop: isDesktop,
                  isHeroMode: true,
                  onSend: (text) => chat.sendMessage(text),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: _quickTopics.map((topic) {
                    return ActionChip(
                      label: Text(
                        topic,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      backgroundColor: AppTheme.surface,
                      side: const BorderSide(color: AppTheme.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      onPressed: () => chat.sendMessage(topic),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Active editorial Q&A thread
    return Column(
      children: [
        // Active session sub-header bar
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 24 : 16,
            vertical: 10,
          ),
          decoration: const BoxDecoration(
            color: AppTheme.bg,
            border: Border(bottom: BorderSide(color: AppTheme.border)),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      chat.activeConversation?.title ?? 'Sesi Aktif',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),
                  if (chat.activeConversation != null) ...[
                    IconButton(
                      tooltip: 'Ganti Judul',
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          _showRenameDialog(chat.activeConversation!),
                    ),
                    IconButton(
                      tooltip: 'Hapus Sesi',
                      icon: const Icon(Icons.delete_outline_rounded, size: 17),
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          _confirmDelete(chat.activeConversation!),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: ListView.builder(
                controller: _scrollController,
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 16 : 12,
                  vertical: 8,
                ),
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
          ),
        ),
        SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 16 : 12,
                  8,
                  isDesktop ? 16 : 12,
                  14,
                ),
                child: ChatInput(
                  enabled: true,
                  isStreaming: chat.isStreaming,
                  isDesktop: isDesktop,
                  onSend: (text) => chat.sendMessage(text),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLibraryView({
    required double maxWidth,
    required ChatProvider chat,
  }) {
    final filtered = _searchQuery.isEmpty
        ? chat.conversations
        : chat.conversations
            .where((c) =>
                c.title.toLowerCase().contains(_searchQuery.toLowerCase()))
            .toList();

    final crossAxisCount = maxWidth >= 1040
        ? 3
        : maxWidth >= 680
            ? 2
            : 1;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Perpustakaan Riwayat',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Semua sesi percakapan tersimpan aman di Neon PostgreSQL',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () async {
                      await chat.createConversation();
                      if (mounted) {
                        setState(() => _activeTab = _WorkspaceTab.chat);
                      }
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Sesi Baru'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _searchQuery = v.trim()),
                decoration: InputDecoration(
                  hintText: 'Cari judul percakapan...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        ),
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: chat.isLoadingList && chat.conversations.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : filtered.isEmpty
                        ? Center(
                            child: Text(
                              _searchQuery.isEmpty
                                  ? 'Belum ada sesi tersimpan.\nMulai dari tab Obrolan!'
                                  : 'Tidak ada sesi yang cocok.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 14,
                              ),
                            ),
                          )
                        : GridView.builder(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              crossAxisSpacing: 14,
                              mainAxisSpacing: 14,
                              mainAxisExtent: 128,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final conv = filtered[index];
                              final isActive =
                                  conv.id == chat.activeConversation?.id;
                              final dateStr = DateFormat('dd MMM yyyy • HH:mm')
                                  .format(conv.updatedAt.toLocal());

                              return Material(
                                color: AppTheme.card,
                                borderRadius: BorderRadius.circular(16),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () async {
                                    await chat.selectConversation(conv.id);
                                    if (mounted) {
                                      setState(() =>
                                          _activeTab = _WorkspaceTab.chat);
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isActive
                                            ? AppTheme.accentCyan
                                                .withOpacity(0.6)
                                            : AppTheme.border,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.article_outlined,
                                              size: 18,
                                              color: isActive
                                                  ? AppTheme.accentCyan
                                                  : AppTheme.textMuted,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                conv.title,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.textPrimary,
                                                ),
                                              ),
                                            ),
                                            PopupMenuButton<String>(
                                              iconSize: 18,
                                              onSelected: (v) {
                                                if (v == 'rename') {
                                                  _showRenameDialog(conv);
                                                } else if (v == 'delete') {
                                                  _confirmDelete(conv);
                                                }
                                              },
                                              itemBuilder: (_) => const [
                                                PopupMenuItem(
                                                  value: 'rename',
                                                  child: Text('Ganti Judul'),
                                                ),
                                                PopupMenuItem(
                                                  value: 'delete',
                                                  child: Text('Hapus'),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        Row(
                                          children: [
                                            Text(
                                              dateStr,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppTheme.textMuted,
                                              ),
                                            ),
                                            const Spacer(),
                                            if (isActive)
                                              const Text(
                                                'Aktif',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.accentCyan,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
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
      if (_activeTab == _WorkspaceTab.chat) {
        _scrollToBottom();
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 820;

        return Scaffold(
          backgroundColor: AppTheme.bg,
          body: SafeArea(
            child: Column(
              children: [
                _buildTopNav(
                  isDesktop: isDesktop,
                  auth: auth,
                  chat: chat,
                ),
                Expanded(
                  child: _activeTab == _WorkspaceTab.chat
                      ? _buildChatView(
                          isDesktop: isDesktop,
                          auth: auth,
                          chat: chat,
                        )
                      : _buildLibraryView(
                          maxWidth: constraints.maxWidth,
                          chat: chat,
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
