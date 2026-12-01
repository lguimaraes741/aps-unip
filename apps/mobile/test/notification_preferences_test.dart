import 'package:alertacidade/core/providers.dart';
import 'package:alertacidade/core/theme/app_theme.dart';
import 'package:alertacidade/data/users_repository.dart';
import 'package:alertacidade/domain/models.dart';
import 'package:alertacidade/features/profile/profile_pages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class MockUsersRepository extends Mock implements UsersRepository {}

Map<String, dynamic> prefsJson(List<String> severities) =>
    {'pushEnabled': true, 'radiusMeters': 5000, 'severities': severities, 'latitude': -23.55, 'longitude': -46.63};

void main() {
  group('NotificationPreferences (seleção múltipla de gravidades)', () {
    test('lê a lista da API e envia em ordem de gravidade', () {
      final p = NotificationPreferences.fromJson(prefsJson(['CRITICAL', 'LOW']));
      expect(p.severities, {Severity.low, Severity.critical});
      expect(p.toJson()['severities'], ['LOW', 'CRITICAL']);
      expect(p.toJson().containsKey('minSeverity'), isFalse);
    });

    test('servidor anterior (só minSeverity): vira "dela para cima"', () {
      final json = prefsJson([])..remove('severities');
      json['minSeverity'] = 'HIGH';
      expect(NotificationPreferences.fromJson(json).severities, {Severity.high, Severity.critical});
    });

    test('resumo legível da seleção', () {
      String s(List<String> l) => NotificationPreferences.fromJson(prefsJson(l)).severitiesSummary;
      expect(s(['LOW', 'MODERATE', 'HIGH', 'CRITICAL']), 'todas as gravidades');
      expect(s(['MODERATE', 'HIGH', 'CRITICAL']), 'a partir de moderada');
      expect(s(['CRITICAL']), 'só crítica');
      expect(s(['LOW', 'CRITICAL']), 'baixa e crítica');
      expect(s(['LOW', 'MODERATE', 'CRITICAL']), 'baixa, moderada e crítica');
    });
  });

  group('tela de notificações', () {
    late MockUsersRepository users;
    late List<NotificationPreferences> saved;

    setUpAll(() => registerFallbackValue(NotificationPreferences.fromJson(prefsJson(['HIGH']))));

    setUp(() {
      users = MockUsersRepository();
      saved = [];
      when(() => users.preferences()).thenAnswer((_) async => NotificationPreferences.fromJson(prefsJson(['MODERATE', 'HIGH', 'CRITICAL'])));
      when(() => users.savePreferences(any())).thenAnswer((i) async {
        final p = i.positionalArguments.first as NotificationPreferences;
        saved.add(p);
        return p;
      });
    });

    Future<void> pump(WidgetTester tester) async {
      final router = GoRouter(initialLocation: '/prefs', routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('início'), routes: [
          GoRoute(path: 'prefs', builder: (_, _) => const NotificationPreferencesPage()),
        ]),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [usersRepositoryProvider.overrideWithValue(users)],
        child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
      ));
      await tester.pumpAndSettle();
    }

    Finder chip(String api) => find.byKey(ValueKey('severity-$api'));

    testWidgets('marca e desmarca várias gravidades e salva a lista escolhida', (tester) async {
      await pump(tester);
      expect(find.text('Gravidades que geram alerta'), findsOneWidget);

      await tester.tap(chip('LOW')); // marca baixa
      await tester.tap(chip('MODERATE')); // desmarca moderada
      await tester.tap(chip('HIGH')); // desmarca alta
      await tester.pump();

      await tester.scrollUntilVisible(find.text('Salvar preferências'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Salvar preferências'));
      await tester.pumpAndSettle();

      expect(saved, hasLength(1));
      expect(saved.single.toJson()['severities'], ['LOW', 'CRITICAL']);
    });

    testWidgets('não deixa desmarcar a última gravidade', (tester) async {
      await pump(tester);
      await tester.tap(chip('MODERATE'));
      await tester.tap(chip('HIGH'));
      await tester.pump();
      await tester.tap(chip('CRITICAL')); // seria a última
      await tester.pump();
      expect(find.text('Mantenha ao menos uma gravidade marcada.'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Salvar preferências'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Salvar preferências'));
      await tester.pumpAndSettle();
      expect(saved, hasLength(1));
      expect(saved.single.severities, {Severity.critical});
    });
  });
}
