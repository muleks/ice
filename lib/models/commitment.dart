import 'dart:convert';

class Commitment {
  final int? id;
  final String? serverId;
  final String? orderServerId;
  final String? farmerServerId;
  final int orderId;
  final int farmerId;
  final String? farmerName;
  final String? farmerPhone;
  final String? farmerNationalId;
  final double quantityOffered;
  final String? status;
  final String? qrCodeData;
  final String? syncStatus;
  final String committedAt;  // ← Changed to String
  final String? approvedAt;  // ← Changed to String

  Commitment({
    this.id,
    this.serverId,
    this.orderServerId,
    this.farmerServerId,
    required this.orderId,
    required this.farmerId,
    this.farmerName,
    this.farmerPhone,
    this.farmerNationalId,
    required this.quantityOffered,
    this.status = 'PENDING',
    this.qrCodeData,
    this.syncStatus = 'PENDING',
    required this.committedAt,  // ← Required String
    this.approvedAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'server_id': serverId,
    'order_server_id': orderServerId,
    'farmer_server_id': farmerServerId,
    'order_id': orderId,
    'farmer_id': farmerId,
    'farmer_name': farmerName,
    'farmer_phone': farmerPhone,
    'farmer_national_id': farmerNationalId,
    'quantity_offered': quantityOffered,
    'status': status,
    'qr_code_data': qrCodeData,
    'sync_status': syncStatus,
    'committed_at': committedAt,
    'approved_at': approvedAt,
  };

  factory Commitment.fromMap(Map<String, dynamic> map) => Commitment(
    id: map['id'],
    serverId: map['server_id'],
    orderServerId: map['order_server_id'],
    farmerServerId: map['farmer_server_id'],
    orderId: map['order_id'] ?? 0,
    farmerId: map['farmer_id'] ?? 0,
    farmerName: map['farmer_name'],
    farmerPhone: map['farmer_phone'],
    farmerNationalId: map['farmer_national_id'],
    quantityOffered: map['quantity_offered']?.toDouble() ?? 0.0,
    status: map['status'] ?? 'PENDING',
    qrCodeData: map['qr_code_data'],
    syncStatus: map['sync_status'] ?? 'PENDING',
    committedAt: map['committed_at'] ?? DateTime.now().toIso8601String(),
    approvedAt: map['approved_at'],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'server_id': serverId,
    'order_server_id': orderServerId,
    'farmer_server_id': farmerServerId,
    'order_id': orderId,
    'farmer_id': farmerId,
    'farmer_name': farmerName,
    'farmer_phone': farmerPhone,
    'farmer_national_id': farmerNationalId,
    'quantity_offered': quantityOffered,
    'status': status,
    'qr_code_data': qrCodeData,
    'sync_status': syncStatus,
    'committed_at': committedAt,
    'approved_at': approvedAt,
  };

  factory Commitment.fromJson(Map<String, dynamic> json) => Commitment(
    id: json['id'],
    serverId: json['server_id'],
    orderServerId: json['order_server_id'],
    farmerServerId: json['farmer_server_id'],
    orderId: json['order_id'] ?? 0,
    farmerId: json['farmer_id'] ?? 0,
    farmerName: json['farmer_name'],
    farmerPhone: json['farmer_phone'],
    farmerNationalId: json['farmer_national_id'],
    quantityOffered: json['quantity_offered']?.toDouble() ?? 0.0,
    status: json['status'] ?? 'PENDING',
    qrCodeData: json['qr_code_data'],
    syncStatus: json['sync_status'] ?? 'PENDING',
    committedAt: json['committed_at'] ?? DateTime.now().toIso8601String(),
    approvedAt: json['approved_at'],
  );

  String toJsonString() => jsonEncode(toJson());
  
  static Commitment fromJsonString(String jsonString) => 
      Commitment.fromJson(jsonDecode(jsonString));

  Commitment copyWith({
    int? id,
    String? serverId,
    String? orderServerId,
    String? farmerServerId,
    int? orderId,
    int? farmerId,
    String? farmerName,
    String? farmerPhone,
    String? farmerNationalId,
    double? quantityOffered,
    String? status,
    String? qrCodeData,
    String? syncStatus,
    String? committedAt,
    String? approvedAt,
  }) {
    return Commitment(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      orderServerId: orderServerId ?? this.orderServerId,
      farmerServerId: farmerServerId ?? this.farmerServerId,
      orderId: orderId ?? this.orderId,
      farmerId: farmerId ?? this.farmerId,
      farmerName: farmerName ?? this.farmerName,
      farmerPhone: farmerPhone ?? this.farmerPhone,
      farmerNationalId: farmerNationalId ?? this.farmerNationalId,
      quantityOffered: quantityOffered ?? this.quantityOffered,
      status: status ?? this.status,
      qrCodeData: qrCodeData ?? this.qrCodeData,
      syncStatus: syncStatus ?? this.syncStatus,
      committedAt: committedAt ?? this.committedAt,
      approvedAt: approvedAt ?? this.approvedAt,
    );
  }

  @override
  String toString() {
    return 'Commitment(id: $id, orderId: $orderId, farmerId: $farmerId, farmerName: $farmerName, quantity: $quantityOffered, status: $status)';
  }
}