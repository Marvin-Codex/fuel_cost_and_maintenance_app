import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../services/api_service.dart';
import '../../services/local_vehicle_store.dart';

/// Videos recorded without a connection. The clip is compressed and kept on the phone, then
/// uploaded by [flush] the next time the app syncs (or when the person adds another and is
/// online). Entries the server refuses for good (too long, target gone, over the limit) are
/// dropped and reported in [lastRejected].
class MediaOutbox {
  MediaOutbox._();
  static final MediaOutbox instance = MediaOutbox._();
  static const _key = 'media_outbox';

  LocalVehicleStore? _store;
  final List<Map<String, dynamic>> _entries = [];
  bool _flushing = false;

  /// Number of waiting uploads (drives "waiting to upload" hints).
  final ValueNotifier<int> waiting = ValueNotifier(0);

  /// Readable reasons for clips the server refused during the last [flush].
  final ValueNotifier<List<String>> lastRejected = ValueNotifier(const []);

  int waitingFor(String purpose, String targetId) => _entries
      .where((e) => e['purpose'] == purpose && e['target'] == targetId)
      .length;

  Future<void> bind(LocalVehicleStore store) async {
    _store = store;
    try {
      final raw = await store.setting(_key);
      if (raw != null && raw.isNotEmpty) {
        final data = jsonDecode(raw);
        if (data is List) {
          for (final e in data) {
            if (e is Map && File('${e['path']}').existsSync()) {
              _entries.add(Map<String, dynamic>.from(e));
            }
          }
        }
      }
    } catch (_) {}
    waiting.value = _entries.length;
  }

  /// Forgets every waiting upload and deletes the cached clips (used when an account is deleted).
  Future<void> clear() async {
    for (final e in List<Map<String, dynamic>>.from(_entries)) {
      try {
        final f = File('${e['path']}');
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
    _entries.clear();
    await _persist();
  }

  Future<void> _persist() async {
    await _store?.putSetting(_key, jsonEncode(_entries));
    waiting.value = _entries.length;
  }

  /// Keeps a compressed clip until it can be uploaded.
  Future<void> enqueueVideo(String purpose, String targetId, List<int> bytes) =>
      _enqueue(purpose, targetId, bytes, video: true);

  /// Keeps a picture until it can be uploaded (reports made offline).
  Future<void> enqueuePhoto(String purpose, String targetId, List<int> bytes) =>
      _enqueue(purpose, targetId, bytes, video: false);

  Future<void> _enqueue(String purpose, String targetId, List<int> bytes,
      {required bool video}) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/media_outbox');
    if (!folder.existsSync()) folder.createSync(recursive: true);
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final file = File('${folder.path}/$id.${video ? 'mp4' : 'jpg'}');
    await file.writeAsBytes(bytes);
    _entries.add({
      'id': id,
      'purpose': purpose,
      'target': targetId,
      'path': file.path,
      'video': video,
      'tries': 0,
    });
    await _persist();
  }

  /// Points waiting uploads at a different target (the server's id for a report).
  Future<void> retarget(String purpose, String oldId, String newId) async {
    var changed = false;
    for (final e in _entries) {
      if (e['purpose'] == purpose && e['target'] == oldId) {
        e['target'] = newId;
        e['tries'] = 0;
        changed = true;
      }
    }
    if (changed) await _persist();
  }

  Future<void> _drop(Map<String, dynamic> entry) async {
    _entries.removeWhere((e) => e['id'] == entry['id']);
    try {
      final f = File('${entry['path']}');
      if (f.existsSync()) await f.delete();
    } catch (_) {}
    await _persist();
  }

  /// Uploads what is waiting. Quietly stops at the first connection problem.
  Future<void> flush(ApiService api) async {
    if (_flushing || _entries.isEmpty) return;
    _flushing = true;
    final rejected = <String>[];
    try {
      for (final entry in List<Map<String, dynamic>>.from(_entries)) {
        final file = File('${entry['path']}');
        if (!file.existsSync()) {
          await _drop(entry);
          continue;
        }
        final res = await api.postMultipart(
          '/api/v1/media/',
          {
            'purpose': '${entry['purpose']}',
            'target_id': '${entry['target']}',
            if (entry['video'] != false) 'kind': 'video',
          },
          [
            (
              field: 'file',
              filename: entry['video'] != false ? 'clip.mp4' : 'photo.jpg',
              bytes: await file.readAsBytes()
            )
          ],
        );
        if (res.statusCode == 201) {
          await _drop(entry);
        } else if (res.statusCode == 404 && ((entry['tries'] as int?) ?? 0) < 8) {
          // The report may simply not have been posted yet; try again next sync.
          entry['tries'] = ((entry['tries'] as int?) ?? 0) + 1;
          await _persist();
        } else if (res.statusCode == 400 || res.statusCode == 404 || res.statusCode == 403) {
          String reason = 'A saved picture or video could not be uploaded.';
          try {
            final body = jsonDecode(res.body);
            if (body is Map && body['detail'] != null) reason = '${body['detail']}';
          } catch (_) {}
          rejected.add(reason);
          await _drop(entry);
        } else {
          break; // offline, signed out, throttled or server trouble: try again next sync
        }
      }
    } catch (_) {
      // No connection: the clips stay queued.
    } finally {
      _flushing = false;
      if (rejected.isNotEmpty) lastRejected.value = rejected;
    }
  }
}
