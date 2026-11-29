import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projeto_integrado_flutter_app/api.dart';
import 'package:projeto_integrado_flutter_app/turma_edit_page.dart';

class FakeTurmaApi extends PortalApi {
  FakeTurmaApi() : super(Uri.parse('https://example.test/api/'));
  Map<String, dynamic>? submitted;
  @override
  Future<void> salvarTurma(int id, Map<String, dynamic> data) async {
    submitted = data;
  }
}

void main() {
  testWidgets('alterações e presença só são enviadas ao salvar', (
    tester,
  ) async {
    final api = FakeTurmaApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TurmaEditPage(
                    api: api,
                    turma: {
                      'id': 1,
                      'nrId': 2,
                      'data': '2026-01-01',
                      'horario': '08:00:00',
                    },
                    participantes: [
                      {
                        'funcionarioId': 3,
                        'funcionario': 'Pessoa',
                        'presente': false,
                      },
                    ],
                    people: [
                      {'id': 3, 'nome': 'Pessoa', 'status': 'At'},
                    ],
                    nrs: [
                      {'id': 2, 'nome': 'NR teste'},
                    ],
                  ),
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    expect(api.submitted, isNull);
    await tester.enterText(
      find.widgetWithText(TextField, 'Data'),
      '2026-02-01',
    );
    await tester.ensureVisible(find.text('Salvar alterações'));
    await tester.tap(find.text('Salvar alterações'));
    await tester.pumpAndSettle();
    expect(api.submitted?['participantes'], [
      {'funcionarioId': 3, 'presente': true},
    ]);
    expect((api.submitted?['turma'] as Map)['data'], '2026-02-01');
    expect((api.submitted?['originalTurma'] as Map)['data'], '2026-01-01');
    expect(api.submitted?['original'], [
      {'funcionarioId': 3, 'presente': false},
    ]);
  });
}
