<div align="center">

# Nova

**Mua đúng món. Sống đúng gu.**

Sàn thương mại điện tử đa nhà bán có tuyển chọn (*Curated Multi-Vendor Marketplace*)
cho phụ kiện công nghệ và góc học tập/làm việc.

[![CI](https://github.com/Terence-0310/nova-store/actions/workflows/ci.yml/badge.svg)](https://github.com/Terence-0310/nova-store/actions/workflows/ci.yml)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-18-4169E1?logo=postgresql&logoColor=white)
![Flyway](https://img.shields.io/badge/Flyway-13-CC0200?logo=flyway&logoColor=white)
![Spring Boot](https://img.shields.io/badge/Spring_Boot-4-6DB33F?logo=springboot&logoColor=white)
![Java](https://img.shields.io/badge/Java-21-ED8B00?logo=openjdk&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-3-02569B?logo=flutter&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)
[![CodeQL](https://github.com/Terence-0310/nova-store/actions/workflows/codeql.yml/badge.svg)](https://github.com/Terence-0310/nova-store/actions/workflows/codeql.yml)
[![Coverage backend](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/Terence-0310/nova-store/badges/coverage-backend.json)](https://github.com/Terence-0310/nova-store/actions/workflows/ci.yml)
[![Coverage mobile](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/Terence-0310/nova-store/badges/coverage-mobile.json)](https://github.com/Terence-0310/nova-store/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

</div>

---

## Mục lục

- [Giới thiệu](#giới-thiệu)
- [Tính năng](#tính-năng)
- [Kiến trúc](#kiến-trúc)
- [Công nghệ](#công-nghệ)
- [Cấu trúc thư mục](#cấu-trúc-thư-mục)
- [Bắt đầu nhanh](#bắt-đầu-nhanh)
- [Cấu hình](#cấu-hình)
- [Kiểm thử](#kiểm-thử)
- [Lệnh thường dùng](#lệnh-thường-dùng)
- [Dữ liệu demo](#dữ-liệu-demo)
- [Tài liệu](#tài-liệu)
- [Lộ trình](#lộ-trình)
- [Phân công nhóm](#phân-công-nhóm)
- [Bảo mật](#bảo-mật)
- [Quy ước đóng góp](#quy-ước-đóng-góp)
- [Giấy phép](#giấy-phép)

## Giới thiệu

Trên Nova, nhiều nhà bán đã được duyệt cùng bán trên **một catalog chuẩn**. Nova kiểm duyệt listing,
thu hộ tiền hàng, tính hoa hồng, đối soát và chi trả cho nhà bán (chi trả hiện là mô phỏng).

Ba điểm khác biệt của sản phẩm:

| Tính năng | Mô tả |
|---|---|
| **Nova Fit** | Kiểm tra tương thích giữa phụ kiện và thiết bị, mỗi kết luận đều có nguồn |
| **Nova Picks** | Combo sản phẩm được tuyển chọn theo nhu cầu sử dụng |
| **Nova Care** | Hậu mãi (đổi trả, bảo hành, ticket) theo từng shop |

Repository là một **monorepo** gồm ba phần, phát triển theo từng phase:

| Phase | Thành phần | Trạng thái |
|---|---|---|
| 01 | **Database** — PostgreSQL 18, Flyway V001–V033, dữ liệu demo, kiểm thử pgTAP, tài liệu thiết kế | Hoàn thành (v3.0) |
| 02 | **Backend** — Spring Boot REST API | 02.1–02.3 hoàn thành |
| 03 | **Mobile** — app khách hàng Flutter (Android/iOS) | 03.1–03.2 hoàn thành |

## Tính năng

**Đã có**

- Đăng ký, đăng nhập, làm mới phiên (refresh token xoay vòng, phát hiện dùng lại), đăng xuất
- Xác thực email bằng mã OTP 6 số, giới hạn tần suất gửi và số lần thử
- Khóa tạm tài khoản sau nhiều lần đăng nhập sai
- Sổ địa chỉ giao hàng (luôn có đúng một địa chỉ mặc định, xóa mềm, an toàn khi có request đồng thời)
- Database marketplace đầy đủ: catalog chuẩn và listing theo shop, tồn kho theo shop, đơn cha/đơn con nhiều shop,
  phân bổ thanh toán, sổ cái hoa hồng, đối soát, chi trả, hậu mãi, đánh giá, audit
- App Flutter: đăng ký → xác thực email → trang chủ → đăng xuất, token lưu trong Keystore/Keychain
- App Flutter: sổ địa chỉ xem được khi mất mạng (SQLite), danh sách cần mua đồng bộ thời gian thực
  (Firebase Realtime Database), chat hỗ trợ (Cloud Firestore), chế độ tối

**Sắp làm:** catalog công khai, giỏ hàng, checkout (xem [Lộ trình](#lộ-trình)).

## Kiến trúc

```mermaid
flowchart LR
    app["Mobile app<br/>Flutter · MVVM"] -- "HTTPS / JSON<br/>JWT Bearer" --> api["Backend API<br/>Spring Boot · modular monolith"]
    api -- "JDBC · role nova_app<br/>(chỉ DML)" --> db[("PostgreSQL 18<br/>schema nova")]
    api -- SMTP --> mail["Mailpit (dev)<br/>/ SMTP thật"]
    fw["Flyway<br/>role nova_migrator"] -- "DDL" --> db
```

- **Database là nguồn sự thật về schema.** Chỉ Flyway được đổi schema; backend chạy với `ddl-auto=validate`
  và không tự migrate.
- **Phân quyền tối thiểu:** mỗi vai trò dùng một role PostgreSQL riêng (superuser, migrator, app, readonly).
  Ứng dụng chỉ có quyền DML, được cấp đến từng cột.
- **Ràng buộc nghiệp vụ quan trọng nằm trong database** (CHECK, trigger, unique index) để làm lưới an toàn cuối;
  backend dịch lỗi database thành mã lỗi API rõ ràng, không bao giờ trả 500.
- Chi tiết: [backend/README.md](backend/README.md), [mobile/README.md](mobile/README.md),
  [docs/database/](docs/database/completion-report.md).

## Công nghệ

| Tầng | Công nghệ |
|---|---|
| Database | PostgreSQL 18, Flyway 13, pgTAP |
| Backend | Java 21, Spring Boot 4 (Web MVC, Security, OAuth2 Resource Server, Data JPA, Mail, Actuator) |
| Mobile | Flutter 3.50+ / Dart 3.14+, `provider`, `go_router`, `dio`, `flutter_secure_storage`, `sqflite`, `shared_preferences`, Firebase (Auth, Firestore, Realtime Database) |
| Hạ tầng dev | Docker Compose, Mailpit, PowerShell / Bash scripts |
| Kiểm thử | pgTAP, JUnit 5 + Spring Boot Test, Postman/newman, `flutter_test`, `integration_test` |
| Tài liệu | Markdown, Mermaid, Draw.io, Python (sinh báo cáo và data dictionary) |

Phiên bản chính xác chỉ khai báo ở một nơi và được Dependabot cập nhật:
[`backend/pom.xml`](backend/pom.xml), [`mobile/pubspec.yaml`](mobile/pubspec.yaml),
[`database/docker/Dockerfile`](database/docker/Dockerfile), [`docker-compose.yml`](docker-compose.yml).

## Cấu trúc thư mục

```text
Nova/
├── backend/              Spring Boot API (Phase 02)
│   ├── src/              mã nguồn + test tích hợp
│   └── postman/          Postman collection + environment (sinh từ build_collection.py)
├── mobile/               App Flutter (Phase 03)
│   ├── lib/              config · routing · data · domain · ui
│   ├── test/             unit + widget test
│   ├── integration_test/ test E2E trên thiết bị
│   └── docs/             lý thuyết và kiến trúc
├── database/
│   ├── migrations/       Flyway V001–V018 (baseline v2) · V019–V032 (marketplace) · V033+ (backend)
│   ├── seeds/            dữ liệu demo marketplace · legacy-v2/ (lịch sử v2) · performance/
│   ├── tests/            pgTAP + fixtures + helpers
│   ├── queries/          truy vấn nghiệp vụ và kiểm tra nhất quán
│   ├── scripts/          sinh tài liệu/báo cáo (Python)
│   ├── config/ docker/   bootstrap cluster, Dockerfile PostgreSQL + pgTAP
│   └── backup/           bản sao lưu cục bộ (git-ignored)
├── docs/database/        tài liệu thiết kế, ADR, ERD, báo cáo
├── scripts/              PowerShell + nova-db.sh (setup, seed, test, backup…)
├── docker-compose.yml    PostgreSQL · Flyway (profile tools) · Mailpit (profile mail)
└── .env.example          mẫu biến môi trường
```

## Bắt đầu nhanh

### Yêu cầu

| Công cụ | Phiên bản | Dùng cho |
|---|---|---|
| Docker Desktop / Docker Engine + Compose v2 | mới nhất | Database, Flyway, Mailpit |
| JDK | 21 | Backend |
| Maven | 3.9+ | Backend |
| Flutter SDK | 3.50+ | Mobile |
| Python | 3.10+ | Sinh tài liệu (tùy chọn) |

Không cần cài PostgreSQL trên máy. Database lắng nghe tại `127.0.0.1:55432`.

### 1. Database

```powershell
git clone https://github.com/Terence-0310/nova-store.git
cd nova-store
Copy-Item .env.example .env       # sau đó đặt mật khẩu và NOVA_JWT_SECRET thật trong .env
.\scripts\setup-db.ps1             # build image, chạy container, tạo role + database, migrate nova_dev
.\scripts\seed-db.ps1 -Reset       # nạp dữ liệu demo vào nova_dev
.\scripts\health-check.ps1
```

Linux/macOS: `./scripts/nova-db.sh setup | seed --reset | test | migrate | backup | restore <file> | health | start | stop`.
Nếu PowerShell chặn script: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

### 2. Backend

```powershell
docker compose --profile mail up -d mailpit   # hộp thư dev: http://localhost:8026
cd backend
mvn spring-boot:run                           # http://localhost:8080
```

Kiểm tra: `GET http://localhost:8080/actuator/health` trả về `{"status":"UP"}`.

### 3. Mobile

```powershell
cd mobile
flutter pub get
flutter run -d emulator-5554     # Android emulator, backend tại http://10.0.2.2:8080
flutter run -d chrome            # web, backend tại http://localhost:8080
flutter run --dart-define=API_BASE_URL=http://<ip-máy-dev>:8080   # điện thoại thật cùng mạng LAN
```

> **Windows:** Gradle wrapper không chạy từ đường dẫn có ký tự tiếng Việt. Nếu thư mục dự án có dấu,
> ánh xạ sang ổ ảo trước khi build Android: `subst N: "<đường dẫn tới repo>"` rồi `cd N:\mobile`.

## Cấu hình

Mọi bí mật nằm trong `.env` ở thư mục gốc (git-ignored). Backend đọc trực tiếp file này. Danh sách đầy đủ
và hướng dẫn sinh giá trị ngẫu nhiên: [.env.example](.env.example).

| Biến | Bắt buộc | Mô tả |
|---|---|---|
| `POSTGRES_SUPERUSER_PASSWORD` | ✔ | Superuser của cluster, chỉ dùng cho setup/test/backup |
| `NOVA_MIGRATOR_PASSWORD` | ✔ | Role Flyway (DDL qua `nova_owner`) |
| `NOVA_APP_PASSWORD` | ✔ | Role runtime của backend (chỉ DML) |
| `NOVA_READONLY_PASSWORD` | ✔ | Role chỉ đọc cho báo cáo |
| `NOVA_JWT_SECRET` | ✔ | Khóa HMAC-SHA256, base64 của tối thiểu 32 byte ngẫu nhiên |
| `NOVA_DB_PORT` · `NOVA_DB_NAME` | | Cổng host (mặc định `55432`), database mặc định của script (`nova_dev`) |
| `NOVA_API_DB` · `NOVA_API_PORT` · `NOVA_CORS_ORIGINS` | | Database, cổng HTTP và CORS của backend |
| `NOVA_MAIL_*` | | SMTP (mặc định Mailpit cục bộ; `NOVA_MAIL_TRANSPORT=log` để chỉ ghi ra log) |

Mobile cấu hình lúc build bằng `--dart-define=API_BASE_URL=...`, không hard-code theo máy.

## Kiểm thử

Mỗi bộ test chạy trên database riêng được tạo lại từ đầu, **không bao giờ đụng `nova_dev`**.

| Lệnh | Phạm vi | Quy mô |
|---|---|---|
| `.\scripts\test-db.ps1` | Schema, ràng buộc, cô lập shop, thanh toán/đối soát, bảo mật, đồng thời (đa kết nối thật) | 198 assertion pgTAP / 7 file |
| `.\scripts\test-backend.ps1` | Test tích hợp Spring Boot trên PostgreSQL thật (`nova_api_test`) | 108 test JUnit |
| `.\scripts\test-api.ps1` | Chạy backend cổng 18080 + Postman collection qua newman, đọc OTP thật từ Mailpit | 66 request / 189 assertion |
| `.\scripts\test-mobile.ps1 [-Device <id>]` | `flutter analyze` + unit/widget test; có `-Device` thì thêm E2E trên thiết bị | 79 test + 1 E2E |

**CI:** [GitHub Actions](.github/workflows/ci.yml) chạy toàn bộ các bộ test trên (trừ E2E cần thiết bị) cho mỗi lần push vào `main` và mỗi pull request,
với mật khẩu ngẫu nhiên sinh mới cho từng lần chạy. Kết quả test được lưu thành artifact của lần chạy.

**Code coverage** (tỉ lệ dòng code được test chạy qua) đo ở mỗi lần CI: backend bằng JaCoCo, mobile bằng
`flutter test --coverage`. Badge ở đầu trang cập nhật sau mỗi lần merge vào `main`; báo cáo chi tiết nằm trong artifact
của lần chạy. Xem tại máy: sau `test-backend.ps1` mở `backend/target/site/jacoco/index.html`; mobile chạy
`flutter test --coverage` rồi đọc `mobile/coverage/lcov.info`.

Báo cáo kiểm thử database được sinh từ lần chạy thật: [docs/database/test-report.md](docs/database/test-report.md).

## Lệnh thường dùng

| Lệnh | Việc làm |
|---|---|
| `.\scripts\start-db.ps1` / `.\scripts\stop-db.ps1` | Bật/tắt container (dữ liệu giữ trong volume `nova_pgdata`) |
| `.\scripts\start-firebase.ps1 [-TestRules]` | Chạy Firebase emulator (giao diện http://localhost:4000), hoặc kiểm tra security rules |
| `.\scripts\migrate-db.ps1 [-Command info\|validate] [-Database nova_test]` | Chạy Flyway (`clean` luôn bị tắt) |
| `.\scripts\seed-db.ps1 [-Reset] [-Database <db>]` | Nạp dữ liệu demo; `-Reset` **xóa** và tái lập database đích |
| `.\scripts\backup-db.ps1` · `.\scripts\restore-db.ps1 -File <dump> -Verify` | Sao lưu ra `database/backup/` · khôi phục vào `nova_restore_check` và kiểm tra |
| `.\scripts\upgrade-check.ps1 -File <dump v2>` | Diễn tập nâng cấp v2 → v3 trên bản sao |
| `.\scripts\perf-db.ps1` | Dựng dataset hiệu năng (200.000 đơn cha) và đo `EXPLAIN ANALYZE` |
| `.\scripts\generate-docs.ps1` · `.\scripts\schema-diff.ps1` | Sinh lại data dictionary, ERD, báo cáo, bản Word as-built · diff schema v2 → v3 |

Kết nối bằng DBeaver/psql: host `127.0.0.1`, port `55432`, database `nova_dev`,
user `nova_readonly` (chỉ đọc) hoặc `nova_app`, mật khẩu trong `.env`.

## Dữ liệu demo

Toàn bộ người, shop và doanh nghiệp trong dữ liệu demo là **hư cấu**, email dùng domain `example.com`.

- Mật khẩu chung cho mọi tài khoản demo: `NovaDemo@2026` (chỉ dùng ở môi trường dev).
- Khách hàng: `an.nguyen@example.com` (đã xác thực), `new.user@example.com` (chưa xác thực), `locked.user@example.com` (bị khóa).
- Nền tảng: `admin@nova.example.com`, `staff.cskh@nova.example.com`.
- Nhà bán: `owner.lumio@shop.example.com`, `owner.deskly@shop.example.com`, `owner.kabo@shop.example.com`,
  `owner.tecca@shop.example.com`, `owner.mochi@shop.example.com`.
- Quy mô: 6 shop (đủ các trạng thái ACTIVE / SUSPENDED / chờ duyệt), 38 sản phẩm chuẩn, 99 listing variant,
  111 đơn cha (gồm đơn nhiều shop và đơn hủy một phần), hoa hồng, ledger, 5 kỳ đối soát, đổi trả, ticket.
- Giá, thông số và giấy tờ (`demo://…`) chỉ mang tính minh họa.

## Tài liệu

| Tài liệu | Nội dung |
|---|---|
| [Completion report](docs/database/completion-report.md) | Tổng kết Database Foundation v3.0 |
| [Marketplace blueprint v3](docs/database/marketplace-blueprint-v3.md) | Đối chiếu yêu cầu → triển khai (bản Word: chạy `.\scripts\generate-docs.ps1`) |
| [Business requirements](docs/database/business-requirements.md) · [Business rules](docs/database/business-rules.md) · [Traceability](docs/database/requirements-traceability.md) | Yêu cầu, quy tắc nghiệp vụ, ma trận truy vết có kết quả test |
| [Conceptual](docs/database/conceptual-model.md) · [Logical](docs/database/logical-model.md) · [Physical model](docs/database/physical-model.md) · [Normalization](docs/database/normalization-report.md) | Mô hình dữ liệu |
| [Diagrams](docs/database/diagrams/README.md) · [Data dictionary](docs/database/data-dictionary.md) | 12 ERD Mermaid + Draw.io, từ điển dữ liệu |
| [Store isolation](docs/database/store-isolation.md) · [Security model](docs/database/security-model.md) | Cô lập dữ liệu giữa shop, phân quyền database |
| [Commission & settlement](docs/database/commission-and-settlement.md) · [Transaction design](docs/database/transaction-design.md) | Hoa hồng, đối soát, chi trả; xử lý đồng thời |
| [Indexing](docs/database/indexing-strategy.md) · [Performance](docs/database/performance-report.md) · [Test report](docs/database/test-report.md) | Index, hiệu năng, kiểm thử |
| [Migration guide](docs/database/migration-guide.md) · [Backup & recovery](docs/database/backup-recovery.md) | Vận hành |
| [Backend handoff](docs/database/backend-handoff.md) · [ADR](docs/database/adr/) | Hợp đồng database ↔ backend, ADR-001…010 |
| [Backend](backend/README.md) · [Mobile](mobile/README.md) | API, quyết định thiết kế, kiến trúc app |

Tài liệu của phiên bản single-vendor v2 (đã được v3 thay thế) xem trong lịch sử git tại commit `a4783ce`.

## Lộ trình

- [x] **01** — Database Foundation v3.0 (marketplace đa nhà bán)
- [x] **02.1** — Backend nền tảng + Identity/Auth (JWT, refresh token xoay vòng)
- [x] **02.2** — Sổ địa chỉ giao hàng
- [x] **02.3** — Xác thực email bằng OTP
- [x] **03.1** — App Flutter: khung app, đăng nhập/đăng ký/xác thực email
- [ ] **02.4+** — Catalog công khai, giỏ hàng, checkout
- [x] **03.2** — Sổ địa chỉ trên app, SQLite, Shared Preferences, Firebase
- [ ] **03.3+** — Các tính năng trong [Phân công nhóm](#phân-công-nhóm)

## Phân công nhóm

Mỗi người làm **trọn một tính năng**, từ API đến màn hình và test. Như vậy ai cũng có phần riêng để demo và trả lời
vấn đáp. Database đã có sẵn bảng cho các tính năng dưới đây; việc còn lại là viết API và giao diện.

| Người | Tính năng | Bài trong giáo trình cần nắm chắc | Nhánh |
|---|---|---|---|
| **Thành viên 1** (nhóm trưởng): Nguyễn Đức Anh Tài | Danh mục, tìm kiếm, chi tiết sản phẩm | Bài 3, 4 (widget, layout, điều hướng); Bài 6 (JSON, REST) | `feature/catalog` |
| **Thành viên 2**: _điền tên_ | Giỏ hàng, đặt hàng, đơn hàng | Bài 7 (Provider, so sánh BLoC và GetX) | `feature/cart-checkout` |
| **Thành viên 3**: _điền tên_ | Firebase: chat hai chiều, thông báo đẩy | Bài 6 (Firebase Auth, Firestore, Realtime Database) | `feature/firebase-care` |
| **Thành viên 4**: _điền tên_ | Quét mã vạch, Nova Fit, yêu thích | Bài 6 (SQLite, Shared Preferences); dùng plugin và quyền camera | `feature/scan-fit` |
| **Thành viên 5**: _điền tên_ | Hồ sơ, đánh giá, đa ngôn ngữ, phát hành | Bài 4 (đa ngôn ngữ, trợ năng, animation); Bài 8 (xuất bản) | `feature/account-release` |

Bài 2 (Dart: null safety, `Future`, `Stream`, `async/await`, OOP) thì cả nhóm đều phải nắm.

### Thành viên 1 — Danh mục và sản phẩm

- [ ] API công khai: danh mục, danh sách sản phẩm (lọc, tìm, phân trang), chi tiết theo `slug`, các shop đang bán. Đọc giá
      từ view `v_public_listing_variants`, không tự nối bảng.
- [ ] App: trang chủ dạng lưới (`GridView`), tìm kiếm, lọc theo danh mục, tải thêm khi cuộn, trang chi tiết.
- [ ] Đủ trạng thái đang tải, rỗng, lỗi, mất mạng.
- [ ] Ảnh: dữ liệu mẫu mới chỉ có đường dẫn `/media/products/...`, chưa có file. Thêm ảnh được phép dùng và cho backend phục vụ.
- [ ] Review pull request của cả nhóm.

**Xong khi:** mở app thấy sản phẩm mẫu, tìm được, xem được chi tiết và giá của từng shop.
**Làm đầu tiên**, vì thành viên 2, 4 và 5 cần dữ liệu sản phẩm.

### Thành viên 2 — Giỏ hàng và đặt hàng

- [ ] API giỏ hàng: xem, thêm, đổi số lượng, xóa.
- [ ] API checkout thanh toán khi nhận hàng (COD), có header `Idempotency-Key` để bấm hai lần không tạo hai đơn.
- [ ] API danh sách đơn, chi tiết đơn, hủy đơn của một shop khi còn chờ.
- [ ] App: giỏ hàng nhóm theo shop, chọn địa chỉ từ Sổ địa chỉ có sẵn, xác nhận, lịch sử đơn.
- [ ] Hiện lỗi rõ ràng khi hết hàng hoặc giá vừa đổi.

**Xong khi:** đặt được một đơn gồm hàng của hai shop và thấy đơn được tách theo shop.
**Đọc trước:** [backend-handoff.md](docs/database/backend-handoff.md) mục 7–10 và 15. Tồn kho và tổng tiền do database tính.

### Thành viên 3 — Firebase và Nova Care

- [ ] Backend cấp Firebase **custom token** theo tài khoản Nova, thay cho đăng nhập ẩn danh, để đổi máy vẫn còn tin nhắn.
- [ ] Màn hình cho nhân viên (role `PLATFORM_STAFF`) xem danh sách cuộc trò chuyện và trả lời.
- [ ] Thông báo đẩy bằng Firebase Cloud Messaging khi có tin trả lời hoặc đơn đổi trạng thái; gửi từ backend.
- [ ] Cập nhật security rules cho vai trò nhân viên và thêm ca kiểm tra vào `mobile/firebase/test_rules.py`.

**Xong khi:** hai máy chat qua lại tức thời, và máy đang tắt màn hình vẫn nhận thông báo.
**Cẩn thận:** file service account là bí mật, không bao giờ đưa lên git. Cloud Functions và Cloud Storage cần gói trả phí
Blaze nên không dùng.

### Thành viên 4 — Quét mã vạch, Nova Fit, yêu thích

- [ ] API tìm sản phẩm theo mã vạch (`product_variants.barcode`), kiểm tra tương thích với thiết bị, thiết bị của tôi, yêu thích.
- [ ] App: quét mã bằng camera (`mobile_scanner`), xử lý khi người dùng từ chối quyền, có ô nhập mã bằng tay.
- [ ] Nova Fit: chọn thiết bị của mình, xem kết luận tương thích **kèm nguồn**. Không có dữ liệu thì ghi "Chưa rõ".
- [ ] Lưu lịch sử quét bằng SQLite; tăng phiên bản database và viết `onUpgrade`, không xóa dữ liệu cũ.

**Dữ liệu mẫu:** mới có 5 biến thể có mã vạch, ví dụ `8930000000013`; tạo mã này thành ảnh để quét thử.

**Xong khi:** quét một mã trong dữ liệu mẫu ra đúng sản phẩm và biết có hợp với máy của mình không.

### Thành viên 5 — Tài khoản, trải nghiệm, phát hành

- [ ] API và màn hình: sửa hồ sơ, đổi mật khẩu, đánh giá sản phẩm đã mua, danh sách thông báo.
- [ ] Đa ngôn ngữ Việt/Anh bằng `flutter_localizations` và file ARB; lưu lựa chọn bằng Shared Preferences.
- [ ] Animation (`Hero` từ danh sách sang chi tiết), nhãn cho trình đọc màn hình, cỡ chữ lớn không vỡ giao diện.
- [ ] Icon và màn hình chờ của app; bản phát hành kèm APK (mục [Phát hành](#phát-hành)).
- [ ] Gom báo cáo, slide, kịch bản demo; quay video demo dự phòng.

**Xong khi:** đổi ngôn ngữ được ngay trong app và có APK trên trang Releases.

### Thứ tự thực hiện

| Giai đoạn | Việc | Điều kiện để qua giai đoạn sau |
|---|---|---|
| 1. Chuẩn bị | Cả nhóm chạy được dự án trên máy mình; thống nhất tên và dữ liệu JSON của từng API | Mỗi người chạy `test-mobile.ps1` đạt |
| 2. Nền | TV1 xong API sản phẩm. Người khác làm giao diện trước với repository giả (xem `mobile/test/testing/fakes.dart`) | API sản phẩm đã vào `main` |
| 3. Tính năng | Mỗi người hoàn thành phần của mình, chia thành nhiều pull request nhỏ | Mọi mục "Xong khi" đều đạt |
| 4. Ghép | Ngừng thêm tính năng; sửa lỗi, chạy E2E, thử trên điện thoại thật | CI xanh, demo trọn luồng không lỗi |
| 5. Vấn đáp | Tập demo, hỏi chéo nhau | Mỗi người giải thích được phần mình và luồng chung |

**Thiếu thời gian thì cắt theo thứ tự:** animation, lịch sử quét, đánh giá, thông báo đẩy. Giữ lại sản phẩm → giỏ hàng → đặt hàng → chat.

### Cách làm việc hằng ngày

```powershell
git switch main; git pull
git switch -c feature/<tên-việc>
# sửa code, rồi chạy test phần mình đụng tới:
.\scripts\test-backend.ps1        # nếu sửa backend
.\scripts\test-mobile.ps1         # nếu sửa app
git add <file>; git commit -m "Add product search"
git push -u origin HEAD
gh pr create --fill               # hoặc mở pull request trên GitHub
```

- Không push thẳng vào `main`. Pull request cần CI xanh và **một người khác xem** trước khi merge.
- Mỗi pull request chỉ một việc nhỏ, merge sớm. `router.dart`, `dependencies.dart` và `pubspec.yaml` ai cũng sửa, để lâu
  dễ xung đột.
- Đổi database: báo nhóm để giữ số migration tiếp theo (bắt đầu từ `V034`), không sửa migration cũ.
- Backend theo mẫu `com.nova.identity` (`web` → `application` → `domain`); app theo mẫu Sổ địa chỉ
  (`ui/addresses` → `AddressRepository` → `AddressApiService`).
- Một việc coi là xong khi có test, chạy được trên máy ảo, có xử lý lỗi và tài liệu đã cập nhật.
- Dùng AI hỗ trợ được, nhưng người mở pull request phải **tự giải thích được từng đoạn code**. Vấn đáp hỏi đúng chỗ này.

### Chuẩn bị vấn đáp

Đọc [mobile/docs/03.1](mobile/docs/03.1-ly-thuyet-va-kien-truc.md) (kiến trúc) và
[mobile/docs/03.2](mobile/docs/03.2-luu-tru-va-firebase.md) (lưu trữ, Firebase, câu hỏi thường gặp). Ai cũng phải trả lời được:

1. Bấm một nút thì dữ liệu đi qua những lớp nào rồi quay lại màn hình?
2. Vì sao dữ liệu này ở PostgreSQL, dữ liệu kia ở Firebase, SQLite hay Shared Preferences?
3. Mất mạng, token hết hạn hoặc bấm hai lần thì app xử lý ra sao?
4. `setState`, Provider, BLoC và GetX khác nhau thế nào, vì sao nhóm chọn Provider?

### Quyền truy cập

Chủ repo cần mời từng thành viên vào GitHub (Settings → Collaborators) và, với người làm Firebase, vào
[Firebase Console](https://console.firebase.google.com/project/nova-store-hutech/settings/iam). Mỗi người tự tạo `.env` trên
máy mình, không gửi `.env` hay khóa ký qua chat.

## Bảo mật

- Không commit `.env` hay bất kỳ bí mật nào; mọi giá trị nhạy cảm đi qua biến môi trường.
- Cổng database và Mailpit chỉ bind `127.0.0.1`.
- Mật khẩu băm BCrypt; refresh token và mã OTP chỉ lưu dạng băm (SHA-256 / HMAC-SHA256).
- Lỗi API không bao giờ lộ stack trace hay thông điệp nội bộ.
- [CodeQL](.github/workflows/codeql.yml) quét bảo mật mã nguồn backend (Java), script Python và các workflow GitHub Actions
  ở mỗi pull request, mỗi lần merge vào `main` và hằng tuần; kết quả ở tab *Security → Code scanning*.
- Secret scanning + push protection của GitHub chặn commit có chứa khóa/token.
- [Dependabot](.github/dependabot.yml) mở PR cập nhật dependency hằng tuần (Maven, pub, Docker, GitHub Actions),
  chỉ nhận bản phát hành đã ra ít nhất 14 ngày; bản vá bảo mật được mở ngay. Mọi PR đều phải qua CI.

Phát hiện lỗ hổng: vui lòng liên hệ riêng với người duy trì qua GitHub thay vì mở issue công khai.

## Quy ước đóng góp

- Nhánh: `feature/<tên>`, `fix/<tên>`, `chore/<tên>`, `docs/<tên>`.
- `main` được bảo vệ: chỉ thay đổi qua pull request, **CI phải pass** và nhánh phải cập nhật với `main`
  trước khi merge; lịch sử giữ thẳng (squash hoặc rebase), không force push.
- Commit message: ngắn gọn, thể mệnh lệnh, theo phase khi phù hợp (ví dụ `Phase 02.4: Public catalog API`).
- Schema chỉ thay đổi bằng migration Flyway **mới** (`V0xx__mo_ta.sql`); không sửa migration đã phát hành.
- Chạy bộ test liên quan trước khi mở pull request.

## Phát hành

1. Nâng phiên bản trong `backend/pom.xml` và `mobile/pubspec.yaml` (ví dụ `1.1.0`) qua pull request.
2. Tạo release trên GitHub với tag khớp phiên bản: `gh release create v1.1.0 --target main --generate-notes`.
3. Workflow [Release](.github/workflows/release.yml) tự kiểm tra tag khớp phiên bản, build `nova-backend-<version>.jar`
   và `nova-mobile-<version>.apk` (ký bằng khóa release lưu trong GitHub Secrets) kèm checksum SHA-256, rồi đính kèm vào release.

Chạy thử không phát hành: Actions → Release → *Run workflow* với `tag` để trống (file chỉ lưu thành artifact của lần chạy).

## Giấy phép

Phát hành theo giấy phép [MIT](LICENSE).

---

<div align="center">
Đồ án môn Lập trình Thiết bị di động
</div>
