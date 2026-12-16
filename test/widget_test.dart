import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:julebino_wallet/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('релиз требует HTTPS и оба документа', () {
    expect(validReleaseConfig('', 'a', 'b'), isFalse);
    expect(validReleaseConfig('http://localhost', 'a', 'b'), isFalse);
    expect(validReleaseConfig('https://api.example.org', ' ', 'b'), isFalse);
    expect(validReleaseConfig('https://api.example.org', 'a', 'b'), isTrue);
  });

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('карты скрыты до входа, а сеанс восстанавливается', (
    tester,
  ) async {
    await tester.pumpWidget(const JulebinoApp());
    await tester.pumpAndSettle();
    expect(find.text('Двор'), findsNothing);
    await tester.enterText(find.byType(TextField), '+79000000000');
    await tester.tap(find.text('Получить код'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('Войти'));
    await tester.pumpAndSettle();
    expect(find.text('Двор'), findsOneWidget);
    expect(find.text('Добавить карту'), findsNothing);
    expect(find.text('Карта'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const JulebinoApp());
    await tester.pumpAndSettle();
    expect(find.text('Двор'), findsOneWidget);
  });

  testWidgets('выход закрывает карты и сбрасывает сохранённый вход', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'julebino.demo.signed-in': 'yes',
    });
    await tester.pumpWidget(const JulebinoApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Профиль'));
    await tester.pumpAndSettle();
    final logout = find.text('Выйти из деморежима');
    await tester.scrollUntilVisible(
      logout,
      180,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.pumpAndSettle();
    await tester.tap(logout);
    await tester.pumpAndSettle();
    expect(find.text('Двор'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const JulebinoApp());
    await tester.pumpAndSettle();
    expect(find.text('Получить код'), findsOneWidget);
  });

  testWidgets('стопка раскрывает карту на узком экране с крупным шрифтом', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'julebino.demo.signed-in': 'yes',
    });
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.7;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const JulebinoApp());
    await tester.pumpAndSettle();
    expect(find.text('Двор'), findsOneWidget);
    expect(find.text('Мята'), findsOneWidget);
    expect(find.text('3%'), findsOneWidget);
    await tester.tap(find.text('Мята'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Условия программы'), 120);
    expect(
      find.text('Постоянная скидка при предъявлении карты.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
