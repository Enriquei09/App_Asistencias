enum ConformityStatus {
  pending('pendiente', 'Pendiente'),
  agreed('conforme', 'Conforme'),
  rejected('rechazada', 'No conforme');

  const ConformityStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static ConformityStatus fromApi(String? v) =>
      values.firstWhere((s) => s.apiValue == v, orElse: () => pending);
}

/// Un concepto del resumen del periodo (`asistencias`, `faltas`, `minutos_retardo`...).
class SummaryItem {
  const SummaryItem({
    required this.concept,
    required this.label,
    required this.quantity,
    required this.inMinutes,
    this.date,
    this.inFavor,
  });

  final String concept;
  final String label;
  final int quantity;
  final bool inMinutes;

  /// Solo en ajustes: día al que corresponde y si favorece al empleado.
  final String? date;
  final bool? inFavor;

  factory SummaryItem.fromJson(Map<String, dynamic> json) => SummaryItem(
        concept: json['concepto'] as String? ?? '',
        label: json['etiqueta'] as String? ?? '',
        quantity: (json['cantidad'] as num?)?.toInt() ?? 0,
        inMinutes: json['en_minutos'] == true,
        date: json['fecha'] as String?,
        inFavor: json['a_favor'] as bool?,
      );
}

/// Conformidad del empleado con un periodo de pago cerrado (`GET /conformidades`).
class Conformity {
  const Conformity({
    required this.id,
    required this.status,
    required this.from,
    required this.to,
    required this.payGroup,
    required this.punchCount,
    this.totals,
    this.adjustments = const [],
    this.seal,
    this.reason,
    this.answeredAt,
  });

  final int id;
  final ConformityStatus status;
  final DateTime from;
  final DateTime to;
  final String payGroup;
  final int punchCount;

  /// Resumen congelado al cerrar; nulo en periodos anteriores a la consolidación.
  final List<SummaryItem>? totals;
  final List<SummaryItem> adjustments;
  final String? seal;
  final String? reason;
  final DateTime? answeredAt;

  bool get isPending => status == ConformityStatus.pending;

  int quantityOf(String concept) =>
      totals?.where((t) => t.concept == concept).firstOrNull?.quantity ?? 0;

  factory Conformity.fromJson(Map<String, dynamic> json) {
    final period = Map<String, dynamic>.from(json['periodo'] as Map);
    final summary = json['resumen'];
    List<SummaryItem> items(Object? list) => [
          for (final i in (list as List? ?? const []))
            SummaryItem.fromJson(Map<String, dynamic>.from(i as Map)),
        ];

    return Conformity(
      id: (json['id'] as num).toInt(),
      status: ConformityStatus.fromApi(json['estado'] as String?),
      from: DateTime.parse(period['desde'] as String),
      to: DateTime.parse(period['hasta'] as String),
      payGroup: period['grupo'] as String? ?? '',
      punchCount: (json['checadas'] as num?)?.toInt() ?? 0,
      totals: summary is Map ? items(summary['totales']) : null,
      adjustments: summary is Map ? items(summary['ajustes']) : const [],
      seal: summary is Map ? summary['sello'] as String? : null,
      reason: json['motivo'] as String?,
      answeredAt: json['respondida_en'] == null
          ? null
          : DateTime.parse(json['respondida_en'] as String).toLocal(),
    );
  }
}
