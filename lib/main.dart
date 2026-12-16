import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;

import 'package:material_ui/material_ui.dart' hide Ink;
import 'package:shared_preferences/shared_preferences.dart';

import 'app/wallet_state.dart';
import 'core/design.dart';
import 'data/api_repository.dart';
import 'data/demo_repository.dart';
import 'features/auth/sign_in.dart';
import 'features/businesses/catalog.dart';
import 'features/businesses/staff.dart';
import 'features/map/district_map.dart';
import 'features/profile/profile.dart';
import 'features/wallet/wallet.dart';

bool validReleaseConfig(String url, String privacy, String terms) {
  final uri = Uri.tryParse(url);
  return uri != null &&
      uri.scheme == 'https' &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty &&
      !uri.hasQuery &&
      !uri.hasFragment &&
      (uri.path.isEmpty || uri.path == '/') &&
      privacy.trim().isNotEmpty &&
      terms.trim().isNotEmpty;
}

void main() {
  const url = String.fromEnvironment('API_URL');
  if (kReleaseMode &&
      !validReleaseConfig(
        url,
        const String.fromEnvironment('PRIVACY_TEXT'),
        const String.fromEnvironment('TERMS_TEXT'),
      )) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Text('Сборка не настроена. Обратитесь в поддержку.'),
            ),
          ),
        ),
      ),
    );
    return;
  }
  runApp(const JulebinoApp(apiUrl: url));
}

class JulebinoApp extends StatefulWidget {
  const JulebinoApp({super.key, this.apiUrl = ''});
  final String apiUrl;
  @override
  State<JulebinoApp> createState() => _JulebinoAppState();
}

class _JulebinoAppState extends State<JulebinoApp> {
  late final WalletState _state;

  ThemeMode _mode = ThemeMode.system;
  final _navigator = GlobalKey<NavigatorState>();
  bool _authenticated = false;
  void _sessionChanged() {
    if (_authenticated && !_state.signedIn) {
      _tab = 0;
      _navigator.currentState?.popUntil((route) => route.isFirst);
    }
    _authenticated = _state.signedIn;
  }

  int _tab = 0;
  Timer? _catalogRefresh;

  @override
  void initState() {
    super.initState();
    _state = WalletState(
      widget.apiUrl.isEmpty
          ? DemoRepository()
          : ApiRepository(Uri.parse(widget.apiUrl)),
    )..addListener(_sessionChanged);
    _state.initialize();
    _restoreTheme();
    if (widget.apiUrl.isNotEmpty) {
      _catalogRefresh = Timer.periodic(const Duration(seconds: 30), (_) async {
        if (!_state.signedIn ||
            _state.saving ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) {
          return;
        }
        try {
          await _state.refresh();
        } on Exception {
          // Keep the last successful snapshot during a transient outage.
        }
      });
    }
  }

  Future<void> _restoreTheme() async {
    try {
      final stored = (await SharedPreferences.getInstance()).getString(
        'appearance',
      );
      if (mounted) {
        setState(
          () => _mode = ThemeMode.values.firstWhere(
            (mode) => mode.name == stored,
            orElse: () => ThemeMode.system,
          ),
        );
      }
    } catch (_) {
      // The system appearance is available when preferences are unavailable.
    }
  }

  @override
  void dispose() {
    _catalogRefresh?.cancel();
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: _navigator,
    title: 'Карта Жулебино',
    debugShowCheckedModeBanner: false,
    theme: Ink.theme,
    darkTheme: Ink.darkTheme,
    themeMode: _mode,
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: ListenableBuilder(
      listenable: _state,
      builder: (context, _) {
        if (_state.loading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator.adaptive()),
          );
        }
        if (_state.error case final error?) {
          return Scaffold(body: AppError(error, _state.initialize));
        }
        void openStaff() => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => StaffPage(Uri.parse(widget.apiUrl)),
          ),
        );
        if (!_state.signedIn) {
          return Scaffold(
            body: SignInPage(
              _state,
              openBusiness: widget.apiUrl.isEmpty ? null : openStaff,
            ),
          );
        }
        if (_state.data == null) {
          return Scaffold(
            body: AppError('Не удалось загрузить карты.', _state.initialize),
          );
        }
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _tab,
              children: [
                WalletPage(_state),
                CatalogPage(_state),
                DistrictMap(_state, active: _tab == 2),
                ProfilePage(
                  _state,
                  demoExit: () async {
                    await runAction(context, _state.signOut);
                    if (mounted && !_state.signedIn) setState(() => _tab = 0);
                  },
                  themeMode: _mode,
                  onThemeChanged: (mode) => runAction(context, () async {
                    await (await SharedPreferences.getInstance()).setString(
                      'appearance',
                      mode.name,
                    );
                    if (mounted) setState(() => _mode = mode);
                  }),
                  openBusiness: widget.apiUrl.isEmpty ? null : openStaff,
                ),
              ],
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(36),
              elevation: 3,
              shadowColor: Colors.black26,
              child: Row(
                children: [
                  for (final (index, (icon, active, label)) in const [
                    (Icons.credit_card_outlined, Icons.credit_card, 'Карты'),
                    (Icons.storefront_outlined, Icons.storefront, 'Бизнесы'),
                    (Icons.map_outlined, Icons.map, 'Карта'),
                    (Icons.person_outline, Icons.person, 'Профиль'),
                  ].indexed)
                    Expanded(
                      child: Semantics(
                        selected: index == _tab,
                        button: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(32),
                          onTap: () {
                            setState(() => _tab = index);
                            if (index != 3) runAction(context, _state.refresh);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 3,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedScale(
                                  duration: Duration(
                                    milliseconds:
                                        MediaQuery.disableAnimationsOf(context)
                                        ? 0
                                        : 210,
                                  ),
                                  scale: _tab == index ? 1.08 : 1,
                                  child: Icon(
                                    index == _tab ? active : icon,
                                    color: index == _tab
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: index == _tab
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
