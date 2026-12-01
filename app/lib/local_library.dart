import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Biblioteca persistida en el dispositivo, sin servidor central.
class LocalLibrary {
  static const _key = 'juicy_local_library_v1';

  Future<Map<String, dynamic>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return {'playlists': <dynamic>[]};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return {'playlists': <dynamic>[]};
  }

  Future<void> _write(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(data));
  }

  Future<List<dynamic>> playlists() async {
    final data = await _read();
    return List<dynamic>.from(data['playlists'] ?? const <dynamic>[]);
  }

  Future<void> upsertPlaylist(Map<String, dynamic> playlist) async {
    final data = await _read();
    final list = List<Map<String, dynamic>>.from(
      (data['playlists'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    final id = playlist['id']?.toString() ?? '';
    final index = list.indexWhere((p) => p['id']?.toString() == id);
    if (index >= 0) {
      list[index] = playlist;
    } else {
      list.add(playlist);
    }
    data['playlists'] = list;
    await _write(data);
  }

  Future<Map<String, dynamic>?> playlist(String id) async {
    final list = await playlists();
    for (final item in list) {
      if (item is Map<String, dynamic> && item['id']?.toString() == id) {
        return item;
      }
    }
    return null;
  }

  Future<void> patchTrack(String id, Map<String, dynamic> patch) async {
    final data = await _read();
    final list = List<Map<String, dynamic>>.from(
      (data['playlists'] as List? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>(),
    );
    for (final playlist in list) {
      final tracks = List<Map<String, dynamic>>.from(
        (playlist['tracks'] as List? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>(),
      );
      for (var i = 0; i < tracks.length; i++) {
        if (tracks[i]['id']?.toString() == id) {
          tracks[i] = {...tracks[i], ...patch};
        }
      }
      playlist['tracks'] = tracks;
    }
    data['playlists'] = list;
    await _write(data);
  }

  Future<Map<String, dynamic>?> findTrack(String id) async {
    for (final playlist in await playlists()) {
      if (playlist is! Map<String, dynamic>) continue;
      for (final track in (playlist['tracks'] as List? ?? const <dynamic>[])) {
        if (track is Map<String, dynamic> && track['id']?.toString() == id) {
          return track;
        }
      }
    }
    return null;
  }
}
