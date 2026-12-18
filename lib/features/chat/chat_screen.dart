import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/network/media_urls.dart';
import '../../models/chat_message.dart';
import '../../shared/context_l10n.dart';
import '../../shared/error_text.dart';
import '../../shared/widgets/empty_view.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import '../auth/auth_controller.dart';
import '../media/image_viewer_screen.dart';
import 'chat_controller.dart';
import 'message_bubble.dart';
import '../channels/channels_controller.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.channelName,
    required this.landscape,
  });

  final String channelName;
  final bool landscape;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _scroll = ScrollController();
  final _input = TextEditingController();
  final _focus = FocusNode();
  ChatController? _chat;
  int _seenDraftRevision = 0;
  bool _applyingDraft = false;

  @override
  void initState() {
    super.initState();
    _input.addListener(_onInput);
    _scroll.addListener(_saveOffset);
    _scroll.addListener(_reportBottom);
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreScroll());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final chat = context.read<ChatController>();
    if (!identical(_chat, chat)) {
      _chat?.removeListener(_onChat);
      _chat = chat;
      chat.addListener(_onChat);
    }
    _applyStoredDraft(chat);
  }

  @override
  void didUpdateWidget(ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.channelName != widget.channelName) {
      _applyStoredDraft(context.read<ChatController>(), force: true);
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreScroll());
    }
  }

  @override
  void dispose() {
    _saveOffset();
    _chat?.removeListener(_onChat);
    _scroll.dispose();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  String? get _username => context.read<AuthController>().session?.username;

  void _applyStoredDraft(ChatController chat, {bool force = false}) {
    final user = _username;
    if (user == null) return;
    if (!force && _input.text.isNotEmpty) return;
    final draft = chat.draftFor(user, widget.channelName);
    if (_input.text == draft) return;
    _applyingDraft = true;
    _input.value = TextEditingValue(
      text: draft,
      selection: TextSelection.collapsed(offset: draft.length),
    );
    _applyingDraft = false;
    _seenDraftRevision = chat.draftRevision;
  }

  void _onInput() {
    if (_applyingDraft) return;
    final user = _username;
    if (user == null) return;
    context.read<ChatController>().updateDraft(
      user,
      widget.channelName,
      _input.text,
    );
  }

  void _saveOffset() {
    if (!_scroll.hasClients) return;
    _chat?.saveScrollOffset(widget.channelName, _scroll.offset);
  }

  void _reportBottom() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final atBottom = position.pixels >= position.maxScrollExtent - 48;
    _chat?.setNearBottom(widget.channelName, atBottom);
  }

  void _onChat() {
    if (!mounted) return;
    final chat = context.read<ChatController>();
    final user = _username;
    if (user != null &&
        chat.draftRevision != _seenDraftRevision &&
        chat.draftRevisionChannel == widget.channelName) {
      _seenDraftRevision = chat.draftRevision;
      final draft = chat.draftFor(user, widget.channelName);
      if (_input.text != draft) {
        _applyingDraft = true;
        _input.value = TextEditingValue(
          text: draft,
          selection: TextSelection.collapsed(offset: draft.length),
        );
        _applyingDraft = false;
      }
    }
    final refreshError = chat.refreshError;
    if (refreshError != null) {
      chat.clearRefreshError();
      final l10n = context.l10n;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${errorText(l10n, refreshError)}. ${l10n.historyKept}',
          ),
        ),
      );
    }
    if (chat.takeScrollToBottom(widget.channelName)) {
      _jumpToBottom();
    }
  }

  void _restoreScroll() {
    if (!mounted || !_scroll.hasClients) return;
    final chat = context.read<ChatController>();
    if (chat.takeScrollToBottom(widget.channelName)) {
      _jumpToBottom();
      return;
    }
    final saved = chat.scrollOffsetOf(widget.channelName);
    if (saved == null) {
      _jumpToBottom();
      return;
    }
    _scroll.jumpTo(saved.clamp(0, _scroll.position.maxScrollExtent));
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _loadOlder() async {
    if (!_scroll.hasClients) return;
    final beforeMax = _scroll.position.maxScrollExtent;
    final beforeOffset = _scroll.offset;
    final added = await context.read<ChatController>().loadOlder();
    if (!added || !mounted || !_scroll.hasClients) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final delta = _scroll.position.maxScrollExtent - beforeMax;
      final target = (beforeOffset + delta).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      _scroll.jumpTo(target);
      _saveOffset();
    });
  }

  Future<bool> _confirmUncertain() async {
    final l10n = context.l10n;
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.unconfirmedDialogTitle),
        content: Text(l10n.unconfirmedDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.repeatSend),
          ),
        ],
      ),
    );
    return answer == true;
  }

  Future<void> _send() async {
    final chat = context.read<ChatController>();
    final user = _username;
    if (user == null || chat.isComposerSending) return;
    final text = _input.text;
    if (text.trim().isEmpty) return;
    final unconfirmed = chat.unconfirmedWithText(text);
    if (unconfirmed != null) {
      final confirmed = await _confirmUncertain();
      if (!confirmed || !mounted) return;
      _setInput('');
      chat.updateDraft(user, widget.channelName, '');
      chat.retry(unconfirmed.localId, confirmed: true);
      return;
    }
    final started = chat.startSend(text);
    if (!started) return;
    _setInput('');
    chat.updateDraft(user, widget.channelName, '');
  }

  Future<void> _retry(ChatMessage message) async {
    final chat = context.read<ChatController>();
    if (message.status == SendStatus.sending) return;
    if (message.status == SendStatus.unconfirmed || message.uncertain) {
      final confirmed = await _confirmUncertain();
      if (!confirmed || !mounted) return;
      chat.retry(message.localId, confirmed: true);
      return;
    }
    chat.retry(message.localId, confirmed: false);
  }

  Future<void> _edit(ChatMessage message) async {
    final l10n = context.l10n;
    final editor = TextEditingController(text: message.body.text);
    final next = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.editQueuedTitle),
        content: TextField(
          controller: editor,
          autofocus: true,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(hintText: l10n.messageHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, editor.text),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    editor.dispose();
    if (next == null || !mounted) return;
    context.read<ChatController>().editQueued(message.localId, next);
  }

  void _returnToEditor(ChatMessage message) {
    final chat = context.read<ChatController>();
    final user = _username;
    final text = chat.textForEditor(message.localId);
    if (user == null || text == null) return;
    if (_input.text.trim().isNotEmpty && _input.text != text) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.editorNotEmpty)));
      return;
    }
    _setInput(text);
    chat.updateDraft(user, widget.channelName, text);
    _focus.requestFocus();
  }

  void _setInput(String text) {
    _applyingDraft = true;
    _input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _applyingDraft = false;
  }

  void _openImage(String url) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ImageViewerScreen(imageUrl: url)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final chat = context.watch<ChatController>();
    final auth = context.watch<AuthController>();
    final config = context.watch<AppConfig>();
    final username = auth.session?.username;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: widget.landscape ? l10n.closeChat : l10n.backToChannels,
          onPressed: () => context.read<ChannelsController>().clearSelection(),
          icon: Icon(widget.landscape ? Icons.close : Icons.arrow_back),
        ),
        title: Text(widget.channelName, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: l10n.refresh,
            onPressed: chat.isRefreshing ? null : chat.refresh,
            icon: chat.isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (chat.olderError != null)
            MaterialBanner(
              content: Text(
                '${errorText(l10n, chat.olderError!)}. ${l10n.historyKept}',
              ),
              actions: [
                TextButton(onPressed: _loadOlder, child: Text(l10n.retry)),
              ],
            ),
          if (chat.viewingSaved)
            MaterialBanner(
              content: Text(l10n.cachedHistoryBanner),
              actions: [
                TextButton(onPressed: chat.refresh, child: Text(l10n.retry)),
              ],
            ),
          Expanded(
            child: Stack(
              children: [
                _history(context, chat, username, config.baseUrl),
                if (chat.pendingNew > 0)
                  Positioned(
                    right: 16,
                    bottom: 12,
                    child: FloatingActionButton.extended(
                      heroTag: 'new-messages',
                      onPressed: chat.jumpToLatest,
                      icon: const Icon(Icons.arrow_downward),
                      label: Text(l10n.newMessages),
                    ),
                  ),
              ],
            ),
          ),
          _Composer(
            controller: _input,
            focusNode: _focus,
            sending: chat.isComposerSending,
            onSend: _send,
          ),
        ],
      ),
    );
  }

  Widget _history(
    BuildContext context,
    ChatController chat,
    String? username,
    String baseUrl,
  ) {
    final l10n = context.l10n;
    if (chat.isLoading && chat.messages.isEmpty) return const LoadingView();
    if (chat.loadError != null && chat.messages.isEmpty) {
      return ErrorView(
        message: errorText(l10n, chat.loadError!),
        onRetry: () => chat.openChannel(widget.channelName),
      );
    }
    if (chat.notLoadedOffline) {
      return ErrorView(
        message: '${l10n.chatNotLoaded}. ${l10n.chatNotLoadedHint}',
        onRetry: () => chat.openChannel(widget.channelName, force: true),
      );
    }
    if (chat.messages.isEmpty) {
      return EmptyView(title: l10n.emptyChat, icon: Icons.chat_bubble_outline);
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      itemCount: chat.messages.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return _OlderButton(
            loading: chat.isLoadingOlder,
            hasMore: chat.hasMoreOlder,
            onPressed: _loadOlder,
          );
        }
        final message = chat.messages[index - 1];
        final thumb = message.body.kind == MessageKind.image
            ? MediaUrls.thumbnail(baseUrl, message.body.imageLink)
            : null;
        final original = message.body.kind == MessageKind.image
            ? MediaUrls.original(baseUrl, message.body.imageLink)
            : null;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: MessageBubble(
            message: message,
            isMine: username != null && message.from == username,
            imageUrl: thumb,
            onOpenImage: original == null ? null : () => _openImage(original),
            onRetry: () => _retry(message),
            onReturnToEditor: () => _returnToEditor(message),
            onEdit: () => _edit(message),
            onDelete: () => chat.deleteQueued(message.localId),
          ),
        );
      },
    );
  }
}

class _OlderButton extends StatelessWidget {
  const _OlderButton({
    required this.loading,
    required this.hasMore,
    required this.onPressed,
  });

  final bool loading;
  final bool hasMore;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          l10n.noOlderMessages,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Center(
        child: loading
            ? const Padding(
                padding: EdgeInsets.all(8),
                child: CircularProgressIndicator(),
              )
            : TextButton(onPressed: onPressed, child: Text(l10n.loadOlder)),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: l10n.messageHint,
                  filled: true,
                  fillColor: scheme.surfaceContainerHigh,
                ),
                onSubmitted: (_) => onSend(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: l10n.send,
              onPressed: sending ? null : onSend,
              icon: sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}
