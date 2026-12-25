import 'package:flutter/material.dart';

/// Labelled input with a leading icon and unit suffix; borders and fill come from the app theme.
InputDecoration fieldDecoration(
  BuildContext context,
  String label, {
  IconData? icon,
  String? suffix,
  String? hint,
  String? helper,
  String? error,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    helperText: helper,
    errorText: error,
    prefixIcon: icon == null ? null : Icon(icon, size: 20),
    suffixText: suffix,
  );
}
