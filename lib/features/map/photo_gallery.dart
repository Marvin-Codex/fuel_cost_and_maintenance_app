import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../../widgets/offline_notice.dart';
import 'map_api.dart';
import 'map_models.dart';
import 'media_outbox.dart';
import 'video_prep.dart';

/// A Google-Maps style row of pictures for a place or road report: thumbnails you can swipe,
/// an "Add photo" tile, and a full-screen viewer. Pictures from other people are reviewed by
/// moderators before they appear; yours show up for you straight away, marked "In review".
class PhotoStrip extends StatefulWidget {
  const PhotoStrip({
    super.key,
    required this.api,
    required this.purpose,
    required this.targetId,
    required this.signedIn,
    this.onChanged,
  });

  final MapApi api;
  final String purpose;
  final String targetId;
  final bool signedIn;
  final VoidCallback? onChanged;

  @override
  State<PhotoStrip> createState() => _PhotoStripState();
}

class _PhotoStripState extends State<PhotoStrip> {
  List<MediaItem> _items = const [];
  bool _loading = true;
  bool _uploading = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await widget.api.pictures(widget.purpose, widget.targetId);
      if (mounted) setState(() => _items = items);
    } catch (_) {
      // Pictures are a bonus: if they cannot load, the rest of the sheet still works.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    if (!widget.signedIn) {
      setState(() => _message = 'Sign in to add pictures.');
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null) return;
    final file = await ImagePicker()
        .pickImage(source: source, maxWidth: 1800, imageQuality: 85);
    if (file == null || !mounted) return;
    setState(() {
      _uploading = true;
      _message = null;
    });
    try {
      final item = await widget.api.uploadPicture(
          widget.purpose, widget.targetId, await file.readAsBytes(), file.name);
      if (!mounted) return;
      setState(() {
        _items = [item, ..._items];
        _message = item.pending
            ? 'Thanks! Your picture will appear once a moderator has checked it.'
            : null;
      });
      widget.onChanged?.call();
    } on MapApiException catch (e) {
      if (mounted) {
        setState(() => _message = e.isOffline ? offlineMessage('Adding pictures') : e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _message =
            looksOffline(e) ? offlineMessage('Adding pictures') : 'Could not upload that picture.');
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _addVideo() async {
    if (!widget.signedIn) {
      setState(() => _message = 'Sign in to add videos.');
      return;
    }
    final file = await ImagePicker().pickVideo(
        source: ImageSource.camera, maxDuration: const Duration(seconds: VideoPrep.maxSeconds));
    if (file == null || !mounted) return;
    setState(() {
      _uploading = true;
      _message = 'Preparing video…';
    });
    ({List<int> bytes, String name})? prepared;
    try {
      final clip = await VideoPrep.prepare(file);
      prepared = clip;
      final item = await widget.api.uploadPicture(
          widget.purpose, widget.targetId, clip.bytes, clip.name,
          video: true);
      if (!mounted) return;
      setState(() {
        _items = [item, ..._items];
        _message = item.pending
            ? 'Thanks! Your video will appear once a moderator has checked it.'
            : null;
      });
      widget.onChanged?.call();
    } on VideoPrepException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } on MapApiException catch (e) {
      if (e.isOffline && prepared != null) {
        await _keepForLater(prepared.bytes);
      } else if (mounted) {
        setState(() => _message = e.message);
      }
    } catch (e) {
      if (looksOffline(e) && prepared != null) {
        await _keepForLater(prepared.bytes);
      } else if (mounted) {
        setState(() => _message = 'Could not upload that video.');
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _keepForLater(List<int> bytes) async {
    await MediaOutbox.instance.enqueueVideo(widget.purpose, widget.targetId, bytes);
    if (mounted) {
      setState(() => _message =
          'Saved on your phone. The video will upload automatically when you are back online.');
    }
  }

  Future<void> _open(int index) async {
    final removed = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _PhotoViewer(api: widget.api, items: _items, initial: index),
        fullscreenDialog: true,
      ),
    );
    if (removed != null && mounted) {
      setState(() => _items = [for (final i in _items) if (i.id != removed) i]);
      widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final addTile = InkWell(
      onTap: _uploading ? null : _add,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 110,
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          _uploading
              ? const SizedBox(
                  width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(Icons.add_a_photo_outlined, color: scheme.primary),
          const SizedBox(height: 6),
          Text(_uploading ? 'Uploading…' : 'Add photo',
              style: Theme.of(context).textTheme.labelMedium),
        ]),
      ),
    );
    final videoTile = InkWell(
      onTap: _uploading ? null : _addVideo,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 110,
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.videocam_outlined, color: scheme.primary),
          const SizedBox(height: 6),
          Text('Add video', style: Theme.of(context).textTheme.labelMedium),
          Text('20 s max', style: Theme.of(context).textTheme.labelSmall),
        ]),
      ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 110,
        child: _loading
            ? const Center(child: LinearProgressIndicator())
            : ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _items.length + 2,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  if (i == _items.length) return addTile;
                  if (i == _items.length + 1) return videoTile;
                  final item = _items[i];
                  return GestureDetector(
                    onTap: () => _open(i),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(children: [
                        Image.network(item.thumbUrl,
                            width: i == 0 ? 160 : 110,
                            height: 110,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                                width: 110,
                                color: scheme.surfaceContainerHighest,
                                child: const Icon(Icons.broken_image_outlined))),
                        if (item.isVideo)
                          const Positioned.fill(
                              child: Center(
                                  child: Icon(Icons.play_circle_fill_rounded,
                                      color: Colors.white, size: 36))),
                        if (item.pending)
                          const Positioned(
                              left: 6,
                              bottom: 6,
                              child: _Badge('In review', Icons.hourglass_top_rounded)),
                        if (item.takenOnSite)
                          const Positioned(
                              left: 6,
                              top: 6,
                              child: _Badge('On site', Icons.location_on_rounded)),
                      ]),
                    ),
                  );
                },
              ),
      ),
      ValueListenableBuilder<int>(
        valueListenable: MediaOutbox.instance.waiting,
        builder: (_, __, ___) {
          final n = MediaOutbox.instance.waitingFor(widget.purpose, widget.targetId);
          if (n == 0) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('$n video${n == 1 ? '' : 's'} waiting to upload',
                style: Theme.of(context).textTheme.bodySmall),
          );
        },
      ),
      if (_message != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(_message!, style: Theme.of(context).textTheme.bodySmall),
        ),
    ]);
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.icon);
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: Colors.white),
          const SizedBox(width: 3),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ]),
      );
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.api, required this.items, required this.initial});
  final MapApi api;
  final List<MediaItem> items;
  final int initial;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  Future<void> _delete() async {
    final item = widget.items[_index];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this picture?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.api.deletePicture(item.id);
      if (mounted) Navigator.pop(context, item.id);
    } on MapApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.items[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1} / ${widget.items.length}'),
        actions: [
          if (item.takenOnSite)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Chip(
                avatar: Icon(Icons.location_on_rounded, size: 16),
                label: Text('Taken on site'),
                visualDensity: VisualDensity.compact,
              ),
            ),
          if (item.mine)
            IconButton(
                tooltip: 'Delete', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: widget.items.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => widget.items[i].isVideo
            ? _VideoPage(url: widget.items[i].url)
            : InteractiveViewer(
          child: Center(
            child: Image.network(
              widget.items[i].url,
              fit: BoxFit.contain,
              loadingBuilder: (_, child, progress) => progress == null
                  ? child
                  : const Center(child: CircularProgressIndicator()),
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
            ),
          ),
        ),
      ),
    );
  }
}

class _VideoPage extends StatefulWidget {
  const _VideoPage({required this.url});
  final String url;

  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> {
  late final VideoPlayerController _c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _c.initialize().then((_) {
      if (mounted) {
        setState(() {});
        _c.setLooping(true);
        _c.play();
      }
    }).catchError((_) {
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const Center(
          child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48));
    }
    if (!_c.value.isInitialized) return const Center(child: CircularProgressIndicator());
    return GestureDetector(
      onTap: () => setState(() => _c.value.isPlaying ? _c.pause() : _c.play()),
      child: Center(
        child: AspectRatio(
          aspectRatio: _c.value.aspectRatio,
          child: Stack(alignment: Alignment.center, children: [
            VideoPlayer(_c),
            if (!_c.value.isPlaying)
              const Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 64),
          ]),
        ),
      ),
    );
  }
}
