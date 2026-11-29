import 'package:material_ui/material_ui.dart';

import 'api.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.api});
  final PortalApi api;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late Future<List<({String title, String details, int days})>> future;
  @override
  void initState() {
    super.initState();
    future = load();
  }

  int? days(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return null;
    final now = DateTime.now();
    return DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  Future<List<({String title, String details, int days})>> load() async {
    final admin = widget.api.role == 'ADM' || widget.api.role == 'tst';
    final results = admin
        ? await Future.wait([
            widget.api.adminList('epis'),
            widget.api.adminList('funcionarios'),
            widget.api.situacoes(todos: true),
            widget.api.adminList('cas'),
          ])
        : await Future.wait([widget.api.list('epis'), widget.api.situacoes()]);
    final List<({String title, String details, int days})> notices = [];
    if (admin) {
      final eligible = results[1]
          .where((p) => p['status'] == 'At' || p['status'] == 'Af')
          .map((p) => p['id'])
          .toSet();
      final warnings = {
        for (final ca in results[3])
          ca['ca'].toString(): (ca['diasAviso'] as num?)?.toInt() ?? 30,
      };
      for (final e in results[0]) {
        final persons = (e['funcionarios'] as List? ?? [])
            .where((p) => p is Map && eligible.contains(p['id']))
            .toList();
        if (e['substituido'] == true ||
            e['dataDescarte'] != null ||
            ((e['funcionarios'] as List? ?? []).isNotEmpty && persons.isEmpty))
          continue;
        final d = days(e['vencimento']);
        if (d != null && d <= (warnings[e['ca'].toString()] ?? 30)) {
          notices.add((
            title: 'EPI: ${e['nome'] ?? '—'}',
            details:
                'CA ${e['ca']} • ${persons.map((p) => (p as Map)['nome'] ?? '').join(', ')}',
            days: d,
          ));
        }
      }
    } else {
      for (final e in results[0]) {
        if (e['substituido'] == true) continue;
        final d = days(e['vencimento']);
        if (d != null && d <= ((e['diasAviso'] as num?)?.toInt() ?? 30))
          notices.add((
            title: 'EPI: ${e['nome'] ?? '—'}',
            details: 'CA ${e['ca'] ?? '—'}',
            days: d,
          ));
      }
    }
    for (final t in results[admin ? 2 : 1]) {
      if (t['situacao'] == 'em_dia') continue;
      final d = (t['dias'] as num?)?.toInt();
      notices.add((
        title: 'Treinamento: ${t['nome'] ?? '—'}',
        details: 'NR ${t['numero'] ?? '—'} • ${t['funcionario'] ?? ''}',
        days: d ?? -999999,
      ));
    }
    notices.sort((a, b) => a.days.compareTo(b.days));
    return notices;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notificações')),
    body: FutureBuilder<List<({String title, String details, int days})>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done)
          return const Center(child: Text('Carregando notificações...'));
        if (snapshot.hasError || !snapshot.hasData)
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Não foi possível carregar as notificações.'),
                TextButton(
                  onPressed: () => setState(() {
                    future = load();
                  }),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          );
        final notices = snapshot.data!;
        if (notices.isEmpty)
          return const Center(child: Text('Nenhum vencimento próximo.'));
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: notices.length,
          itemBuilder: (context, index) {
            final n = notices[index];
            final expired = n.days < 0;
            return Card(
              color: expired
                  ? const Color(0xffffe3e6)
                  : const Color(0xffffefd9),
              child: ListTile(
                leading: Icon(
                  n.title.startsWith('EPI:') ? Icons.shield : Icons.description,
                  color: expired ? Colors.red.shade800 : Colors.orange.shade900,
                ),
                title: Text(n.title),
                subtitle: Text(
                  '${n.details}\n${n.days == -999999
                      ? 'Treinamento não realizado'
                      : expired
                      ? 'Vencido há ${-n.days} dia(s)'
                      : 'Vence em ${n.days} dia(s)'}',
                ),
                isThreeLine: true,
              ),
            );
          },
        );
      },
    ),
  );
}
