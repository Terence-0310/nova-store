import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/address.dart';
import '../../../routing/routes.dart';
import '../../core/ui/nova_widgets.dart';
import '../view_models/addresses_view_model.dart';

class AddressesScreen extends StatelessWidget {
  const AddressesScreen({super.key, required this.viewModel});

  final AddressesViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sổ địa chỉ')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('addresses.add'),
        onPressed: () => context.go(Routes.addressForm),
        icon: const Icon(Icons.add),
        label: const Text('Thêm địa chỉ'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (viewModel.offline)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: InfoBanner('Đang mất kết nối. Đây là dữ liệu đã lưu trên máy.', icon: Icons.cloud_off_outlined),
              ),
            Expanded(child: _content(context)),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final addresses = viewModel.addresses;
    if (addresses.isEmpty) {
      if (viewModel.load.running) return const Center(child: CircularProgressIndicator());
      if (viewModel.load.error) {
        return EmptyState(
          icon: Icons.cloud_off_outlined,
          message: errorMessage(viewModel.load.exception),
          onRetry: viewModel.load.execute,
        );
      }
      return const EmptyState(icon: Icons.location_off_outlined, message: 'Bạn chưa lưu địa chỉ nào.');
    }
    return RefreshIndicator(
      onRefresh: viewModel.load.execute,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), // room for the floating button
        itemCount: addresses.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _AddressCard(address: addresses[index], viewModel: viewModel),
      ),
    );
  }
}

enum _Action { edit, makeDefault, delete }

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.address, required this.viewModel});

  final Address address;
  final AddressesViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final details = address.details;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: ValueKey(address.id),
        isThreeLine: true,
        leading: Icon(address.isDefault ? Icons.home : Icons.location_on_outlined),
        title: Text(details.label == null ? details.recipientName : '${details.recipientName} · ${details.label}'),
        subtitle: Text([
          details.recipientPhone,
          address.fullAddress,
          if (address.isDefault) 'Mặc định',
        ].join('\n')),
        onTap: () => _run(context, _Action.edit),
        trailing: PopupMenuButton<_Action>(
          tooltip: 'Tùy chọn',
          onSelected: (action) => _run(context, action),
          itemBuilder: (context) => [
            const PopupMenuItem(value: _Action.edit, child: Text('Sửa')),
            if (!address.isDefault) const PopupMenuItem(value: _Action.makeDefault, child: Text('Đặt làm mặc định')),
            const PopupMenuItem(value: _Action.delete, child: Text('Xóa')),
          ],
        ),
      ),
    );
  }

  Future<void> _run(BuildContext context, _Action action) async {
    switch (action) {
      case _Action.edit:
        context.go(Routes.addressForm, extra: address);
      case _Action.makeDefault:
        await runWithFeedback(context, viewModel.makeDefault, () => viewModel.makeDefault.execute(address.id));
      case _Action.delete:
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Xóa địa chỉ?'),
            content: Text(address.fullAddress),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) return;
        await runWithFeedback(context, viewModel.delete, () => viewModel.delete.execute(address.id));
    }
  }
}
