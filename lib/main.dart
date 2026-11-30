import 'dart:math' show sqrt2;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kReleaseMode, defaultTargetPlatform, TargetPlatform;

import 'api.dart';
import 'history_page.dart';
import 'notifications_page.dart';
import 'admin_page.dart';
import 'recovery_dialog.dart';
import 'compliance_overview.dart';

const blue = Color(0xff003d6c);
const orange = Color(0xffe27425);
const background = Color(0xfff3f7fa);
const line = Color(0xffdce5ec);
const documents = MethodChannel('br.com.mar/documentos');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const configuredUrl = String.fromEnvironment(
    'MAR_API_URL',
  );
  final url = configuredUrl.isNotEmpty
      ? configuredUrl
      : kReleaseMode
          ? 'https://tst-app-backend.onrender.com/api/'
          : defaultTargetPlatform == TargetPlatform.android
              ? 'http://10.0.2.2:8080/api/'
              : 'http://127.0.0.1:8080/api/';
  runApp(
    MarApp(
      api: PortalApi(Uri.parse(url.endsWith('/') ? url : '$url/')),
      showStartup: true,
    ),
  );
}

class MarApp extends StatefulWidget {
  const MarApp({super.key, required this.api, this.showStartup = false});
  final bool showStartup;
  final PortalApi api;

  @override
  State<MarApp> createState() => _MarAppState();
}

class _MarAppState extends State<MarApp> {
  String? name;
  late bool opening;

  @override
  void initState() {
    super.initState();
    opening = widget.showStartup;
    if (!opening) return;
    widget.api.warmUp();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // The GIF has 16 frames at 310 ms each. Keep the startup screen for one cycle.
      await Future<void>.delayed(const Duration(milliseconds: 5200));
      if (mounted) setState(() => opening = false);
    });
  }

  void endSession() => setState(() {
    widget.api.token = null;
    widget.api.role = null;
    name = null;
  });

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MAR',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: blue)
          .copyWith(primary: blue, secondary: orange),
      scaffoldBackgroundColor: background,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: opening
        ? const WaveLoading()
        : name == null
        ? LoginPage(
            api: widget.api,
            onLogin: (value) => setState(() => name = value),
          )
        : ['ADM', 'tst'].contains(widget.api.role)
        ? AdminPage(api: widget.api, name: name!, onExit: endSession)
        : EmployeePage(api: widget.api, name: name!, onExit: endSession),
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.api, required this.onLogin});
  final PortalApi api;
  final ValueChanged<String> onLogin;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final form = GlobalKey<FormState>();
  final cpf = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    cpf.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> signIn() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final name = await widget.api.login(cpf.text.trim(), password.text);
      if (mounted) widget.onLogin(name);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => error = switch (e) {
          PortalError(status: 403) =>
            'Seu perfil não tem acesso ao aplicativo.',
          PortalError(status: 400 || 401) => 'Confira seu CPF e sua senha.',
          PortalError(status: 429) =>
            'Muitas tentativas. Aguarde e tente novamente.',
          PortalUnavailable() => 'Não foi possível conectar à API do app. Confira a conexão e tente novamente.',
          PortalError(status: >= 500) => 'O serviço de login está indisponível. Tente novamente em instantes.',
          _ => 'Não foi possível entrar. Tente novamente.',
        },
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => busy
      ? const WaveLoading()
      : Scaffold(
          appBar: AppBar(
            title: const Text('MAR'),
            backgroundColor: blue,
            foregroundColor: Colors.white,
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Panel(
                    child: AutofillGroup(
                      child: Form(
                        key: form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Image.asset(
                              'assets/logo-mar.png',
                              height: 56,
                              fit: BoxFit.contain,
                              semanticLabel: 'MAR Metalúrgica',
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Portal do funcionário',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 20),
                            TextFormField(
                              controller: cpf,
                              keyboardType: TextInputType.number,
                              autofillHints: const [AutofillHints.username],
                              maxLength: 14,
                              decoration: const InputDecoration(
                                labelText: 'CPF',
                                hintText: '000.000.000-00',
                                counterText: '',
                              ),
                              validator: (value) =>
                                  RegExp(
                                    r'^(?:[0-9]{11}|[0-9]{3}\.[0-9]{3}\.[0-9]{3}-[0-9]{2})$',
                                  ).hasMatch((value ?? '').trim())
                                  ? null
                                  : 'Informe um CPF com 11 dígitos.',
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: password,
                              obscureText: true,
                              maxLength: 72,
                              autofillHints: const [AutofillHints.password],
                              onFieldSubmitted: (_) => signIn(),
                              decoration: const InputDecoration(
                                labelText: 'Senha',
                                counterText: '',
                              ),
                              validator: (value) => (value ?? '').isEmpty
                                  ? 'Informe sua senha.'
                                  : null,
                            ),
                            if (error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    error!,
                                    style: const TextStyle(color: Colors.red),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: busy ? null : signIn,
                              child: Text(busy ? 'Entrando…' : 'Entrar'),
                            ),
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => showDialog<void>(
                                      context: context,
                                      barrierDismissible: false,
                                      builder: (_) =>
                                          RecoveryDialog(api: widget.api),
                                    ),
                              child: const Text('Esqueci minha senha'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
}

class EmployeePage extends StatefulWidget {
  const EmployeePage({
    super.key,
    required this.api,
    required this.name,
    required this.onExit,
  });
  final PortalApi api;
  final String name;
  final VoidCallback onExit;

  @override
  State<EmployeePage> createState() => _EmployeePageState();
}

class _EmployeePageState extends State<EmployeePage> {
  int selected = 0;
  bool signingOut = false;

  void openTab(int tab) => setState(() => selected = tab);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('MAR  |  Portal do funcionário'),
      backgroundColor: blue,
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
                    // A sessão local também termina se a conexão estiver indisponível.
                  }
                  if (mounted) widget.onExit();
                },
        ),
      ],
    ),
    body: SafeArea(
      child: selected == 0
          ? EmployeeHome(api: widget.api, name: widget.name, onOpen: openTab)
          : PortalPage(
              key: ValueKey(selected),
              api: widget.api,
              name: widget.name,
              training: selected == 2,
              onExit: widget.onExit,
            ),
    ),
    drawer: Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            const DrawerHeader(child: Text('MAR')),
            for (final item in [
              (0, 'Início', Icons.home_outlined),
              (1, 'Meus EPIs', Icons.health_and_safety_outlined),
              (2, 'Meus Treinamentos', Icons.school_outlined),
            ])
              ListTile(
                leading: Icon(item.$3),
                title: Text(item.$2),
                selected: selected == item.$1,
                onTap: () {
                  Navigator.pop(context);
                  openTab(item.$1);
                },
              ),
          ],
        ),
      ),
    ),
  );
}

class EmployeeHome extends StatelessWidget {
  const EmployeeHome({
    super.key,
    required this.api,
    required this.name,
    required this.onOpen,
  });

  final PortalApi api;

  final String name;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Image.asset('assets/logo-mar.png', height: 90),
      const SizedBox(height: 12),
      Text(
        'Olá, $name',
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(color: blue, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 20),
      ComplianceOverview(api: api),
      const SizedBox(height: 20),
      shortcut(
        title: 'Meus EPIs',
        subtitle: 'Equipamentos, fichas de entrega e relatos.',
        icon: Icons.health_and_safety_outlined,
        color: blue,
        tab: 1,
      ),
      const SizedBox(height: 12),
      shortcut(
        title: 'Meus treinamentos',
        subtitle: 'Treinamentos, situação e vencimentos.',
        icon: Icons.school_outlined,
        color: orange,
        tab: 2,
      ),
      TextButton.icon(
        icon: const Icon(Icons.history),
        label: const Text('Meu histórico'),
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => HistoryPage(api: api))),
      ),
      const SizedBox(height: 20),
      const Text(
        'Prevenção hoje e segurança para o amanhã.',
        style: TextStyle(color: blue, fontWeight: FontWeight.bold),
      ),
    ],
  );

  Widget shortcut({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required int tab,
  }) => Card(
    color: Colors.white,
    margin: EdgeInsets.zero,
    elevation: 0,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: line),
      borderRadius: BorderRadius.circular(14),
    ),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: .12),
        foregroundColor: color,
        child: Icon(icon),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => onOpen(tab),
    ),
  );
}

class PortalPage extends StatefulWidget {
  const PortalPage({
    super.key,
    required this.api,
    required this.name,
    required this.training,
    required this.onExit,
  });
  final PortalApi api;
  final String name;
  final bool training;
  final VoidCallback onExit;

  @override
  State<PortalPage> createState() => _PortalPageState();
}

class _PortalPageState extends State<PortalPage> {
  late Future<List<Map<String, dynamic>>> records;
  Future<List<Map<String, dynamic>>>? sheets;
  bool savingPdf = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    records = fetch(widget.training ? 'meus-treinamentos' : 'epis');
    if (!widget.training) sheets = fetch('fichas-epi');
  }

  Future<List<Map<String, dynamic>>> fetch(String path) async {
    try {
      return await widget.api.list(path);
    } on PortalError catch (error) {
      if (error.status == 401 && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onExit();
        });
      }
      rethrow;
    }
  }

  Future<void> download(int id) async {
    if (savingPdf) return;
    setState(() => savingPdf = true);
    try {
      final bytes = await widget.api.ficha(id);
      if (!mounted) return;
      final saved = await documents.invokeMethod<bool>('savePdf', {
        'id': id,
        'bytes': bytes,
      });
      if (mounted && saved == true) message('Ficha salva.');
    } on PortalError catch (error) {
      if (!mounted) return;
      if (error.status == 401) {
        widget.onExit();
      } else {
        message('Não foi possível baixar a ficha.');
      }
    } catch (_) {
      if (mounted) message('Não foi possível salvar a ficha.');
    } finally {
      if (mounted) setState(() => savingPdf = false);
    }
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async {
      setState(load);
      await Future.wait([records, if (sheets != null) sheets!])
          .then<void>((_) {}, onError: (Object _) {});
    },
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
      children: [
        Text(
          'Olá, ${widget.name}',
          style: const TextStyle(color: Color(0xff667485)),
        ),
        Text(
          widget.training ? 'Meus treinamentos' : 'Meus EPIs',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: blue, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          widget.training ? 'Consulte suas NRs e acompanhe os vencimentos.' : 'Consulte seus equipamentos, baixe fichas e relate desgaste ou dano.',
        ),
        const SizedBox(height: 20),
        section(
          widget.training ? 'Treinamentos por NR' : 'Equipamentos vinculados',
          records,
          widget.training
              ? 'Nenhum treinamento registrado.'
              : 'Nenhum EPI vinculado.',
          equipmentCard,
        ),
        if (sheets != null) ...[
          const SizedBox(height: 22),
          section(
            'Fichas de entrega',
            sheets!,
            'Nenhuma ficha disponível.',
            (item) => Panel(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.picture_as_pdf_outlined, color: blue),
                title: Text(label(item['nome'], 'Ficha de entrega')),
                subtitle: Text('Entrega em ${dateLabel(item['dataEntrega'])}'),
                trailing: IconButton(
                  tooltip: 'Salvar PDF',
                  icon: const Icon(Icons.download),
                  onPressed: savingPdf
                      ? null
                      : () => download(item['id'] as int),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget section(
    String title,
    Future<List<Map<String, dynamic>>> future,
    String empty,
    Widget Function(Map<String, dynamic>) card,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(color: blue),
      ),
      const SizedBox(height: 8),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Panel(
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Panel(
              child: Column(
                children: [
                  const Text('Não foi possível carregar os dados.'),
                  TextButton(
                    onPressed: () => setState(load),
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            );
          }
          final items = snapshot.requireData;
          if (widget.training) return trainingTables(items);
          if (items.isEmpty) return Panel(child: Text(empty));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: card(item),
                ),
            ],
          );
        },
      ),
    ],
  );

  Widget equipmentCard(Map<String, dynamic> item) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.shield_outlined, color: blue),
          title: Text(label(item['nome'], 'Equipamento')),
          subtitle: Text(
            'CA ${label(item['ca'], '—')}\nEntrega: ${dateLabel(item['dataEntrega'])}\nVencimento: ${dateLabel(item['vencimento'])}\nAviso prévio: ${label(item['diasAviso'], '—')} dias',
          ),
        ),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusBadge(equipmentStatus(item).$1, equipmentStatus(item).$2),
            TextButton.icon(
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Relatar estado'),
              onPressed: () async {
                final sent = await showDialog<bool>(
                  context: context,
                  builder: (_) => ReportDialog(
                    api: widget.api,
                    id: item['id'] as int,
                    title: label(item['nome'], 'EPI'),
                  ),
                );
                if (mounted && sent == true) message('Relato enviado.');
              },
            ),
          ],
        ),
      ],
    ),
  );

  Widget trainingTables(List<Map<String, dynamic>> items) {
    final groups = <Object?, List<Map<String, dynamic>>>{};
    for (final item in items) {
      (groups[item['nrId']] ??= []).add(item);
    }
    final panels = <Widget>[];
    for (final group in groups.values) {
      final nr = group.first;
      final requiredForRole = nr['exigida'] == true;
      final sessions = group.where((item) => item['id'] != null).toList();
      if (!requiredForRole && sessions.isEmpty) continue;
      panels.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${nr['nr']} · ${nr['nome']}',
                  style: const TextStyle(
                    color: blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  requiredForRole
                      ? 'Exigida para sua função'
                      : 'Não exigida para sua função',
                ),
                const SizedBox(height: 8),
                if (sessions.isEmpty)
                  const Text(
                    'Nenhum treinamento registrado para esta NR obrigatória. Informe um funcionário do TST.',
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('Treinamento')),
                        DataColumn(label: Text('Vencimento')),
                        DataColumn(label: Text('Validade')),
                        DataColumn(label: Text('Aviso prévio')),
                        DataColumn(label: Text('Situação')),
                      ],
                      rows: [
                        for (final item in sessions)
                          DataRow(
                            cells: [
                              DataCell(Text(dateLabel(item['data']))),
                              DataCell(Text(dateLabel(item['vencimento']))),
                              DataCell(
                                Text(
                                  item['validadeMeses'] == null
                                      ? 'Sem vencimento'
                                      : '${item['validadeMeses']} meses',
                                ),
                              ),
                              DataCell(Text('${item['diasAviso']} dias')),
                              DataCell(
                                StatusBadge(
                                  trainingStatus(item).$1,
                                  trainingStatus(item).$2,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return panels.isEmpty
        ? const Panel(
            child: Text('Nenhuma NR exigida ou treinamento registrado.'),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: panels,
          );
  }
}

String label(Object? value, String fallback) => value?.toString() ?? fallback;

String dateLabel(Object? value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  if (date == null) return '—';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

(String, Color) equipmentStatus(Map<String, dynamic> item) {
  if (item['substituido'] == true) return ('Substituído', Colors.blueGrey);
  final due = DateTime.tryParse(item['vencimento']?.toString() ?? '');
  if (due == null) return ('Sem vencimento informado', Colors.blueGrey);
  final now = DateTime.now();
  final days = DateTime.utc(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  if (days < 0) return ('Vencido', Colors.red.shade800);
  if (days <= (item['diasAviso'] as num? ?? 30))
    return ('Próximo do vencimento', Colors.brown);
  return ('Em dia', Colors.green.shade800);
}

(String, Color) trainingStatus(Map<String, dynamic> item) {
  if (item['presente'] != true) return ('Não realizado', Colors.blueGrey);
  final due = DateTime.tryParse(item['vencimento']?.toString() ?? '');
  if (due == null) return ('Em dia', Colors.green.shade800);
  final today = DateTime.now();
  final days = DateTime.utc(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  if (days < 0) return ('Vencido', Colors.red.shade800);
  if (days <= (item['diasAviso'] as num? ?? 30))
    return ('Próximo do vencimento', Colors.brown);
  return ('Em dia', Colors.green.shade800);
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: line),
      borderRadius: BorderRadius.circular(14),
    ),
    child: child,
  );
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, this.color, {super.key});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontWeight: FontWeight.w600),
    ),
  );
}

class ReportDialog extends StatefulWidget {
  const ReportDialog({
    super.key,
    required this.api,
    required this.id,
    required this.title,
  });
  final PortalApi api;
  final int id;
  final String title;
  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> {
  static const options = ['Substituição imediata', 'Outro registro'];
  final comment = TextEditingController();
  String status = options.first;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  Future<void> send() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.relato(widget.id, status, comment.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        setState(() {
          busy = false;
          error = 'Não foi possível confirmar o envio do relato.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text('Relatar estado • ${widget.title}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: status,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Situação'),
              items: [
                for (final option in options)
                  DropdownMenuItem(value: option, child: Text(option)),
              ],
              onChanged: busy
                  ? null
                  : (value) {
                      if (value != null) setState(() => status = value);
                    },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: comment,
              maxLength: 4000,
              maxLines: 3,
              enabled: !busy,
              decoration: const InputDecoration(
                labelText: 'Comentário (opcional)',
              ),
            ),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: busy ? null : send,
          child: Text(busy ? 'Enviando…' : 'Enviar'),
        ),
      ],
    ),
  );
}

class WaveLoading extends StatefulWidget {
  const WaveLoading({super.key});

  @override
  State<WaveLoading> createState() => _WaveLoadingState();
}

class _WaveLoadingState extends State<WaveLoading> {
  var dots = 1;

  @override
  void initState() {
    super.initState();
    Future.doWhile(() async {
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return false;
      setState(() => dots = dots % 3 + 1);
      return true;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: CustomPaint(
      painter: const WaveStripes(),
      child: SizedBox.expand(
        child: SafeArea(
          child: Center(
            child: Semantics(
              liveRegion: true,
              label: 'Carregando o MAR${'.' * dots}',
              child: Container(
                padding: const EdgeInsets.all(12),
                color: Colors.white,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: Image.asset(
                      MediaQuery.disableAnimationsOf(context)
                          ? 'assets/logo-mar.png'
                          : 'assets/onda-mar.gif',
                      width: 309,
                      height: 307,
                      fit: BoxFit.scaleDown,
                      excludeFromSemantics: true,
                    )),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Carregando o MAR${'.' * dots}',
                        style: const TextStyle(color: blue, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class WaveStripes extends CustomPainter {
  const WaveStripes();

  @override
  void paint(Canvas canvas, Size size) {
    const colors = [
      orange,
      Color(0xff505050),
      blue,
      Color(0xff505050),
      Color(0xff04679e),
      Color(0xff686868),
      Color(0xff1996d0),
      Color(0xff686868),
      Color(0xfff68d17),
      Color(0xff686868),
    ];
    const colorWidth = 32.0;
    const grayWidth = 32.0;
    const pairWidth = colorWidth + grayWidth;
    final period = (colors.length ~/ 2) * pairWidth;
    final side = period / sqrt2;
    double stop(int i) =>
        ((i ~/ 2) * pairWidth + (i.isOdd ? colorWidth : 0)) / period;
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        for (final color in colors) ...[color, color],
      ],
      stops: [
        for (var i = 0; i < colors.length; i++) ...[stop(i), stop(i + 1)],
      ],
      tileMode: TileMode.repeated,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = gradient.createShader(Rect.fromLTWH(0, 0, side, side)),
    );
  }

  @override
  bool shouldRepaint(covariant WaveStripes oldDelegate) => false;
}
