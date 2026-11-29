import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'employee_selection.dart';

class TurmaEditPage extends StatefulWidget {
  const TurmaEditPage({
    super.key,
    required this.api,
    required this.turma,
    required this.participantes,
    required this.people,
    required this.nrs,
    this.onNavigate,
  });
  final PortalApi api;
  final Map<String, dynamic> turma;
  final List<Map<String, dynamic>> participantes, people, nrs;
  final ValueChanged<int>? onNavigate;
  @override
  State<TurmaEditPage> createState() => _TurmaEditPageState();
}

class _TurmaEditPageState extends State<TurmaEditPage> {
  late int? nrId;
  late final TextEditingController data, horario;
  late final Map<String, dynamic> originalTurma;
  late final List<Map<String, dynamic>> original;
  late List<Map<String, dynamic>> rascunho;
  bool busy = false;
  String? erro;

  @override
  void initState() {
    super.initState();
    nrId = (widget.turma['nrId'] as num?)?.toInt();
    final d = widget.turma['data']?.toString() ?? '';
    final h = widget.turma['horario']?.toString() ?? '';
    data = TextEditingController(text: d);
    horario = TextEditingController(
      text: h.length >= 5 ? h.substring(0, 5) : h,
    );
    originalTurma = {'nrId': nrId, 'data': d, 'horario': h};
    original = [
      for (final p in widget.participantes)
        if (p['funcionarioId'] != null)
          {
            'funcionarioId': (p['funcionarioId'] as num).toInt(),
            'presente': p['presente'] == true,
          },
    ];
    rascunho = [
      for (final p in widget.participantes)
        if (p['funcionarioId'] != null)
          {
            'funcionarioId': (p['funcionarioId'] as num).toInt(),
            'funcionario': p['funcionario']?.toString() ?? '',
            'presente': p['presente'] == true,
          },
    ];
  }

  @override
  void dispose() {
    data.dispose();
    horario.dispose();
    super.dispose();
  }

  Future<void> selecionar() async {
    final ids = await Navigator.push<Set<int>>(
      context,
      MaterialPageRoute(
        builder: (_) => EmployeeSelectionPage(
          people: widget.people,
          selected: rascunho.map((p) => p['funcionarioId'] as int).toSet(),
        ),
      ),
    );
    if (ids == null || !mounted) return;
    final anteriores = {for (final p in rascunho) p['funcionarioId'] as int: p};
    setState(() {
      rascunho = [
        for (final id in ids)
          anteriores[id] ??
              {
                'funcionarioId': id,
                'funcionario':
                    widget.people
                        .where((p) => (p['id'] as num).toInt() == id)
                        .map((p) => p['nome']?.toString() ?? '')
                        .firstOrNull ??
                    '',
                'presente': false,
              },
      ];
    });
  }

  Future<void> salvar() async {
    if (busy) return;
    final d = data.text.trim(), h = horario.text.trim();
    if (nrId == null ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d) ||
        DateTime.tryParse(d) == null ||
        !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(h)) {
      setState(() => erro = 'Informe NR, data e horário válidos.');
      return;
    }
    setState(() {
      busy = true;
      erro = null;
    });
    try {
      await widget.api.salvarTurma((widget.turma['id'] as num).toInt(), {
        'turma': {'nrId': nrId, 'data': d, 'horario': h},
        'originalTurma': originalTurma,
        'original': original,
        'participantes': [
          for (final p in rascunho)
            {'funcionarioId': p['funcionarioId'], 'presente': p['presente']},
        ],
      });
      if (mounted) Navigator.pop(context, true);
    } on PortalError catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          erro = e.status == 409
              ? 'A turma foi alterada por outra pessoa. Volte e abra novamente.'
              : 'Não foi possível salvar as alterações.';
        });
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          erro = 'Não foi possível salvar as alterações.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: Text('Turma #${widget.turma['id']}')),
      drawer: widget.onNavigate == null
          ? null
          : Drawer(
              child: SafeArea(
                child: ListView(
                  children: [
                    const DrawerHeader(child: Text('MAR')),
                    for (final item in [
                      (0, 'Início', Icons.home_outlined),
                      (1, 'EPIs', Icons.health_and_safety_outlined),
                      (2, 'Treinamentos', Icons.school_outlined),
                      (3, 'NRs', Icons.library_books_outlined),
                      (4, 'Funcionários', Icons.people_outline),
                      (5, 'Meus EPIs', Icons.shield_outlined),
                      (6, 'Meus Treinamentos', Icons.school),
                    ])
                      ListTile(
                        leading: Icon(item.$3),
                        title: Text(item.$2),
                        onTap: busy
                            ? null
                            : () {
                                Navigator.pop(context);
                                widget.onNavigate!(item.$1);
                              },
                      ),
                  ],
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          DropdownButtonFormField<int>(
            initialValue: nrId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'NR'),
            items: [
              for (final n in widget.nrs)
                if ((n['id'] as num).toInt() > 0)
                  DropdownMenuItem(
                    value: (n['id'] as num).toInt(),
                    child: Text(
                      n['nome'].toString(),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
            ],
            onChanged: busy ? null : (v) => setState(() => nrId = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: data,
            enabled: !busy,
            decoration: const InputDecoration(
              labelText: 'Data',
              hintText: 'AAAA-MM-DD',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: horario,
            enabled: !busy,
            decoration: const InputDecoration(
              labelText: 'Horário',
              hintText: 'HH:MM',
            ),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: busy ? null : selecionar,
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Adicionar funcionários'),
          ),
          for (final p in rascunho)
            Card(
              child: Row(
                children: [
                  Expanded(
                    child: SwitchListTile(
                      title: Text(p['funcionario'].toString()),
                      subtitle: Text(
                        p['presente'] == true ? 'Presente' : 'Não marcado',
                      ),
                      value: p['presente'] == true,
                      onChanged: busy
                          ? null
                          : (v) => setState(() => p['presente'] = v),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Excluir participante',
                    onPressed: busy
                        ? null
                        : () => setState(() => rascunho.remove(p)),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
          if (rascunho.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Turma sem participantes.'),
            ),
          if (erro != null)
            Text(erro!, style: TextStyle(color: Colors.red.shade800)),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: busy ? null : salvar,
            child: Text(busy ? 'Salvando...' : 'Salvar alterações'),
          ),
        ],
      ),
    ),
  );
}
