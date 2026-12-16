import 'package:flutter/material.dart';
import '../services/gym_finder.dart';
import '../widgets/glass_widgets.dart';

const _blue = Color(0xFF64B5F6);

/// Gyms around the user's location, nearest first, with directions.
class GymsScreen extends StatefulWidget {
  const GymsScreen({super.key});

  @override
  State<GymsScreen> createState() => _GymsScreenState();
}

class _GymsScreenState extends State<GymsScreen> {
  GymSearchResult? _result;
  bool _loading = true;
  String? _error;
  LocationProblem? _problem;
  double? _lat, _lon; // kept even when the gym search fails, for Google Maps
  bool _approximate = false; // position is only a city-level guess

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _problem = null;
    });
    try {
      final pos = await GymFinder.currentPosition();
      _lat = pos.latitude;
      _lon = pos.longitude;
      _approximate = pos.approximate;
      // Never spin forever: the free map servers can be very slow.
      final r = await GymFinder.nearbyAt(pos.latitude, pos.longitude)
          .timeout(const Duration(seconds: 60));
      if (mounted) setState(() => _result = r);
    } on LocationProblem catch (p) {
      if (mounted) setState(() => _problem = p);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Future<bool> Function() action) async {
    final ok = await action();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.redAccent,
        content: Text('Could not open this on your phone.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        title: const Text('Gyms near me', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          const Positioned(left: -120, top: 60, child: GlowOrb(size: 320, color: _blue)),
          RefreshIndicator(
            color: kGreen,
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
              children: [
                _mapsButton(r),
                const SizedBox(height: 14),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.only(top: 90),
                    child: Column(
                      children: [
                        CircularProgressIndicator(color: kGreen),
                        SizedBox(height: 14),
                        Text('Finding gyms around you…', style: TextStyle(color: Colors.white60)),
                      ],
                    ),
                  )
                else if (_problem != null)
                  _problemCard(_problem!)
                else if (_error != null)
                  _mapsFallbackCard(Icons.cloud_off_rounded,
                      'The free gym map is not answering right now. Google Maps can show every gym around you.')
                else if (r != null && r.gyms.isEmpty)
                  _mapsFallbackCard(Icons.search_off_rounded,
                      'No gyms are listed within ${r.radiusKm} km on the free open map. '
                      'Google Maps has the full list for your area.')
                else if (r != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 10),
                    child: Text(
                        '${r.gyms.length} found within ${r.radiusKm} km • nearest first'
                        '${_approximate ? ' • around your city (GPS not available)' : ''}',
                        style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
                  ),
                  for (final g in r.gyms)
                    Padding(padding: const EdgeInsets.only(bottom: 10), child: _gymCard(g)),
                  const SizedBox(height: 8),
                  Text(
                    r.fromGoogle
                        ? 'Gym data from Google Maps.'
                        : 'Gym data from OpenStreetMap. Some gyms may be missing: Google Maps shows more.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white30, fontSize: 11, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mapsButton(GymSearchResult? r) {
    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: Colors.white24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        ),
        onPressed: () => _open(() => GymFinder.searchInMaps(_lat ?? r?.lat, _lon ?? r?.lon)),
        icon: const Icon(Icons.map_rounded, color: kGreen),
        label: const Text('Open in Google Maps', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
  }

  Widget _gymCard(Gym g) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(shape: BoxShape.circle, color: kGreen.withOpacity(0.16)),
                child: const Icon(Icons.fitness_center_rounded, color: kGreen, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    if (g.rating > 0) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 15, color: Colors.amber),
                          const SizedBox(width: 3),
                          Text(g.rating.toStringAsFixed(1),
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ],
                    if (g.address.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(g.address,
                          style: const TextStyle(color: Colors.white54, fontSize: 12.5, height: 1.3)),
                    ],
                    if (g.hours.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.schedule_rounded, size: 14, color: Colors.white38),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(g.hours,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(g.distanceText,
                  style: const TextStyle(color: kOrange, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _action(Icons.directions_rounded, 'Directions', () => _open(() => GymFinder.directions(g)),
                  primary: true),
              if (g.phone.isNotEmpty) _action(Icons.call_rounded, 'Call', () => _open(() => GymFinder.call(g))),
              if (g.website.isNotEmpty)
                _action(Icons.language_rounded, 'Website', () => _open(() => GymFinder.website(g))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap, {bool primary = false}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: primary ? kGreen : Colors.white10,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: primary ? Colors.black : Colors.white),
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: primary ? Colors.black : Colors.white)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _problemCard(LocationProblem p) {
    return GlassCard(
      tint: kOrange,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.location_off_rounded, color: kOrange, size: 30),
          const SizedBox(height: 10),
          Text(p.message, style: const TextStyle(color: Colors.white70, height: 1.4)),
          const SizedBox(height: 14),
          Row(
            children: [
              if (p.openSettings || p.openLocation)
                TextButton(
                  onPressed: () =>
                      p.openSettings ? GymFinder.openAppSettings() : GymFinder.openLocationSettings(),
                  child: const Text('Open settings',
                      style: TextStyle(color: kGreen, fontWeight: FontWeight.w800)),
                ),
              TextButton(
                onPressed: _load,
                child: const Text('Try again',
                    style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          if (!p.openSettings && !p.openLocation)
            TextButton.icon(
              onPressed: () => _open(() => GymFinder.searchInMaps(null, null)),
              icon: const Icon(Icons.map_rounded, color: kGreen, size: 18),
              label: const Text('Show gyms in Google Maps',
                  style: TextStyle(color: kGreen, fontWeight: FontWeight.w800)),
            ),
        ],
      ),
    );
  }

  /// When the in-app list cannot help, send the user straight to Google
  /// Maps, which always has the full gym list.
  Widget _mapsFallbackCard(IconData icon, String text) {
    return GlassCard(
      tint: kGreen,
      child: Column(
        children: [
          Icon(icon, size: 34, color: Colors.white54),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.4)),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kGreen,
                foregroundColor: Colors.black,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
              ),
              onPressed: () => _open(() => GymFinder.searchInMaps(_lat, _lon)),
              icon: const Icon(Icons.map_rounded),
              label: const Text('Show gyms in Google Maps', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
          TextButton(
            onPressed: _load,
            child: const Text('Try again', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
