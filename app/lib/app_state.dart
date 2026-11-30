import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';

/// Configuración compartida por todas las pantallas.
class AppSettings extends ChangeNotifier {
  static const _storage = FlutterSecureStorage();

  String baseUrl;
  String token;
  String outDir;
  int jobs;
  bool playlistSubdir;
  bool localFirst;
  bool loaded = false;

  AppSettings({
    this.baseUrl = 'http://127.0.0.1:18080',
    this.token = '',
    this.localFirst = true,
    this.outDir = '/mixes',
    this.jobs = 6,
    this.playlistSubdir = true,
  });

  static const _baseOverride = String.fromEnvironment('JUICY_BASE');
  static const _tokenOverride = String.fromEnvironment('JUICY_TOKEN');

  JuicyApi get api => JuicyApi(baseUrl, token);
  bool get hasServer => baseUrl.trim().isNotEmpty;

  Future<void> load() async {
    final base = await _storage.read(key: 'base_url');
    final tok = await _storage.read(key: 'token');
    final out = await _storage.read(key: 'out_dir');
    final j = await _storage.read(key: 'jobs');
    final sub = await _storage.read(key: 'playlist_subdir');
    final local = await _storage.read(key: 'local_first');

    localFirst = local == null ? true : local != 'false';
    baseUrl = _baseOverride.isNotEmpty ? _baseOverride : (base ?? baseUrl);
    token = _tokenOverride.isNotEmpty ? _tokenOverride : (tok ?? token);
    outDir = out ?? outDir;
    if (j != null) jobs = int.tryParse(j) ?? jobs;
    if (sub != null) playlistSubdir = sub == 'true';
    loaded = true;
    // Los defines de compilación se guardan para que el build release herede
    // la configuración de pruebas sin volver a pedirla al usuario.
    if (_baseOverride.isNotEmpty || _tokenOverride.isNotEmpty) {
      await save();
    }
    notifyListeners();
  }

  Future<void> save() async {
    await _storage.write(key: 'base_url', value: baseUrl.trim());
    await _storage.write(key: 'token', value: token.trim());
    await _storage.write(key: 'out_dir', value: outDir.trim());
    await _storage.write(key: 'jobs', value: jobs.toString());
    await _storage.write(key: 'playlist_subdir', value: playlistSubdir.toString());
    await _storage.write(key: 'local_first', value: localFirst.toString());
    notifyListeners();
  }

  void update({
    String? base,
    String? tokenValue,
    String? out,
    int? jobCount,
    bool? subdir,
  }) {
    if (base != null) baseUrl = base;
    if (tokenValue != null) token = tokenValue;
    if (out != null) outDir = out;
    if (jobCount != null) jobs = jobCount;
    if (subdir != null) playlistSubdir = subdir;
    notifyListeners();
  }
}
