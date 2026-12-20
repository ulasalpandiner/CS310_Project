import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/chat.dart';
import '../models/listing.dart';
import '../state/market_state.dart';
import '../theme.dart';
import '../widgets/data_status.dart';
import '../widgets/market_ui.dart';

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key, required this.onOpenListing});

  final Future<void> Function(BuildContext, Listing) onOpenListing;

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketState>();
    final conversations = market.conversations;
    return MarketPage(
      title: 'Messages',
      child: market.conversationError || conversations == null
          ? DataStatus(
              message: market.conversationError
                  ? 'Could not load conversations.'
                  : 'Loading conversations',
              retry: market.conversationError
                  ? market.retryConversations
                  : null,
            )
          : conversations.isEmpty
          ? const EmptyState(message: 'No conversations yet.')
          : ListView.separated(
              itemCount: conversations.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: AppSpacing.medium),
              itemBuilder: (context, index) {
                final thread = conversations[index];
                final listing = market.listing(thread.listingId);
                return Card(
                  child: ListTile(
                    leading: ListingImage(
                      source:
                          listing?.photos.firstOrNull ?? thread.listingPhoto,
                      width: 53,
                      height: 53,
                    ),
                    title: Text(thread.otherName(market.user.id)),
                    subtitle: Text(
                      '${listing?.title ?? thread.listingTitle}\n${thread.lastMessage.isEmpty ? 'Start a conversation.' : thread.lastMessage}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ConversationScreen(
                          conversation: thread,
                          onOpenListing: onOpenListing,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.conversation,
    required this.onOpenListing,
  });

  final Conversation conversation;
  final Future<void> Function(BuildContext, Listing) onOpenListing;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final _messageController = TextEditingController();
  late Stream<List<ChatMessage>> _messages;
  bool _sending = false;
  String? _messageError;

  @override
  void initState() {
    super.initState();
    _messages = context.read<MarketState>().watchMessages(
      widget.conversation.id,
    );
  }

  void _retry() => setState(() {
    _messages = context.read<MarketState>().watchMessages(
      widget.conversation.id,
    );
  });

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final text = _messageController.text.trim();
    if (text.isEmpty) {
      setState(() => _messageError = 'Enter a message.');
      return;
    }
    setState(() {
      _sending = true;
      _messageError = null;
    });
    try {
      await context.read<MarketState>().sendMessage(widget.conversation, text);
      if (mounted) _messageController.clear();
    } on TimeoutException {
      if (mounted) {
        setState(
          () => _messageError = 'Send not confirmed. Retry this message.',
        );
      }
    } catch (_) {
      if (mounted) setState(() => _messageError = 'Could not send. Try again.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // The keyboard and a multi-line draft can leave very little vertical space.
  Widget _status(Widget content) => Center(
    child: SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: content,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketState>();
    final thread = widget.conversation;
    final listing = market.listing(thread.listingId);
    final otherName = thread.otherName(market.user.id);
    return MarketPage(
      title: otherName,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Offstage(
            offstage: MediaQuery.viewInsetsOf(context).bottom > 0,
            child: Card(
              child: ListTile(
                title: Text(
                  listing?.title ?? thread.listingTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: listing == null
                    ? const Text('Listing unavailable')
                    : null,
                onTap: listing == null
                    ? null
                    : () => widget.onOpenListing(context, listing),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              key: ObjectKey(_messages),
              stream: _messages,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _status(
                    DataStatus(
                      message: 'Could not load messages.',
                      retry: _retry,
                    ),
                  );
                }
                final messages = snapshot.data;
                if (messages == null) {
                  return _status(const DataStatus(message: 'Loading messages'));
                }
                if (messages.isEmpty) {
                  return _status(
                    const EmptyState(
                      icon: Icons.chat_bubble_outline_rounded,
                      message: 'Start a conversation about this listing.',
                    ),
                  );
                }
                return ListView.builder(
                  reverse: true,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[messages.length - 1 - index];
                    return _MessageBubble(
                      message: message,
                      otherName: otherName,
                      fromMe: message.senderId == market.user.id,
                    );
                  },
                );
              },
            ),
          ),
          if (_sending) const LinearProgressIndicator(),
          const Divider(color: AppColors.line, height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  enabled: !_sending,
                  decoration: InputDecoration(
                    labelText: 'Message',
                    errorText: _messageError,
                    errorMaxLines: 3,
                  ),
                  minLines: 1,
                  maxLines: 3,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onChanged: (_) {
                    if (_messageError != null) {
                      setState(() => _messageError = null);
                    }
                  },
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: AppSpacing.small),
              ElevatedButton(
                onPressed: _sending ? null : _send,
                child: const Text('Send'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.otherName,
    required this.fromMe,
  });

  final ChatMessage message;
  final String otherName;
  final bool fromMe;

  @override
  Widget build(BuildContext context) {
    final sender = fromMe ? 'You' : otherName;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.medium),
      child: FractionallySizedBox(
        widthFactor: .86,
        alignment: fromMe ? Alignment.centerRight : Alignment.centerLeft,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fromMe ? AppColors.navy : AppColors.white,
            border: fromMe ? null : Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(19),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.medium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message.text,
                  style: TextStyle(
                    color: fromMe ? AppColors.white : AppColors.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.small),
                Text(
                  '$sender · ${message.time}',
                  style: AppText.note.copyWith(
                    color: fromMe ? AppColors.soft : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
