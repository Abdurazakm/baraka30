import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

const downloadTimeout = Duration(seconds: 25);

Future<Uint8List> fetchResource(
  http.Client client,
  Uri url, {
  required bool audio,
}) async {
  final host = audio ? 'everyayah.com' : 'quranenc.com';
  if (url.scheme != 'https' ||
      url.host != host ||
      url.port != 443 ||
      url.userInfo.isNotEmpty) {
    throw const FormatException('Unexpected origin');
  }
  final request = http.Request('GET', url)..followRedirects = false;
  final response = await client.send(request).timeout(downloadTimeout);
  final limit = audio ? 16000000 : 4000000;
  if (response.statusCode != 200 ||
      response.isRedirect ||
      (response.contentLength ?? 0) > limit) {
    await response.stream.listen(null).cancel();
    throw HttpException('Unexpected response (${response.statusCode})');
  }
  final buffer = BytesBuilder(copy: false);
  await for (final chunk in response.stream.timeout(downloadTimeout)) {
    if (buffer.length + chunk.length > limit) {
      throw const FormatException('Oversized response');
    }
    buffer.add(chunk);
  }
  if (response.contentLength != null &&
      response.headers['content-encoding'] == null &&
      buffer.length != response.contentLength) {
    throw const FormatException('Incomplete response');
  }
  return buffer.takeBytes();
}

Map<int, String> decodeChapter(List<int> bytes, int chapter, int count) {
  final data = jsonDecode(utf8.decode(bytes));
  if (data is! Map ||
      data['result'] is! List ||
      data['result'].length != count ||
      count < 1) {
    throw const FormatException('Missing verses');
  }
  final result = <int, String>{};
  for (final row in data['result']) {
    final n = result.length + 1;
    if (row is! Map ||
        row['sura'].toString() != chapter.toString() ||
        row['aya'].toString() != n.toString() ||
        row['translation'] is! String) {
      throw const FormatException('Wrong passage');
    }
    final text = row['translation'] as String;
    if (text.trim().isEmpty ||
        text.contains('�') ||
        RegExp(r'^\s*\d+\s*$').hasMatch(text)) {
      throw const FormatException('Invalid translation');
    }
    result[n] = text;
  }
  return result;
}

bool audioHeader(List<int> bytes) =>
    bytes.length > 128 &&
    ((bytes[0] == 73 && bytes[1] == 68 && bytes[2] == 51) ||
        (bytes[0] == 255 && bytes[1] & 224 == 224));

// Stage on the same filesystem. Never truncate a previous copy on network failure.
Future<void> stageDownload(
  File target,
  List<int> bytes,
  void Function(List<int>) validate,
) async {
  validate(bytes);
  final temp = await target.parent.createTemp('incoming-');
  try {
    final file = File('${temp.path}/content');
    await file.writeAsBytes(bytes, flush: true);
    final copy = await file.readAsBytes();
    if (copy.length != bytes.length) {
      throw const FormatException('Incomplete write');
    }
    for (var i = 0; i < copy.length; i++) {
      if (copy[i] != bytes[i]) throw const FormatException('Changed bytes');
    }
    validate(copy);
    await file.rename(target.path);
  } finally {
    await temp.delete(recursive: true);
  }
}
