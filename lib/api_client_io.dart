import 'dart:io';

import 'package:http/io_client.dart';

IOClient createApiClient() =>
    IOClient(HttpClient()..connectionTimeout = const Duration(seconds: 10));
