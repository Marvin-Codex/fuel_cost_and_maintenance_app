import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'api_service.dart';
import 'local_vehicle_store.dart';
import 'record_ids.dart';

/// One picture of a vehicle. [path] is the copy on this phone (so it shows offline);
/// [mediaId] is the server's id once it has been uploaded (null while waiting for a connection).
class VehiclePhotoEntry {
  const VehiclePhotoEntry({required this.id, required this.path, this.mediaId});
  final String id;
  final String path;
  final String? mediaId;

  VehiclePhotoEntry withMedia(String media) =>
      VehiclePhotoEntry(id: id, path: path, mediaId: media);

  Map<String, dynamic> toJson() => {'id': id, 'path': path, 'media': mediaId};

  static VehiclePhotoEntry? fromJson(Object? j) {
    if (j is! Map || j['id'] == null || j['path'] == null) return null;
    return VehiclePhotoEntry(
        id: '${j['id']}', path: '${j['path']}', mediaId: j['media']?.toString());
  }
}

/// Up to [maxPerVehicle] pictures per tracked vehicle, kept on the phone so the app works
/// offline, and synced with the server when a connection and an account are available:
/// new pictures upload, removed ones are deleted there, and pictures added elsewhere (another
/// phone, the web) are downloaded.
class VehiclePhotos {
  VehiclePhotos._();
  static final VehiclePhotos instance = VehiclePhotos._();
  static const maxPerVehicle = 8;
  static const _key = 'vehicle_photos';
  static const _deletedKey = 'vehicle_photos_deleted';

  /// vehicle id -> pictures (the first is the cover). Widgets rebuild when this changes.
  final ValueNotifier<Map<String, List<VehiclePhotoEntry>>> photos = ValueNotifier(const {});
  LocalVehicleStore? _store;
  final List<String> _deleted = []; // server media ids to delete when online
  bool _syncing = false;

  List<VehiclePhotoEntry> of(String vehicleId) => photos.value[vehicleId] ?? const [];

  Future<void> bind(LocalVehicleStore store) async {
    _store = store;
    try {
      final raw = await store.setting(_key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final out = <String, List<VehiclePhotoEntry>>{};
          for (final e in decoded.entries) {
            final list = <VehiclePhotoEntry>[];
            for (final item in (e.value is List ? e.value as List : const [])) {
              final entry = VehiclePhotoEntry.fromJson(item);
              if (entry != null && File(entry.path).existsSync()) list.add(entry);
            }
            if (list.isNotEmpty) out['${e.key}'] = list;
          }
          photos.value = out;
        }
      }
      final del = await store.setting(_deletedKey);
      if (del != null && del.isNotEmpty) {
        final decoded = jsonDecode(del);
        if (decoded is List) _deleted.addAll(decoded.map((e) => '$e'));
      }
    } catch (_) {}
  }

  Future<void> _persist() async {
    final store = _store;
    if (store == null) return;
    await store.putSetting(
        _key, jsonEncode({for (final e in photos.value.entries) e.key: [for (final p in e.value) p.toJson()]}));
    await store.putSetting(_deletedKey, jsonEncode(_deleted));
  }

  void _set(String vehicleId, List<VehiclePhotoEntry> list) {
    final next = {...photos.value};
    if (list.isEmpty) {
      next.remove(vehicleId);
    } else {
      next[vehicleId] = list;
    }
    photos.value = next;
  }

  Future<File> _newFile(String vehicleId, List<int> bytes) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/vehicle_photos');
    if (!folder.existsSync()) folder.createSync(recursive: true);
    final file = File('${folder.path}/$vehicleId-${DateTime.now().microsecondsSinceEpoch}.jpg');
    await file.writeAsBytes(bytes);
    return file;
  }

  /// Adds a picture on this phone. It uploads on the next sync (or straight away if possible).
  Future<void> add(String vehicleId, XFile picked) async {
    if (of(vehicleId).length >= maxPerVehicle) return;
    final file = await _newFile(vehicleId, await picked.readAsBytes());
    final entry = VehiclePhotoEntry(
        id: 'p${DateTime.now().microsecondsSinceEpoch}', path: file.path);
    _set(vehicleId, [...of(vehicleId), entry]);
    await _persist();
  }

  Future<void> remove(String vehicleId, String entryId) async {
    final list = of(vehicleId);
    final gone = list.where((e) => e.id == entryId).firstOrNull;
    if (gone == null) return;
    if (gone.mediaId != null) _deleted.add(gone.mediaId!);
    try {
      final f = File(gone.path);
      if (f.existsSync()) await f.delete();
    } catch (_) {}
    _set(vehicleId, [for (final e in list) if (e.id != entryId) e]);
    await _persist();
  }

  /// A vehicle's local id was replaced by the server's.
  Future<void> rekey(String oldId, String newId) async {
    final list = photos.value[oldId];
    if (list == null) return;
    final next = {...photos.value}..remove(oldId);
    next[newId] = [...?next[newId], ...list];
    photos.value = next;
    await _persist();
  }

  /// Uploads waiting pictures, deletes removed ones, and downloads pictures added elsewhere.
  /// Safe to call often; it quietly does nothing without a connection or an account.
  Future<void> sync(ApiService api) async {
    if (_syncing || _store == null) return;
    _syncing = true;
    try {
      // Deletions first.
      for (final id in List<String>.from(_deleted)) {
        final res = await api.request('DELETE', '/api/v1/media/$id/');
        if (res.statusCode == 204 || res.statusCode == 404) _deleted.remove(id);
      }
      for (final vehicleId in photos.value.keys.toList()) {
        if (!isUuid(vehicleId)) continue; // not on the server yet
        await _syncVehicle(api, vehicleId);
      }
      // Vehicles on the server that have pictures this phone has not seen.
      for (final vehicle in _store!.vehicles) {
        if (isUuid(vehicle.id) && !photos.value.containsKey(vehicle.id)) {
          await _syncVehicle(api, vehicle.id);
        }
      }
      await _persist();
    } catch (_) {
      // Offline or signed out: try again at the next sync.
    } finally {
      _syncing = false;
    }
  }

  Future<void> _syncVehicle(ApiService api, String vehicleId) async {
    // 1. Upload what is waiting.
    for (final entry in List<VehiclePhotoEntry>.from(of(vehicleId))) {
      if (entry.mediaId != null) continue;
      final file = File(entry.path);
      if (!file.existsSync()) continue;
      final res = await api.postMultipart(
        '/api/v1/media/',
        {'purpose': 'vehicle', 'target_id': vehicleId},
        [(field: 'file', filename: 'photo.jpg', bytes: await file.readAsBytes())],
      );
      if (res.statusCode == 201) {
        final media = (jsonDecode(res.body) as Map)['id']?.toString();
        if (media != null) {
          _set(vehicleId,
              [for (final e in of(vehicleId)) e.id == entry.id ? e.withMedia(media) : e]);
        }
      } else if (res.statusCode == 400) {
        await remove(vehicleId, entry.id); // refused for good (too many / not a picture)
      } else {
        return; // offline or server trouble: keep it and retry later
      }
    }
    // 2. Mirror the server: fetch new ones, drop ones deleted elsewhere.
    final res = await api.request('GET', '/api/v1/media/',
        query: {'purpose': 'vehicle', 'target_id': vehicleId});
    if (res.statusCode != 200) return;
    final remote = (jsonDecode(res.body) as List).whereType<Map>().toList();
    final remoteIds = {for (final m in remote) '${m['id']}'};
    var local = of(vehicleId);
    local = [
      for (final e in local) if (e.mediaId == null || remoteIds.contains(e.mediaId)) e
    ];
    final haveMedia = {for (final e in local) e.mediaId};
    for (final m in remote) {
      final id = '${m['id']}';
      if (haveMedia.contains(id) || _deleted.contains(id) || local.length >= maxPerVehicle) {
        continue;
      }
      final img = await http.get(Uri.parse('${m['url']}'));
      if (img.statusCode != 200) continue;
      final file = await _newFile(vehicleId, img.bodyBytes);
      local = [
        ...local,
        VehiclePhotoEntry(id: 'p${DateTime.now().microsecondsSinceEpoch}', path: file.path, mediaId: id)
      ];
    }
    _set(vehicleId, local);
  }
}

/// A rounded vehicle picture (the cover), or [fallback] (usually the type icon) when none.
class VehiclePhoto extends StatelessWidget {
  const VehiclePhoto({
    super.key,
    required this.vehicleId,
    required this.size,
    required this.fallback,
  });

  final String vehicleId;
  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, List<VehiclePhotoEntry>>>(
        valueListenable: VehiclePhotos.instance.photos,
        builder: (_, map, __) {
          final list = map[vehicleId];
          if (list == null || list.isEmpty) return fallback;
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(File(list.first.path),
                width: size,
                height: size,
                fit: BoxFit.cover,
                cacheWidth: (size * 3).round(),
                errorBuilder: (_, __, ___) => fallback),
          );
        },
      );
}
