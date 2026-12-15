import 'package:url_launcher/url_launcher.dart';

/// YouTube search link for an exercise tutorial. A search (not one fixed
/// video) always works, and YouTube ranks the clearest, most-watched
/// tutorials first.
Uri exerciseVideoUri(String name, [String query = '']) {
  final q = query.trim().isNotEmpty ? query.trim() : '$name exercise proper form tutorial';
  return Uri.https('www.youtube.com', '/results', {'search_query': q});
}

/// Opens the tutorial search in the YouTube app (or the browser).
Future<bool> openExerciseVideo(String name, [String query = '']) async {
  final uri = exerciseVideoUri(name, query);
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return true;
  } catch (_) {}
  return launchUrl(uri);
}
