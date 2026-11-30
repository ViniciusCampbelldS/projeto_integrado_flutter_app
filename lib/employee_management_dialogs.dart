import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'employee_selection.dart';

class EmployeeStatusDialog extends StatefulWidget {
  const EmployeeStatusDialog({
    super.key,
    required this.api,
    required this.employee,
  });
  final PortalApi api;
  final Map<String, dynamic> employee;
  @override
  State<EmployeeStatusDialog> createState() => _EmployeeStatusDialogState();
}

class _EmployeeStatusDialogState extends State<EmployeeStatusDialog> {
  late String status;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    status = widget.employee['status']?.toString() ?? 'At';
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.alterarSituacao(
        (widget.employee['id'] as num).toInt(),
        status,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error = 'Não foi possível alterar a situação.';
        });
    }
  }

  Future<void> remove() async {
    final confirm = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteEmployeeDialog(
        name: widget.employee['nome']?.toString() ?? 'funcionário',
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.excluirFuncionario(
        (widget.employee['id'] as num).toInt(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error = 'Não foi possível excluir o funcionário.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: const Text('Alterar situação'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.employee['nome']?.toString() ?? ''),
          DropdownButtonFormField<String>(
            initialValue: status,
            decoration: const InputDecoration(labelText: 'Situação'),
            items: const [
              DropdownMenuItem(value: 'At', child: Text('Ativo')),
              DropdownMenuItem(value: 'Af', child: Text('Afastado')),
              DropdownMenuItem(value: 'In', child: Text('Inativo')),
            ],
            onChanged: busy ? null : (v) => setState(() => status = v!),
          ),
          TextButton.icon(
            onPressed: busy ? null : remove,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Excluir funcionário'),
          ),
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.red)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Salvando...' : 'Salvar'),
        ),
      ],
    ),
  );
}

class DeleteEmployeeDialog extends StatefulWidget {
  const DeleteEmployeeDialog({super.key, required this.name});
  final String name;
  @override
  State<DeleteEmployeeDialog> createState() => _DeleteEmployeeDialogState();
}

class _DeleteEmployeeDialogState extends State<DeleteEmployeeDialog> {
  int seconds = 3;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => seconds--);
      if (seconds <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Excluir funcionário?'),
    content: Text(
      'Recomendamos alterar a situação de ${widget.name} para inativo, preservando seu histórico.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: seconds > 0 ? null : () => Navigator.pop(context, true),
        child: Text(
          seconds > 0
              ? 'Confirmar exclusão (${seconds}s)'
              : 'Confirmar exclusão',
        ),
      ),
    ],
  );
}

class NrEmployeesDialog extends StatefulWidget {
  const NrEmployeesDialog({
    super.key,
    required this.api,
    required this.nr,
    required this.people,
    required this.original,
  });
  final PortalApi api;
  final Map<String, dynamic> nr;
  final List<Map<String, dynamic>> people;
  final List<int> original;
  @override
  State<NrEmployeesDialog> createState() => _NrEmployeesDialogState();
}

class _NrEmployeesDialogState extends State<NrEmployeesDialog> {
  late Set<int> ids;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    ids = widget.original.toSet();
  }

  Future<void> add() async {
    final result = await Navigator.push<Set<int>>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            EmployeeSelectionPage(people: widget.people, selected: ids),
      ),
    );
    if (mounted && result != null) setState(() => ids = result);
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.salvarNrFuncionarios(
        (widget.nr['id'] as num).toInt(),
        ids.toList(),
        widget.original,
      );
      if (mounted) Navigator.pop(context, true);
    } on PortalError catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = e.status == 409
              ? 'Os vínculos mudaram. Cancele e abra novamente.'
              : 'Não foi possível salvar os vínculos.';
        });
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error = 'Não foi possível salvar os vínculos.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text('Funcionários — NR ${widget.nr['numero']}'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final p in widget.people.where(
                (p) => ids.contains((p['id'] as num).toInt()),
              ))
                ListTile(
                  title: Text(p['nome']?.toString() ?? '—'),
                  trailing: IconButton(
                    tooltip: 'Desvincular',
                    icon: const Icon(Icons.person_remove_outlined),
                    onPressed: busy
                        ? null
                        : () => setState(
                            () => ids.remove((p['id'] as num).toInt()),
                          ),
                  ),
                ),
              if (ids.isEmpty) const Text('Nenhum funcionário vinculado.'),
              Wrap(
                children: [
                  TextButton(
                    onPressed: busy ? null : add,
                    child: const Text('Adicionar funcionários'),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => setState(ids.clear),
                    child: const Text('Desvincular todos'),
                  ),
                ],
              ),
              if (error != null)
                Text(error!, style: const TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Salvando...' : 'Salvar'),
        ),
      ],
    ),
  );
}
