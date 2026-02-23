import 'package:chat/features/chats/data/chat_models.dart';
import 'package:flutter/material.dart';

class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    required this.message,
    required this.isMine,
    required this.currentUid,
    required this.peerUid,
    required this.onLongPress,
    super.key,
  });

  final ChatMessage message;
  final bool isMine;
  final String currentUid;
  final String peerUid;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final alignment = isMine ? Alignment.centerRight : Alignment.centerLeft;
    final bubbleColor = isMine
        ? Theme.of(context).colorScheme.primaryContainer
        : Theme.of(context).colorScheme.surfaceContainerHighest;

    final time = _formatTime(message.createdAt);
    final status = message.statusByUser[peerUid] ?? '';

    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: GestureDetector(
          onLongPress: onLongPress,
          child: Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            color: bubbleColor,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment:
                    isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  if (message.forwardedFromName != null)
                    Text(
                      'Forwarded from ${message.forwardedFromName}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  Text(
                    message.senderName,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  if (message.replyToText != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surface
                            .withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            message.replyToSenderName ?? 'Reply',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          Text(
                            message.replyToText ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    message.isDeletedFor(currentUid)
                        ? 'Message deleted'
                        : message.text,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        time,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      if (message.editedAt != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          'edited v${message.version}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                      if (isMine) ...[
                        const SizedBox(width: 6),
                        Text(
                          status,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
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
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}


