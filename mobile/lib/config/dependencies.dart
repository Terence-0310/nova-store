import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/repositories/address/address_repository.dart';
import '../data/repositories/auth/auth_repository.dart';
import '../data/repositories/auth/auth_repository_remote.dart';
import '../data/repositories/settings/settings_repository.dart';
import '../data/repositories/shopping/shopping_list_repository.dart';
import '../data/repositories/support/support_chat_repository.dart';
import '../data/services/api/address_api_service.dart';
import '../data/services/api/api_client.dart';
import '../data/services/api/auth_api_service.dart';
import '../data/services/firebase/firebase_session.dart';
import '../data/services/local/address_cache.dart';
import '../data/services/storage/token_store.dart';
import 'app_config.dart';

/// Dependency graph of the app (dependency injection with `provider`).
///
/// Services first, then repositories built from them. View models are not registered here:
/// each screen creates its own from these repositories (see routing/router.dart).
///
/// [preferences] and [firebaseAvailable] are prepared by main() because they start asynchronously.
List<SingleChildWidget> providers(
  AppConfig config, {
  required SharedPreferences preferences,
  required bool firebaseAvailable,
}) =>
    [
      ChangeNotifierProvider<SettingsRepository>(create: (_) => SettingsRepository(preferences)),
      Provider<TokenStore>(create: (_) => SecureTokenStore()),
      Provider<ApiClient>(
        create: (context) => ApiClient(baseUrl: config.apiBaseUrl, tokenStore: context.read()),
      ),
      Provider<AuthApiService>(create: (context) => AuthApiService(context.read())),
      ChangeNotifierProvider<AuthRepository>(
        create: (context) => AuthRepositoryRemote(
          apiClient: context.read(),
          authApi: context.read(),
          tokenStore: context.read(),
        )..restoreSession(),
      ),
      Provider<AddressApiService>(create: (context) => AddressApiService(context.read())),
      Provider<AddressCache>(create: (_) => kIsWeb ? InMemoryAddressCache() : SqliteAddressCache()),
      ChangeNotifierProvider<AddressRepository>(
        lazy: false, // must see every sign-out to erase the copy on the device
        create: (context) => AddressRepositoryImpl(
          authRepository: context.read(),
          api: context.read(),
          cache: context.read(),
        ),
      ),
      Provider<FirebaseSession>(create: (_) => FirebaseSession(available: firebaseAvailable)),
      Provider<SupportChatRepository>(create: (context) => FirestoreSupportChatRepository(context.read())),
      Provider<ShoppingListRepository>(create: (context) => RealtimeShoppingListRepository(context.read())),
    ];
