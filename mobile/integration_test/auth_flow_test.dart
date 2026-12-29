// End-to-end test on a real device/emulator against the real backend and Mailpit.
//
//   scripts/test-mobile.ps1  (starts everything), or manually:
//   flutter test integration_test -d emulator-5554
//
// Needs: backend on the host port 8080 (seeded database, NOT nova_dev), Mailpit on 8026 and the
// Firebase emulators (firebase emulators:start --project demo-nova, in mobile/).
// From the Android emulator the host is 10.0.2.2.
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_mobile/config/app_config.dart';
import 'package:nova_mobile/data/services/storage/token_store.dart';
import 'package:nova_mobile/main.dart';
import 'package:sqflite/sqflite.dart';

const _mailpitUrl = String.fromEnvironment('MAILPIT_URL', defaultValue: 'http://10.0.2.2:8026');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('register → verify → addresses → Firebase tabs → logout → login', (tester) async {
    await SecureTokenStore().clear(); // start signed out, whatever the previous run left
    final email = 'mobile.${DateTime.now().millisecondsSinceEpoch}@example.com';

    await tester.pumpWidget(await buildApp(AppConfig.fromEnvironment()));
    await pumpUntilFound(tester, find.text('Chào mừng trở lại'));

    // ---- register
    await tester.tap(find.text('Chưa có tài khoản? Đăng ký'));
    await pumpUntilFound(tester, find.text('Tạo tài khoản'));
    await tester.enterText(find.byKey(const Key('register.fullName')), 'Thiết Bị Di Động');
    await tester.enterText(find.byKey(const Key('register.email')), email);
    await tester.enterText(find.byKey(const Key('register.password')), 'Secret123');
    await tester.enterText(find.byKey(const Key('register.confirm')), 'Secret123');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
    await pumpUntilFound(tester, find.text('Xác thực email'));

    // ---- the code really travelled through SMTP to the inbox
    final code = await readCodeFromMailpit(email);
    expect(code, matches(RegExp(r'^[0-9]{6}$')));

    await tester.enterText(find.byKey(const Key('verify.code')), code);
    await tester.tap(find.widgetWithText(FilledButton, 'Xác thực'));
    await pumpUntilFound(tester, find.text('Đã xác thực'));
    expect(find.text('Thiết Bị Di Động'), findsOneWidget);

    // ---- address book: REST API + SQLite
    await tester.tap(find.byKey(const Key('home.addresses')));
    await pumpUntilFound(tester, find.text('Bạn chưa lưu địa chỉ nào.'));
    await tester.tap(find.byKey(const Key('addresses.add')));
    await pumpUntilFound(tester, find.byKey(const Key('address.recipientName')));
    const address = {
      'recipientName': 'Hoài An',
      'recipientPhone': '0901234567',
      'province': 'TP. Hồ Chí Minh',
      'ward': 'Phường Thạnh Mỹ Tây',
      'addressLine': '475A Điện Biên Phủ',
    };
    for (final MapEntry(:key, :value) in address.entries) {
      await tester.ensureVisible(find.byKey(Key('address.$key')));
      await tester.enterText(find.byKey(Key('address.$key')), value);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(seconds: 1)); // keyboard closing
    await tester.ensureVisible(find.byKey(const Key('address.save')));
    await tester.tap(find.byKey(const Key('address.save')));
    // The first address becomes the default: decided by the server.
    await pumpUntilFound(tester, find.textContaining('Mặc định'));
    final db = await openDatabase('nova.db');
    await pumpUntil(tester, () async => (await db.query('addresses')).length == 1);

    // ---- shopping list: Realtime Database
    await tester.tap(find.text('Cần mua'));
    await pumpUntilFound(tester, find.text('Danh sách trống. Thêm món đầu tiên nhé!'));
    await tester.enterText(find.byKey(const Key('shopping.input')), 'Bàn phím cơ');
    await tester.tap(find.byKey(const Key('shopping.add')));
    await pumpUntilFound(tester, find.widgetWithText(CheckboxListTile, 'Bàn phím cơ'));
    await tester.tap(find.byType(Checkbox));
    await pumpUntil(tester, () async => tester.widget<Checkbox>(find.byType(Checkbox)).value == true);

    // ---- support chat: Firestore. "09:41" instead of "Đang gửi…" = accepted by the security rules.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Hỗ trợ'));
    await pumpUntilFound(tester, find.textContaining('Bạn cần hỗ trợ gì?'));
    await tester.enterText(find.byKey(const Key('support.input')), 'Shop ơi, còn hàng không?');
    await tester.tap(find.byKey(const Key('support.send')));
    await pumpUntilFound(tester, find.text('Shop ơi, còn hàng không?'));
    await pumpUntil(tester, () async => find.text('Đang gửi…').evaluate().isEmpty);
    expect(find.text('Shop ơi, còn hàng không?'), findsOneWidget);

    // ---- logout erases the addresses stored on the device; then sign in again
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Trang chủ'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Trang chủ')); // second tap: back to the first screen of the tab
    await pumpUntilFound(tester, find.byKey(const Key('home.logout')));
    await tester.tap(find.byKey(const Key('home.logout')));
    await pumpUntilFound(tester, find.text('Chào mừng trở lại'));
    await pumpUntil(tester, () async => (await db.query('addresses')).isEmpty);
    await tester.enterText(find.byKey(const Key('login.email')), email);
    await tester.enterText(find.byKey(const Key('login.password')), 'Secret123');
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await pumpUntilFound(tester, find.text('Đã xác thực'));

    // ---- wrong password is reported by the server
    await tester.tap(find.byKey(const Key('home.logout')));
    await pumpUntilFound(tester, find.text('Chào mừng trở lại'));
    await tester.enterText(find.byKey(const Key('login.email')), email);
    await tester.enterText(find.byKey(const Key('login.password')), 'Wrong12345');
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await pumpUntilFound(tester, find.text('Email hoặc mật khẩu không đúng'));
  });
}

/// Pumps frames until the asynchronous [condition] holds.
Future<void> pumpUntil(WidgetTester tester, Future<bool> Function() condition) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    if (await condition()) return;
  }
  throw TestFailure('Condition not reached');
}

/// Pumps frames (real time on a device) until [finder] matches, or fails after [timeout].
Future<void> pumpUntilFound(WidgetTester tester, Finder finder,
    {Duration timeout = const Duration(seconds: 30)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out after $timeout waiting for $finder');
}

/// Polls Mailpit's API for the verification email and extracts the 6-digit code.
Future<String> readCodeFromMailpit(String email) async {
  final mailpit = Dio(BaseOptions(baseUrl: _mailpitUrl));
  for (var attempt = 0; attempt < 30; attempt++) {
    final search = await mailpit.get<Map<String, dynamic>>('/api/v1/search', queryParameters: {'query': 'to:$email'});
    final messages = (search.data?['messages'] as List<dynamic>?) ?? const [];
    if (messages.isNotEmpty) {
      final id = (messages.first as Map<String, dynamic>)['ID'] as String;
      final message = await mailpit.get<Map<String, dynamic>>('/api/v1/message/$id');
      final match = RegExp(r'[0-9]{6}').firstMatch(message.data!['Text'] as String);
      if (match != null) return match.group(0)!;
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  throw TestFailure('No verification email for $email in Mailpit');
}
