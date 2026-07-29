import 'dart:convert';

class Order {
  final int? id;
  final String? serverId;
  final String productType;
  final double totalNeeded;
  final double approvedQuantity;
  final String? deadline;
  final String? status; // OPEN, CLOSED
  final DateTime createdAt;

  Order({
    this.id,
    this.serverId,
    required this.productType,
    required this.totalNeeded,
    this.approvedQuantity = 0,
    this.deadline,
    this.status = 'OPEN',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  // Computed properties
  double get remainingQuantity => totalNeeded - approvedQuantity;
  bool get isOpen {
    final normalized = (status ?? '').toUpperCase();
    return normalized == 'OPEN' || normalized == 'NEW' || normalized.isEmpty;
  }

  bool get isClosed => (status ?? '').toUpperCase() == 'CLOSED';
  bool get isCommitted => (status ?? '').toUpperCase() == 'COMMITTED';
  bool get isCancelled => (status ?? '').toUpperCase() == 'CANCELLED';
  bool get isExpired => (status ?? '').toUpperCase() == 'EXPIRED';
  String get displayStatus {
    final normalized = (status ?? '').toUpperCase();
    if (normalized == 'COMMITTED') return 'Committed';
    if (normalized == 'CANCELLED') return 'Cancelled';
    if (normalized == 'CLOSED') return 'Closed';
    return 'Open';
  }
  
  // Check if deadline has passed
  bool get isDeadlinePassed {
    if (deadline == null) return false;
    try {
      final deadlineDate = DateTime.parse(deadline!);
      return DateTime.now().isAfter(deadlineDate);
    } catch (_) {
      return false;
    }
  }

  // Format deadline for display
  String get formattedDeadline {
    if (deadline == null) return 'No deadline';
    try {
      final date = DateTime.parse(deadline!);
      return '${date.day}/${date.month}/${date.year}';
    } catch (_) {
      return deadline!;
    }
  }

  // Format created date for display
  String get formattedCreatedAt {
    return '${createdAt.day}/${createdAt.month}/${createdAt.year} ${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}';
  }

  // Get days until deadline
  int? get daysUntilDeadline {
    if (deadline == null) return null;
    try {
      final deadlineDate = DateTime.parse(deadline!);
      return deadlineDate.difference(DateTime.now()).inDays;
    } catch (_) {
      return null;
    }
  }

  static double _toDouble(dynamic v, [double fallback = 0.0]) {
    if (v == null) return fallback;
    if (v is num) return v.toDouble();
    if (v is String) {
      try {
        return double.parse(v.replaceAll(',', ''));
      } catch (_) {
        return fallback;
      }
    }
    return fallback;
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'server_id': serverId,
    'product_type': productType,
    'total_needed': totalNeeded,
    'approved_quantity': approvedQuantity,
    'deadline': deadline,
    'status': status,
    'created_at': createdAt.toIso8601String(),
  };

  static String _getString(Map<String, dynamic> map, List<String> keys, [String fallback = '']) {
    for (final key in keys) {
      final value = map[key];
      if (value is String && value.isNotEmpty) return value;
      if (value != null) return value.toString();
    }
    return fallback;
  }

  static double _getDouble(Map<String, dynamic> map, List<String> keys, [double fallback = 0.0]) {
    for (final key in keys) {
      if (!map.containsKey(key)) continue;
      final value = map[key];
      final parsed = _toDouble(value, double.nan);
      if (parsed.isFinite) return parsed;
    }
    return fallback;
  }

  factory Order.fromMap(Map<String, dynamic> map) => Order(
    id: map['id'],
    serverId: _getString(map, ['server_id', 'serverId']),
    productType: _getString(map, ['product_type', 'productType']),
    totalNeeded: _getDouble(map, ['total_needed', 'totalNeeded']),
    approvedQuantity: _getDouble(map, ['approved_quantity', 'approvedQuantity']),
    deadline: _getString(map, ['deadline']),
    status: _getString(map, ['status'], 'OPEN'),
    createdAt: map['created_at'] != null 
        ? DateTime.parse(map['created_at']) 
        : DateTime.now(),
  );

  factory Order.fromJson(Map<String, dynamic> json) {
    final dynamic rawId = json['id'];
    final int? id = rawId is int ? rawId : null;
    final String serverId = _getString(json, ['server_id', 'serverId', 'id'], '');

    return Order(
      id: id,
      serverId: serverId.isNotEmpty ? serverId : null,
      productType: _getString(json, ['product_type', 'productType']),
      totalNeeded: _getDouble(json, ['total_needed', 'totalNeeded']),
      approvedQuantity: _getDouble(json, ['approved_quantity', 'approvedQuantity']),
      deadline: _getString(json, ['deadline']),
      status: _getString(json, ['status'], 'OPEN'),
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'] as String) 
          : DateTime.now(),
    );
  }

  factory Order.fromTraceMarkBackend(Map<String, dynamic> json) {
    final orderId = json['orderid']?.toString() ?? json['order_id']?.toString();
    final items = json['order items'] ?? json['items'] ?? json['password'] ?? '';
    final productType = items.toString().isNotEmpty
        ? items.toString()
        : 'Order ${orderId ?? 'unknown'}';

    return Order(
      serverId: orderId,
      productType: productType,
      totalNeeded: _toDouble(json['Qty']),
      approvedQuantity: 0.0,
      deadline: json['Expected Delivery']?.toString(),
      status: 'OPEN',
      createdAt: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'server_id': serverId,
    'product_type': productType,
    'total_needed': totalNeeded,
    'approved_quantity': approvedQuantity,
    'deadline': deadline,
    'status': status,
    'created_at': createdAt.toIso8601String(),
  };

  String toJsonString() => jsonEncode(toJson());
  
  static Order fromJsonString(String jsonString) => 
      Order.fromJson(jsonDecode(jsonString));

  Order copyWith({
    int? id,
    String? serverId,
    String? productType,
    double? totalNeeded,
    double? approvedQuantity,
    String? deadline,
    String? status,
    DateTime? createdAt,
  }) {
    return Order(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      productType: productType ?? this.productType,
      totalNeeded: totalNeeded ?? this.totalNeeded,
      approvedQuantity: approvedQuantity ?? this.approvedQuantity,
      deadline: deadline ?? this.deadline,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'Order(id: $id, productType: $productType, totalNeeded: $totalNeeded, remaining: $remainingQuantity, status: $status)';
  }
}