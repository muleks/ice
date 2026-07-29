class FarmerPreferences {
  final int? id;
  final int farmerId;
  final bool enableSoundAlerts;
  final bool enableVibrationAlerts;
  final List<String> autoAcceptProductTypes; // Products to auto-accept
  final int callTimeoutSeconds; // How long to ring before auto-reject
  final bool enableAutoAccept;

  FarmerPreferences({
    this.id,
    required this.farmerId,
    this.enableSoundAlerts = true,
    this.enableVibrationAlerts = true,
    this.autoAcceptProductTypes = const [],
    this.callTimeoutSeconds = 60,
    this.enableAutoAccept = false,
  });

  FarmerPreferences copyWith({
    int? id,
    int? farmerId,
    bool? enableSoundAlerts,
    bool? enableVibrationAlerts,
    List<String>? autoAcceptProductTypes,
    int? callTimeoutSeconds,
    bool? enableAutoAccept,
  }) {
    return FarmerPreferences(
      id: id ?? this.id,
      farmerId: farmerId ?? this.farmerId,
      enableSoundAlerts: enableSoundAlerts ?? this.enableSoundAlerts,
      enableVibrationAlerts: enableVibrationAlerts ?? this.enableVibrationAlerts,
      autoAcceptProductTypes: autoAcceptProductTypes ?? this.autoAcceptProductTypes,
      callTimeoutSeconds: callTimeoutSeconds ?? this.callTimeoutSeconds,
      enableAutoAccept: enableAutoAccept ?? this.enableAutoAccept,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'farmer_id': farmerId,
      'enable_sound_alerts': enableSoundAlerts ? 1 : 0,
      'enable_vibration_alerts': enableVibrationAlerts ? 1 : 0,
      'auto_accept_products': autoAcceptProductTypes.join(','),
      'call_timeout_seconds': callTimeoutSeconds,
      'enable_auto_accept': enableAutoAccept ? 1 : 0,
    };
  }

  factory FarmerPreferences.fromMap(Map<String, dynamic> map) {
    final productsStr = map['auto_accept_products'] as String?;
    final products = productsStr?.isNotEmpty == true ? productsStr!.split(',') : <String>[];
    
    return FarmerPreferences(
      id: map['id'] as int?,
      farmerId: map['farmer_id'] as int,
      enableSoundAlerts: (map['enable_sound_alerts'] as int?) == 1,
      enableVibrationAlerts: (map['enable_vibration_alerts'] as int?) == 1,
      autoAcceptProductTypes: products,
      callTimeoutSeconds: map['call_timeout_seconds'] as int? ?? 60,
      enableAutoAccept: (map['enable_auto_accept'] as int?) == 1,
    );
  }

  bool shouldAutoAccept(String productType) {
    return enableAutoAccept && autoAcceptProductTypes.contains(productType);
  }
}
