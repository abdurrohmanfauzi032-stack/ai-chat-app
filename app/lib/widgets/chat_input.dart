import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

class ChatInput extends StatefulWidget {
  final bool enabled;
  final bool isStreaming;
  final bool isDesktop;
  final bool isHeroMode;
  final ValueChanged<String> onSend;

  const ChatInput({
    super.key,
    required this.enabled,
    required this.isStreaming,
    this.isDesktop = false,
    this.isHeroMode = false,
    required this.onSend,
  });

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (mounted) {
        setState(() => _hasFocus = _focusNode.hasFocus);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    if (!widget.enabled || widget.isStreaming) return;
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    widget.onSend(text);
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final canSend = widget.enabled && !widget.isStreaming;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: EdgeInsets.fromLTRB(
        16,
        widget.isHeroMode ? 10 : 6,
        10,
        widget.isHeroMode ? 10 : 6,
      ),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(widget.isHeroMode ? 18 : 16),
        border: Border.all(
          color: _hasFocus
              ? AppTheme.accentCyan.withOpacity(0.75)
              : AppTheme.border,
          width: _hasFocus ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: _hasFocus
                ? AppTheme.accentCyan.withOpacity(0.12)
                : Colors.black.withOpacity(0.28),
            blurRadius: widget.isHeroMode ? 28 : 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.enter &&
                    !HardwareKeyboard.instance.isShiftPressed) {
                  _submit();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                enabled: canSend,
                minLines: widget.isHeroMode ? 2 : 1,
                maxLines: 6,
                textInputAction: TextInputAction.newline,
                style: TextStyle(
                  fontSize: widget.isHeroMode ? 15.5 : 14.5,
                  color: AppTheme.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: widget.isHeroMode
                      ? 'Ketik pertanyaan atau topik yang ingin dicari...'
                      : 'Tanyakan pertanyaan lanjutan...',
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 2,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: SizedBox(
              height: 40,
              child: FilledButton.icon(
                onPressed: canSend ? _submit : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accentCyan,
                  foregroundColor: const Color(0xFF0A0D14),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                icon: widget.isStreaming
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF0A0D14),
                        ),
                      )
                    : const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text(
                  widget.isDesktop ? 'Kirim' : '',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
