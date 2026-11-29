import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projeto_integrado_flutter_app/admin_page.dart';
import 'package:projeto_integrado_flutter_app/api.dart';

class FakeFluxoApi extends PortalApi {
  FakeFluxoApi() : super(Uri.parse('https://example.test/api/'));
  Map<String, dynamic>? submitted;
  @override
  Future<List<Map<String, dynamic>>> adminList(String resource) async {
    if (resource == 'nrs')
      return [
        {'id': 4, 'numero': 18, 'nome': 'NR teste'},
      ];
    if (resource == 'funcionarios')
      return [
        {'id': 2, 'nome': 'Ana', 'status': 'At'},
        {'id': 3, 'nome': 'Bia', 'status': 'At'},
      ];
    if (resource == 'turmas')
      return [
        {
          'id': 7,
          'nrId': 4,
          'nrNumero': 18,
          'nrNome': 'NR teste',
          'data': '2026-01-01',
          'horario': '08:00:00',
          'funcionarioId': 2,
          'funcionario': 'Ana',
          'presente': false,
        },
        {
          'id': 7,
          'nrId': 4,
          'nrNumero': 18,
          'nrNome': 'NR teste',
          'data': '2026-01-01',
          'horario': '08:00:00',
          'funcionarioId': 3,
          'funcionario': 'Bia',
          'presente': true,
        },
      ];
    return [];
  }

  @override
  Future<void> salvarTurma(int id, Map<String, dynamic> data) async {
    submitted = data;
  }
}

void main() {
  testWidgets('busca agrupa turma e abre edição antes de marcar presença', (
    tester,
  ) async {
    final api = FakeFluxoApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminList(api: api, resource: 'treinamentos', onExit: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Pesquisar'), '7');
    await tester.pumpAndSettle();
    expect(find.textContaining('Turma #7'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNothing);
    await tester.tap(find.textContaining('Turma #7'));
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsNWidgets(2));
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pump();
    expect(api.submitted, isNull);
    await tester.ensureVisible(find.text('Salvar alterações'));
    await tester.tap(find.text('Salvar alterações'));
    await tester.pumpAndSettle();
    expect(api.submitted?['participantes'], [
      {'funcionarioId': 2, 'presente': true},
      {'funcionarioId': 3, 'presente': true},
    ]);
    expect(find.widgetWithText(TextField, 'Pesquisar'), findsOneWidget);
  });
}
