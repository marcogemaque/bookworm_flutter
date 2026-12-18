bool _secure(Uri uri) =>
    uri.scheme == 'https' && uri.port == 443 && uri.userInfo.isEmpty;

String? trustedCoverUrl(Object? value) {
  if (value is! String) return null;
  final uri = Uri.tryParse(value);
  if (uri == null || !_secure(uri) || uri.host != 'covers.openlibrary.org') {
    return null;
  }
  return uri.toString();
}

// Open Library serves cover files through Internet Archive's storage hosts.
bool trustedCoverRedirect(Uri uri) =>
    _secure(uri) &&
    (uri.host == 'covers.openlibrary.org' ||
        uri.host == 'archive.org' ||
        uri.host.endsWith('.archive.org'));
