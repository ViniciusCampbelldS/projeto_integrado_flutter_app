import 'package:material_ui/material_ui.dart';

import 'api.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.api, this.areas = const {}});

  final PortalApi api;
  final Map<String, String> areas;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  static const fieldStyle = TextStyle(
    color: Color(0xff003d6c),
    fontWeight: FontWeight.bold,
  );
  static const valueStyle = TextStyle(color: Color(0xffe27425));

  String? area;
  int page = 0;
  int size = 20;
  late Future<Map<String, dynamic>> result;

  @override
  void initState() {
    super.initState();
    area = widget.areas.keys.firstOrNull;
    load();
  }

  void load() {
    result = widget.api.historico(page, size, area: area);
  }

  String display(Object? value) => switch (value) {
    null => '—',
    bool flag => flag ? 'Sim' : 'Não',
    List values => values.isEmpty ? '—' : values.map(display).join(', '),
    _ => value.toString(),
  };

  String timestamp(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  Widget entry(Map item) {
    final before = item['antes'] as Map? ?? const {};
    final after = item['depois'] as Map? ?? const {};
    final fields = {
      ...before.keys,
      ...after.keys,
    }.where((field) => display(before[field]) != display(after[field]));
    final by = item['autorNome'];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(display(item['acao']), style: fieldStyle),
            Text('${by == null ? '' : '$by · '}${timestamp(item['criadoEm'])}'),
            const SizedBox(height: 8),
            for (final field in fields)
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '$field: ', style: fieldStyle),
                    if (before.containsKey(field)) ...[
                      TextSpan(text: display(before[field]), style: valueStyle),
                      const TextSpan(text: ' → '),
                    ],
                    TextSpan(text: display(after[field]), style: valueStyle),
                  ],
                ),
              ),
            for (final comment
                in (item['comentarios'] as List? ?? []).whereType<Map>())
              Text(
                '${comment['autorNome'] == null ? '' : "${comment['autorNome']}: "}'
                '${display(comment['texto'])} (${timestamp(comment['criadoEm'])})',
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(area == null ? 'Meu histórico' : 'Histórico de alterações'),
    ),
    body: SafeArea(
      child: FutureBuilder<Map<String, dynamic>>(
        future: result,
        builder: (context, snapshot) {
          final ready = snapshot.connectionState == ConnectionState.done;
          final data = ready ? snapshot.data : null;
          final items = (data?['itens'] as List? ?? []).whereType<Map>();
          final total = (data?['total'] as num?)?.toInt() ?? 0;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (widget.areas.length > 1)
                    DropdownButton<String>(
                      value: area,
                      items: [
                        for (final option in widget.areas.entries)
                          DropdownMenuItem(
                            value: option.key,
                            child: Text(option.value),
                          ),
                      ],
                      onChanged: (value) => setState(() {
                        area = value;
                        page = 0;
                        load();
                      }),
                    ),
                  const Text('Linhas por página'),
                  DropdownButton<int>(
                    value: size,
                    items: [
                      for (final n in [20, 50, 100])
                        DropdownMenuItem(value: n, child: Text('$n')),
                    ],
                    onChanged: (value) {
                      if (value != null)
                        setState(() {
                          size = value;
                          page = 0;
                          load();
                        });
                    },
                  ),
                ],
              ),
              if (!ready)
                const Center(child: CircularProgressIndicator())
              else if (snapshot.hasError) ...[
                const Text('Não foi possível carregar o histórico.'),
                TextButton(
                  onPressed: () => setState(load),
                  child: const Text('Tentar novamente'),
                ),
              ] else if (items.isEmpty)
                const Text('Nenhuma alteração registrada.')
              else ...[
                for (final item in items) entry(item),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Anterior',
                      icon: const Icon(Icons.chevron_left),
                      onPressed: page == 0
                          ? null
                          : () => setState(() {
                              page--;
                              load();
                            }),
                    ),
                    Text('Página ${page + 1} · $total registros'),
                    IconButton(
                      tooltip: 'Próxima',
                      icon: const Icon(Icons.chevron_right),
                      onPressed: (page + 1) * size >= total
                          ? null
                          : () => setState(() {
                              page++;
                              load();
                            }),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}
