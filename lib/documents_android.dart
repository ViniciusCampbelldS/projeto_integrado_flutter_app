import 'package:flutter/services.dart';

const _documents = MethodChannel('br.com.mar/documentos');

Future<Map<String, dynamic>?> pickPdf() =>
    _documents.invokeMapMethod<String, dynamic>('pickPdf');

Future<bool?> savePdf(int id, Uint8List bytes) =>
    _documents.invokeMethod<bool>('savePdf', {'id': id, 'bytes': bytes});
