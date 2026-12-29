import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:video_compress/video_compress.dart';

/// Short clips: at most [maxSeconds] long, squeezed on the phone to about 720p before
/// uploading (the server checks again and refuses anything over its limits).
class VideoPrep {
  static const maxSeconds = 20;
  static const maxBytes = 25 * 1024 * 1024;

  /// Compresses [source]; throws [VideoPrepException] with a readable message when the clip
  /// is too long or still too big after compression.
  static Future<({List<int> bytes, String name})> prepare(XFile source) async {
    final info = await VideoCompress.getMediaInfo(source.path);
    final seconds = (info.duration ?? 0) / 1000;
    if (seconds > maxSeconds + 0.5) {
      throw const VideoPrepException('Videos can be 20 seconds at most. Trim it and try again.');
    }
    final out = await VideoCompress.compressVideo(
      source.path,
      quality: VideoQuality.MediumQuality,
      includeAudio: true,
      frameRate: 24,
      deleteOrigin: false,
    );
    final file = out?.file;
    if (file == null) throw const VideoPrepException('Could not prepare that video.');
    final bytes = await file.readAsBytes();
    if (bytes.length > maxBytes) {
      throw const VideoPrepException('That video is still too large. Try a shorter clip.');
    }
    try {
      await VideoCompress.deleteAllCache();
    } catch (_) {}
    return (bytes: bytes, name: 'clip.mp4');
  }
}

class VideoPrepException implements Exception {
  const VideoPrepException(this.message);
  final String message;
}
