import 'package:hahanote_app/hahanote_lib_sync/storage/utils.dart';
import 'package:http/http.dart' as http;

/// download generate cert bytes, run: `flutter test test/cert_test.dart`
Future<void> main() async {
// r代表raw字符串，可保留转义字符，例如\、\n等
// """这种格式代表多行字符串，可保留换行符"""
  final prefixString = r'''
// Website: https://curl.se/docs/caextract.html
// Download: https://curl.se/ca/cacert.pem
const bundledCertsBytes=[''';

  final certUrl = "https://curl.se/ca/cacert.pem";
  final response = await http.get(Uri.parse(certUrl));
  if (response.statusCode == 200) {
    final out = await getFileAndMakeSureParentDirExist('lib/hahanote_lib_sync/remotes/base/bundled_certs.dart');
    final bundledCertsBytes = response.bodyBytes;
    final lastIdx = bundledCertsBytes.length - 1;
    final sb = StringBuffer(prefixString);
    for(final (idx, b) in bundledCertsBytes.indexed) {
      sb.write(b.toString());
      if(idx < lastIdx) {
        sb.write(',');
      }
    }

    sb.write('];\n');
    out.writeAsStringSync(sb.toString(), flush: true);
  }else {
    throw StateError("http response: ${response.statusCode}, ${response.body}");
  }
}
