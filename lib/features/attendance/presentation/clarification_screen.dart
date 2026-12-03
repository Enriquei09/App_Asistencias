import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formats.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/form_widgets.dart';
import '../application/conformity_providers.dart';
import '../../../core/theme/neumorphism.dart';

/// "No estoy conforme": rechaza la conformidad de un periodo con un motivo
/// (`POST /conformidades/{id}/responder`, decision = rechazada).
class ClarificationScreen extends ConsumerStatefulWidget {
  const ClarificationScreen({super.key, required this.conformityId});

  final int conformityId;

  @override
  ConsumerState<ClarificationScreen> createState() =>
      _ClarificationScreenState();
}

class _ClarificationScreenState extends ConsumerState<ClarificationScreen> {
  static const _reasons = [
    'El registro falló',
    'Olvidé registrar',
    'Estaba en trabajo de campo',
    'Tenía un permiso autorizado',
    'Otro',
  ];

  static const _topics = [
    'Faltas',
    'Retardos',
    'Horas extra no reflejadas',
    'Checadas faltantes',
  ];

  /// El backend acepta hasta 1000 caracteres en `motivo`.
  static const _maxReason = 1000;

  final Set<String> _selected = {};
  String _reason = _reasons.first;
  final _explanationCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _explanationCtrl.dispose();
    super.dispose();
  }

  String _composeReason() {
    final parts = [
      'Motivo: $_reason.',
      if (_selected.isNotEmpty) 'Aclara: ${_selected.join(', ')}.',
      _explanationCtrl.text.trim(),
    ];
    final text = parts.join('\n');
    return text.length <= _maxReason ? text : text.substring(0, _maxReason);
  }

  Future<void> _submit() async {
    if (_explanationCtrl.text.trim().isEmpty) {
      showAppSnack(context, 'Explica brevemente la razón.');
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(conformitiesProvider.notifier).answer(
            widget.conformityId,
            agree: false,
            reason: _composeReason(),
          );
      if (!mounted) return;
      showAppSnack(context, 'Enviado. Recursos Humanos revisará tu periodo.');
      context.pop();
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final conformity = ref.watch(conformityByIdProvider(widget.conformityId));
    // Espacio para el texto que se agrega antes de la explicación.
    final maxExplanation = _maxReason - 120;

    return Scaffold(
      appBar: AppBar(title: const Text('No estoy conforme')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Center(
              child: Icon(
                Icons.assignment_late_outlined,
                size: 72,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            if (conformity != null)
              Text(
                'Periodo ${DateFormats.range(conformity.from, conformity.to)}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            const SizedBox(height: 16),
            Text(
              '¿Qué quieres aclarar?',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, t) in _topics.indexed) ...[
                    if (i > 0) const Divider(),
                    CheckboxListTile(
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _selected.contains(t),
                      onChanged: (v) => setState(() {
                        v == true ? _selected.add(t) : _selected.remove(t);
                      }),
                      title: Text(t),
                    ),
                  ],
                ],
              ),
            ),
            const FieldLabel('Motivo'),
            DropdownButtonFormField<String>(
              initialValue: _reason,
              isExpanded: true,
              items: [
                for (final r in _reasons)
                  DropdownMenuItem(value: r, child: Text(r)),
              ],
              onChanged: (v) => setState(() => _reason = v ?? _reason),
            ),
            const FieldLabel('Explica la razón'),
            TextField(
              controller: _explanationCtrl,
              maxLines: 4,
              maxLength: maxExplanation,
              decoration: const InputDecoration(
                hintText: 'Ej. El 11 de noviembre sí asistí, pero no se generó '
                    'mi registro de entrada por falta de conexión.',
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Si tienes evidencia (fotos, constancias), entrégala a Recursos '
              'Humanos.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            NeuFilledButton.icon(
              onPressed: _sending ? null : _submit,
              icon: const Icon(Icons.send_outlined),
              label: Text(_sending ? 'Enviando…' : 'Enviar aclaración'),
            ),
          ],
        ),
      ),
    );
  }
}
