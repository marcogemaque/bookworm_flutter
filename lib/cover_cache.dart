import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;

import 'cover_url.dart';

final coverCache = CacheManager(
  Config('bookwormCovers', fileService: CoverFileService(http.Client())),
);

class CoverFileService extends FileService {
  CoverFileService(this._client);

  final http.Client _client;

  @override
  Future<FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    final trusted = trustedCoverUrl(url);
    if (trusted == null) throw const FormatException('Untrusted cover URL');
    var uri = Uri.parse(trusted);
    for (var redirects = 0; redirects <= 5; redirects++) {
      final request = http.Request('GET', uri)..followRedirects = false;
      if (headers != null && redirects == 0) request.headers.addAll(headers);
      final response = await _client.send(request);
      if (!const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        return HttpGetResponse(response, uri);
      }
      await response.stream.listen(null).cancel();
      final location = response.headers['location'];
      final next = location == null ? null : uri.resolve(location);
      if (next == null || !trustedCoverRedirect(next)) {
        throw const FormatException('Untrusted cover redirect');
      }
      uri = next;
    }
    throw const FormatException('Too many cover redirects');
  }
}
