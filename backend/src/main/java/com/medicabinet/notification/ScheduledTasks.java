package com.medicabinet.notification;

import com.medicabinet.appointment.Appointment;
import com.medicabinet.appointment.AppointmentRepository;
import com.medicabinet.appointment.AppointmentStatus;
import com.medicabinet.auth.PasswordResetTokenRepository;
import com.medicabinet.auth.RefreshTokenRepository;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Tâches planifiées : rappels de rendez-vous et purge des jetons expirés.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class ScheduledTasks {

    private static final DateTimeFormatter HOUR = DateTimeFormatter.ofPattern("HH:mm");

    private final AppointmentRepository appointmentRepository;
    private final NotificationRepository notificationRepository;
    private final NotificationService notificationService;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordResetTokenRepository passwordResetTokenRepository;
    private final Clock clock;

    /** Chaque soir (18:00 par défaut) : rappel aux patients ayant un rendez-vous confirmé le lendemain. */
    @Scheduled(cron = "${app.reminders.cron:0 0 18 * * *}", zone = "Africa/Casablanca")
    @Transactional
    public void sendReminders() {
        LocalDate tomorrow = LocalDate.now(clock).plusDays(1);
        int sent = 0;
        for (Appointment a : appointmentRepository.findByStatusAndStartAtGreaterThanEqualAndStartAtLessThan(
                AppointmentStatus.CONFIRMED, tomorrow.atStartOfDay(), tomorrow.plusDays(1).atStartOfDay())) {
            var user = a.getPatient().getUser();
            if (user == null || notificationRepository.existsByTypeAndRelatedEntityIdAndUserId(
                    NotificationType.APPOINTMENT_REMINDER, a.getId(), user.getId())) {
                continue;
            }
            notificationService.notify(user, NotificationType.APPOINTMENT_REMINDER, "Rappel de rendez-vous",
                    "Rappel : rendez-vous demain à %s avec %s.".formatted(a.getStartAt().format(HOUR),
                            a.getDoctor().getFullName()),
                    "APPOINTMENT", a.getId());
            sent++;
        }
        log.info("Rappels de rendez-vous envoyés : {}", sent);
    }

    /** Chaque nuit à 03:00 : suppression des jetons expirés depuis plus de 30 jours. */
    @Scheduled(cron = "0 0 3 * * *", zone = "Africa/Casablanca")
    @Transactional
    public void purgeExpiredTokens() {
        LocalDateTime limit = LocalDateTime.now(clock).minusDays(30);
        int refresh = refreshTokenRepository.deleteExpiredBefore(limit);
        int reset = passwordResetTokenRepository.deleteExpiredBefore(limit);
        log.info("Purge des jetons expirés : {} refresh, {} réinitialisation", refresh, reset);
    }
}
