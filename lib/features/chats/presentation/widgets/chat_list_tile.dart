import 'package:chat/features/chats/data/chat_models.dart';
import 'package:chat/shared/theme/app_tokens.dart';
import 'package:chat/shared/widgets/app_badge.dart';
import 'package:chat/shared/widgets/initial_avatar.dart';
import 'package:flutter/material.dart';

class ChatListTile extends StatefulWidget {
  const ChatListTile({
    required this.chat,
    required this.currentUid,
    required this.peerName,
    required this.unreadCount,
    required this.onTap,
    super.key,
  });

  final ChatThread chat;
  final String currentUid;
  final String peerName;
  final int unreadCount;
  final VoidCallback onTap;

  @override
  State<ChatListTile> createState() => _ChatListTileState();
}

class _ChatListTileState extends State<ChatListTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasUnread = widget.unreadCount > 0;
    final background = _hovered
        ? scheme.surfaceContainerHigh
        : hasUnread
        ? scheme.secondaryContainer.withValues(alpha: 0.32)
        : Colors.transparent;
    final preview = widget.chat.lastMessage.isEmpty
        ? 'No messages yet'
        : widget.chat.lastMessage;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: Semantics(
        button: true,
        label: 'Open chat with ${widget.peerName}',
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: AppRadius.md,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: background,
              borderRadius: AppRadius.md,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Hero(
                  tag: 'avatar-${widget.chat.chatId}',
                  child: InitialAvatar(name: widget.peerName, radius: 24),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.peerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: hasUnread
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _formatTime(widget.chat.lastMessageAt),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: hasUnread
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (hasUnread)
                      AppBadge(
                        label: widget.unreadCount > 99
                            ? '99+'
                            : '${widget.unreadCount}',
                      )
                    else
                      const SizedBox(height: 20),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) {
      return '';
    }
    final now = DateTime.now();
    final isToday =
        now.year == dateTime.year &&
        now.month == dateTime.month &&
        now.day == dateTime.day;
    if (!isToday) {
      return '${dateTime.day}/${dateTime.month}';
    }
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
