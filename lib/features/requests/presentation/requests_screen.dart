import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_formats.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/pill_tabs.dart';
import '../../../shared/widgets/status_chip.dart';
import '../application/requests_providers.dart';
import '../domain/leave_request.dart';
import '../../../core/theme/neumorphism.dart';

class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key, this.initialType = RequestType.vacation});

  final RequestType initialType;

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  late RequestType _type = widget.initialType;

  @override
  void didUpdateWidget(covariant RequestsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialType != widget.initialType) {
      _type = widget.initialType;
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(requestsProvider);
    final items = (async.value ?? const <LeaveRequest>[])
        .where((r) => r.type == _type)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Solicitudes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          PillTabs(
            labels: [for (final t in RequestType.values) t.label],
            selectedIndex: _type.index,
            onChanged: (i) => setState(() => _type = RequestType.values[i]),
          ),
          const SizedBox(height: 12),
          const NotConnectedNotice(),
          const SizedBox(height: 12),
          NeuFilledButton.icon(
            onPressed: () => context.push(AppRoutes.newRequestOf(_type)),
            icon: const Icon(Icons.add),
            label: const Text('Nueva solicitud'),
          ),
          const SizedBox(height: 20),
          Text('Mis solicitudes', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 10),
          if (async.isLoading && items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (items.isEmpty)
            const EmptyState(
              icon: Icons.description_outlined,
              title: 'Sin solicitudes',
              message: 'Aquí aparecerán las solicitudes que envíes.',
            )
          else
            for (final r in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _RequestTile(request: r),
              ),
        ],
      ),
    );
  }
}

/// Las solicitudes aún no tienen endpoint en la API: se guardan solo en el
/// teléfono mientras la app está abierta.
class NotConnectedNotice extends StatelessWidget {
  const NotConnectedNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: AppColors.amber),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Vista previa: las solicitudes todavía no se envían a Recursos '
              'Humanos. Tramítalas por el medio habitual.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.request});

  final LeaveRequest request;

  @override
  Widget build(BuildContext context) {
    final (color, bg) = switch (request.status) {
      RequestStatus.inReview => (AppColors.amber, AppColors.warningSoft),
      RequestStatus.approved => (AppColors.success, AppColors.successSoft),
      RequestStatus.rejected => (AppColors.danger, AppColors.dangerSoft),
    };
    final days = request.days == 1 ? '1 día' : '${request.days} días';

    return AppCard(
      onTap: () => _showDetail(context),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(
            request.type == RequestType.vacation
                ? Icons.event_note_outlined
                : request.emergencyType?.icon ?? Icons.medical_services_outlined,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  request.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  '${DateFormats.range(request.startDate, request.endDate)} ($days)',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          StatusChip(label: request.status.label, color: color, background: bg),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }

  void _showDetail(BuildContext context) {
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 110,
                child: Text(
                  label,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              Expanded(child: Text(value)),
            ],
          ),
        );

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(request.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              row('Estado', request.status.label),
              row('Desde', DateFormats.weekdayDayMonth(request.startDate)),
              row('Hasta', DateFormats.weekdayDayMonth(request.endDate)),
              row('Días', '${request.days}'),
              if (request.description != null)
                row('Descripción', request.description!),
              if (request.contactPhone != null)
                row('Teléfono', request.contactPhone!),
              if (request.attachment != null)
                row('Adjunto', request.attachment!),
            ],
          ),
        ),
      ),
    );
  }
}
