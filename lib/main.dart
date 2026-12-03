import 'package:material_ui/material_ui.dart' hide Ink;

import 'app/wallet_state.dart';
import 'core/design.dart';
import 'data/api_repository.dart';
import 'data/demo_repository.dart';
import 'features/auth/sign_in.dart';
import 'features/businesses/catalog.dart';
import 'features/profile/profile.dart';
import 'features/wallet/wallet.dart';

void main() {
  const api = String.fromEnvironment('API_URL');
  runApp(JulebinoApp(apiUrl: api));
}

class JulebinoApp extends StatefulWidget {
  const JulebinoApp({super.key, this.apiUrl = ''});
  final String apiUrl;
  @override
  State<JulebinoApp> createState() => _JulebinoAppState();
}

class _JulebinoAppState extends State<JulebinoApp> {
  WalletState? _live;
  WalletState? _demo;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    if (widget.apiUrl.isEmpty) {
      _demo = WalletState(DemoRepository())..initialize();
    } else {
      _live = WalletState(ApiRepository(Uri.parse(widget.apiUrl)))
        ..initialize();
    }
  }

  void _enterDemo() => setState(() {
    _tab = 0;
    _demo = WalletState(DemoRepository())..initialize();
  });

  void _exitDemo() => setState(() {
    _tab = 0;
    final previous = _demo;
    _demo = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => previous?.dispose());
  });

  @override
  void dispose() {
    _demo?.dispose();
    _live?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Карта Жулебино',
    debugShowCheckedModeBanner: false,
    theme: Ink.theme,
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: _home(),
  );

  Widget _home() {
    final state = _demo ?? _live;
    if (state == null) {
      return Scaffold(body: SignInPage(null, openDemo: _enterDemo));
    }
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        if (state.loading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator.adaptive()),
          );
        }
        if (state.error case final error?) {
          return Scaffold(body: AppError(error, state.initialize));
        }
        if (!state.signedIn) {
          return Scaffold(body: SignInPage(state, openDemo: _enterDemo));
        }
        if (state.data == null) {
          return Scaffold(
            body: AppError('Не удалось загрузить карты.', state.initialize),
          );
        }
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _tab,
              children: [
                WalletPage(
                  state,
                  () => setState(() => _tab = 1),
                  key: ObjectKey(state),
                ),
                CatalogPage(state, key: ValueKey((state, 'catalog'))),
                ProfilePage(
                  state,
                  demoExit: state.repository.demo ? _exitDemo : null,
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            backgroundColor: Ink.paper,
            indicatorColor: Ink.lime,
            selectedIndex: _tab,
            onDestinationSelected: (index) => setState(() => _tab = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.credit_card_outlined),
                label: 'Карты',
              ),
              NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                label: 'Бизнесы',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: 'Профиль',
              ),
            ],
          ),
        );
      },
    );
  }
}
