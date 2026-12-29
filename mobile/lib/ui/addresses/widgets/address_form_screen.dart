import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/address.dart';
import '../../../routing/routes.dart';
import '../../core/ui/nova_widgets.dart';
import '../../core/validators.dart';
import '../view_models/address_form_view_model.dart';

class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({super.key, required this.viewModel});

  final AddressFormViewModel viewModel;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final AddressDraft? _initial = widget.viewModel.original?.details;
  late final _name = TextEditingController(text: _initial?.recipientName);
  late final _phone = TextEditingController(text: _initial?.recipientPhone);
  late final _province = TextEditingController(text: _initial?.province);
  late final _ward = TextEditingController(text: _initial?.ward);
  late final _line = TextEditingController(text: _initial?.addressLine);
  late final _label = TextEditingController(text: _initial?.label);
  late bool _makeDefault = widget.viewModel.original?.isDefault ?? false;

  @override
  void dispose() {
    for (final controller in [_name, _phone, _province, _ward, _line, _label]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final label = _label.text.trim();
    await widget.viewModel.save.execute((
      draft: AddressDraft(
        label: label.isEmpty ? null : label,
        recipientName: _name.text.trim(),
        recipientPhone: _phone.text.trim(),
        province: _province.text.trim(),
        ward: _ward.text.trim(),
        addressLine: _line.text.trim(),
      ),
      makeDefault: _makeDefault,
    ));
    if (mounted && widget.viewModel.save.completed) context.go(Routes.addresses);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final alreadyDefault = viewModel.original?.isDefault ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(viewModel.isNew ? 'Thêm địa chỉ' : 'Sửa địa chỉ')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (viewModel.save.error) ...[
                  ErrorBanner(errorMessage(viewModel.save.exception)),
                  const SizedBox(height: 16),
                ],
                _field(_name, 'recipientName', 'Người nhận', Validators.requiredText('tên người nhận', 120)),
                _field(_phone, 'recipientPhone', 'Số điện thoại', Validators.requiredPhone,
                    keyboard: TextInputType.phone),
                _field(_province, 'province', 'Tỉnh/thành phố', Validators.requiredText('tỉnh/thành phố', 80)),
                _field(_ward, 'ward', 'Phường/xã', Validators.requiredText('phường/xã', 80)),
                _field(_line, 'addressLine', 'Số nhà, tên đường', Validators.requiredText('địa chỉ chi tiết', 255)),
                _field(_label, 'label', 'Nhãn (không bắt buộc)',
                    (value) => (value?.trim().length ?? 0) > 40 ? 'Tối đa 40 ký tự' : null),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Đặt làm địa chỉ mặc định'),
                  // The default moves by choosing another address, it cannot just be switched off.
                  subtitle: alreadyDefault ? const Text('Đang là địa chỉ mặc định') : null,
                  value: _makeDefault,
                  onChanged: alreadyDefault ? null : (value) => setState(() => _makeDefault = value),
                ),
                const SizedBox(height: 16),
                CommandButton(
                    key: const Key('address.save'), command: viewModel.save, label: 'Lưu địa chỉ', onPressed: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String field, String label, FormFieldValidator<String> validator,
          {TextInputType? keyboard}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          key: Key('address.$field'),
          controller: controller,
          keyboardType: keyboard,
          textInputAction: TextInputAction.next,
          validator: validator,
          decoration: InputDecoration(labelText: label, errorText: widget.viewModel.fieldError(field)),
        ),
      );
}
