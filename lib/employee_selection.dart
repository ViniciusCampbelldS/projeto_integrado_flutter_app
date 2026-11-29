import 'package:material_ui/material_ui.dart';

class EmployeeSelectionPage extends StatefulWidget {
  const EmployeeSelectionPage({
    super.key,
    required this.people,
    required this.selected,
  });
  final List<Map<String, dynamic>> people;
  final Set<int> selected;
  @override
  State<EmployeeSelectionPage> createState() => _EmployeeSelectionPageState();
}

class _EmployeeSelectionPageState extends State<EmployeeSelectionPage> {
  late Set<int> selected;
  String search = '';
  @override
  void initState() {
    super.initState();
    selected = {...widget.selected};
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.people.where((p) {
      final id = (p['id'] as num).toInt();
      if (p['status'] == 'In' && !selected.contains(id)) return false;
      return [p['nome'], p['cpf'], p['cargo'], p['setor']].any(
        (v) =>
            v?.toString().toLowerCase().contains(search.toLowerCase()) == true,
      );
    }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Adicionar funcionários')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'Buscar por nome, CPF, cargo ou setor',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => search = v),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final p in filtered)
                  CheckboxListTile(
                    title: Text(p['nome']?.toString() ?? '—'),
                    subtitle: Text('${p['cargo'] ?? ''} • ${p['setor'] ?? ''}'),
                    value: selected.contains((p['id'] as num).toInt()),
                    onChanged: (v) => setState(() {
                      final id = (p['id'] as num).toInt();
                      if (v == true) {
                        selected.add(id);
                      } else {
                        selected.remove(id);
                      }
                    }),
                  ),
                if (filtered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Nenhum funcionário encontrado.'),
                  ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: () => Navigator.pop(context, selected),
                child: Text('Confirmar seleção (${selected.length})'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
