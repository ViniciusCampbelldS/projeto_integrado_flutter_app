import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projeto_integrado_flutter_app/admin_page.dart';
import 'package:projeto_integrado_flutter_app/api.dart';
import 'package:projeto_integrado_flutter_app/main.dart';

class FakeApi extends PortalApi {
  FakeApi(this.userRole) : super(Uri.parse('http://127.0.0.1:8080/api/'));
  final String userRole;
  Map<String, dynamic>? saved;
  int? savedId;
  @override
  Future<void> adminSave(
    String resource,
    Map<String, dynamic> data, {
    int? id,
    Uint8List? pdf,
    String? pdfName,
  }) async {
    saved = data;
    savedId = id;
  }

  @override
  Future<String> login(String cpf, String senha) async {
    token = 'teste';
    role = userRole;
    return 'Pessoa de teste';
  }

  @override
  Future<Map<String, dynamic>> conformidade() async => {
    'epis': {'total': 2, 'emDia': 1, 'proximos': 0, 'vencidos': 1},
    'treinamentos': {'total': 1, 'emDia': 1, 'proximos': 0, 'vencidos': 0},
  };

  @override
  Future<List<Map<String, dynamic>>> situacoes({bool todos = false}) async =>
      [];

  @override
  Future<List<Map<String, dynamic>>> adminList(String resource) async =>
      resource == 'cas'
      ? [
          {'id': 9, 'ca': 123, 'nome': 'Luva', 'diasAviso': 15},
        ]
      : [];

  @override
  Future<List<Map<String, dynamic>>> list(String path) async => [];
}

class FakeNotificationsApi extends FakeApi {
  FakeNotificationsApi() : super('field');
  @override
  Future<List<Map<String, dynamic>>> situacoes({bool todos = false}) async => [
    {
      'funcionarioId': 1,
      'nrId': 1,
      'nome': 'Trabalho em altura',
      'numero': 35,
      'situacao': 'vencido',
      'dias': -4,
    },
    {
      'funcionarioId': 1,
      'nrId': 2,
      'nome': 'Sem validade',
      'numero': 18,
      'situacao': 'em_dia',
      'dias': null,
    },
  ];
}

Future<void> signIn(WidgetTester tester, FakeApi api) async {
  await tester.pumpWidget(MarApp(api: api));
  await tester.enterText(find.byTypeTextFieldAt(0), '12345678901');
  await tester.enterText(find.byTypeTextFieldAt(1), 'senha-teste');
  await tester.tap(find.text('Entrar'));
  await tester.pumpAndSettle();
}

extension on CommonFinders {
  Finder byTypeTextFieldAt(int index) => byWidgetPredicate(
    (widget) => widget.runtimeType.toString() == 'TextFormField',
  ).at(index);
}

void main() {
  testWidgets('funcionário vê seus dados sem acesso ao catálogo de NRs', (
    tester,
  ) async {
    await signIn(tester, FakeApi('field'));
    expect(find.text('Meus EPIs'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Meus treinamentos'), 200);
    expect(find.text('Meus treinamentos'), findsOneWidget);
    expect(find.text('NRs'), findsNothing);
  });

  testWidgets('administrador acessa o catálogo de NRs', (tester) async {
    await signIn(tester, FakeApi('ADM'));
    await tester.scrollUntilVisible(
      find.text('Visão geral de conformidade'),
      200,
    );
    expect(find.text('Visão geral de conformidade'), findsOneWidget);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('EPIs').last);
    await tester.pumpAndSettle();
    expect(find.text('Gerenciar EPIs'), findsOneWidget);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('NRs'));
    await tester.pumpAndSettle();
    expect(find.text('Editar NRs'), findsOneWidget);
    expect(find.text('Adicionar'), findsOneWidget);
  });

  testWidgets('NR salva número separado do identificador gerado', (
    tester,
  ) async {
    final api = FakeApi('ADM');
    await tester.pumpWidget(
      MaterialApp(
        home: AdminForm(
          api: api,
          resource: 'nrs',
          nrs: const [],
          people: const [],
        ),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Número da NR'),
      '12',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nome da NR'),
      'Treinamento',
    );
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(api.saved?['numero'], 12);
    expect(api.saved?.containsKey('id'), false);
    expect(api.savedId, isNull);
  });

  testWidgets('CA existente preenche nome e impede edição', (tester) async {
    final api = FakeApi('ADM');
    await tester.pumpWidget(
      MaterialApp(
        home: AdminForm(
          api: api,
          resource: 'epis',
          nrs: const [],
          people: const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'CA'), '123');
    await tester.pump();
    final nome = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Nome do EPI'),
    );
    expect(nome.controller?.text, 'Luva');
    expect(nome.enabled, false);
    await tester.enterText(find.widgetWithText(TextFormField, 'CA'), '124');
    await tester.pump();
    final outroNome = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Nome do EPI'),
    );
    expect(outroNome.enabled, true);
    expect(outroNome.controller?.text, isEmpty);
  });

  testWidgets(
    'notificações mostram treinamento vencido e ignoram NR sem vencimento',
    (tester) async {
      await signIn(tester, FakeNotificationsApi());
      await tester.tap(find.byTooltip('Notificações'));
      await tester.pumpAndSettle();
      expect(find.text('Treinamento: Trabalho em altura'), findsOneWidget);
      expect(find.textContaining('Vencido há'), findsOneWidget);
      expect(find.text('Treinamento: Sem validade'), findsNothing);
    },
  );

  test('situação considera vencimento e dias de aviso', () {
    final past = DateTime.now()
        .subtract(const Duration(days: 3))
        .toIso8601String()
        .substring(0, 10);
    final soon = DateTime.now()
        .add(const Duration(days: 3))
        .toIso8601String()
        .substring(0, 10);
    expect(equipmentStatus({'vencimento': past}).$1, 'Vencido');
    expect(
      equipmentStatus({'vencimento': soon, 'diasAviso': 10}).$1,
      'Próximo do vencimento',
    );
    expect(trainingStatus({'presente': false}).$1, 'Não realizado');
    expect(trainingStatus({'presente': true, 'vencimento': null}).$1, 'Em dia');
    expect(
      trainingStatus({'presente': true, 'vencimento': past}).$1,
      'Vencido',
    );
  });
}
