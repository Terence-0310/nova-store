import 'package:material_ui/material_ui.dart';

import '../../../domain/models/shopping_item.dart';
import '../../core/ui/nova_widgets.dart';
import '../view_models/shopping_list_view_model.dart';

class ShoppingListScreen extends StatefulWidget {
  const ShoppingListScreen({super.key, required this.viewModel});

  final ShoppingListViewModel viewModel;

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final name = _input.text;
    if (name.trim().isEmpty || widget.viewModel.add.running) return;
    _input.clear();
    final saved = await runWithFeedback(context, widget.viewModel.add, () => widget.viewModel.add.execute(name));
    if (!saved && mounted && _input.text.isEmpty) _input.text = name; // do not lose what was typed
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return Scaffold(
      appBar: AppBar(title: Text(viewModel.remaining == 0 ? 'Cần mua' : 'Cần mua (${viewModel.remaining})')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                key: const Key('shopping.input'),
                controller: _input,
                maxLength: ShoppingListViewModel.maxLength,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _add(),
                decoration: InputDecoration(
                  labelText: 'Thêm món cần mua',
                  counterText: '',
                  suffixIcon: IconButton(
                      key: const Key('shopping.add'), tooltip: 'Thêm', icon: const Icon(Icons.add), onPressed: _add),
                ),
              ),
            ),
            Expanded(child: _content(context)),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final viewModel = widget.viewModel;
    if (viewModel.error != null) {
      return EmptyState(
          icon: Icons.cloud_off_outlined, message: errorMessage(viewModel.error), onRetry: viewModel.connect);
    }
    final items = viewModel.items;
    if (items == null) return const Center(child: CircularProgressIndicator());
    if (items.isEmpty) {
      return const EmptyState(icon: Icons.checklist, message: 'Danh sách trống. Thêm món đầu tiên nhé!');
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) => _tile(context, items[index]),
    );
  }

  Widget _tile(BuildContext context, ShoppingItem item) {
    final colors = Theme.of(context).colorScheme;
    final viewModel = widget.viewModel;
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: colors.errorContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Icon(Icons.delete_outline, color: colors.onErrorContainer),
      ),
      // Delete first: if that fails the item slides back instead of disappearing.
      confirmDismiss: (_) => runWithFeedback(context, viewModel.remove, () => viewModel.remove.execute(item)),
      onDismissed: (_) => viewModel.hide(item),
      child: CheckboxListTile(
        value: item.done,
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: (_) => runWithFeedback(context, viewModel.toggle, () => viewModel.toggle.execute(item)),
        title: Text(
          item.name,
          style: item.done
              ? TextStyle(decoration: TextDecoration.lineThrough, color: colors.onSurfaceVariant)
              : null,
        ),
      ),
    );
  }
}
