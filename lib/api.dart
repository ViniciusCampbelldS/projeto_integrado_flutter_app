import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_client.dart';

class PortalError implements Exception {
  const PortalError(this.status);
  final int status;
}

class PortalUnavailable implements Exception {
  const PortalUnavailable();
}

class PortalApi {
  PortalApi(this.base);
  final Uri base;
  final _client = createApiClient();
  String? token;
  String? role;

  Future<void> warmUp() async {
    try {
      await _request('warmup');
    } catch (_) {
      /* O login pode tentar novamente. */
    }
  }

  Future<Uint8List> _request(
    String route, {
    String method = 'GET',
    Object? body,
    Uint8List? pdf,
    String? pdfName,
  }) async {
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      method,
      base.resolve(route),
      abortTrigger: abort.future,
    )..followRedirects = false;
    final session = token;
    if (session != null) {
      request.headers['Authorization'] = 'Bearer $session';
    }
    if (pdf != null) {
      final boundary = 'mar-${DateTime.now().microsecondsSinceEpoch}';
      request.headers['Content-Type'] = 'multipart/form-data; boundary=$boundary';
      final payload = BytesBuilder(copy: false);
      final rawName = (pdfName ?? 'ficha.pdf').replaceAll(
        RegExp(r'[^a-zA-Z0-9._-]'),
        '_',
      );
      final stem = rawName.replaceFirst(
        RegExp(r'\.pdf$', caseSensitive: false),
        '',
      );
      final filename =
          '${stem.isEmpty ? 'ficha' : stem.substring(0, stem.length > 180 ? 180 : stem.length)}.pdf';
      payload.add(
        utf8.encode(
          '--$boundary\r\nContent-Disposition: form-data; name="entrega"\r\nContent-Type: application/json\r\n\r\n${jsonEncode(body)}\r\n',
        ),
      );
      payload.add(
        utf8.encode(
          '--$boundary\r\nContent-Disposition: form-data; name="ficha"; filename="$filename"\r\nContent-Type: application/pdf\r\n\r\n',
        ),
      );
      payload.add(pdf);
      payload.add(utf8.encode('\r\n--$boundary--\r\n'));
      request.bodyBytes = payload.takeBytes();
    } else if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    try {
      final response = await _client.send(request).timeout(
        const Duration(seconds: 80),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        abort.complete();
        throw PortalError(response.statusCode);
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream.timeout(const Duration(seconds: 35))) {
        bytes.add(chunk);
      }
      return bytes.takeBytes();
    } on TimeoutException {
      abort.complete();
      throw const PortalError(504);
    } on http.ClientException {
      throw const PortalUnavailable();
    }
  }

  Future<String> login(String cpf, String senha) async {
    try {
      final login = jsonDecode(
        utf8.decode(
          await _request(
            'auth/login',
            method: 'POST',
            body: {'cpf': cpf, 'senha': senha},
          ),
        ),
      ) as Map;
      token = login['access_token'] as String;
      if (([
            'field',
            'rh',
            'gerencia',
            'tst',
            'ADM',
          ].contains(login['permissoes'])) &&
          login['nome'] is String) {
        role = login['permissoes'] as String;
        return login['nome'] as String;
      }
      final user = jsonDecode(utf8.decode(await _request('auth/me'))) as Map;
      if (![
        'field',
        'rh',
        'gerencia',
        'tst',
        'ADM',
      ].contains(user['permissoes']))
        throw const PortalError(403);
      role = user['permissoes'] as String;
      return user['nome'] as String;
    } catch (_) {
      token = null;
      role = null;
      rethrow;
    }
  }

  Future<String> recoverPassword(String email) async {
    final response = await _request(
      'auth/recuperar-senha',
      method: 'POST',
      body: {'email': email},
    );
    return (jsonDecode(utf8.decode(response)) as Map)['mensagem'] as String;
  }

  Future<void> logout() async {
    try {
      await _request('auth/logout', method: 'POST');
    } finally {
      token = null;
      role = null;
    }
  }

  Future<List<Map<String, dynamic>>> list(String path) async {
    final result =
        jsonDecode(utf8.decode(await _request('portal/$path'))) as List;
    return result.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> conformidade() async =>
      (jsonDecode(utf8.decode(await _request('portal/conformidade'))) as Map)
          .cast<String, dynamic>();

  Future<List<Map<String, dynamic>>> situacoes({bool todos = false}) async {
    final result = jsonDecode(
      utf8.decode(await _request('portal/situacoes-treinamentos?todos=$todos')),
    ) as List;
    return result.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> historico(
    int pagina,
    int tamanho, {
    String? area,
  }) async {
    final path = area == null ? 'portal/historico' : 'admin/historico';
    final uri = Uri(
      path: path,
      queryParameters: {
        if (area != null) 'area': area,
        'pagina': '$pagina',
        'tamanho': '$tamanho',
      },
    );
    return (jsonDecode(utf8.decode(await _request(uri.toString()))) as Map)
        .cast<String, dynamic>();
  }

  Future<List<Map<String, dynamic>>> adminList(String resource) async {
    final result =
        jsonDecode(utf8.decode(await _request('admin/$resource'))) as List;
    return result.cast<Map<String, dynamic>>();
  }

  Future<void> adminSave(
    String resource,
    Map<String, dynamic> data, {
    int? id,
    Uint8List? pdf,
    String? pdfName,
  }) async {
    await _request(
      id == null ? 'admin/$resource' : 'admin/$resource/$id',
      method: id == null ? 'POST' : 'PUT',
      body: data,
      pdf: pdf,
      pdfName: pdfName,
    );
  }

  Future<List<int>> nrFuncionarios(int id) async {
    final data = jsonDecode(
      utf8.decode(await _request('admin/nrs/$id/funcionarios')),
    ) as List;
    return data.map((e) => (e as num).toInt()).toList();
  }

  Future<void> salvarNrFuncionarios(
    int id,
    List<int> funcionarios,
    List<int> original,
  ) async {
    await _request(
      'admin/nrs/$id/funcionarios',
      method: 'PUT',
      body: {'funcionarios': funcionarios, 'original': original},
    );
  }

  Future<void> alterarSituacao(int id, String status) async {
    await _request(
      'admin/funcionarios/$id/situacao',
      method: 'PATCH',
      body: {'status': status},
    );
  }

  Future<void> excluirFuncionario(int id) async {
    await _request('admin/funcionarios/$id', method: 'DELETE');
  }

  Future<void> adminDeleteNr(int id) async {
    await _request('admin/nrs/$id', method: 'DELETE');
  }

  Future<void> definePassword(int id, String password) async {
    await _request(
      'admin/funcionarios/$id/senha',
      method: 'POST',
      body: {'senha': password},
    );
  }

  Future<List<Map<String, dynamic>>> availableEpis() async {
    final result = jsonDecode(
      utf8.decode(await _request('admin/epis/disponiveis')),
    ) as List;
    return result.cast<Map<String, dynamic>>();
  }

  Future<void> epiOperation(
    int id,
    String operation,
    Map<String, dynamic> data,
  ) async {
    await _request('admin/epis/$id/$operation', method: 'POST', body: data);
  }

  Future<void> salvarTurma(int id, Map<String, dynamic> dados) async {
    await _request(
      'admin/turmas/$id/participantes',
      method: 'PUT',
      body: dados,
    );
  }

  Future<void> adminPresence(
    int turmaId,
    int funcionarioId,
    bool presente,
  ) async {
    await _request(
      'admin/turmas/$turmaId/participantes/$funcionarioId',
      method: 'PATCH',
      body: {'presente': presente},
    );
  }

  Future<Uint8List> ficha(int id) => _request('portal/fichas-epi/$id');

  Future<void> relato(int id, String situacao, String comentario) async {
    await _request(
      'portal/relatos',
      method: 'POST',
      body: {'epiId': id, 'situacao': situacao, 'comentario': comentario},
    );
  }
}
