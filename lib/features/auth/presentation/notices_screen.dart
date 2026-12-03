import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/form_widgets.dart';
import '../../../shared/widgets/status_chip.dart';
import '../application/auth_controller.dart';
import '../domain/legal_document.dart';
import '../../../core/theme/neumorphism.dart';

final noticesProvider = FutureProvider.autoDispose<List<LegalDocument>>(
  (ref) => ref.watch(authRepositoryProvider).fetchNotices(),
);

/// Aviso de privacidad y acuerdo de registro. Sin aceptarlos, la API responde
/// 403 `aceptacion_pendiente` a todo lo demás.
class NoticesScreen extends ConsumerStatefulWidget {
  const NoticesScreen({super.key});

  @override
  ConsumerState<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends ConsumerState<NoticesScreen> {
  int? _accepting;

  Future<void> _accept(LegalDocument doc) async {
    setState(() => _accepting = doc.id);
    try {
      await ref.read(authRepositoryProvider).acceptNotice(doc.id);
      final remaining = await ref.refresh(noticesProvider.future);
      if (remaining.every((d) => d.accepted)) {
        await ref.read(authControllerProvider.notifier).refreshProfile();
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _accepting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(noticesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Avisos y acuerdos'),
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
            child: const Text('Salir'),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$e', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                NeuOutlinedButton(
                  onPressed: () => ref.invalidate(noticesProvider),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
        data: (docs) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              'Para usar la app debes leer y aceptar las versiones vigentes de '
              'estos documentos.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            for (final doc in docs) ...[
              _DocumentCard(
                doc: doc,
                accepting: _accepting == doc.id,
                onAccept: _accepting == null ? () => _accept(doc) : null,
              ),
              const SizedBox(height: 12),
            ],
            if (docs.isNotEmpty && docs.every((d) => d.accepted))
              NeuFilledButton(
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).refreshProfile(),
                child: const Text('Continuar'),
              ),
          ],
        ),
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.doc,
    required this.accepting,
    required this.onAccept,
  });

  final LegalDocument doc;
  final bool accepting;
  final VoidCallback? onAccept;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  doc.typeLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              doc.accepted
                  ? StatusChip(
                      label: 'Aceptado',
                      color: AppColors.success,
                      background: AppColors.successSoft,
                      icon: Icons.check,
                    )
                  : StatusChip(
                      label: 'Pendiente',
                      color: AppColors.amber,
                      background: AppColors.warningSoft,
                    ),
            ],
          ),
          const SizedBox(height: 6),
          Text(doc.title, style: Theme.of(context).textTheme.titleSmall),
          Text(
            'Versión ${doc.version}',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          NeuOutlinedButton(
            onPressed: () => _read(context),
            child: const Text('Leer documento'),
          ),
          if (!doc.accepted) ...[
            const SizedBox(height: 8),
            NeuFilledButton(
              onPressed: onAccept,
              child: Text(accepting ? 'Enviando…' : 'He leído y acepto'),
            ),
          ],
        ],
      ),
    );
  }

  void _read(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            Text(doc.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            SelectableText(doc.content),
          ],
        ),
      ),
    );
  }
}
