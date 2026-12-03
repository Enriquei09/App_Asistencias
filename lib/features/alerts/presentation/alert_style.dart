import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/alert_models.dart';

/// Ícono y colores de cada tipo de alerta.
({IconData icon, Color color, Color background}) alertStyle(AlertType type) =>
    switch (type) {
      AlertType.lateEntry => (
          icon: Icons.warning_amber_rounded,
          color: AppColors.warning,
          background: AppColors.warningSoft,
        ),
      AlertType.exitReminder => (
          icon: Icons.schedule,
          color: AppColors.primary,
          background: AppColors.primarySoft,
        ),
      AlertType.incident || AlertType.punchRejected => (
          icon: Icons.flag_outlined,
          color: AppColors.danger,
          background: AppColors.dangerSoft,
        ),
      AlertType.punchReview => (
          icon: Icons.manage_search,
          color: AppColors.warning,
          background: AppColors.warningSoft,
        ),
      AlertType.offlineQueue => (
          icon: Icons.cloud_upload_outlined,
          color: AppColors.primary,
          background: AppColors.primarySoft,
        ),
      AlertType.conformity => (
          icon: Icons.fact_check_outlined,
          color: AppColors.success,
          background: AppColors.successSoft,
        ),
    };
