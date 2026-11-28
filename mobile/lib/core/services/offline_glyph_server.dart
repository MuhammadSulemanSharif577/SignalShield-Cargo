
import 'dart:io';

import 'package:flutter/services.dart';

class OfflineGlyphServer {
  HttpServer? _server;

  static const String _fontFamily = 'Klokantech Noto Sans Regular';

  Future<String> start() async {
    // Avoid starting multiple servers.
    if (_server != null) {
      return _glyphUrl;
    }

    _server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    print('--------GLYPH SERVER STARTED: ${_server!.port}');

    _server!.listen(_handleRequest);

    return _glyphUrl;
  }

  String get _glyphUrl {
    final port = _server!.port;

    return 'http://127.0.0.1:$port/{fontstack}/{range}.pbf';
  }

  Future<void> _handleRequest(HttpRequest request) async {
    print('GLYPH REQUEST: ${request.uri.path}');

    try {
      final segments = request.uri.pathSegments;

      if (request.method != 'GET' || segments.length != 2) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final fontStack = segments[0];
      final fileName = segments[1];

      // Only serve the font family included in our app.
      if (fontStack != _fontFamily ||
          !RegExp(r'^\d+-\d+\.pbf$').hasMatch(fileName)) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final encodedFontFamily = Uri.encodeComponent(_fontFamily);

      final assetPath =
          'assets/map_fonts/KlokantechNotoSansRegular/$fileName';

      final data = await rootBundle.load(assetPath);

      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType =
          ContentType('application', 'x-protobuf');
      request.response.headers.contentLength = data.lengthInBytes;

      request.response.add(
        data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        ),
      );

      await request.response.close();
    } catch (error, stackTrace) {
      print('--------------GLYPH SERVER ERROR---------: $error');
      print(stackTrace);

      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    }
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }
}
