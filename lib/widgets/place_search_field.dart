import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../features/map/map_api.dart';
import '../features/map/map_models.dart';

/// A text field that finds places by name as you type: community places (garages, fuel
/// stations…) first, then OpenStreetMap. Typing "lat, lon" still works and is not searched.
class PlaceSearchField extends StatefulWidget {
  const PlaceSearchField({
    super.key,
    required this.api,
    required this.controller,
    required this.labelText,
    required this.hintText,
    required this.prefixIcon,
    required this.onPicked,
    required this.onTextChanged,
    this.suffixIcon,
  });

  final MapApi api;
  final TextEditingController controller;
  final String labelText;
  final String hintText;
  final Widget prefixIcon;
  final Widget? suffixIcon;

  /// The user chose a suggestion. The controller text is already updated.
  final void Function(LatLng point, String label) onPicked;

  /// The user typed (not a programmatic change): any earlier pick no longer applies.
  final ValueChanged<String> onTextChanged;

  @override
  State<PlaceSearchField> createState() => _PlaceSearchFieldState();
}

class _PlaceSearchFieldState extends State<PlaceSearchField> {
  static final _coords = RegExp(r'^\s*-?\d+(\.\d+)?\s*,\s*-?\d+(\.\d+)?\s*$');

  Timer? _debounce;
  int _seq = 0; // drops answers for text that has since changed
  List<PlaceHit> _hits = const [];
  bool _busy = false;
  String? _note;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _changed(String value) {
    widget.onTextChanged(value);
    _debounce?.cancel();
    final query = value.trim();
    final seq = ++_seq;
    if (query.length < 2 || _coords.hasMatch(query)) {
      setState(() {
        _hits = const [];
        _busy = false;
        _note = null;
      });
      return;
    }
    setState(() => _busy = true);
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final hits = await widget.api.searchPlaces(query);
        if (!mounted || seq != _seq) return;
        setState(() {
          _hits = hits;
          _busy = false;
          _note = hits.isEmpty ? 'No places found. Try another name.' : null;
        });
      } on MapApiException catch (e) {
        if (!mounted || seq != _seq) return;
        setState(() {
          _hits = const [];
          _busy = false;
          _note = e.isOffline
              ? 'No connection. Enter coordinates as "lat, lon" instead.'
              : e.message;
        });
      }
    });
  }

  void _pick(PlaceHit hit) {
    _debounce?.cancel();
    _seq++; // ignore any search still in flight
    widget.controller.text = hit.shortLabel;
    widget.controller.selection =
        TextSelection.collapsed(offset: widget.controller.text.length);
    setState(() {
      _hits = const [];
      _note = null;
      _busy = false;
    });
    widget.onPicked(hit.point, hit.shortLabel);
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: widget.controller,
          onChanged: _changed,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: widget.labelText,
            hintText: widget.hintText,
            prefixIcon: widget.prefixIcon,
            suffixIcon: _busy
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : widget.suffixIcon,
          ),
        ),
        if (_note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Text(_note!,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant)),
          ),
        if (_hits.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(top: 6),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final hit in _hits)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      hit.isCommunity ? Icons.verified_rounded : Icons.place_outlined,
                      color: hit.isCommunity ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                    title: Text(hit.primary, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      [hit.kind, hit.secondary].where((s) => s.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _pick(hit),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
