/// Respuesta de `GET /yo`.
class Profile {
  const Profile({
    required this.userId,
    required this.userName,
    required this.email,
    required this.pendingNotices,
    this.employee,
    this.policy,
  });

  final int userId;
  final String userName;
  final String email;

  /// Mientras sea mayor que cero, la API solo permite ver y aceptar avisos.
  final int pendingNotices;

  /// Nulo si la cuenta no tiene relación laboral vigente.
  final EmployeeInfo? employee;

  /// Política de checada; nula si no tiene ninguna asignada.
  final CheckPolicy? policy;

  String get displayName => employee?.name ?? userName;

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';
    final first = parts.first[0];
    final second = parts.length > 1 ? parts[1][0] : '';
    return '$first$second'.toUpperCase();
  }

  factory Profile.fromJson(Map<String, dynamic> json) {
    final user = Map<String, dynamic>.from(json['usuario'] as Map);
    final employee = json['empleado'];
    final policy = json['politica'];
    return Profile(
      userId: (user['id'] as num).toInt(),
      userName: user['nombre'] as String? ?? '',
      email: user['email'] as String? ?? '',
      pendingNotices: (json['avisos_pendientes'] as num?)?.toInt() ?? 0,
      employee: employee is Map
          ? EmployeeInfo.fromJson(Map<String, dynamic>.from(employee))
          : null,
      policy: policy is Map
          ? CheckPolicy.fromJson(Map<String, dynamic>.from(policy))
          : null,
    );
  }
}

class EmployeeInfo {
  const EmployeeInfo({
    required this.employmentId,
    required this.employeeNumber,
    required this.name,
    required this.position,
    required this.area,
    required this.workCenter,
    required this.timeZone,
    required this.consentPending,
  });

  final int employmentId;
  final String employeeNumber;
  final String name;
  final String position;
  final String area;
  final String workCenter;
  final String timeZone;

  /// Sin consentimiento, el backend rechaza las checadas (`consentimiento_pendiente`).
  final bool consentPending;

  factory EmployeeInfo.fromJson(Map<String, dynamic> json) => EmployeeInfo(
        employmentId: (json['relacion_laboral_id'] as num).toInt(),
        employeeNumber: '${json['numero_empleado'] ?? ''}',
        name: json['nombre'] as String? ?? '',
        position: json['puesto'] as String? ?? '',
        area: json['area'] as String? ?? '',
        workCenter: json['centro_trabajo'] as String? ?? '',
        timeZone: json['zona_horaria'] as String? ?? '',
        consentPending: json['consentimiento_pendiente'] == true,
      );
}

class CheckPolicy {
  const CheckPolicy({
    required this.id,
    required this.name,
    required this.identificationMethods,
    required this.requiresPhoto,
    required this.requiresGeofence,
    required this.requiresFaceRecognition,
    this.offlineWindowHours,
  });

  final int id;
  final String name;
  final List<String> identificationMethods;
  final bool requiresPhoto;
  final bool requiresGeofence;
  final bool requiresFaceRecognition;

  /// Cuántas horas puede guardarse una checada sin conexión antes de enviarla.
  final int? offlineWindowHours;

  factory CheckPolicy.fromJson(Map<String, dynamic> json) => CheckPolicy(
        id: (json['id'] as num).toInt(),
        name: json['nombre'] as String? ?? '',
        identificationMethods: [
          for (final f in (json['formas_identificacion'] as List? ?? const []))
            f.toString(),
        ],
        requiresPhoto: json['exige_foto'] == true,
        requiresGeofence: json['exige_geocerca'] == true,
        requiresFaceRecognition: json['exige_reconocimiento_facial'] == true,
        offlineWindowHours: (json['plazo_sin_conexion_horas'] as num?)?.toInt(),
      );
}
