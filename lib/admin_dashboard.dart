import 'package:material_ui/material_ui.dart';

import 'api.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key, required this.api});
  final PortalApi api;
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late Future<List<List<Map<String, dynamic>>>> future;
  bool episOpen = false, treinosOpen = false;

  @override
  void initState() {
    super.initState();
    future = load();
  }

  Future<List<List<Map<String, dynamic>>>> load() => Future.wait([
    widget.api.adminList('epis'),
    widget.api.adminList('funcionarios'),
    widget.api.adminList('turmas'),
    widget.api.adminList('cas'),
    widget.api.situacoes(todos: true),
  ]);

  int? days(Object? value) {
    final d = DateTime.tryParse(value?.toString() ?? '');
    if (d == null) return null;
    final now = DateTime.now();
    return DateTime.utc(
      d.year,
      d.month,
      d.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<List<Map<String, dynamic>>>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done)
        return const Text('Carregando indicadores...');
      if (snapshot.hasError || !snapshot.hasData)
        return Column(
          children: [
            const Text('Não foi possível carregar os indicadores.'),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                backgroundColor: const Color(0xff3f95d0),
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0xff26659c)),
              ),
              onPressed: () => setState(() {
                future = load();
              }),
              child: const Text('Tentar novamente'),
            ),
          ],
        );
      final data = snapshot.data!;
      final people = {for (final p in data[1]) p['id']: p};
      final eligible = people.values
          .where((p) => p['status'] == 'At' || p['status'] == 'Af')
          .map((p) => p['id'])
          .toSet();
      final warnings = {
        for (final c in data[3])
          c['ca'].toString(): (c['diasAviso'] as num?)?.toInt() ?? 30,
      };
      final epis = data[0].where((e) {
        final assigned = (e['funcionarios'] as List? ?? []);
        return e['substituido'] != true &&
            e['dataDescarte'] == null &&
            (assigned.isEmpty ||
                assigned.any((p) => p is Map && eligible.contains(p['id'])));
      }).toList();
      final epiLate = epis
          .where((e) => (days(e['vencimento']) ?? 999999) < 0)
          .toList();
      final epiSoon = epis.where((e) {
        final d = days(e['vencimento']);
        return d != null && d >= 0 && d <= (warnings[e['ca'].toString()] ?? 30);
      }).toList();
      final allClasses = data[2];
      final late = data[4].where((t) => t['situacao'] == 'vencido').toList();
      final soon = data[4].where((t) => t['situacao'] == 'proximo').toList();
      final today = DateTime.now();
      final start = DateTime(today.year, today.month, today.day);
      final scheduled = allClasses
          .where((t) {
            final date = DateTime.tryParse(t['data']?.toString() ?? '');
            return eligible.contains(t['funcionarioId']) &&
                date != null &&
                date.isAfter(start);
          })
          .map((t) => t['id'])
          .toSet()
          .length;
      final metrics = <(String, int, Color)>[
        ('EPIs monitorados', epis.length, const Color(0xffe5f1f8)),
        (
          'EPIs em dia',
          epis.length - epiLate.length - epiSoon.length,
          const Color(0xffe1f4e8),
        ),
        ('EPIs próximos', epiSoon.length, const Color(0xffffefd9)),
        ('EPIs vencidos', epiLate.length, const Color(0xffffe3e6)),
        (
          'Total de treinamentos',
          allClasses.map((t) => t['id']).toSet().length,
          const Color(0xffe5f1f8),
        ),
        ('Treinamentos agendados', scheduled, const Color(0xffe1f4e8)),
        ('Treinamentos próximos', soon.length, const Color(0xffffefd9)),
        ('Treinamentos vencidos', late.length, const Color(0xffffe3e6)),
      ];
      String when(int d) =>
          d < 0 ? 'Vencido há ${-d} dia(s)' : 'Vence em $d dia(s)';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final metric in metrics)
                SizedBox(
                  width: 160,
                  child: Card(
                    color: metric.$3,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(metric.$1),
                          Row(
                            children: [
                              Icon(
                                [
                                  Icons.security,
                                  Icons.check_circle_outline,
                                  Icons.schedule,
                                  Icons.error_outline,
                                  Icons.school,
                                  Icons.event,
                                  Icons.schedule,
                                  Icons.error_outline,
                                ][metrics.indexOf(metric)],
                                color: const Color(0xff26659b),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${metric.$2}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 22,
                                  color: Color(0xff003d6c),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: const Color(0xff3f95d0),
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xff26659c)),
            ),
            onPressed: () => setState(() {
              episOpen = !episOpen;
            }),
            child: Text(
              '${episOpen ? 'Ocultar' : 'Exibir'} pendências de EPIs',
            ),
          ),
          if (episOpen) ...[
            const Text(
              'Pendências de EPIs',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            if (epiLate.isEmpty && epiSoon.isEmpty)
              const Text('Nenhum EPI precisa de atenção.'),
            for (final e in [...epiLate, ...epiSoon])
              Card(
                color: (days(e['vencimento']) ?? 0) < 0
                    ? const Color(0xffffe3e6)
                    : const Color(0xffffefd9),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '${e['nome'] ?? 'EPI'} • CA ${e['ca']} • ${(e['funcionarios'] as List? ?? []).map((p) => p is Map ? p['nome'] ?? '' : '').join(', ')} • ${when(days(e['vencimento'])!)}',
                  ),
                ),
              ),
          ],
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              backgroundColor: const Color(0xff3f95d0),
              foregroundColor: Colors.white,
              side: const BorderSide(color: Color(0xff26659c)),
            ),
            onPressed: () => setState(() {
              treinosOpen = !treinosOpen;
            }),
            child: Text(
              '${treinosOpen ? 'Ocultar' : 'Exibir'} pendências de treinamentos',
            ),
          ),
          if (treinosOpen) ...[
            const Text(
              'Pendências de treinamentos',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            if (late.isEmpty && soon.isEmpty)
              const Text('Nenhum treinamento precisa de atenção.'),
            for (final t in [...late, ...soon])
              Card(
                color: t['situacao'] == 'vencido'
                    ? const Color(0xffffe3e6)
                    : const Color(0xffffefd9),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '${t['nome'] ?? 'Treinamento'} • NR ${t['numero'] ?? '—'} • ${t['funcionario'] ?? '—'} • ${t['dias'] == null ? 'Treinamento não realizado' : when((t['dias'] as num).toInt())}',
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
        ],
      );
    },
  );
}
