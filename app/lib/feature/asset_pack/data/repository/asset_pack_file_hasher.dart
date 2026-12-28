import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

class const AssetPackFileHasher() {
  Future<String> sha256Hex(File file) {
    final path = file.path;
    return Isolate.run(() async {
      final digest = await sha256.bind(File(path).openRead()).first;
      return digest.toString();
    });
  }
}
