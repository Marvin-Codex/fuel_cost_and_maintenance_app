import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/api_service.dart';

const legalDocuments = <(String slug, String title)>[
  ('terms', 'Terms of Service'),
  ('privacy', 'Privacy Policy'),
  ('community', 'Community Guidelines'),
];

/// Opens one legal document (public, no sign-in needed).
Future<void> openLegal(BuildContext context, ApiService api, String slug) {
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => LegalPage(api: api, slug: slug)),
  );
}

/// Renders a legal document served by the backend, the same text the website shows.
class LegalPage extends StatefulWidget {
  const LegalPage({super.key, required this.api, required this.slug});
  final ApiService api;
  final String slug;

  @override
  State<LegalPage> createState() => _LegalPageState();
}

class _LegalPageState extends State<LegalPage> {
  Map<String, dynamic>? _doc;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.api.request('GET', '/api/v1/auth/legal/${widget.slug}/');
      if (!mounted) return;
      if (res.statusCode == 200) {
        setState(() => _doc = jsonDecode(res.body) as Map<String, dynamic>);
      } else {
        setState(() => _error = 'This document could not be loaded.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'No connection. Connect to the internet to read this document.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Consecutive "- " lines become one bulleted block; other lines are paragraphs.
  List<Widget> _body(List<dynamic> lines, TextTheme text) {
    final out = <Widget>[];
    for (final raw in lines) {
      final line = raw.toString();
      if (line.startsWith('- ')) {
        out.add(Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('•  '),
            Expanded(child: Text(line.substring(2), style: text.bodyMedium?.copyWith(height: 1.45))),
          ]),
        ));
      } else {
        out.add(Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(line, style: text.bodyMedium?.copyWith(height: 1.5)),
        ));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final doc = _doc;
    return Scaffold(
      appBar: AppBar(title: Text(doc?['title']?.toString() ?? 'Legal')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text('Try again')),
                    ]),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    Text('Version ${doc?['version']} · last updated ${doc?['updated']}',
                        style: text.bodySmall),
                    const SizedBox(height: 8),
                    Text(doc?['summary']?.toString() ?? '', style: text.bodyLarge),
                    for (final s in (doc?['sections'] as List? ?? const [])) ...[
                      const SizedBox(height: 18),
                      Text(s['heading'].toString(), style: text.titleMedium),
                      const SizedBox(height: 6),
                      ..._body(s['body'] as List, text),
                    ],
                  ],
                ),
    );
  }
}
