import 'dart:convert';

class Farmer {
  final int? id;
  final String? serverId;
  final String name;
  final String phone;
  final String nationalId;
  final String? email;
  final String? address;
  final double? gpsLatitude;
  final double? gpsLongitude;
  final String? efrisCode;
  final String role;
  final String? passwordHash;
  final String status;
  final String syncStatus;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Farmer({
    this.id,
    this.serverId,
    required this.name,
    required this.phone,
    required this.nationalId,
    this.email,
    this.address,
    this.gpsLatitude,
    this.gpsLongitude,
    this.efrisCode,
    this.role = 'FARMER',
    this.passwordHash,
    this.status = 'PENDING',
    this.syncStatus = 'PENDING',
    DateTime? createdAt,
    this.updatedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
    'id': id,
    'server_id': serverId,
    'name': name,
    'phone': phone,
    'national_id': nationalId,
    'email': email,
    'address': address,
    'gps_latitude': gpsLatitude,
    'gps_longitude': gpsLongitude,
    'efris_code': efrisCode,
    'role': role,
    'password_hash': passwordHash,
    'status': status,
    'sync_status': syncStatus,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt?.toIso8601String(),
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'server_id': serverId,
    'name': name,
    'phone': phone,
    'national_id': nationalId,
    'email': email,
    'address': address,
    'gps_latitude': gpsLatitude,
    'gps_longitude': gpsLongitude,
    'efris_code': efrisCode,
    'role': role,
    'password_hash': passwordHash,
    'status': status,
    'sync_status': syncStatus,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt?.toIso8601String(),
  };

  factory Farmer.fromMap(Map<String, dynamic> map) => Farmer(
    id: map['id'],
    serverId: map['server_id'],
    name: map['name'] ?? '',
    phone: map['phone'] ?? '',
    nationalId: map['national_id'] ?? '',
    email: map['email'],
    address: map['address'],
    gpsLatitude: map['gps_latitude']?.toDouble(),
    gpsLongitude: map['gps_longitude']?.toDouble(),
    efrisCode: map['efris_code'],
    role: map['role'] ?? 'FARMER',
    passwordHash: map['password_hash'],
    status: map['status'] ?? 'PENDING',
    syncStatus: map['sync_status'] ?? 'PENDING',
    createdAt: map['created_at'] != null 
        ? DateTime.parse(map['created_at']) 
        : DateTime.now(),
    updatedAt: map['updated_at'] != null 
        ? DateTime.parse(map['updated_at']) 
        : null,
  );

  factory Farmer.fromJson(Map<String, dynamic> json) => Farmer(
    id: null, // Local id will be assigned when inserted into local DB
    serverId: json['server_id'] ?? json['serverId'] ?? json['id'],
    name: json['name'] ?? '',
    phone: json['phone'] ?? '',
    nationalId: json['national_id'] ?? json['nationalId'] ?? '',
    email: json['email'] ?? json['email_address'],
    address: json['address'] ?? json['home_address'],
    gpsLatitude: json['gps_latitude']?.toDouble() ?? json['gpsLatitude']?.toDouble(),
    gpsLongitude: json['gps_longitude']?.toDouble() ?? json['gpsLongitude']?.toDouble(),
    efrisCode: json['efris_code'],
    role: json['role'] ?? json['user_type'] ?? 'FARMER',
    passwordHash: json['password_hash'],
    status: json['status'] ?? 'PENDING',
    syncStatus: json['sync_status'] ?? 'PENDING',
    createdAt: json['created_at'] != null 
        ? DateTime.parse(json['created_at']) 
        : DateTime.now(),
    updatedAt: json['updated_at'] != null 
        ? DateTime.parse(json['updated_at']) 
        : null,
  );

  String toJsonString() => jsonEncode(toJson());
  
  static Farmer fromJsonString(String jsonString) => 
      Farmer.fromJson(jsonDecode(jsonString));

  Farmer copyWith({
    int? id,
    String? serverId,
    String? name,
    String? phone,
    String? nationalId,
    String? email,
    String? address,
    double? gpsLatitude,
    double? gpsLongitude,
    String? efrisCode,
    String? role,
    String? passwordHash,
    String? status,
    String? syncStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Farmer(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      nationalId: nationalId ?? this.nationalId,
      email: email ?? this.email,
      address: address ?? this.address,
      gpsLatitude: gpsLatitude ?? this.gpsLatitude,
      gpsLongitude: gpsLongitude ?? this.gpsLongitude,
      efrisCode: efrisCode ?? this.efrisCode,
      role: role ?? this.role,
      passwordHash: passwordHash ?? this.passwordHash,
      status: status ?? this.status,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get isAdmin => role.toUpperCase() == 'ADMIN';

  @override
  String toString() {
    return 'Farmer(id: $id, name: $name, phone: $phone, role: $role, nationalId: $nationalId)';
  }
}
