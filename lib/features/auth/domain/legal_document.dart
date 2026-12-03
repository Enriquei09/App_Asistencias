/// Versión vigente del aviso de privacidad o del acuerdo de registro (`GET /avisos`).
class LegalDocument {
  const LegalDocument({
    required this.id,
    required this.type,
    required this.typeLabel,
    required this.version,
    required this.title,
    required this.content,
    required this.accepted,
  });

  /// Id de la versión; se usa en `POST /avisos/{id}/aceptar`.
  final int id;
  final String type;
  final String typeLabel;
  final String version;
  final String title;
  final String content;
  final bool accepted;

  factory LegalDocument.fromJson(Map<String, dynamic> json) => LegalDocument(
        id: (json['id'] as num).toInt(),
        type: json['tipo'] as String? ?? '',
        typeLabel: json['tipo_etiqueta'] as String? ?? '',
        version: '${json['version'] ?? ''}',
        title: json['titulo'] as String? ?? '',
        content: json['contenido'] as String? ?? '',
        accepted: json['aceptada'] == true,
      );
}
