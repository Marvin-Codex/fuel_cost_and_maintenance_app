import 'package:flutter/material.dart';

/// Disposes [controllers] when the widget leaves the tree. Use it inside a dialog's builder:
/// disposing right after `await showDialog` is too early, because the dialog is still animating
/// out and its text fields still use the controllers.
class ControllerOwner extends StatefulWidget {
  const ControllerOwner({super.key, required this.controllers, required this.child});

  final List<TextEditingController> controllers;
  final Widget child;

  @override
  State<ControllerOwner> createState() => _ControllerOwnerState();
}

class _ControllerOwnerState extends State<ControllerOwner> {
  @override
  void dispose() {
    for (final c in widget.controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
