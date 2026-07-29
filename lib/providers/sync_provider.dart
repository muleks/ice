import 'package:flutter_riverpod/flutter_riverpod.dart';

enum SyncStatus { offline, syncing, online }

final syncStatusProvider = StateProvider<SyncStatus>((ref) => SyncStatus.offline);
final syncProgressProvider = StateProvider<double>((ref) => 0.0);
final syncErrorProvider = StateProvider<String?>((ref) => null);
final isSyncingProvider = StateProvider<bool>((ref) => false);