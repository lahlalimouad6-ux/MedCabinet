package com.medicabinet.appointment;

import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentCreateRequest;
import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentResponse;
import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentStatusRequest;
import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentUpdateRequest;
import com.medicabinet.audit.AuditAction;
import com.medicabinet.audit.AuditService;
import com.medicabinet.common.PageResponse;
import com.medicabinet.consultation.ConsultationRepository;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.doctor.DoctorRepository;
import com.medicabinet.doctor.DoctorScheduleRepository;
import com.medicabinet.doctor.DoctorUnavailabilityRepository;
import com.medicabinet.exception.ApiException;
import com.medicabinet.notification.NotificationService;
import com.medicabinet.notification.NotificationType;
import com.medicabinet.patient.Patient;
import com.medicabinet.patient.PatientRepository;
import com.medicabinet.security.AccessGuard;
import com.medicabinet.security.AuthenticatedUser;
import com.medicabinet.security.CurrentUser;
import com.medicabinet.settings.SettingsService;
import com.medicabinet.user.Role;
import com.medicabinet.user.UserRepository;
import java.time.Clock;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Gestion des rendez-vous et de leurs règles métier.
 *
 * <p><b>Concurrence (RDV-6)</b> : chaque création ou déplacement verrouille la ligne du médecin
 * puis celle du patient (SELECT ... FOR UPDATE, toujours dans cet ordre pour éviter les
 * interblocages). Les contrôles de chevauchement et l'insertion ont lieu dans la même
 * transaction : deux réservations simultanées sur le même médecin sont donc traitées l'une
 * après l'autre, et la seconde voit le rendez-vous de la première.</p>
 */
@Service
@RequiredArgsConstructor
public class AppointmentService {

    private static final DateTimeFormatter DISPLAY = DateTimeFormatter.ofPattern("dd/MM/yyyy 'à' HH:mm");

    private final AppointmentRepository appointmentRepository;
    private final DoctorRepository doctorRepository;
    private final PatientRepository patientRepository;
    private final DoctorScheduleRepository scheduleRepository;
    private final DoctorUnavailabilityRepository unavailabilityRepository;
    private final ConsultationRepository consultationRepository;
    private final UserRepository userRepository;
    private final SettingsService settingsService;
    private final NotificationService notificationService;
    private final AccessGuard accessGuard;
    private final AuditService auditService;
    private final Clock clock;

    // ------------------------------------------------------------------ lecture

    /** Liste filtrée. Le périmètre dépend du rôle : un patient ne voit que les siens, un médecin les siens. */
    @Transactional(readOnly = true)
    public PageResponse<AppointmentResponse> search(Long doctorId, Long patientId, AppointmentStatus status,
                                                    LocalDate from, LocalDate to, Pageable pageable) {
        AuthenticatedUser user = CurrentUser.get();
        Long effectiveDoctor = doctorId;
        Long effectivePatient = patientId;
        if (user.is(Role.PATIENT)) {
            effectivePatient = accessGuard.currentPatient().getId();
        } else if (user.is(Role.DOCTOR)) {
            effectiveDoctor = accessGuard.currentDoctor().getId();
        }
        return PageResponse.of(appointmentRepository.search(effectiveDoctor, effectivePatient, status,
                        from == null ? null : from.atStartOfDay(),
                        to == null ? null : to.plusDays(1).atStartOfDay(), pageable),
                AppointmentResponse::from);
    }

    @Transactional(readOnly = true)
    public AppointmentResponse get(Long id) {
        return AppointmentResponse.from(findAccessible(id),
                consultationRepository.findIdByAppointmentId(id).orElse(null));
    }

    // ------------------------------------------------------------------ création

    @Transactional
    public AppointmentResponse create(AppointmentCreateRequest request) {
        AuthenticatedUser user = CurrentUser.get();
        Long patientId;
        AppointmentStatus initialStatus;
        switch (user.role()) {
            case PATIENT -> {
                patientId = accessGuard.currentPatient().getId();
                initialStatus = AppointmentStatus.PENDING;        // demande à confirmer par le cabinet
            }
            case ADMIN, SECRETARY -> {
                if (request.patientId() == null) {
                    throw ApiException.badRequest("PATIENT_REQUIRED", "Le patient est obligatoire.");
                }
                patientId = request.patientId();
                initialStatus = AppointmentStatus.CONFIRMED;      // pris directement par l'accueil
            }
            default -> throw ApiException.forbidden("Les rendez-vous sont créés par l'accueil ou par le patient.");
        }

        // RDV-6 : verrous dans un ordre fixe (médecin puis patient).
        Doctor doctor = doctorRepository.findByIdForUpdate(request.doctorId())
                .orElseThrow(() -> ApiException.notFound("Médecin"));
        Patient patient = patientRepository.findByIdForUpdate(patientId)
                .orElseThrow(() -> ApiException.notFound("Patient"));

        LocalDateTime start = request.startAt().withSecond(0).withNano(0);
        LocalDateTime end = resolveEnd(doctor, start, request.endAt());
        validateSlot(doctor, patient, start, end, null);

        Appointment appointment = new Appointment();
        appointment.setDoctor(doctor);
        appointment.setPatient(patient);
        appointment.setStartAt(start);
        appointment.setEndAt(end);
        appointment.setReason(request.reason().trim());
        appointment.setStatus(initialStatus);
        appointment.setCreatedBy(userRepository.getReferenceById(user.id()));
        appointmentRepository.save(appointment);

        auditService.log(AuditAction.CREATE, "APPOINTMENT", appointment.getId(),
                Map.of("status", initialStatus, "start", start));
        if (initialStatus == AppointmentStatus.PENDING) {
            String message = "%s demande un rendez-vous avec %s le %s.".formatted(
                    patient.getFullName(), doctor.getFullName(), start.format(DISPLAY));
            notificationService.notifyRole(Role.SECRETARY, NotificationType.APPOINTMENT_REQUESTED,
                    "Nouvelle demande de rendez-vous", message, "APPOINTMENT", appointment.getId());
            notificationService.notify(doctor.getUser(), NotificationType.APPOINTMENT_REQUESTED,
                    "Nouvelle demande de rendez-vous", message, "APPOINTMENT", appointment.getId());
        } else {
            notifyPatient(appointment, NotificationType.APPOINTMENT_CONFIRMED, "Rendez-vous confirmé",
                    "Votre rendez-vous avec %s est confirmé pour le %s.".formatted(
                            doctor.getFullName(), start.format(DISPLAY)));
        }
        return AppointmentResponse.from(appointment);
    }

    // ------------------------------------------------------------------ modification

    /** Déplacement / modification : uniquement un rendez-vous actif, par l'accueil ou le médecin concerné. */
    @Transactional
    public AppointmentResponse update(Long id, AppointmentUpdateRequest request) {
        AuthenticatedUser user = CurrentUser.get();
        Appointment appointment = findAccessible(id);
        if (user.is(Role.PATIENT)) {
            throw ApiException.forbidden("Un patient ne peut pas modifier un rendez-vous : annulez-le puis refaites une demande.");
        }
        if (user.is(Role.DOCTOR) && !request.doctorId().equals(appointment.getDoctor().getId())) {
            throw ApiException.forbidden("Un médecin ne peut pas transférer un rendez-vous à un confrère.");
        }
        if (!appointment.getStatus().isActive()) {
            throw ApiException.businessRule("APPOINTMENT_NOT_ACTIVE",
                    "Seul un rendez-vous en attente ou confirmé peut être modifié.");
        }

        Doctor doctor = doctorRepository.findByIdForUpdate(request.doctorId())
                .orElseThrow(() -> ApiException.notFound("Médecin"));
        Patient patient = patientRepository.findByIdForUpdate(appointment.getPatient().getId()).orElseThrow();

        LocalDateTime start = request.startAt().withSecond(0).withNano(0);
        LocalDateTime end = resolveEnd(doctor, start, request.endAt());
        validateSlot(doctor, patient, start, end, appointment.getId());

        appointment.setDoctor(doctor);
        appointment.setStartAt(start);
        appointment.setEndAt(end);
        appointment.setReason(request.reason().trim());
        auditService.log(AuditAction.UPDATE, "APPOINTMENT", id, Map.of("start", start, "doctor", doctor.getId()));
        notifyPatient(appointment, NotificationType.APPOINTMENT_UPDATED, "Rendez-vous modifié",
                "Votre rendez-vous a été déplacé au %s avec %s.".formatted(start.format(DISPLAY), doctor.getFullName()));
        return AppointmentResponse.from(appointment);
    }

    // ------------------------------------------------------------------ changement de statut

    @Transactional
    public AppointmentResponse changeStatus(Long id, AppointmentStatusRequest request) {
        AuthenticatedUser user = CurrentUser.get();
        Appointment appointment = findAccessible(id);
        AppointmentStatus target = request.status();
        LocalDateTime now = LocalDateTime.now(clock);

        switch (target) {
            case CONFIRMED -> requireRole(user, "confirmer", Role.ADMIN, Role.SECRETARY, Role.DOCTOR);
            case CANCELLED -> {
                if (user.is(Role.PATIENT)) {
                    int minHours = settingsService.current().getPatientCancelMinHours();
                    if (Duration.between(now, appointment.getStartAt()).toMinutes() < minHours * 60L) {
                        throw ApiException.businessRule("CANCELLATION_TOO_LATE",
                                "L'annulation en ligne n'est possible que jusqu'à " + minHours
                                        + " h avant le rendez-vous. Contactez le cabinet.");
                    }
                }
            }
            case COMPLETED, NO_SHOW -> {
                requireRole(user, "clôturer", Role.SECRETARY, Role.DOCTOR, Role.ADMIN);
                if (appointment.getStartAt().isAfter(now)) {
                    throw ApiException.businessRule("APPOINTMENT_NOT_STARTED",
                            "Un rendez-vous ne peut être clôturé qu'après son heure de début.");
                }
            }
            case PENDING -> throw ApiException.businessRule("INVALID_STATUS_TRANSITION",
                    "Un rendez-vous ne peut pas revenir à l'état en attente.");
        }

        AppointmentStatus previous = appointment.getStatus();
        appointment.changeStatus(target);
        if (target == AppointmentStatus.CANCELLED) {
            appointment.setCancellationReason(request.reason());
        }
        auditService.log(AuditAction.STATUS_CHANGE, "APPOINTMENT", id, Map.of("from", previous, "to", target));

        String when = appointment.getStartAt().format(DISPLAY);
        if (target == AppointmentStatus.CONFIRMED) {
            notifyPatient(appointment, NotificationType.APPOINTMENT_CONFIRMED, "Rendez-vous confirmé",
                    "Votre rendez-vous avec %s le %s est confirmé.".formatted(appointment.getDoctor().getFullName(), when));
        } else if (target == AppointmentStatus.CANCELLED) {
            String message = "Le rendez-vous de %s avec %s le %s a été annulé.".formatted(
                    appointment.getPatient().getFullName(), appointment.getDoctor().getFullName(), when);
            if (!user.is(Role.PATIENT)) {
                notifyPatient(appointment, NotificationType.APPOINTMENT_CANCELLED, "Rendez-vous annulé", message);
            }
            if (!user.is(Role.DOCTOR)) {
                notificationService.notify(appointment.getDoctor().getUser(), NotificationType.APPOINTMENT_CANCELLED,
                        "Rendez-vous annulé", message, "APPOINTMENT", id);
            }
        }
        return AppointmentResponse.from(appointment);
    }

    // ------------------------------------------------------------------ règles métier

    /**
     * Vérifie les règles RDV-1 à RDV-4 pour le créneau [start, end[.
     * Doit être appelée après la prise des verrous (RDV-6).
     */
    void validateSlot(Doctor doctor, Patient patient, LocalDateTime start, LocalDateTime end, Long excludeId) {
        LocalDateTime now = LocalDateTime.now(clock);
        if (!doctor.isActive()) {
            throw ApiException.businessRule("DOCTOR_INACTIVE", "Ce médecin n'accepte pas de rendez-vous.");
        }
        if (patient.isArchived()) {
            throw ApiException.businessRule("PATIENT_ARCHIVED", "Ce dossier patient est archivé.");
        }
        if (!end.isAfter(start)) {
            throw ApiException.businessRule("INVALID_TIME_RANGE", "L'heure de fin doit suivre l'heure de début.");
        }
        if (!start.isAfter(now)) {                                                            // RDV-4
            throw ApiException.businessRule("APPOINTMENT_IN_PAST", "Impossible de prendre un rendez-vous dans le passé.");
        }
        boolean withinSchedule = scheduleRepository                                         // RDV-3
                .findByDoctorIdAndDayOfWeekOrderByStartTimeAsc(doctor.getId(), start.getDayOfWeek().getValue())
                .stream().anyMatch(s -> s.covers(start, end));
        if (!withinSchedule) {
            throw ApiException.businessRule("OUTSIDE_DOCTOR_SCHEDULE",
                    "Ce créneau est en dehors des horaires de consultation du médecin.");
        }
        if (!unavailabilityRepository.findOverlapping(doctor.getId(), start, end).isEmpty()) {
            throw ApiException.businessRule("DOCTOR_UNAVAILABLE", "Le médecin est indisponible sur ce créneau.");
        }
        if (appointmentRepository.existsDoctorOverlap(doctor.getId(), start, end,           // RDV-1
                AppointmentStatus.ACTIVE, excludeId)) {
            throw ApiException.conflict("APPOINTMENT_CONFLICT", "Le médecin a déjà un rendez-vous sur ce créneau.");
        }
        if (appointmentRepository.existsPatientOverlap(patient.getId(), start, end,         // RDV-2
                AppointmentStatus.ACTIVE, excludeId)) {
            throw ApiException.conflict("PATIENT_APPOINTMENT_CONFLICT",
                    "Le patient a déjà un rendez-vous sur ce créneau.");
        }
    }

    private static LocalDateTime resolveEnd(Doctor doctor, LocalDateTime start, LocalDateTime requestedEnd) {
        return requestedEnd != null
                ? requestedEnd.withSecond(0).withNano(0)
                : start.plusMinutes(doctor.getConsultationDurationMin());
    }

    /** Charge un rendez-vous en vérifiant que l'utilisateur courant y a accès (404 sinon). */
    private Appointment findAccessible(Long id) {
        Appointment appointment = appointmentRepository.findWithDetailsById(id)
                .orElseThrow(() -> ApiException.notFound("Rendez-vous"));
        AuthenticatedUser user = CurrentUser.get();
        boolean allowed = switch (user.role()) {
            case ADMIN, SECRETARY -> true;
            case DOCTOR -> appointment.getDoctor().getId().equals(accessGuard.currentDoctor().getId());
            case PATIENT -> appointment.getPatient().getId().equals(accessGuard.currentPatient().getId());
        };
        if (!allowed) {
            throw ApiException.notFound("Rendez-vous");
        }
        return appointment;
    }

    private static void requireRole(AuthenticatedUser user, String action, Role... roles) {
        for (Role role : roles) {
            if (user.is(role)) {
                return;
            }
        }
        throw ApiException.forbidden("Vous n'êtes pas autorisé à " + action + " ce rendez-vous.");
    }

    private void notifyPatient(Appointment appointment, NotificationType type, String title, String message) {
        if (appointment.getPatient().getUser() != null) {
            notificationService.notify(appointment.getPatient().getUser(), type, title, message,
                    "APPOINTMENT", appointment.getId());
        }
    }
}
