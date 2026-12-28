import 'dart:async';
import 'dart:io' show SocketException;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' show ClientException;

/// True when [error] means "no connection" rather than a server-side refusal.
bool looksOffline(Object error) =>
    error is SocketException ||
    error is ClientException ||
    error is TimeoutException ||
    error.toString().contains('No connection');

/// What to tell the person when an online-only service fails.
String offlineMessage(String service) =>
    "You're offline. $service needs an internet connection. Check your connection and try again.";

/// A notice shown on screens that need the server (trip planner, billing, profile, fleet
/// tracking, moderation...) whenever the phone has no connection, and gone when it returns.
class OfflineBanner extends StatefulWidget {
  const OfflineBanner(this.service, {super.key, this.margin = EdgeInsets.zero});

  /// Name of the service, e.g. "The trip planner".
  final String service;
  final EdgeInsetsGeometry margin;

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner> {
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _offline = false;

  static bool _none(List<ConnectivityResult> r) =>
      r.isEmpty || r.every((c) => c == ConnectivityResult.none);

  @override
  void initState() {
    super.initState();
    Connectivity().checkConnectivity().then((r) {
      if (mounted) setState(() => _offline = _none(r));
    }).catchError((_) {});
    _sub = Connectivity().onConnectivityChanged.listen((r) {
      if (mounted) setState(() => _offline = _none(r));
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_offline) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: widget.margin,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.wifi_off_rounded, color: scheme.onErrorContainer),
        const SizedBox(width: 12),
        Expanded(
          child: Text(offlineMessage(widget.service),
              style: TextStyle(color: scheme.onErrorContainer)),
        ),
      ]),
    );
  }
}
