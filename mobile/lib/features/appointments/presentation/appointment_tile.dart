import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/cards.dart';
import '../data/appointment_models.dart';

/// Carte de rendez-vous utilisée dans les listes, le calendrier et les tableaux de bord.
class AppointmentTile extends StatelessWidget {
  const AppointmentTile({super.key, required this.appointment, this.showPatient = true, this.showDoctor = true, this.showDate = false});

  final Appointment appointment;
  final bool showPatient;
  final bool showDoctor;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/appointments/${a.id}'),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 5, color: a.status.color),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(Fmt.time(a.startAt), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text(Fmt.time(a.endAt), style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ]),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (showDate)
                    Text(Fmt.dayLongYear(a.startAt), style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  Text(showPatient ? a.patientName : a.doctorName,
                      style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(
                    [if (showPatient && showDoctor) a.doctorName, if (!showPatient) a.specialty, a.reason].join(' • '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: StatusChip(label: a.status.label, color: a.status.color)),
            ),
          ]),
        ),
      ),
    );
  }
}
