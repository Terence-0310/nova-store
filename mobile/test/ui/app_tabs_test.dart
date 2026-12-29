import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_mobile/data/repositories/address/address_repository.dart';
import 'package:nova_mobile/data/repositories/auth/auth_repository.dart';
import 'package:nova_mobile/data/repositories/settings/settings_repository.dart';
import 'package:nova_mobile/data/repositories/shopping/shopping_list_repository.dart';
import 'package:nova_mobile/data/repositories/support/support_chat_repository.dart';
import 'package:nova_mobile/main.dart';
import 'package:nova_mobile/utils/cloud_exception.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../testing/fakes.dart';

/// The signed-in app (real NovaApp, router, screens and view models) on fake repositories.
void main() {
  late FakeAddressRepository addresses;
  late FakeShoppingListRepository shopping;
  late FakeSupportChatRepository chat;
  late SharedPreferences preferences;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    addresses = FakeAddressRepository();
    shopping = FakeShoppingListRepository();
    chat = FakeSupportChatRepository();
  });

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthRepository>(
          create: (_) => FakeAuthRepository(status: AuthStatus.authenticated, user: sampleUser(verified: true)),
        ),
        ChangeNotifierProvider(create: (_) => SettingsRepository(preferences)),
        ChangeNotifierProvider<AddressRepository>.value(value: addresses),
        Provider<ShoppingListRepository>.value(value: shopping),
        Provider<SupportChatRepository>.value(value: chat),
      ],
      child: const NovaApp(),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('theme: choosing dark changes the app and is remembered', (tester) async {
    await pumpHome(tester);

    await open(tester, find.text('Tối'));

    expect(Theme.of(tester.element(find.text('Giao diện'))).brightness, Brightness.dark);
    expect(SettingsRepository(preferences).themeMode, ThemeMode.dark);
  });

  testWidgets('addresses: the form validates, then the new address appears in the list', (tester) async {
    await pumpHome(tester);
    await open(tester, find.byKey(const Key('home.addresses')));
    expect(find.text('Bạn chưa lưu địa chỉ nào.'), findsOneWidget);
    await open(tester, find.byKey(const Key('addresses.add')));

    await tester.ensureVisible(find.byKey(const Key('address.save')));
    await open(tester, find.byKey(const Key('address.save')));
    expect(find.text('Vui lòng nhập số điện thoại'), findsOneWidget);
    expect(addresses.addresses, isEmpty);

    for (final (field, value) in [
      ('recipientName', 'Trần Mai'),
      ('recipientPhone', '0901234567'),
      ('province', 'TP. Hồ Chí Minh'),
      ('ward', 'Phường Sài Gòn'),
      ('addressLine', '1 Lê Lợi'),
    ]) {
      await tester.enterText(find.byKey(Key('address.$field')), value);
    }
    await tester.ensureVisible(find.byKey(const Key('address.save')));
    await open(tester, find.byKey(const Key('address.save')));

    expect(find.text('Trần Mai'), findsOneWidget);
    expect(find.textContaining('1 Lê Lợi, Phường Sài Gòn, TP. Hồ Chí Minh'), findsOneWidget);
  });

  testWidgets('addresses: deleting asks first; offline data is announced', (tester) async {
    addresses = FakeAddressRepository([sampleAddress(1)])..offline = true;
    await pumpHome(tester);
    await open(tester, find.byKey(const Key('home.addresses')));
    expect(find.textContaining('Đang mất kết nối'), findsOneWidget);

    await open(tester, find.byTooltip('Tùy chọn'));
    await open(tester, find.text('Xóa'));
    await open(tester, find.text('Hủy'));
    expect(addresses.addresses, hasLength(1));

    await open(tester, find.byTooltip('Tùy chọn'));
    await open(tester, find.text('Xóa'));
    await open(tester, find.widgetWithText(TextButton, 'Xóa'));
    expect(addresses.addresses, isEmpty);
  });

  testWidgets('shopping list: add, tick, swipe to delete', (tester) async {
    await pumpHome(tester);
    await open(tester, find.text('Cần mua'));

    await tester.enterText(find.byKey(const Key('shopping.input')), '  Đèn bàn ');
    await open(tester, find.byKey(const Key('shopping.add')));
    expect(find.text('Cần mua (1)'), findsOneWidget);
    expect(shopping.items.single.name, 'Đèn bàn');

    await open(tester, find.byType(Checkbox));
    expect(shopping.items.single.done, isTrue);

    await tester.drag(find.text('Đèn bàn'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(shopping.items, isEmpty);
    expect(find.text('Danh sách trống. Thêm món đầu tiên nhé!'), findsOneWidget);
  });

  testWidgets('shopping list: an item that could not be deleted stays', (tester) async {
    await pumpHome(tester);
    await open(tester, find.text('Cần mua'));
    await tester.enterText(find.byKey(const Key('shopping.input')), 'Đèn bàn');
    await open(tester, find.byKey(const Key('shopping.add')));

    shopping.failure = const CloudException('Không xóa được');
    await tester.drag(find.text('Đèn bàn'), const Offset(-600, 0));
    await tester.pumpAndSettle();

    expect(find.text('Đèn bàn'), findsOneWidget);
    expect(find.text('Không xóa được'), findsOneWidget);
  });

  testWidgets('support chat: sends, and shows an answer as soon as it arrives', (tester) async {
    await pumpHome(tester);
    await open(tester, find.text('Hỗ trợ'));

    await tester.enterText(find.byKey(const Key('support.input')), 'Còn hàng không?');
    await open(tester, find.byKey(const Key('support.send')));
    chat.receive('Dạ còn ạ!');
    await tester.pumpAndSettle();

    expect(chat.messages.map((m) => m.text), ['Dạ còn ạ!', 'Còn hàng không?']);
    // The answer is newer, so it is below the question.
    expect(tester.getTopLeft(find.text('Dạ còn ạ!')).dy,
        greaterThan(tester.getTopLeft(find.text('Còn hàng không?')).dy));
  });

  testWidgets('support chat: a failed send keeps the text; a failed connection can be retried', (tester) async {
    chat.watchFailure = const CloudException('Không kết nối được Firebase');
    await pumpHome(tester);
    await open(tester, find.text('Hỗ trợ'));
    expect(find.text('Không kết nối được Firebase'), findsOneWidget);

    chat.watchFailure = null;
    await open(tester, find.text('Thử lại'));
    chat.failure = const CloudException('Chưa gửi được');
    await tester.enterText(find.byKey(const Key('support.input')), 'Alo');
    await open(tester, find.byKey(const Key('support.send')));

    expect(find.text('Chưa gửi được'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('support.input'))).controller!.text, 'Alo');
  });
}
