/// A clock that never runs backwards. Paid-plan expiry and the 30-day check-in read this,
/// so winding the phone clock back gains nothing offline.
///
/// - Keeps a high-water mark of the latest time ever seen; [now] returns max(device, mark).
/// - If the device clock reads earlier than the mark ([tolerance] allowed), [tampered] is set.
///   A paid package then needs an online sync, which clears it by re-anchoring to server time.
class TrustedClock {
  TrustedClock({DateTime Function()? source, this.tolerance = const Duration(minutes: 5)})
      : _source = source ?? DateTime.now;

  final DateTime Function() _source;
  final Duration tolerance;

  DateTime? _highWater;
  bool tampered = false;

  /// Set when the mark moves forward enough to be worth persisting.
  bool needsSave = false;

  DateTime? get highWater => _highWater;

  void restore(String? stored, {bool wasTampered = false}) {
    final at = stored == null ? null : DateTime.tryParse(stored);
    if (at != null) _highWater = at;
    tampered = tampered || wasTampered;
  }

  DateTime now() {
    final device = _source();
    final mark = _highWater;
    if (mark == null) {
      _highWater = device;
      needsSave = true;
      return device;
    }
    if (device.isBefore(mark.subtract(tolerance))) {
      if (!tampered) needsSave = true;
      tampered = true;
      return mark;
    }
    if (device.isAfter(mark)) {
      if (device.difference(mark) > const Duration(minutes: 1)) needsSave = true;
      _highWater = device;
      return device;
    }
    return mark;
  }

  /// A successful online sync: the server's time is the truth, so reset to it.
  void anchor(DateTime serverTime) {
    _highWater = serverTime;
    tampered = false;
    needsSave = true;
  }
}
