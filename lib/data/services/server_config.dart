import 'package:shared_preferences/shared_preferences.dart';

class ServerConfig {
  ServerConfig._();

  static const storageKey = 'smart_factory_api_base';

  static Future<String?> load() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = preferences.getString(storageKey);
    if (saved == null || saved.trim().isEmpty) return null;
    try {
      return normalize(saved);
    } on FormatException {
      return null;
    }
  }

  static Future<String> save(String raw) async {
    final normalized = normalize(raw);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(storageKey, normalized);
    return normalized;
  }

  static String normalize(String raw) {
    var value = raw.trim();
    if (value.isEmpty) {
      throw const FormatException('Enter a server address.');
    }

    final lower = value.toLowerCase();
    if (lower.contains('://') &&
        !lower.startsWith('http://') &&
        !lower.startsWith('https://')) {
      throw const FormatException(
        'Enter a valid http or https server address.',
      );
    }
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
      value = 'http://$value';
    }

    final uri = Uri.tryParse(value);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw const FormatException(
        'Enter a valid http or https server address.',
      );
    }

    final port = uri.hasPort
        ? uri.port
        : uri.scheme == 'http'
            ? 4000
            : null;
    var path = uri.path.replaceAll(RegExp(r'/+'), '/');
    path = path.replaceAll(RegExp(r'/+$'), '');
    if (path.isEmpty) {
      path = '/api';
    } else if (!path.endsWith('/api')) {
      path = '$path/api';
    }

    if (port != null) {
      return Uri(
        scheme: uri.scheme,
        host: uri.host,
        port: port,
        path: path,
      ).toString();
    }
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      path: path,
    ).toString();
  }

  static Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(storageKey);
  }
}
