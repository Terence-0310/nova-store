# Nova Mobile — Flutter (Phase 03)

App khách hàng của Nova, viết bằng **Flutter** (3.50+, Dart 3.14+), chạy trên **Android và iOS** (kiểm thử thêm
trên web). Kiến trúc theo **hướng dẫn chính thức của Flutter** (MVVM, repository, `provider`, `go_router`).
Lý thuyết và lý do của từng lựa chọn: [docs/03.1-ly-thuyet-va-kien-truc.md](docs/03.1-ly-thuyet-va-kien-truc.md).

| Bước | Phạm vi | Trạng thái |
|---|---|---|
| **03.1** | Khung app, theme Nova, mạng (Dio + JWT + refresh xoay vòng), lưu token an toàn; đăng ký, đăng nhập, xác thực email OTP, hồ sơ, đăng xuất | Xong |
| **03.2** | Thanh điều hướng dưới, chế độ tối (Shared Preferences), sổ địa chỉ (REST + SQLite), danh sách cần mua (Realtime Database), chat Nova Care (Auth ẩn danh + Firestore) | Xong: 70 test, 23 kiểm tra security rules, E2E trên emulator. Xem [docs/03.2-luu-tru-va-firebase.md](docs/03.2-luu-tru-va-firebase.md) |

## 1. Chạy

Cần: Flutter 3.50+, backend đang chạy (xem `../backend/README.md`), Mailpit nếu muốn nhận mã OTP
(`docker compose --profile mail up -d mailpit`, hộp thư http://localhost:8026).

```powershell
cd mobile
flutter pub get
flutter run -d chrome                                   # web: backend http://localhost:8080
flutter run -d emulator-5554                            # Android emulator: backend http://10.0.2.2:8080
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080   # điện thoại thật cùng mạng LAN
```

**Firebase:** app dùng dự án thật `nova-store-hutech`, cần Internet cho tab Cần mua và Hỗ trợ. Muốn dùng emulator trên máy:
chạy `.\scripts\start-firebase.ps1` ở cửa sổ riêng rồi thêm `--dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2`
(web: `localhost`) vào `flutter run`.

**Windows + đường dẫn có dấu:** Gradle wrapper không chạy được từ thư mục có ký tự tiếng Việt
("Thiết bị di động"). Build Android từ một ổ ảo: `subst N: "<đường dẫn tới thư mục Nova>"` rồi `cd N:\mobile`
(gỡ bằng `subst N: /d`). `scripts/test-mobile.ps1` tự làm việc này.
Bản **release** cần thư mục `Keys/` nằm ngoài `Nova/`, nên ánh xạ thư mục cha: `subst N: "<thư mục chứa Nova và Keys>"` rồi `cd N:\Nova\mobile`.

**Build APK release.** Bản release ký bằng khóa riêng khai báo trong `android/key.properties` (git-ignored, **không bao giờ
commit**). Thiếu file này (CI, máy khác) thì bản release tự ký bằng khóa debug để vẫn build được.

```properties
# android/key.properties — đường dẫn storeFile tính từ android/app/
storePassword=<mật khẩu>
keyPassword=<mật khẩu>
keyAlias=nova
storeFile=../../../../Keys/nova-release.jks
```

Sao lưu keystore và mật khẩu cẩn thận: mất khóa thì không phát hành bản cập nhật đè lên app đã cài được nữa.
Mạng (`android/app/src/*/res/xml/network_security_config.xml`): bản release chỉ cho HTTP tới `10.0.2.2`, `localhost`,
`127.0.0.1` (backend trên máy dev khi chạy emulator), mọi địa chỉ khác bắt buộc HTTPS; bản debug cho HTTP tới mọi địa chỉ.

**iOS** cần macOS + Xcode (`flutter run -d ios`). Phần cấu hình iOS đã có sẵn (tên app, App Transport Security
cho mạng cục bộ khi dev).

Tài khoản demo (mật khẩu `NovaDemo@2026`): `an.nguyen@example.com` (đã xác thực), `new.user@example.com`
(chưa xác thực), `locked.user@example.com` (bị khóa).

## 2. Kiểm thử

```powershell
.\scripts\test-mobile.ps1                          # flutter analyze + 70 unit/widget test (không cần thiết bị)
.\scripts\test-mobile.ps1 -Device emulator-5554    # + test E2E trên emulator với backend thật và Mailpit
```

Chế độ có thiết bị: seed lại `nova_api_test` (không đụng `nova_dev`), chạy backend ở cổng 18080, test đăng ký →
đọc mã OTP thật từ Mailpit → xác thực → đăng xuất → đăng nhập lại → sai mật khẩu.

| File test | Nội dung |
|---|---|
| `test/utils/command_test.dart` (3) | Command: running/completed/error, chặn bấm hai lần |
| `test/data/token_store_test.dart` (3) | lưu phiên và hồ sơ, app bị tắt giữa lúc lưu, hồ sơ hỏng |
| `test/data/api_client_test.dart` (10) | lỗi `problem+json` → `ApiException`, mất mạng, payload hỏng, gắn token, **401 → refresh một lần → gửi lại**, **3 request 401 cùng lúc → đúng 1 lần refresh**, refresh bị từ chối → hết phiên, refresh lỗi mạng → giữ phiên |
| `test/data/auth_repository_remote_test.dart` (17) | khôi phục phiên (không token / hợp lệ / hết hạn / bị thu hồi / mất mạng / nâng cấp từ 1.1.0), đăng nhập, đăng ký, đăng xuất (kể cả mất mạng), xác thực email, mốc gửi mã, hết phiên từ interceptor |
| `test/ui/validators_and_routing_test.dart` (8) | luật form giống backend, bảng `redirect` theo trạng thái đăng nhập |
| `test/ui/view_models_test.dart` (13) | ViewModel với repository giả: khóa tạm, lỗi theo ô nhập, đếm ngược gửi lại, số lần thử, 429 |
| `test/ui/screens_test.dart` (8) | widget test toàn app (router + màn hình thật): validate, nút khóa khi đang gửi, lỗi server, đăng ký → xác thực → trang chủ, đăng xuất |
| `test/data/address_repository_test.dart` (10) | REST + SQLite thật (FFI): thứ tự, mất mạng, tách tài khoản, đăng xuất xóa dữ liệu |
| `test/ui/app_tabs_test.dart` (7) | chế độ tối, form địa chỉ, danh sách cần mua, chat |
| `firebase/test_rules.py` (23) | security rules trên emulator: `.\scripts\start-firebase.ps1 -TestRules` |
| `integration_test/auth_flow_test.dart` (1) | E2E trên thiết bị với backend, Mailpit và Firebase emulator |

## 3. Cấu trúc

```
lib/
  main.dart                    MultiProvider (DI) + MaterialApp.router
  config/                      AppConfig (--dart-define), danh sách provider
  routing/                     go_router + authRedirect (hàm thuần, có test)
  utils/                       Result<T> (sealed), Command0/Command1
  domain/models/               User (bất biến)
  data/services/api/           ApiClient (Dio), AuthInterceptor (QueuedInterceptor), AuthApiService, ApiException
  data/services/storage/       TokenStore → flutter_secure_storage (Keystore / Keychain)
  data/repositories/auth/      AuthRepository (trừu tượng, ChangeNotifier) ← AuthRepositoryRemote
  ui/core/                     theme Nova, validators, widget dùng chung
  ui/auth/{login,register,verify_email}/   view_models/ + widgets/
  data/services/local/         AddressCache → SQLite (sqflite)
  data/services/firebase/      khởi động Firebase, đăng nhập ẩn danh
  data/repositories/{address,settings,shopping,support}/
  ui/{shell,home,addresses,shopping,support,splash}/
test/                          mirror lib/ + testing/fakes.dart (HTTP giả, token store, repository giả)
integration_test/              E2E trên thiết bị
```

Thư viện chính: `provider`, `go_router`, `dio`, `flutter_secure_storage`, `shared_preferences`, `sqflite`, Firebase, `material_ui` (Material tách thành package
từ Flutter 3.50). Phiên bản khai báo trong `pubspec.yaml`; Dependabot chỉ nâng lên bản đã phát hành ít nhất 14 ngày.
