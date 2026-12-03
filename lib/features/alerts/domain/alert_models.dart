enum AlertType {
  /// Ya es hora de entrar y no hay checada de entrada.
  lateEntry,

  /// Pasó la hora de salida y no hay checada de salida.
  exitReminder,

  /// Retardo estimado de un día reciente.
  incident,

  /// Checada en revisión o rechazada por el backend.
  punchReview,

  /// Checada rechazada al enviarla (p. ej. faltó la foto).
  punchRejected,

  /// Checadas guardadas sin conexión que aún no se envían.
  offlineQueue,

  /// Conformidad de un periodo cerrado por responder.
  conformity,
}

/// Alerta calculada en el teléfono a partir de horario, checadas y
/// conformidades (la API no tiene un endpoint de alertas).
class AlertItem {
  const AlertItem({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.createdAt,
    this.isPending = false,
    this.isRead = false,
    this.relatedDate,
    this.scheduledAt,
    this.registeredAt,
    this.minutes = 0,
    this.conformityId,
  });

  final String id;
  final AlertType type;
  final String title;
  final String message;
  final DateTime createdAt;

  /// Requiere una acción del empleado.
  final bool isPending;
  final bool isRead;

  final DateTime? relatedDate;
  final DateTime? scheduledAt;
  final DateTime? registeredAt;
  final int minutes;
  final int? conformityId;

  AlertItem withRead(bool read) => AlertItem(
        id: id,
        type: type,
        title: title,
        message: message,
        createdAt: createdAt,
        isPending: isPending,
        isRead: read,
        relatedDate: relatedDate,
        scheduledAt: scheduledAt,
        registeredAt: registeredAt,
        minutes: minutes,
        conformityId: conformityId,
      );
}

/// Preferencias de alertas. Se guardan solo en el teléfono.
class AlertSettings {
  const AlertSettings({
    this.beforeEntry = true,
    this.toleranceExpired = true,
    this.exitReminder = true,
  });

  final bool beforeEntry;
  final bool toleranceExpired;
  final bool exitReminder;

  AlertSettings copyWith({
    bool? beforeEntry,
    bool? toleranceExpired,
    bool? exitReminder,
  }) =>
      AlertSettings(
        beforeEntry: beforeEntry ?? this.beforeEntry,
        toleranceExpired: toleranceExpired ?? this.toleranceExpired,
        exitReminder: exitReminder ?? this.exitReminder,
      );

  Map<String, bool> toJson() => {
        'antes_entrada': beforeEntry,
        'tolerancia': toleranceExpired,
        'salida': exitReminder,
      };

  factory AlertSettings.fromJson(Map<String, dynamic> json) => AlertSettings(
        beforeEntry: json['antes_entrada'] as bool? ?? true,
        toleranceExpired: json['tolerancia'] as bool? ?? true,
        exitReminder: json['salida'] as bool? ?? true,
      );
}
