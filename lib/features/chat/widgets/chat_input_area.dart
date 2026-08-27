import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';

class ChatInputArea extends StatelessWidget {
  final bool isChatSold;
  final bool isRecording;
  final bool isRecordingLocked;
  final bool isSending;
  final Duration recordDuration;
  final double dragOffset;
  final TextEditingController messageController;
  final VoidCallback onShowAttachmentSheet;
  final VoidCallback onSendMessage;
  final VoidCallback onStartRecording;
  final VoidCallback onStopRecording;
  final VoidCallback onCancelRecording;
  final ValueChanged<double> onDragOffsetChanged;
  final VoidCallback onLockRecording;

  const ChatInputArea({
    super.key,
    required this.isChatSold,
    required this.isRecording,
    required this.isRecordingLocked,
    required this.isSending,
    required this.recordDuration,
    required this.dragOffset,
    required this.messageController,
    required this.onShowAttachmentSheet,
    required this.onSendMessage,
    required this.onStartRecording,
    required this.onStopRecording,
    required this.onCancelRecording,
    required this.onDragOffsetChanged,
    required this.onLockRecording,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final plaza = context.plaza;

    if (isChatSold) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        color: isDark ? Colors.black26 : Colors.grey.shade200,
        child: const SafeArea(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_rounded, color: Colors.grey),
              SizedBox(width: 8),
              Text(
                'This listing has been marked as sold.',
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: plaza.bg,
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
          ),
        ),
      ),
      child: SafeArea(
        child: Row(
          children: [
            if (!isRecording) ...[
              IconButton(
                icon: Icon(Icons.add_circle_outline_rounded, color: plaza.textSecondary),
                onPressed: onShowAttachmentSheet,
              ),
              Expanded(
                child: TextField(
                  controller: messageController,
                  style: const TextStyle(fontSize: 15),
                  decoration: InputDecoration(
                    hintText: 'Type a message...',
                    hintStyle: TextStyle(color: isDark ? Colors.white38 : Colors.black38),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                  ),
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSendMessage(),
                ),
              ),
            ] else ...[
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.mic, color: Colors.redAccent, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        "${recordDuration.inMinutes}:${(recordDuration.inSeconds % 60).toString().padLeft(2, '0')}",
                        style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.redAccent, fontSize: 15),
                      ),
                      const Spacer(),
                      if (isRecordingLocked) ...[
                        TextButton.icon(
                          onPressed: () {
                            HapticFeedback.mediumImpact();
                            onCancelRecording();
                          },
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18),
                          label: const Text('Cancel', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                        ),
                      ] else ...[
                        const Row(
                          children: [
                            Icon(Icons.chevron_left_rounded, size: 16, color: Colors.grey),
                            Text('Slide to cancel', style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w500)),
                          ],
                        ),
                        const SizedBox(width: 4),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(width: 8),
            // Action Button
            if (isRecording && isRecordingLocked)
              CircleAvatar(
                backgroundColor: plaza.accent,
                radius: 22,
                child: IconButton(
                  icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    onStopRecording();
                  },
                  tooltip: 'Send voice note',
                ),
              )
            else if (messageController.text.trim().isNotEmpty)
              CircleAvatar(
                backgroundColor: plaza.accent,
                radius: 22,
                child: isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : IconButton(
                        icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                        onPressed: isSending ? null : () => onSendMessage(),
                        tooltip: 'Send message',
                      ),
              )
            else
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  if (isRecording && !isRecordingLocked)
                    Positioned(
                      bottom: 54,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.grey.shade900 : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 10,
                              offset: const Offset(0, -2),
                            ),
                          ],
                        ),
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.lock_outline_rounded, size: 16, color: Colors.redAccent),
                            SizedBox(height: 2),
                            Icon(Icons.keyboard_arrow_up_rounded, size: 16, color: Colors.grey),
                          ],
                        ),
                      ),
                    ),
                  Transform.translate(
                    offset: Offset(dragOffset, 0),
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        if (isRecording) {
                          onStopRecording();
                        } else {
                          onStartRecording();
                        }
                      },
                      onLongPress: onStartRecording,
                      onLongPressUp: () {
                        if (isRecording && !isRecordingLocked) {
                          onStopRecording();
                        }
                      },
                      onPanUpdate: (details) {
                        if (isRecordingLocked) return;
                        if (details.delta.dx < 0) {
                          final newOffset = dragOffset + details.delta.dx;
                          onDragOffsetChanged(newOffset);
                          if (newOffset < -80) {
                            HapticFeedback.heavyImpact();
                            onCancelRecording();
                          }
                        }
                        if (details.localPosition.dy < -30) {
                          HapticFeedback.mediumImpact();
                          onLockRecording();
                        }
                      },
                      child: CircleAvatar(
                        backgroundColor: isRecording ? Colors.redAccent : Colors.orange.shade600,
                        radius: 22,
                        child: Icon(
                          isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
