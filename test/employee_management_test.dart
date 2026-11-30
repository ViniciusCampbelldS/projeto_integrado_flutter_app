import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projeto_integrado_flutter_app/api.dart';
import 'package:projeto_integrado_flutter_app/employee_management_dialogs.dart';

class FakeApi extends PortalApi {
  FakeApi() : super(Uri.parse('https://example.test/api/'));
  int deleted = 0;
  List<int>? saved;
  @override
  Future<void> excluirFuncionario(int id) async {
    deleted++;
  }

  @override
  Future<void> salvarNrFuncionarios(
    int id,
    List<int> funcionarios,
    List<int> original,
  ) async {
    saved = funcionarios;
  }
}

void main() {
  testWidgets('exclusão espera três segundos e reinicia ao reabrir', (
    tester,
  ) async {
    final api = FakeApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmployeeStatusDialog(
            api: api,
            employee: {'id': 1, 'nome': 'Pessoa', 'status': 'At'},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Excluir funcionário'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmar exclusão (3s)'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(api.deleted, 0);
    await tester.tap(find.text('Cancelar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excluir funcionário'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmar exclusão (3s)'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    await tester.tap(find.text('Confirmar exclusão'));
    await tester.pumpAndSettle();
    expect(api.deleted, 1);
  });
  testWidgets('desvincular só envia alterações ao salvar', (tester) async {
    final api = FakeApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NrEmployeesDialog(
            api: api,
            nr: {'id': 1, 'numero': 18},
            people: const [
              {'id': 3, 'nome': 'Pessoa', 'status': 'At'},
            ],
            original: const [3],
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Desvincular'));
    await tester.pump();
    expect(api.saved, isNull);
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(api.saved, isEmpty);
  });
}
