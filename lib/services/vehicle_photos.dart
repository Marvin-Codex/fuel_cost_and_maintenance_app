import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'local_vehicle_store.dart';

/// One picture per tracked vehicle, kept on the phone (the app works offline-first, so the
/// picture belongs to the local vehicle record). The picture is shrunk by the picker, copied
/// into the app's own folder and referenced from a settings entry.
class VehiclePhotos {
  VehiclePhotos._();
  static final VehiclePhotos instance = VehiclePhotos._();
  static const _key = 'vehicle_photos';

  /// vehicle id -> file path. Widgets rebuild when this changes.
  final ValueNotifier<Map<String, String>> paths = ValueNotifier(const {});
  LocalVehicleStore? _store;

  Future<void> bind(LocalVehicleStore store) async {
    _store = store;
    try {
      final raw = await store.setting(_key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          paths.value = {
            for (final e in decoded.entries)
              if (File('${e.value}').existsSync()) '${e.key}': '${e.value}'
          };
        }
      }
    } catch (_) {}
  }

  Future<void> _persist() async =>
      _store?.putSetting(_key, jsonEncode(paths.value));

  Future<void> set(String vehicleId, XFile file) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/vehicle_photos');
    if (!folder.existsSync()) folder.createSync(recursive: true);
    // A new name each time so the image widget does not keep showing a cached old picture.
    final target =
        File('${folder.path}/$vehicleId-${DateTime.now().millisecondsSinceEpoch}.jpg');
    await target.writeAsBytes(await file.readAsBytes());
    await _delete(paths.value[vehicleId]);
    paths.value = {...paths.value, vehicleId: target.path};
    await _persist();
  }

  Future<void> remove(String vehicleId) async {
    await _delete(paths.value[vehicleId]);
    paths.value = {...paths.value}..remove(vehicleId);
    await _persist();
  }

  Future<void> _delete(String? path) async {
    if (path == null) return;
    try {
      final f = File(path);
      if (f.existsSync()) await f.delete();
    } catch (_) {}
  }
}

/// A rounded vehicle picture, or [fallback] (usually the type icon) when there is none.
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
      ValueListenableBuilder<Map<String, String>>(
        valueListenable: VehiclePhotos.instance.paths,
        builder: (_, map, __) {
          final path = map[vehicleId];
          if (path == null) return fallback;
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(File(path),
                width: size,
                height: size,
                fit: BoxFit.cover,
                cacheWidth: (size * 3).round(),
                errorBuilder: (_, __, ___) => fallback),
          );
        },
      );
}
