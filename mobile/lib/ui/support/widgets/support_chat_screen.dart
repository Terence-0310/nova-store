import 'package:material_ui/material_ui.dart';

import '../../../domain/models/chat_message.dart';
import '../../core/themes/nova_theme.dart';
import '../../core/ui/nova_widgets.dart';
import '../view_models/support_chat_view_model.dart';

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key, required this.viewModel});

  final SupportChatViewModel viewModel;

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty || widget.viewModel.send.running) return;
    _input.clear();
    final sent = await runWithFeedback(context, widget.viewModel.send, () => widget.viewModel.send.execute(text));
    if (!sent && mounted && _input.text.isEmpty) _input.text = text; // do not lose what was typed
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nova Care')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _content()),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('support.input'),
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: SupportChatViewModel.maxLength,
                      decoration: const InputDecoration(hintText: 'Nhập tin nhắn', counterText: ''),
                    ),
                  ),
                  IconButton(
                    key: const Key('support.send'),
                    tooltip: 'Gửi',
                    icon: const Icon(Icons.send),
                    onPressed: _send,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content() {
    final viewModel = widget.viewModel;
    if (viewModel.error != null) {
      return EmptyState(
          icon: Icons.cloud_off_outlined, message: errorMessage(viewModel.error), onRetry: viewModel.connect);
    }
    final messages = viewModel.messages;
    if (messages == null) return const Center(child: CircularProgressIndicator());
    if (messages.isEmpty) {
      return const EmptyState(
          icon: Icons.support_agent, message: 'Bạn cần hỗ trợ gì? Hãy để lại tin nhắn cho Nova Care.');
    }
    return ListView.builder(
      reverse: true, // newest first in the list = at the bottom of the screen
      padding: const EdgeInsets.all(16),
      itemCount: messages.length,
      itemBuilder: (context, index) => _MessageBubble(message: messages[index]),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final mine = message.fromCustomer;
    final foreground = mine ? colors.onPrimary : colors.onSurface;
    final time = TimeOfDay.fromDateTime(message.sentAt).format(context);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? colors.primary : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(NovaTheme.radius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(message.text, style: TextStyle(color: foreground)),
            const SizedBox(height: 2),
            Text(message.pending ? 'Đang gửi…' : time,
                style: TextStyle(color: foreground.withValues(alpha: 0.75), fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
