import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

/// Ensures location permission is available. Shows dialogs to explain why
/// permission is needed and guides the user to app settings when permanently
/// denied.
Future<void> ensureLocationPermission(BuildContext context) async {
  try {
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      if (!context.mounted) return;
      final allow = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Location Permission'),
          content: const Text('FarmGate needs access to your location to capture GPS coordinates.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Skip')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Allow')),
          ],
        ),
      );

      if (allow == true) {
        permission = await Geolocator.requestPermission();
        if (!context.mounted) return;
      } else {
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Location Permanently Denied'),
          content: const Text('Location permissions are permanently denied. Please open app settings to enable location access.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await Geolocator.openAppSettings();
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
    }
  } catch (_) {
    // ignore errors here; permission flow is best-effort
  }
}
