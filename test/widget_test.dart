import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:julebino_wallet/main.dart';

void main() {
  testWidgets('демо: каталог, поиск, добавление карты и профиль', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const JulebinoApp());
    await tester.pumpAndSettle();
    expect(find.text('840 бал.'), findsOneWidget);
    await tester.tap(find.text('Двор'));
    await tester.pumpAndSettle();
    expect(find.text('История операций'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Бизнесы'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Полка');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Полка', findRichText: false).last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Добавить карту'),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Добавить карту'));
    await tester.pumpAndSettle();
    expect(find.text('Карта уже в кошельке'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Профиль'));
    await tester.pumpAndSettle();
    expect(find.text('Александра'), findsOneWidget);
  });

  testWidgets('кошелёк и карта доступны на узком экране с крупным текстом', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.7;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(const JulebinoApp());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Двор'),
      140,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.text('Двор')),
      alignment: .25,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Двор'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Условия программы'),
      140,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Условия программы'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
