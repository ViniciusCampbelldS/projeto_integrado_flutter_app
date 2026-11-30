import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Map<String, dynamic>?> pickPdf() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'application/pdf,.pdf';
  final selection = Completer<web.File?>();
  input.addEventListener('change', ((web.Event _) {
    selection.complete(input.files?.item(0));
  }).toJS);
  input.addEventListener('cancel', ((web.Event _) {
    selection.complete(null);
  }).toJS);

  web.document.body!.append(input);
  try {
    input.click();
    final file = await selection.future;
    if (file == null) return null;
    if (file.size < 5 || file.size > 5 * 1024 * 1024) {
      throw const FormatException();
    }
    final bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
    return {'bytes': bytes, 'name': file.name};
  } finally {
    input.remove();
  }
}

Future<bool> savePdf(int id, Uint8List bytes) async {
  final url = web.URL.createObjectURL(
    web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'application/pdf')),
  );
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = 'ficha-epi-$id.pdf';
  web.document.body!.append(link);
  try {
    link.click();
    return true;
  } finally {
    link.remove();
    Timer(const Duration(seconds: 1), () => web.URL.revokeObjectURL(url));
  }
}
