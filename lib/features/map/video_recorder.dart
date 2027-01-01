import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'video_prep.dart';

/// Opens the in-app recorder and returns the clip, or null when cancelled. Unlike the phone's own
/// camera app (which many phones let run past any limit), this stops by itself at
/// [VideoPrep.maxSeconds] and shows the time left while recording.
Future<XFile?> recordClip(BuildContext context) => Navigator.of(context).push<XFile>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => const VideoRecorderPage()),
    );

class VideoRecorderPage extends StatefulWidget {
  const VideoRecorderPage({super.key});

  @override
  State<VideoRecorderPage> createState() => _VideoRecorderPageState();
}

class _VideoRecorderPageState extends State<VideoRecorderPage> with WidgetsBindingObserver {
  CameraController? _controller;
  Timer? _ticker;
  int _elapsedMs = 0;
  bool _recording = false;
  bool _finishing = false;
  String? _error;

  static const _limitMs = VideoPrep.maxSeconds * 1000;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _error = 'No camera found on this device.');
        return;
      }
      final back = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first);
      final controller = CameraController(back, ResolutionPreset.medium, enableAudio: true);
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _error = (e.code.contains('Denied') || e.code.contains('denied'))
          ? 'Allow camera and microphone access in Settings to record a video.'
          : 'Could not open the camera.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open the camera.');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Leaving the app mid-recording would leave the camera locked; finish the clip instead.
    if (state == AppLifecycleState.inactive && _recording) _stop();
  }

  Future<void> _record() async {
    final c = _controller;
    if (c == null || _recording || _finishing) return;
    try {
      await c.startVideoRecording();
    } on CameraException {
      if (mounted) setState(() => _error = 'Could not start recording.');
      return;
    }
    _elapsedMs = 0;
    setState(() => _recording = true);
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _elapsedMs += 100;
      if (_elapsedMs >= _limitMs) {
        _stop();
      } else if (mounted) {
        setState(() {});
      }
    });
  }

  Future<void> _stop() async {
    final c = _controller;
    if (c == null || !_recording || _finishing) return;
    _finishing = true;
    _ticker?.cancel();
    try {
      final file = await c.stopVideoRecording();
      if (mounted) Navigator.of(context).pop(file);
    } on CameraException {
      if (mounted) {
        setState(() {
          _recording = false;
          _finishing = false;
          _error = 'Could not save the recording. Try again.';
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  String _clock(int ms) {
    final s = (ms / 1000).floor();
    return '0:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final left = ((_limitMs - _elapsedMs) / 1000).ceil().clamp(0, VideoPrep.maxSeconds);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(_error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 16)),
                      ),
                    )
                  : c == null
                      ? const Center(child: CircularProgressIndicator())
                      : Center(child: CameraPreview(c)),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: IconButton(
                color: Colors.white,
                icon: const Icon(Icons.close),
                tooltip: 'Cancel',
                onPressed: _finishing ? null : () => Navigator.of(context).pop(),
              ),
            ),
            Positioned(
              top: 16,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _recording ? Colors.red.withOpacity(0.85) : Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _recording
                        ? '● ${_clock(_elapsedMs)} / ${_clock(_limitMs)}  ·  ${left}s left'
                        : 'Up to ${VideoPrep.maxSeconds} seconds',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
            if (_recording)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  value: (_elapsedMs / _limitMs).clamp(0.0, 1.0),
                  minHeight: 4,
                  color: Colors.red,
                  backgroundColor: Colors.white24,
                ),
              ),
            if (_error == null && c != null)
              Positioned(
                bottom: 28,
                left: 0,
                right: 0,
                child: Center(
                  child: GestureDetector(
                    onTap: _recording ? _stop : _record,
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                      padding: const EdgeInsets.all(8),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: _recording ? BoxShape.rectangle : BoxShape.circle,
                          borderRadius: _recording ? BorderRadius.circular(8) : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
