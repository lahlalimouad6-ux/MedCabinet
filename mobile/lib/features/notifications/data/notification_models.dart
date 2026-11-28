import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/json.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    this.relatedEntityType,
    this.relatedEntityId,
    required this.read,
    required this.createdAt,
  });

  final int id;
  final String type;
  final String title;
  final String message;
  final String? relatedEntityType;
  final int? relatedEntityId;
  final bool read;
  final DateTime createdAt;

  IconData get icon => switch (type) {
        'APPOINTMENT_CONFIRMED' => Icons.event_available,
        'APPOINTMENT_CANCELLED' => Icons.event_busy,
        'APPOINTMENT_REMINDER' => Icons.alarm,
        'APPOINTMENT_REQUESTED' => Icons.event_note,
        'APPOINTMENT_UPDATED' => Icons.update,
        'PRESCRIPTION_ISSUED' => Icons.medication_outlined,
        'INVOICE_AVAILABLE' => Icons.receipt_long_outlined,
        _ => Icons.notifications_outlined,
      };

  Color get color => switch (type) {
        'APPOINTMENT_CANCELLED' => AppColors.danger,
        'APPOINTMENT_REMINDER' || 'APPOINTMENT_REQUESTED' => AppColors.warning,
        'PRESCRIPTION_ISSUED' => AppColors.accent,
        _ => AppColors.primary,
      };

  /// Route de l'écran concerné par la notification, si elle existe.
  String? get route => switch (relatedEntityType) {
        'APPOINTMENT' when relatedEntityId != null => '/appointments/$relatedEntityId',
        'PRESCRIPTION' when relatedEntityId != null => '/prescriptions/$relatedEntityId',
        'INVOICE' when relatedEntityId != null => '/invoices/$relatedEntityId',
        _ => null,
      };

  factory AppNotification.fromJson(Json json) => AppNotification(
        id: json['id'] as int,
        type: json['type'] as String,
        title: json['title'] as String,
        message: json['message'] as String,
        relatedEntityType: json['relatedEntityType'] as String?,
        relatedEntityId: toIntOrNull(json['relatedEntityId']),
        read: json['read'] as bool,
        createdAt: parseDateRequired(json['createdAt']),
      );
}
