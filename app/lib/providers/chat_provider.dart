import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../models/conversation.dart';
import '../models/message.dart';

class ChatProvider extends ChangeNotifier {
  ApiClient? _api;

  List<ConversationModel> conversations = [];
  ConversationModel? activeConversation;
  List<ChatMessage> messages = [];

  bool isLoadingList = false;
  bool isLoadingMessages = false;
  bool isStreaming = false;
  String? statusText;
  String? errorMessage;
  String? lastFailedPrompt;

  void attachApi(ApiClient api) {
    _api = api;
  }

  void clear() {
    conversations = [];
    activeConversation = null;
    messages = [];
    isLoadingList = false;
    isLoadingMessages = false;
    isStreaming = false;
    statusText = null;
    errorMessage = null;
    lastFailedPrompt = null;
    notifyListeners();
  }

  Future<void> loadConversations({bool selectFirst = false}) async {
    if (_api == null) return;
    isLoadingList = true;
    errorMessage = null;
    notifyListeners();
    try {
      conversations = await _api!.listConversations();
      if (selectFirst && conversations.isNotEmpty && activeConversation == null) {
        await selectConversation(conversations.first.id);
      }
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'Gagal memuat daftar percakapan.';
    } finally {
      isLoadingList = false;
      notifyListeners();
    }
  }

  Future<ConversationModel?> createConversation({
    String title = 'Percakapan Baru',
  }) async {
    if (_api == null) return null;
    try {
      final created = await _api!.createConversation(title: title);
      conversations = [created, ...conversations];
      activeConversation = created;
      messages = [];
      errorMessage = null;
      notifyListeners();
      return created;
    } on ApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<void> selectConversation(String id) async {
    if (_api == null || isStreaming) return;
    isLoadingMessages = true;
    errorMessage = null;
    lastFailedPrompt = null;
    notifyListeners();
    try {
      final detail = await _api!.getConversation(id);
      activeConversation = detail;
      messages = List<ChatMessage>.from(detail.messages);
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'Gagal memuat riwayat percakapan.';
    } finally {
      isLoadingMessages = false;
      notifyListeners();
    }
  }

  Future<void> renameConversation(String id, String newTitle) async {
    if (_api == null) return;
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    try {
      final updated = await _api!.renameConversation(id, trimmed);
      conversations = conversations
          .map((c) => c.id == id ? c.copyWith(title: updated.title, updatedAt: updated.updatedAt) : c)
          .toList();
      if (activeConversation?.id == id) {
        activeConversation = activeConversation!.copyWith(
          title: updated.title,
          updatedAt: updated.updatedAt,
        );
      }
      notifyListeners();
    } on ApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
    }
  }

  Future<void> deleteConversation(String id) async {
    if (_api == null) return;
    try {
      await _api!.deleteConversation(id);
      conversations.removeWhere((c) => c.id == id);
      if (activeConversation?.id == id) {
        activeConversation = null;
        messages = [];
      }
      notifyListeners();
    } on ApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
    }
  }

  Future<void> sendMessage(String rawText) async {
    if (_api == null || isStreaming) return;
    final text = rawText.trim();
    if (text.isEmpty) return;

    var conv = activeConversation;
    if (conv == null) {
      conv = await createConversation();
      if (conv == null) return;
    }

    final now = DateTime.now();
    final tempUserId = 'temp-user-${now.microsecondsSinceEpoch}';
    final tempAssistantId = 'temp-assistant-${now.microsecondsSinceEpoch}';

    messages = [
      ...messages,
      ChatMessage(
        id: tempUserId,
        conversationId: conv.id,
        role: 'user',
        content: text,
        createdAt: now,
      ),
      ChatMessage(
        id: tempAssistantId,
        conversationId: conv.id,
        role: 'assistant',
        content: '',
        createdAt: now,
      ),
    ];

    isStreaming = true;
    statusText = 'Sedang berpikir...';
    errorMessage = null;
    lastFailedPrompt = null;
    notifyListeners();

    final buffer = StringBuffer();

    await for (final event in _api!.streamMessage(
      conversationId: conv.id,
      content: text,
    )) {
      switch (event.event) {
        case 'user_saved':
          final savedId = event.data['message_id']?.toString();
          final newTitle = event.data['title']?.toString();
          final idx = messages.indexWhere((m) => m.id == tempUserId);
          if (idx != -1 && savedId != null) {
            messages[idx] = messages[idx].copyWith(id: savedId);
          }
          if (newTitle != null && newTitle.isNotEmpty) {
            activeConversation = activeConversation?.copyWith(
              title: newTitle,
              updatedAt: DateTime.now(),
            );
            conversations = conversations
                .map(
                  (c) => c.id == conv!.id
                      ? c.copyWith(title: newTitle, updatedAt: DateTime.now())
                      : c,
                )
                .toList();
            conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          }
          notifyListeners();
          break;

        case 'status':
          statusText = event.data['message']?.toString();
          notifyListeners();
          break;

        case 'chunk':
          final piece = event.data['text']?.toString() ?? '';
          buffer.write(piece);
          final idx = messages.indexWhere((m) => m.id == tempAssistantId);
          if (idx != -1) {
            messages[idx] = messages[idx].copyWith(content: buffer.toString());
          }
          notifyListeners();
          break;

        case 'done':
          final savedId = event.data['message_id']?.toString();
          final idx = messages.indexWhere((m) => m.id == tempAssistantId);
          if (idx != -1 && savedId != null) {
            messages[idx] = messages[idx].copyWith(id: savedId);
          }
          break;

        case 'error':
          final msg = event.data['message']?.toString() ??
              'Terjadi kesalahan saat menghubungi AI.';
          final retryable = event.data['retryable'] == true;
          final idx = messages.indexWhere((m) => m.id == tempAssistantId);
          if (idx != -1) {
            messages[idx] = messages[idx].copyWith(
              content: buffer.isEmpty ? msg : '${buffer.toString()}\n\n_$msg',
              isError: true,
              retryable: retryable,
            );
          }
          if (retryable) {
            lastFailedPrompt = text;
          }
          errorMessage = msg;
          break;
      }
    }

    isStreaming = false;
    statusText = null;
    notifyListeners();
  }

  Future<void> retryLastMessage() async {
    final prompt = lastFailedPrompt;
    if (prompt == null || isStreaming) return;
    // Hapus pesan error terakhir sebelum mengulang.
    if (messages.isNotEmpty && messages.last.isError) {
      messages = messages.sublist(0, messages.length - 1);
    }
    if (messages.isNotEmpty && messages.last.isUser && messages.last.content == prompt) {
      messages = messages.sublist(0, messages.length - 1);
    }
    await sendMessage(prompt);
  }
}
