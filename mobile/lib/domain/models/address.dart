import 'package:flutter/foundation.dart';

/// Editable content of an address (request body of POST/PUT /users/me/addresses).
@immutable
class AddressDraft {
  const AddressDraft({
    required this.recipientName,
    required this.recipientPhone,
    required this.province,
    required this.ward,
    required this.addressLine,
    this.label,
  });

  final String? label;
  final String recipientName;
  final String recipientPhone;
  final String province;
  final String ward;
  final String addressLine;

  /// Serialize: Dart object → JSON map.
  Map<String, dynamic> toJson() => {
        'label': label,
        'recipientName': recipientName,
        'recipientPhone': recipientPhone,
        'province': province,
        'ward': ward,
        'addressLine': addressLine,
      };
}

/// A saved delivery address of the signed-in customer.
@immutable
class Address {
  const Address({required this.id, required this.details, required this.isDefault});

  final int id;
  final AddressDraft details;
  final bool isDefault;

  String get fullAddress => '${details.addressLine}, ${details.ward}, ${details.province}';

  /// Deserialize the backend's AddressView. Throws [FormatException] on a malformed payload.
  factory Address.fromJson(Map<String, dynamic> json) {
    try {
      return Address(
        id: json['id'] as int,
        isDefault: json['isDefault'] as bool,
        details: AddressDraft(
          label: json['label'] as String?,
          recipientName: json['recipientName'] as String,
          recipientPhone: json['recipientPhone'] as String,
          province: json['province'] as String,
          ward: json['ward'] as String,
          addressLine: json['addressLine'] as String,
        ),
      );
    } on TypeError catch (e) {
      throw FormatException('Invalid address payload: $e');
    }
  }
}
