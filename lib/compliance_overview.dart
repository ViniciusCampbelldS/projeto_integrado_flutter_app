import 'package:material_ui/material_ui.dart';

import 'api.dart';

class ComplianceOverview extends StatefulWidget {
  const ComplianceOverview({super.key, required this.api});
  final PortalApi api;

  @override
  State<ComplianceOverview> createState() => _ComplianceOverviewState();
}

class _ComplianceOverviewState extends State<ComplianceOverview> {
  late Future<Map<String, dynamic>> future;

  @override
  void initState() {
    super.initState();
    future = widget.api.conformidade();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xfff1f7fb),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xffdce5ec)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Visão geral de conformidade',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: const Color(0xff003d6c),
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        const Text('Situação atual de EPIs e treinamentos.'),
        const SizedBox(height: 14),
        FutureBuilder<Map<String, dynamic>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Text('Carregando...');
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Não foi possível carregar a conformidade.'),
                  TextButton(
                    onPressed: () => setState(() {
                      future = widget.api.conformidade();
                    }),
                    child: const Text('Tentar novamente'),
                  ),
                ],
              );
            }
            final dados = snapshot.data!;
            return Column(
              children: [
                _summary(
                  'EPIs',
                  Icons.shield_outlined,
                  const Color(0xff26659b),
                  dados['epis'],
                ),
                const SizedBox(height: 10),
                _summary(
                  'Treinamentos e NRs',
                  Icons.school_outlined,
                  const Color(0xffd7762f),
                  dados['treinamentos'],
                ),
              ],
            );
          },
        ),
      ],
    ),
  );

  Widget _summary(String title, IconData icon, Color color, dynamic raw) {
    final data = raw is Map ? raw : const {};
    final total = (data['total'] as num?)?.toInt() ?? 0;
    final emDia = (data['emDia'] as num?)?.toInt() ?? 0;
    final proximos = (data['proximos'] as num?)?.toInt() ?? 0;
    final vencidos = (data['vencidos'] as num?)?.toInt() ?? 0;
    final ratio = total == 0 ? null : (total - vencidos) / total;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xffdce5ec)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xff003d6c),
                  ),
                ),
              ),
              Text(
                ratio == null ? '—' : '${(ratio * 100).round()}%',
                style: TextStyle(
                  color: color,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: ratio ?? 0,
            color: color,
            backgroundColor: const Color(0xffedf1f4),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 5,
            children: [
              Text(
                '${emDia + proximos} dentro da validade',
                style: TextStyle(color: Colors.green.shade800),
              ),
              Text(
                '$proximos próximo(s)',
                style: TextStyle(color: Colors.orange.shade900),
              ),
              Text(
                '$vencidos vencido(s)',
                style: TextStyle(color: Colors.red.shade800),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
