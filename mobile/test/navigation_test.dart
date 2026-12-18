import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomsync/main.dart';
import 'package:roomsync/viewport_preview.dart';

void main() {
  testWidgets('Preview resizes and rotates the current page', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => ViewportPreview(child: child!),
        home: Builder(
          builder: (context) {
            final size = MediaQuery.sizeOf(context);
            return Text('Page ${size.width} by ${size.height}');
          },
        ),
      ),
    );
    await tester.tap(find.text('iPhone'));
    await tester.pumpAndSettle();
    expect(find.text('Page 390.0 by 844.0'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.screen_rotation_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Page 844.0 by 390.0'), findsOneWidget);
  });

  testWidgets('Phone navigation and HouseMart search', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({'token': 'test'});
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: options.path == '/auth/config'
                  ? {'googleClientId': ''}
                  : {
                      'name': 'Sam',
                      'me': 'a',
                      'code': 'abc',
                      'board': {
                        'title': 'Flat 302',
                        'people': {'a': 'Sam', 'b': 'Jo'},
                        'channel': '',
                        'photos': {
                          'a': 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
                        },
                        'items': [
                          {
                            'id': 'paste',
                            'remaining': 4,
                            'title': 'Toothpaste',
                            'category': 'Bathroom',
                            'status': 'Low',
                            'owner': '',
                          },
                        ],
                      },
                    },
            ),
          );
        },
      ),
    );
    await tester.pumpWidget(const ProviderScope(child: RoomSync()));
    await tester.pumpAndSettle();
    expect(find.text('Flat 302'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byTooltip('Profile'),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Expense'));
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('HouseMart'));
    await tester.pumpAndSettle();
    expect(find.text('Claim all'), findsOneWidget);
    final edit = find.widgetWithIcon(IconButton, Icons.edit_outlined);
    final card = find.ancestor(of: edit, matching: find.byType(Stack)).first;
    expect(tester.getTopRight(edit), tester.getTopRight(card));
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.text('Save changes'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    for (final n in [1, 2, 3, 4, 0]) {
      await tester.tap(find.byTooltip('Increase claim'));
      await tester.pumpAndSettle();
      expect(find.text(n == 0 ? 'Claim all' : 'Claim $n'), findsOneWidget);
    }
    await tester.tap(find.byTooltip('Decrease claim'));
    await tester.pumpAndSettle();
    expect(find.text('Claim 4'), findsOneWidget);
    await tester.tap(find.byTooltip('Add item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Specify quantity'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(QuantityInput),
        matching: find.byType(TextField),
      ),
      '50',
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<QuantityInput>(find.byType(QuantityInput)).initial,
      50,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'soap');
    await tester.pumpAndSettle();
    expect(find.text('No matching items'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'tooth');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toothpaste'));
    await tester.pumpAndSettle();
    expect(find.text('Update stock'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    for (final width in [320.0, 390.0, 540.0, 768.0, 1024.0, 1440.0]) {
      tester.view.physicalSize = Size(width, 780);
      await tester.pumpAndSettle();
      for (final label in [
        'Home',
        'Expenses',
        'Chores',
        'Profile',
        'HouseMart',
      ]) {
        final target = find.text(label).hitTestable();
        if (target.evaluate().isNotEmpty) {
          await tester.tap(target.last);
        } else {
          await tester.tap(
            find
                .byIcon(
                  {
                    'Home': Icons.home_rounded,
                    'Expenses': Icons.account_balance_wallet_outlined,
                    'Chores': Icons.check_circle_outline,
                    'Profile': Icons.person_outline,
                    'HouseMart': Icons.shopping_basket_outlined,
                  }[label]!,
                )
                .hitTestable()
                .last,
          );
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Scaffold).first).width, 1440);
    await tester.tap(find.text('Houses / Rooms'));
    await tester.pumpAndSettle();
    expect(find.text('Add house'), findsOneWidget);
    await tester.tap(find.text('Add house'));
    await tester.pumpAndSettle();
    expect(find.text('Create household'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    for (final theme in palettes.keys) {
      await tester.tap(find.text(theme));
      await tester.pumpAndSettle();
      expect(appearance.value, theme);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
