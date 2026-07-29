// ============================================================================
// PRODUCT MODEL
// ============================================================================
// Represents a farmer's agricultural product with all its properties.
// Supports offline-first storage with SQLite and JSON serialization.
// ============================================================================

import 'dart:convert';

class Product {
  // ==========================================================================
  // PROPERTIES
  // ==========================================================================

  /// Local database ID (auto-generated)
  final int? id;

  /// Server ID from backend (null until synced)
  final String? serverId;

  /// ID of the farmer who owns this product
  final int farmerId;

  /// Name of the crop/product (e.g., "Maize", "Beans")
  final String cropName;

  /// Quantity available (in the specified unit)
  final double quantity;

  /// Unit of measurement: KG, TON, BAG, etc.
  final String unit;

  /// Local file paths of uploaded product photos
  final List<String> photosLocalPaths;

  /// Whether this product is registered with EFris
  final bool efrisRegistered;

  /// Sync status: 'PENDING', 'SYNCED', 'ERROR'
  final String syncStatus;

  /// When the product was created
  final DateTime createdAt;

  // ==========================================================================
  // CONSTRUCTOR
  // ==========================================================================

  Product({
    this.id,
    this.serverId,
    required this.farmerId,
    required this.cropName,
    required this.quantity,
    this.unit = 'KG',
    this.photosLocalPaths = const [],
    this.efrisRegistered = false,
    this.syncStatus = 'PENDING',
    required this.createdAt,
  });

  // ==========================================================================
  // COMPUTED PROPERTIES
  // ==========================================================================

  /// Whether the product has been synced to the server
  bool get isSynced => syncStatus == 'SYNCED';

  /// Whether the product is pending sync
  bool get isPending => syncStatus == 'PENDING';

  /// Whether the product has sync error
  bool get hasError => syncStatus == 'ERROR';

  /// Whether the product has photos
  bool get hasPhotos => photosLocalPaths.isNotEmpty;

  /// Display name with crop and quantity
  String get displayName => '$cropName (${quantity.toStringAsFixed(0)} $unit)';

  // ==========================================================================
  // DATABASE CONVERSION (SQLite)
  // ==========================================================================

  /// Converts Product to Map for SQLite storage
  Map<String, dynamic> toMap() => {
    'id': id,
    'server_id': serverId,
    'farmer_id': farmerId,
    'crop_name': cropName,
    'quantity': quantity,
    'unit': unit,
    'photos_local_paths': jsonEncode(photosLocalPaths),
    'efris_registered': efrisRegistered ? 1 : 0,
    'sync_status': syncStatus,
    'created_at': createdAt.toIso8601String(),
  };

  /// Creates Product from SQLite Map
  factory Product.fromMap(Map<String, dynamic> map) => Product(
    id: map['id'],
    serverId: map['server_id'],
    farmerId: map['farmer_id'] ?? 0,
    cropName: map['crop_name'] ?? '',
    quantity: (map['quantity'] ?? 0).toDouble(),
    unit: map['unit'] ?? 'KG',
    photosLocalPaths: map['photos_local_paths'] != null
        ? List<String>.from(jsonDecode(map['photos_local_paths']))
        : [],
    efrisRegistered: map['efris_registered'] == 1,
    syncStatus: map['sync_status'] ?? 'PENDING',
    createdAt: map['created_at'] != null
        ? DateTime.parse(map['created_at'])
        : DateTime.now(),
  );

  // ==========================================================================
  // API CONVERSION (JSON)
  // ==========================================================================

  /// Converts Product to JSON for API requests
  Map<String, dynamic> toJson() => {
    'crop_name': cropName,
    'quantity': quantity,
    'unit': unit,
    'photo_paths': photosLocalPaths,
    'farmer_id': farmerId,
  };

  /// Creates Product from API JSON response
  factory Product.fromJson(Map<String, dynamic> json) {
    // Safely convert id to int (handle both int and string types)
    int? parsedId;
    final id = json['id'];
    if (id != null) {
      if (id is int) {
        parsedId = id;
      } else if (id is String) {
        parsedId = int.tryParse(id);
      }
    }
    
    // Safely convert farmer_id to int (handle both int and string types)
    int parsedFarmerId = 0;
    final farmerId = json['farmer_id'];
    if (farmerId != null) {
      if (farmerId is int) {
        parsedFarmerId = farmerId;
      } else if (farmerId is String) {
        parsedFarmerId = int.tryParse(farmerId) ?? 0;
      }
    }
    
    // Safely convert quantity to double
    double parsedQuantity = 0;
    final quantity = json['quantity'];
    if (quantity != null) {
      if (quantity is double) {
        parsedQuantity = quantity;
      } else if (quantity is int) {
        parsedQuantity = quantity.toDouble();
      } else if (quantity is String) {
        parsedQuantity = double.tryParse(quantity) ?? 0;
      }
    }
    
    return Product(
      id: parsedId,
      serverId: json['server_id'],
      farmerId: parsedFarmerId,
      cropName: json['crop_name'] ?? '',
      quantity: parsedQuantity,
      unit: json['unit'] ?? 'KG',
      photosLocalPaths: json['photos_local_paths'] != null
          ? List<String>.from(json['photos_local_paths'] as List)
          : [],
      efrisRegistered: json['efris_registered'] == 1 || json['efris_registered'] == true,
      syncStatus: json['sync_status'] ?? 'PENDING',
      createdAt: json['created_at'] is String
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }

  // ==========================================================================
  // JSON STRING HELPERS
  // ==========================================================================

  /// Converts Product to JSON string
  String toJsonString() => jsonEncode(toJson());

  /// Creates Product from JSON string
  static Product fromJsonString(String jsonString) =>
      Product.fromJson(jsonDecode(jsonString));

  // ==========================================================================
  // IMMUTABLE UPDATE
  // ==========================================================================

  /// Creates a copy of this Product with updated fields
  Product copyWith({
    int? id,
    String? serverId,
    int? farmerId,
    String? cropName,
    double? quantity,
    String? unit,
    List<String>? photosLocalPaths,
    bool? efrisRegistered,
    String? syncStatus,
    DateTime? createdAt,
  }) {
    return Product(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      farmerId: farmerId ?? this.farmerId,
      cropName: cropName ?? this.cropName,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      photosLocalPaths: photosLocalPaths ?? this.photosLocalPaths,
      efrisRegistered: efrisRegistered ?? this.efrisRegistered,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  // ==========================================================================
  // EQUALITY & STRING REPRESENTATION
  // ==========================================================================

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Product &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          serverId == other.serverId;

  @override
  int get hashCode => id.hashCode ^ serverId.hashCode;

  @override
  String toString() => 'Product(id: $id, cropName: $cropName, quantity: $quantity $unit)';
}