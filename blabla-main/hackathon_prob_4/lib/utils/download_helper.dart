import 'dart:typed_data';

import 'download_helper_stub.dart'
    if (dart.library.html) 'download_helper_web.dart';

Future<void> downloadFile(String filename, Uint8List bytes, String mimeType) {
  return downloadFileImpl(filename, bytes, mimeType);
}
