import 'employee_management_dialogs.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'history_page.dart';
import 'notifications_page.dart';
import 'compliance_overview.dart';
import 'admin_dashboard.dart';
import 'employee_selection.dart';
import 'turma_edit_page.dart';
import 'main.dart' show PortalPage;

const _blue = Color(0xff003d6c);

class AdminPage extends StatefulWidget {
  const AdminPage({
    super.key,
    required this.api,
    required this.name,
    required this.onExit,
  });
  final PortalApi api;
  final String name;
  final VoidCallback onExit;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  static const resources = [
    'inicio',
    'epis',
    'treinamentos',
    'nrs',
    'funcionarios',
    'meus-epis',
    'meus-treinamentos',
  ];
  static const titles = [
    'Início',
    'EPIs',
    'Treinamentos',
    'NRs',
    'Funcionários',
    'Meus EPIs',
    'Meus Treinamentos',
  ];
  int selected = 0;
  bool signingOut = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('MAR | ${titles[selected]}'),
      backgroundColor: _blue,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          tooltip: 'Notificações',
          icon: const Icon(Icons.notifications_outlined),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => NotificationsPage(api: widget.api),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Sair',
          icon: const Icon(Icons.logout),
          onPressed: signingOut
              ? null
              : () async {
                  setState(() => signingOut = true);
                  try {
                    await widget.api.logout();
                  } catch (_) {
                    /* A sessão local é encerrada mesmo sem rede. */
                  }
                  if (mounted) widget.onExit();
                },
        ),
      ],
    ),
    body: SafeArea(
      child: selected == 0
          ? ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Image.asset('assets/logo-mar.png', height: 90),
                const SizedBox(height: 12),
                Text(
                  'Olá, ${widget.name}',
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(color: _blue, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                AdminDashboard(api: widget.api),
                ComplianceOverview(api: widget.api),
                const SizedBox(height: 20),
                const Text('Prevenção hoje e segurança para o amanhã.'),
              ],
            )
          : selected >= 5
          ? PortalPage(
              key: ValueKey(selected),
              api: widget.api,
              name: widget.name,
              training: selected == 6,
              onExit: widget.onExit,
            )
          : AdminList(
              key: ValueKey(selected),
              api: widget.api,
              resource: resources[selected],
              onExit: widget.onExit,
              onNavigate: (index) => setState(() => selected = index),
            ),
    ),
    drawer: Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            const DrawerHeader(child: Text('MAR')),
            for (var i = 0; i < titles.length; i++)
              ListTile(
                leading: Icon(
                  [
                    Icons.home_outlined,
                    Icons.health_and_safety_outlined,
                    Icons.school_outlined,
                    Icons.library_books_outlined,
                    Icons.people_outline,
                    Icons.shield_outlined,
                    Icons.school,
                  ][i],
                ),
                title: Text(titles[i]),
                selected: selected == i,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => selected = i);
                },
              ),
          ],
        ),
      ),
    ),
  );
}

class AdminList extends StatefulWidget {
  const AdminList({
    super.key,
    required this.api,
    required this.resource,
    required this.onExit,
    this.onNavigate,
  });
  final PortalApi api;
  final String resource;
  final VoidCallback onExit;
  final ValueChanged<int>? onNavigate;

  @override
  State<AdminList> createState() => _AdminListState();
}

class _AdminListState extends State<AdminList> {
  late Future<List<Map<String, dynamic>>> future;
  String search = '';
  bool busy = false;

  String get endpoint =>
      widget.resource == 'treinamentos' ? 'turmas' : widget.resource;
  String get title => switch (widget.resource) {
    'epis' => 'Gerenciar EPIs',
    'nrs' => 'Editar NRs',
    'cas' => 'Configurar aviso prévio',
    'funcionarios' => 'Gerenciar funcionários',
    _ => 'Gerenciar treinamentos',
  };
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    epiPage = 0;
    future = widget.api.adminList(endpoint);
  }

  int epiPageSize = 20;
  int epiPage = 0;

  void refresh() => setState(load);

  Future<void> edit([Map<String, dynamic>? item]) async {
    try {
      List<Map<String, dynamic>> nrs = [];
      List<Map<String, dynamic>> people = [];
      if (widget.resource == 'treinamentos' ||
          widget.resource == 'funcionarios') {
        setState(() => busy = true);
        nrs = ordenarNrs(await widget.api.adminList('nrs'));
        if (widget.resource == 'treinamentos')
          people = await widget.api.adminList('funcionarios');
      }
      if (!mounted) return;
      setState(() => busy = false);
      final result = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AdminForm(
          api: widget.api,
          resource: endpoint,
          item: item,
          nrs: nrs,
          people: people,
        ),
      );
      if (result == true && mounted) refresh();
    } on PortalError catch (error) {
      if (!mounted) return;
      setState(() => busy = false);
      if (error.status == 401) {
        widget.onExit();
        return;
      }
      showMessage('Não foi possível carregar os dados necessários.');
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        showMessage('Não foi possível conectar ao serviço.');
      }
    }
  }

  void showMessage(String value) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));

  Future<void> abrirSituacao(Map<String, dynamic> item) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EmployeeStatusDialog(api: widget.api, employee: item),
    );
    if (result == true && mounted) refresh();
  }

  Future<void> abrirFuncionariosNr(Map<String, dynamic> nr) async {
    setState(() => busy = true);
    try {
      final ids = await widget.api.nrFuncionarios((nr['id'] as num).toInt());
      final people = await widget.api.adminList('funcionarios');
      if (!mounted) return;
      setState(() => busy = false);
      await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => NrEmployeesDialog(
          api: widget.api,
          nr: nr,
          people: people,
          original: ids,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        showMessage('Não foi possível carregar os funcionários.');
      }
    }
  }

  Future<void> deleteNr(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir NR?'),
        content: Text('Deseja excluir ${item['nome']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.api.adminDeleteNr((item['id'] as num).toInt());
      if (mounted) {
        showMessage('NR excluída.');
        refresh();
      }
    } on PortalError catch (error) {
      if (!mounted) return;
      if (error.status == 401) {
        widget.onExit();
        return;
      }
      showMessage('Não foi possível excluir a NR; ela pode estar vinculada.');
    } catch (_) {
      if (mounted) showMessage('Não foi possível excluir a NR.');
    }
  }

  Future<void> abrirTurma(
    Map<String, dynamic> item,
    List<Map<String, dynamic>> todos,
  ) async {
    setState(() => busy = true);
    try {
      final dados = await Future.wait([
        widget.api.adminList('nrs'),
        widget.api.adminList('funcionarios'),
      ]);
      if (!mounted) return;
      setState(() => busy = false);
      final salvo = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => TurmaEditPage(
            api: widget.api,
            turma: item,
            participantes: todos.where((p) => p['id'] == item['id']).toList(),
            nrs: ordenarNrs(dados[0]),
            people: dados[1],
            onNavigate: widget.onNavigate == null
                ? null
                : (index) {
                    Navigator.of(context).pop();
                    widget.onNavigate!(index);
                  },
          ),
        ),
      );
      if (salvo == true && mounted) refresh();
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        showMessage('Não foi possível carregar a turma.');
      }
    }
  }

  Future<void> delivery() async {
    setState(() => busy = true);
    try {
      final people = await widget.api.adminList('funcionarios');
      final epis = await widget.api.availableEpis();
      if (!mounted) return;
      setState(() => busy = false);
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AdminForm(
          api: widget.api,
          resource: 'entregas',
          nrs: const [],
          people: people,
          available: epis,
        ),
      );
      if (saved == true && mounted) {
        showMessage('Entrega registrada.');
        refresh();
      }
    } on PortalError catch (error) {
      if (!mounted) return;
      setState(() => busy = false);
      if (error.status == 401) {
        widget.onExit();
        return;
      }
      showMessage('Não foi possível carregar os dados da entrega.');
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        showMessage('Não foi possível carregar os dados da entrega.');
      }
    }
  }

  Future<void> epiOperation(Map<String, dynamic> item, String operation) async {
    List<Map<String, dynamic>> available = [];
    try {
      if (operation == 'substituicao')
        available = await widget.api.availableEpis();
    } on PortalError catch (error) {
      if (!mounted) return;
      if (error.status == 401) {
        widget.onExit();
        return;
      }
      showMessage('Não foi possível carregar os EPIs disponíveis.');
      return;
    } catch (_) {
      if (mounted)
        showMessage('Não foi possível carregar os EPIs disponíveis.');
      return;
    }
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EpiOperationDialog(
        api: widget.api,
        item: item,
        operation: operation,
        available: available,
      ),
    );
    if (saved == true && mounted) {
      showMessage(
        operation == 'descarte'
            ? 'Descarte registrado.'
            : 'Substituição registrada.',
      );
      refresh();
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError &&
          snapshot.error is PortalError &&
          (snapshot.error as PortalError).status == 401) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onExit();
        });
      }
      final items = snapshot.data ?? [];
      final filtered = <Map<String, dynamic>>[];
      final vistos = <Object?>{};
      for (final item in items) {
        final campos = widget.resource == 'treinamentos'
            ? [item['id'], item['nrNome'], item['nrNumero'], item['data']]
            : item.values;
        if (!campos.any(
          (v) => v.toString().toLowerCase().contains(search.toLowerCase()),
        ))
          continue;
        if (widget.resource == 'treinamentos' && !vistos.add(item['id']))
          continue;
        filtered.add(item);
      }
      return RefreshIndicator(
        onRefresh: () async {
          refresh();
          try {
            await future;
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(color: _blue, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              widget.resource == 'treinamentos'
                  ? 'Consulte as turmas, marque presenças e cadastre novas turmas.'
                  : 'Consulte e atualize os registros cadastrados.',
            ),
            const SizedBox(height: 16),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Pesquisar',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() {
                search = value;
                epiPage = 0;
              }),
            ),
            const SizedBox(height: 12),
            if (widget.resource == 'epis' || widget.resource == 'treinamentos')
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.history),
                  label: const Text('Histórico de alterações'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HistoryPage(
                        api: widget.api,
                        areas: widget.resource == 'epis'
                            ? const {'EPI': 'EPIs'}
                            : const {
                                'TURMA': 'Turmas',
                                'TREINAMENTO': 'Treinamentos',
                                'NR': 'NRs',
                              },
                      ),
                    ),
                  ),
                ),
              ),
            if (widget.resource != 'cas' &&
                (widget.resource != 'funcionarios' || widget.api.role == 'ADM'))
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: busy ? null : () => edit(),
                  icon: const Icon(Icons.add),
                  label: Text(
                    widget.resource == 'treinamentos'
                        ? 'Nova turma'
                        : widget.resource == 'epis'
                        ? 'Cadastrar EPIs'
                        : 'Adicionar',
                  ),
                ),
              ),
            if (widget.resource == 'epis')
              TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(
                        title: const Text('Configurar aviso prévio'),
                      ),
                      body: SafeArea(
                        child: AdminList(
                          api: widget.api,
                          resource: 'cas',
                          onExit: widget.onExit,
                        ),
                      ),
                    ),
                  ),
                ),
                icon: const Icon(Icons.notifications_outlined),
                label: const Text('Configurar aviso prévio'),
              ),
            if (widget.resource == 'epis')
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: busy ? null : delivery,
                  icon: const Icon(Icons.assignment_turned_in_outlined),
                  label: const Text('Registrar entrega'),
                ),
              ),
            const SizedBox(height: 12),
            if (snapshot.connectionState != ConnectionState.done || busy)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (snapshot.hasError)
              Column(
                children: [
                  const Text('Não foi possível carregar os dados.'),
                  TextButton(
                    onPressed: refresh,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              )
            else if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('Nenhum registro encontrado.'),
              )
            else
              for (final item
                  in widget.resource == 'epis'
                      ? filtered.skip(epiPage * epiPageSize).take(epiPageSize)
                      : filtered)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: widget.resource == 'treinamentos'
                      ? Card(
                          child: ListTile(
                            title: Text(
                              item['nrNome']?.toString() ?? 'Treinamento',
                            ),
                            subtitle: Text(
                              'Turma #${item['id']} • ${item['data']} • ${item['horario']}',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: busy ? null : () => abrirTurma(item, items),
                          ),
                        )
                      : card(item),
                ),
            if (widget.resource == 'epis' && filtered.isNotEmpty)
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Linhas por página'),
                  DropdownButton<int>(
                    value: epiPageSize,
                    items: [
                      for (final size in [20, 50, 100])
                        DropdownMenuItem(value: size, child: Text('$size')),
                    ],
                    onChanged: (size) {
                      if (size != null)
                        setState(() {
                          epiPageSize = size;
                          epiPage = 0;
                        });
                    },
                  ),
                  IconButton(
                    tooltip: 'Anterior',
                    onPressed: epiPage == 0
                        ? null
                        : () => setState(() => epiPage--),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('Página ${epiPage + 1}'),
                  IconButton(
                    tooltip: 'Próxima',
                    onPressed: (epiPage + 1) * epiPageSize >= filtered.length
                        ? null
                        : () => setState(() => epiPage++),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        ),
      );
    },
  );

  Widget card(Map<String, dynamic> item) {
    final isTraining = widget.resource == 'treinamentos';
    final name = isTraining
        ? (item['nrNome'] ?? 'Treinamento')
        : (item['nome'] ?? 'Registro');
    final detail = switch (widget.resource) {
      'epis' =>
        'CA ${item['ca']} • Lote ${item['lote']} • Validade ${item['vencimento']}',
      'nrs' =>
        'NR ${item['numero']} • Validade: ${item['validadeMeses'] == null ? 'sem vencimento' : '${item['validadeMeses']} meses'} • ${item['diasAviso'] ?? 30} dias de aviso',
      'funcionarios' =>
        '${item['cargo'] ?? ''} • ${item['setor'] ?? ''} • ${item['status'] ?? ''}',
      'cas' => 'CA ${item['ca']} • ${item['diasAviso']} dias de aviso',
      _ =>
        'Turma #${item['id']} • ${item['data']} • ${item['funcionario'] ?? ''}',
    };
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name.toString(),
              style: const TextStyle(color: _blue, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(detail),
            if (!isTraining)
              Wrap(
                spacing: 8,
                children: [
                  if (widget.resource != 'funcionarios' ||
                      widget.api.role == 'ADM')
                    TextButton.icon(
                      onPressed: () => edit(item),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Editar'),
                    ),
                  if (widget.resource == 'funcionarios' &&
                      widget.api.role == 'ADM')
                    TextButton.icon(
                      onPressed: () => showDialog<void>(
                        context: context,
                        barrierDismissible: false,
                        builder: (_) =>
                            PasswordDialog(api: widget.api, employee: item),
                      ),
                      icon: const Icon(Icons.lock_outline),
                      label: const Text('Definir senha'),
                    ),
                  if (widget.resource == 'funcionarios' &&
                      widget.api.role == 'ADM')
                    TextButton.icon(
                      onPressed: busy ? null : () => abrirSituacao(item),
                      icon: const Icon(Icons.tune),
                      label: const Text('Alterar situação'),
                    ),
                  if (widget.resource == 'nrs')
                    TextButton.icon(
                      onPressed: busy ? null : () => abrirFuncionariosNr(item),
                      icon: const Icon(Icons.people_outline),
                      label: const Text('Funcionários'),
                    ),
                  if (widget.resource == 'nrs')
                    TextButton.icon(
                      onPressed: () => deleteNr(item),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Excluir'),
                    ),
                  if (widget.resource == 'epis' && item['dataDescarte'] == null)
                    TextButton(
                      onPressed: () => epiOperation(item, 'descarte'),
                      child: const Text('Descartar'),
                    ),
                  if (widget.resource == 'epis' &&
                      item['dataDescarte'] == null &&
                      item['substituido'] != true &&
                      (item['funcionarios'] as List? ?? []).isNotEmpty)
                    TextButton(
                      onPressed: () => epiOperation(item, 'substituicao'),
                      child: const Text('Substituir'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class PasswordDialog extends StatefulWidget {
  const PasswordDialog({super.key, required this.api, required this.employee});
  final PortalApi api;
  final Map<String, dynamic> employee;
  @override
  State<PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<PasswordDialog> {
  final password = TextEditingController();
  final confirm = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    if (password.text.length < 8 ||
        password.text.length > 72 ||
        password.text != confirm.text) {
      setState(() => error = 'Use de 8 a 72 caracteres e confirme a senha.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.definePassword(
        (widget.employee['id'] as num).toInt(),
        password.text,
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error = 'Não foi possível definir a senha.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: const Text('Definir senha'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'A senha de ${widget.employee['nome']} será alterada e as sessões anteriores serão encerradas.',
            ),
            TextField(
              controller: password,
              obscureText: true,
              enabled: !busy,
              maxLength: 72,
              decoration: const InputDecoration(labelText: 'Nova senha'),
            ),
            TextField(
              controller: confirm,
              obscureText: true,
              enabled: !busy,
              maxLength: 72,
              decoration: const InputDecoration(labelText: 'Confirmar senha'),
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Salvando...' : 'Definir senha'),
        ),
      ],
    ),
  );
}

class AdminForm extends StatefulWidget {
  const AdminForm({
    super.key,
    required this.api,
    required this.resource,
    this.item,
    required this.nrs,
    required this.people,
    this.available = const [],
  });
  final PortalApi api;
  final String resource;
  final Map<String, dynamic>? item;
  final List<Map<String, dynamic>> nrs;
  final List<Map<String, dynamic>> people;
  final List<Map<String, dynamic>> available;
  @override
  State<AdminForm> createState() => _AdminFormState();
}

class _AdminFormState extends State<AdminForm> {
  final key = GlobalKey<FormState>();
  final fields = <String, TextEditingController>{};
  final nrNames = <String>{};
  final peopleIds = <int>{};
  final epiIds = <int>{};
  Uint8List? ficha;
  String? fichaNome;
  int? nrId;
  String status = 'At';
  String role = 'field';
  bool busy = false;
  String? error;
  bool get editing => widget.item != null;
  List<Map<String, dynamic>> cas = [];
  bool carregandoCas = false;
  bool erroCas = false;
  bool nomeAssociadoAoCa = false;
  bool get caExistente =>
      cas.any((c) => c['ca'] == int.tryParse(fields['ca']!.text.trim()));

  void atualizarCa() {
    final ca = int.tryParse(fields['ca']!.text.trim());
    final encontrados = cas.where((c) => c['ca'] == ca);
    setState(() {
      if (encontrados.isNotEmpty) {
        fields['nome']!.text = encontrados.first['nome']?.toString() ?? '';
        nomeAssociadoAoCa = true;
      } else if (nomeAssociadoAoCa) {
        fields['nome']!.clear();
        nomeAssociadoAoCa = false;
      }
    });
  }

  Future<void> carregarCas() async {
    setState(() {
      carregandoCas = true;
      erroCas = false;
    });
    try {
      final resultado = await widget.api.adminList('cas');
      if (!mounted) return;
      setState(() {
        cas = resultado;
        carregandoCas = false;
      });
      atualizarCa();
    } catch (_) {
      if (mounted)
        setState(() {
          carregandoCas = false;
          erroCas = true;
        });
    }
  }

  Future<void> selecionarFuncionarios() async {
    final ids = await Navigator.of(context).push<Set<int>>(
      MaterialPageRoute(
        builder: (_) =>
            EmployeeSelectionPage(people: widget.people, selected: peopleIds),
      ),
    );
    if (ids != null && mounted)
      setState(() {
        peopleIds
          ..clear()
          ..addAll(ids);
      });
  }

  Future<void> selecionarFicha() async {
    try {
      final file = await const MethodChannel('br.com.mar/documentos')
          .invokeMapMethod<String, dynamic>('pickPdf');
      if (!mounted || file == null) return;
      final bytes = file['bytes'];
      if (bytes is! Uint8List ||
          bytes.length > 5 * 1024 * 1024 ||
          bytes.length < 5)
        throw const FormatException();
      setState(() {
        ficha = bytes;
        fichaNome = (file['name'] as String?) ?? 'ficha.pdf';
        error = null;
      });
    } catch (_) {
      if (mounted)
        setState(
          () => error = 'Não foi possível selecionar o PDF de até 5 MB.',
        );
    }
  }

  @override
  void initState() {
    super.initState();
    final i = widget.item ?? {};
    for (final name in [
      'id',
      'numero',
      'diasAviso',
      'nome',
      'ca',
      'lote',
      'vencimento',
      'quantidade',
      'validadeMeses',
      'cpf',
      'cargo',
      'setor',
      'email',
      'data',
      'horario',
    ]) {
      fields[name] = TextEditingController(text: i[name]?.toString() ?? '');
    }
    if (widget.resource == 'nrs' && fields['diasAviso']!.text.isEmpty)
      fields['diasAviso']!.text = '30';
    if (widget.resource == 'epis') {
      fields['quantidade']!.text = '1';
      fields['ca']!.addListener(atualizarCa);
      carregarCas();
    }
    status = (i['status'] ?? 'At').toString();
    role = (i['permissoes'] ?? 'field').toString();
    nrNames.addAll((i['nRs'] as List? ?? []).map((e) => e.toString()));
    nrId = (i['nrId'] as num?)?.toInt();
    if (!editing) {
      fields['data']!.text = DateTime.now().toIso8601String().substring(0, 10);
      fields['horario']!.text = '08:00';
    } else if (widget.resource == 'turmas' &&
        fields['horario']!.text.length >= 5) {
      fields['horario']!.text = fields['horario']!.text.substring(0, 5);
    }
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget textField(
    String name,
    String label, {
    bool required = true,
    bool number = false,
    bool date = false,
    bool enabled = true,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: fields[name],
      enabled: enabled && !busy,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        hintText: date ? 'AAAA-MM-DD' : null,
      ),
      validator: (value) {
        final v = (value ?? '').trim();
        if (required && v.isEmpty) return 'Informe $label.';
        if (v.isNotEmpty &&
            number &&
            num.tryParse(v.replaceAll(',', '.')) == null)
          return 'Informe um número válido.';
        if (v.isNotEmpty &&
            date &&
            (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v) ||
                DateTime.tryParse(v) == null))
          return 'Use AAAA-MM-DD.';
        return null;
      },
    ),
  );

  Future<void> save() async {
    if (busy ||
        (widget.resource == 'epis' && (carregandoCas || erroCas)) ||
        !key.currentState!.validate())
      return;
    final f = (String name) => fields[name]!.text.trim();
    final quantidade = widget.resource == 'epis' && !editing
        ? int.tryParse(f('quantidade'))
        : 1;
    if (quantidade == null || quantidade < 1 || quantidade > 1000) {
      setState(() => error = 'Informe uma quantidade inteira entre 1 e 1000.');
      return;
    }
    final Map<String, dynamic> data;
    if (widget.resource == 'epis') {
      final linked = (widget.item?['funcionarios'] as List? ?? [])
          .map((e) => (e as Map)['id'])
          .toList();
      data = {
        'nome': f('nome'),
        'ca': int.tryParse(f('ca')),
        'lote': f('lote'),
        'vencimento': f('vencimento'),
        'substituido': widget.item?['substituido'] == true,
        'funcionarioIds': linked,
      };
      if (data['ca'] == null || (data['ca'] as int) <= 0) {
        setState(() => error = 'Informe um CA inteiro positivo.');
        return;
      }
    } else if (widget.resource == 'nrs') {
      final n = int.tryParse(f('numero'));
      final validity = f('validadeMeses').isEmpty
          ? null
          : double.tryParse(f('validadeMeses').replaceAll(',', '.'));
      if (n == null || n < 0 || (validity != null && validity <= 0)) {
        setState(() => error = 'Confira o número e a validade da NR.');
        return;
      }
      final dias = int.tryParse(f('diasAviso'));
      if (dias == null || dias < 0) {
        setState(() => error = 'Informe dias de aviso válidos.');
        return;
      }
      data = {
        'numero': n,
        'nome': f('nome'),
        'validadeMeses': validity,
        'diasAviso': dias,
      };
    } else if (widget.resource == 'cas') {
      final ca = int.tryParse(f('ca'));
      final dias = int.tryParse(f('diasAviso'));
      if (ca == null || ca <= 0 || dias == null || dias <= 0) {
        setState(() => error = 'Confira o CA e os dias de aviso.');
        return;
      }
      data = {'ca': ca, 'nome': f('nome'), 'diasAviso': dias};
    } else if (widget.resource == 'funcionarios') {
      final cpf = f('cpf').replaceAll(RegExp(r'\D'), '');
      if (cpf.length != 11) {
        setState(() => error = 'Informe um CPF com 11 dígitos.');
        return;
      }
      data = {
        'nome': f('nome'),
        'cpf': cpf,
        'cargo': f('cargo'),
        'setor': f('setor'),
        'email': f('email').isEmpty ? null : f('email'),
        'status': status,
        'permissoes': role,
        'nRs': nrNames.toList(),
      };
    } else if (widget.resource == 'turmas') {
      if (nrId == null ||
          (!editing && peopleIds.isEmpty) ||
          !RegExp(r'^\d{2}:\d{2}$').hasMatch(f('horario'))) {
        setState(
          () => error = 'Selecione a NR, funcionários e horário válido.',
        );
        return;
      }
      data = {
        'nrId': nrId,
        'data': f('data'),
        'horario': f('horario'),
        if (!editing) 'funcionarioIds': peopleIds.toList(),
      };
    } else {
      if (peopleIds.length != 1 || epiIds.isEmpty) {
        setState(() => error = 'Selecione um funcionário e ao menos um EPI.');
        return;
      }
      data = {
        'funcionarioId': peopleIds.single,
        'dataEntrega': f('data'),
        'epiIds': epiIds.toList(),
      };
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.resource == 'epis' && !editing) {
        data.remove('funcionarioIds');
        await widget.api.adminSave('epis/bulk', {
          'epis': List.generate(quantidade, (_) => data),
        });
      } else {
        await widget.api.adminSave(
          widget.resource,
          data,
          id: editing ? (widget.item!['id'] as num).toInt() : null,
          pdf: widget.resource == 'entregas' ? ficha : null,
          pdfName: fichaNome,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error =
              'Não foi possível salvar. Confira os dados e tente novamente.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text(
        editing
            ? 'Editar registro'
            : widget.resource == 'turmas'
            ? 'Nova turma'
            : 'Novo registro',
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.resource == 'epis') ...[
                  textField('ca', 'CA', number: true),
                  if (carregandoCas) const Text('Consultando CAs...'),
                  if (erroCas)
                    TextButton(
                      onPressed: carregarCas,
                      child: const Text(
                        'Não foi possível consultar os CAs. Tentar novamente',
                      ),
                    ),
                  textField(
                    'nome',
                    'Nome do EPI',
                    enabled: !caExistente && !carregandoCas && !erroCas,
                  ),
                  if (caExistente)
                    const Text('Nome preenchido pelo CA cadastrado.'),
                  textField('lote', 'Lote'),
                  textField('vencimento', 'Validade', date: true),
                  if (!editing) ...[
                    textField(
                      'quantidade',
                      'Quantidade recebida',
                      number: true,
                    ),
                  ],
                ],
                if (widget.resource == 'cas') ...[
                  textField('ca', 'CA', number: true, enabled: false),
                  textField('nome', 'Nome do EPI'),
                  textField('diasAviso', 'Dias de aviso', number: true),
                ],
                if (widget.resource == 'nrs') ...[
                  textField('numero', 'Número da NR', number: true),
                  textField('nome', 'Nome da NR'),
                  textField('diasAviso', 'Dias de aviso prévio', number: true),
                  textField(
                    'validadeMeses',
                    'Validade em meses',
                    number: true,
                    required: false,
                  ),
                ],
                if (widget.resource == 'funcionarios') ...[
                  textField('nome', 'Nome'),
                  textField('cpf', 'CPF'),
                  textField('cargo', 'Cargo', required: false),
                  textField('setor', 'Setor', required: false),
                  textField('email', 'E-mail', required: false),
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
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'Perfil'),
                    items: const [
                      DropdownMenuItem(
                        value: 'field',
                        child: Text('Funcionário'),
                      ),
                      DropdownMenuItem(value: 'tst', child: Text('TST')),
                      DropdownMenuItem(value: 'rh', child: Text('RH')),
                      DropdownMenuItem(
                        value: 'gerencia',
                        child: Text('Gerência'),
                      ),
                      DropdownMenuItem(
                        value: 'ADM',
                        child: Text('Administrador'),
                      ),
                    ],
                    onChanged: busy ? null : (v) => setState(() => role = v!),
                  ),
                  const SizedBox(height: 12),
                  const Text('NRs vinculadas'),
                  for (final n in ordenarNrs(widget.nrs))
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(n['nome'].toString()),
                      value: nrNames.contains(n['nome']),
                      onChanged: busy
                          ? null
                          : (v) => setState(() {
                              if (v == true) {
                                nrNames.add(n['nome'].toString());
                              } else {
                                nrNames.remove(n['nome'].toString());
                              }
                            }),
                    ),
                ],
                if (widget.resource == 'turmas') ...[
                  DropdownButtonFormField<int>(
                    initialValue: nrId,
                    decoration: const InputDecoration(labelText: 'NR'),
                    isExpanded: true,
                    items: [
                      for (final n in ordenarNrs(widget.nrs))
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
                  textField('data', 'Data', date: true),
                  textField('horario', 'Horário (HH:MM)'),
                  if (!editing)
                    TextButton.icon(
                      onPressed: busy ? null : selecionarFuncionarios,
                      icon: const Icon(Icons.person_add_alt_1),
                      label: Text(
                        'Adicionar funcionários (${peopleIds.length})',
                      ),
                    ),
                ],
                if (widget.resource == 'entregas') ...[
                  textField('data', 'Data da entrega', date: true),
                  TextButton.icon(
                    onPressed: busy ? null : selecionarFicha,
                    icon: const Icon(Icons.attach_file),
                    label: const Text(
                      'Selecionar ficha PDF (opcional, até 5 MB)',
                    ),
                  ),
                  if (fichaNome != null)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            fichaNome!,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remover ficha',
                          onPressed: busy
                              ? null
                              : () => setState(() {
                                  ficha = null;
                                  fichaNome = null;
                                }),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  const Text('Funcionário'),
                  for (final f in widget.people.where(
                    (f) => f['status'] == 'At' || f['status'] == 'Af',
                  ))
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(f['nome'].toString()),
                      value: peopleIds.contains((f['id'] as num).toInt()),
                      onChanged: busy
                          ? null
                          : (v) => setState(() {
                              peopleIds.clear();
                              if (v == true)
                                peopleIds.add((f['id'] as num).toInt());
                            }),
                    ),
                  const SizedBox(height: 12),
                  const Text('EPIs disponíveis'),
                  if (widget.available.isEmpty)
                    const Text('Nenhum EPI disponível para entrega.'),
                  for (final e in widget.available)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${e['nome']} • CA ${e['ca']} • #${e['id']}'),
                      value: epiIds.contains((e['id'] as num).toInt()),
                      onChanged: busy
                          ? null
                          : (v) => setState(() {
                              final id = (e['id'] as num).toInt();
                              if (v == true) {
                                epiIds.add(id);
                              } else {
                                epiIds.remove(id);
                              }
                            }),
                    ),
                ],
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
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

class EpiOperationDialog extends StatefulWidget {
  const EpiOperationDialog({
    super.key,
    required this.api,
    required this.item,
    required this.operation,
    required this.available,
  });
  final PortalApi api;
  final Map<String, dynamic> item;
  final String operation;
  final List<Map<String, dynamic>> available;
  @override
  State<EpiOperationDialog> createState() => _EpiOperationDialogState();
}

class _EpiOperationDialogState extends State<EpiOperationDialog> {
  final form = GlobalKey<FormState>();
  final motivo = TextEditingController();
  final data = TextEditingController(
    text: DateTime.now().toIso8601String().substring(0, 10),
  );
  int? novoId;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    motivo.dispose();
    data.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    if (widget.operation == 'substituicao' && novoId == null) {
      setState(() => error = 'Selecione o novo EPI.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.epiOperation(
        (widget.item['id'] as num).toInt(),
        widget.operation,
        {
          'motivo': motivo.text.trim(),
          'data': data.text.trim(),
          if (novoId != null) 'novoEpiId': novoId,
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error = 'Não foi possível registrar a operação. Confira os dados.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text(
        widget.operation == 'descarte' ? 'Descartar EPI' : 'Substituir EPI',
      ),
      content: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.item['nome'].toString()),
              if (widget.operation == 'substituicao')
                DropdownButtonFormField<int>(
                  initialValue: novoId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Novo EPI'),
                  items: [
                    for (final e in widget.available)
                      DropdownMenuItem(
                        value: (e['id'] as num).toInt(),
                        child: Text(
                          '${e['nome']} • #${e['id']}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: busy ? null : (v) => setState(() => novoId = v),
                ),
              TextFormField(
                controller: motivo,
                enabled: !busy,
                maxLength: 2000,
                decoration: const InputDecoration(labelText: 'Motivo'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Informe o motivo.' : null,
              ),
              TextFormField(
                controller: data,
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText: 'Data (AAAA-MM-DD)',
                ),
                validator: (v) =>
                    RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v ?? '') &&
                        DateTime.tryParse(v!) != null
                    ? null
                    : 'Informe uma data válida.',
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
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
          child: Text(busy ? 'Salvando...' : 'Confirmar'),
        ),
      ],
    ),
  );
}

List<Map<String, dynamic>> ordenarNrs(List<Map<String, dynamic>> items) =>
    [...items]..sort((a, b) => chaveNr(a).compareTo(chaveNr(b)));

String chaveNr(Map<String, dynamic> nr) {
  final nome = (nr['nome'] ?? '').toString().toLowerCase();
  const grupos = ['áàãâä', 'éèêë', 'íìîï', 'óòõôö', 'úùûü', 'ç'];
  var chave = nome;
  for (var i = 0; i < grupos.length; i++) {
    chave = chave.replaceAll(RegExp('[${grupos[i]}]'), 'aeiouc'[i]);
  }
  return chave;
}
