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
    // Length check: skipped (not fatal) when the plugin cannot read the file; the camera already
    // stops at maxSeconds and the server checks again.
    try {
      final info = await VideoCompress.getMediaInfo(source.path);
      final seconds = (info.duration ?? 0) / 1000;
      if (seconds > maxSeconds + 0.5) {
        throw const VideoPrepException('Videos can be 20 seconds at most. Trim it and try again.');
      }
    } on VideoPrepException {
      rethrow;
    } catch (_) {}

    // Compression is a nicety. The plugin returns null or throws on some phones/files (or when
    // another compression is still running), so fall back to the original if it fits.
    List<int>? bytes;
    try {
      await VideoCompress.cancelCompression();
    } catch (_) {}
    try {
      final out = await VideoCompress.compressVideo(
        source.path,
        quality: VideoQuality.MediumQuality,
        includeAudio: true,
        frameRate: 24,
        deleteOrigin: false,
      );
      final file = out?.file;
      if (file != null) bytes = await file.readAsBytes();
    } catch (_) {}

    if (bytes == null || bytes.isEmpty) {
      bytes = await source.readAsBytes();
      if (bytes.length > maxBytes) {
        throw const VideoPrepException(
            'That video is too large and could not be compressed. Record a shorter clip (20 seconds at most).');
      }
    } else if (bytes.length > maxBytes) {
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
