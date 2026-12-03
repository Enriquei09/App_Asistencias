import 'package:flutter/material.dart';

enum RequestType {
  vacation('Vacaciones'),
  emergency('Baja por emergencia');

  const RequestType(this.label);
  final String label;
}

enum RequestStatus {
  inReview('En revisión'),
  approved('Aprobada'),
  rejected('Rechazada');

  const RequestStatus(this.label);
  final String label;
}

enum EmergencyType {
  health('Salud', Icons.favorite_border),
  family('Familiar', Icons.people_outline),
  accident('Accidente', Icons.directions_car_outlined),
  other('Otro', Icons.more_horiz);

  const EmergencyType(this.label, this.icon);
  final String label;
  final IconData icon;
}

class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.type,
    required this.status,
    required this.startDate,
    required this.days,
    this.emergencyType,
    this.description,
    this.contactPhone,
    this.attachment,
  });

  final String id;
  final RequestType type;
  final RequestStatus status;
  final DateTime startDate;
  final int days;
  final EmergencyType? emergencyType;
  final String? description;
  final String? contactPhone;
  final String? attachment;

  DateTime get endDate =>
      DateTime(startDate.year, startDate.month, startDate.day + days - 1);

  String get title => type == RequestType.emergency && emergencyType != null
      ? 'Baja · ${emergencyType!.label}'
      : type.label;
}
