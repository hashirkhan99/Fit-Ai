import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

String formatDate(DateTime d) => DateFormat('EEE, d MMM yyyy').format(d);

String formatDateTime(DateTime d) => DateFormat('d MMM yyyy, h:mm a').format(d);

/// Stored as "HH:mm" so schedule rows sort correctly as plain strings.
String timeToText(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

TimeOfDay textToTime(String s) {
  final parts = s.split(':');
  if (parts.length != 2) return const TimeOfDay(hour: 8, minute: 30);
  return TimeOfDay(
    hour: int.tryParse(parts[0]) ?? 8,
    minute: int.tryParse(parts[1]) ?? 30,
  );
}

/// "13:05" -> "1:05 PM"
String prettyTime(String s) {
  final t = textToTime(s);
  return DateFormat('h:mm a').format(DateTime(2000, 1, 1, t.hour, t.minute));
}
