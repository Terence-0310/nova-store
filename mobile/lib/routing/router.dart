import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/repositories/auth/auth_repository.dart';
import '../domain/models/address.dart';
import '../domain/models/user.dart';
import '../ui/addresses/view_models/address_form_view_model.dart';
import '../ui/addresses/view_models/addresses_view_model.dart';
import '../ui/addresses/widgets/address_form_screen.dart';
import '../ui/addresses/widgets/addresses_screen.dart';
import '../ui/auth/login/view_models/login_view_model.dart';
import '../ui/auth/login/widgets/login_screen.dart';
import '../ui/auth/register/view_models/register_view_model.dart';
import '../ui/auth/register/widgets/register_screen.dart';
import '../ui/auth/verify_email/view_models/verify_email_view_model.dart';
import '../ui/auth/verify_email/widgets/verify_email_screen.dart';
import '../ui/home/view_models/home_view_model.dart';
import '../ui/home/widgets/home_screen.dart';
import '../ui/shell/app_shell.dart';
import '../ui/shopping/view_models/shopping_list_view_model.dart';
import '../ui/shopping/widgets/shopping_list_screen.dart';
import '../ui/splash/splash_screen.dart';
import '../ui/support/view_models/support_chat_view_model.dart';
import '../ui/support/widgets/support_chat_screen.dart';
import 'routes.dart';

/// Declarative navigation. The router listens to [AuthRepository] (`refreshListenable`): signing in,
/// signing out or losing the session re-runs [authRedirect], so no screen navigates after login itself.
GoRouter buildRouter(AuthRepository authRepository) => GoRouter(
      initialLocation: Routes.splash,
      refreshListenable: authRepository,
      redirect: (context, state) =>
          authRedirect(authRepository.status, authRepository.currentUser, state.matchedLocation),
      routes: [
        GoRoute(path: Routes.splash, builder: (context, state) => const SplashScreen()),
        GoRoute(
          path: Routes.login,
          builder: (context, state) => _screen(
            (context) => LoginViewModel(authRepository: context.read()),
            (viewModel) => LoginScreen(viewModel: viewModel),
          ),
        ),
        GoRoute(
          path: Routes.register,
          builder: (context, state) => _screen(
            (context) => RegisterViewModel(authRepository: context.read()),
            (viewModel) => RegisterScreen(viewModel: viewModel),
          ),
        ),
        GoRoute(
          path: Routes.verifyEmail,
          builder: (context, state) => _screen(
            (context) => VerifyEmailViewModel(authRepository: context.read()),
            (viewModel) => VerifyEmailScreen(viewModel: viewModel),
          ),
        ),
        // Bottom navigation: every tab keeps its own navigation stack and state, and is only built
        // when it is opened for the first time.
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                path: Routes.home,
                builder: (context, state) => _screen(
                  (context) => HomeViewModel(authRepository: context.read()),
                  (viewModel) => HomeScreen(viewModel: viewModel),
                ),
                routes: [
                  GoRoute(
                    path: 'addresses',
                    builder: (context, state) => _screen(
                      (context) => AddressesViewModel(repository: context.read())..load.execute(),
                      (viewModel) => AddressesScreen(viewModel: viewModel),
                    ),
                    routes: [
                      GoRoute(
                        path: 'form',
                        // extra: the address to edit, or null for a new one.
                        builder: (context, state) => _screen(
                          (context) =>
                              AddressFormViewModel(repository: context.read(), original: state.extra as Address?),
                          (viewModel) => AddressFormScreen(viewModel: viewModel),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: Routes.shopping,
                builder: (context, state) => _screen(
                  (context) => ShoppingListViewModel(
                      repository: context.read(), accountId: authRepository.currentUser!.id),
                  (viewModel) => ShoppingListScreen(viewModel: viewModel),
                ),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: Routes.support,
                builder: (context, state) => _screen(
                  (context) => SupportChatViewModel(
                      repository: context.read(), accountId: authRepository.currentUser!.id),
                  (viewModel) => SupportChatScreen(viewModel: viewModel),
                ),
              ),
            ]),
          ],
        ),
      ],
    );

/// Where the app must go for a given session state, or null to stay on [location].
///
/// * session being restored → splash;
/// * signed out → only login/register;
/// * signed in → never the splash/login/register screens; a new, unverified account lands on the
///   verification screen (it may still skip it and use the app).
String? authRedirect(AuthStatus status, User? user, String location) {
  switch (status) {
    case AuthStatus.unknown:
      return location == Routes.splash ? null : Routes.splash;
    case AuthStatus.unauthenticated:
      return Routes.public.contains(location) ? null : Routes.login;
    case AuthStatus.authenticated:
      final verified = user?.emailVerified ?? false;
      if (location == Routes.splash || Routes.public.contains(location)) {
        return verified ? Routes.home : Routes.verifyEmail;
      }
      if (location == Routes.verifyEmail && verified) {
        return Routes.home;
      }
      return null;
  }
}

/// Creates the screen's view model once per route and disposes it when the route goes away.
Widget _screen<T extends ChangeNotifier>(T Function(BuildContext) create, Widget Function(T viewModel) build) =>
    ChangeNotifierProvider<T>(
      create: create,
      child: Consumer<T>(builder: (context, viewModel, _) => build(viewModel)),
    );
