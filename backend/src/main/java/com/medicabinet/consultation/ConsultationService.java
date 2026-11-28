package com.medicabinet.consultation;

import com.medicabinet.appointment.Appointment;
import com.medicabinet.appointment.AppointmentRepository;
import com.medicabinet.appointment.AppointmentStatus;
import com.medicabinet.audit.AuditAction;
import com.medicabinet.audit.AuditService;
import com.medicabinet.common.PageResponse;
import com.medicabinet.consultation.dto.ConsultationDtos.ConsultationCreateRequest;
import com.medicabinet.consultation.dto.ConsultationDtos.ConsultationResponse;
import com.medicabinet.consultation.dto.ConsultationDtos.ConsultationUpdateRequest;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.exception.ApiException;
import com.medicabinet.patient.Patient;
import com.medicabinet.patient.PatientRepository;
import com.medicabinet.security.AccessGuard;
import com.medicabinet.security.AuthenticatedUser;
import com.medicabinet.security.CurrentUser;
import com.medicabinet.user.Role;
import java.time.Clock;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Consultations médicales. Accès : médecin traitant (lecture de tout l'historique du patient,
 * écriture de ses propres consultations) et patient (lecture, sans les notes privées).
 * L'ADMIN et la SECRETARY n'y ont jamais accès.
 */
@Service
@RequiredArgsConstructor
public class ConsultationService {

    private final ConsultationRepository consultationRepository;
    private final AppointmentRepository appointmentRepository;
    private final PatientRepository patientRepository;
    private final AccessGuard accessGuard;
    private final AuditService auditService;
    private final Clock clock;

    @Transactional(readOnly = true)
    public PageResponse<ConsultationResponse> search(Long patientId, ConsultationStatus status, Pageable pageable) {
        AuthenticatedUser user = CurrentUser.get();
        return switch (user.role()) {
            case PATIENT -> PageResponse.of(consultationRepository.search(
                            accessGuard.currentPatient().getId(), null, ConsultationStatus.COMPLETED, pageable),
                    c -> ConsultationResponse.from(c, false));
            case DOCTOR -> {
                Doctor doctor = accessGuard.currentDoctor();
                if (patientId != null) {
                    // Historique complet d'un patient suivi (toutes consultations, tous médecins)
                    if (!accessGuard.doctorFollowsPatient(doctor.getId(), patientId)) {
                        throw ApiException.notFound("Patient");
                    }
                    yield PageResponse.of(consultationRepository.search(patientId, null, status, pageable),
                            c -> ConsultationResponse.from(c, c.getDoctor().getId().equals(doctor.getId())));
                }
                yield PageResponse.of(consultationRepository.search(null, doctor.getId(), status, pageable),
                        c -> ConsultationResponse.from(c, true));
            }
            case ADMIN, SECRETARY -> throw medicalForbidden();
        };
    }

    /** Lecture d'une consultation ; les lectures par un médecin sont journalisées. */
    @Transactional
    public ConsultationResponse get(Long id) {
        Consultation consultation = find(id);
        AuthenticatedUser user = CurrentUser.get();
        accessGuard.assertCanViewMedicalData(consultation.getPatient());
        if (user.is(Role.PATIENT)) {
            if (consultation.getStatus() != ConsultationStatus.COMPLETED) {
                throw ApiException.notFound("Consultation");
            }
            return ConsultationResponse.from(consultation, false);
        }
        Doctor doctor = accessGuard.currentDoctor();
        auditService.log(AuditAction.READ_MEDICAL, "CONSULTATION", id, Map.of("patient", consultation.getPatient().getId()));
        return ConsultationResponse.from(consultation, consultation.getDoctor().getId().equals(doctor.getId()));
    }

    @Transactional
    public ConsultationResponse create(ConsultationCreateRequest request) {
        Doctor doctor = accessGuard.currentDoctor();
        Patient patient;
        Appointment appointment = null;
        if (request.appointmentId() != null) {
            appointment = appointmentRepository.findWithDetailsById(request.appointmentId())
                    .orElseThrow(() -> ApiException.notFound("Rendez-vous"));
            if (!appointment.getDoctor().getId().equals(doctor.getId())) {
                throw ApiException.notFound("Rendez-vous");
            }
            if (appointment.getStatus() != AppointmentStatus.CONFIRMED) {
                throw ApiException.businessRule("APPOINTMENT_NOT_CONFIRMED",
                        "Une consultation ne peut être ouverte que sur un rendez-vous confirmé.");
            }
            if (consultationRepository.existsByAppointmentId(appointment.getId())) {
                throw ApiException.conflict("CONSULTATION_ALREADY_EXISTS",
                        "Une consultation existe déjà pour ce rendez-vous.");
            }
            patient = appointment.getPatient();
        } else {
            if (request.patientId() == null) {
                throw ApiException.badRequest("PATIENT_REQUIRED",
                        "Indiquez le rendez-vous ou, pour une urgence, le patient.");
            }
            patient = patientRepository.findById(request.patientId())
                    .orElseThrow(() -> ApiException.notFound("Patient"));
        }
        if (patient.isArchived()) {
            throw ApiException.businessRule("PATIENT_ARCHIVED", "Ce dossier patient est archivé.");
        }

        Consultation consultation = new Consultation();
        consultation.setDoctor(doctor);
        consultation.setPatient(patient);
        consultation.setAppointment(appointment);
        consultation.setConsultationDate(LocalDateTime.now(clock));
        applyContent(consultation, request.reason(), request.symptoms(), request.diagnosis(), request.observations(),
                request.recommendedTreatment(), request.privateNotes());
        consultationRepository.save(consultation);
        auditService.log(AuditAction.CREATE, "CONSULTATION", consultation.getId(),
                Map.of("patient", patient.getId(), "urgence", appointment == null));
        return ConsultationResponse.from(consultation, true);
    }

    /**
     * Modification par le médecin auteur. Après clôture, la modification est un amendement :
     * la liste des champs modifiés est conservée dans le journal d'audit.
     */
    @Transactional
    public ConsultationResponse update(Long id, ConsultationUpdateRequest request) {
        Consultation consultation = findOwned(id);
        List<String> changed = changedFields(consultation, request);
        applyContent(consultation, request.reason(), request.symptoms(), request.diagnosis(), request.observations(),
                request.recommendedTreatment(), request.privateNotes());
        AuditAction action = consultation.getStatus() == ConsultationStatus.COMPLETED
                ? AuditAction.AMEND : AuditAction.UPDATE;
        Map<String, Object> details = new LinkedHashMap<>();
        details.put("champs", changed.isEmpty() ? "aucun" : String.join(",", changed));
        auditService.log(action, "CONSULTATION", id, details);
        return ConsultationResponse.from(consultation, true);
    }

    /** Clôture : la consultation passe COMPLETED et le rendez-vous associé aussi. */
    @Transactional
    public ConsultationResponse complete(Long id) {
        Consultation consultation = findOwned(id);
        if (consultation.getStatus() == ConsultationStatus.COMPLETED) {
            throw ApiException.businessRule("CONSULTATION_ALREADY_COMPLETED", "Cette consultation est déjà clôturée.");
        }
        if (consultation.getDiagnosis() == null || consultation.getDiagnosis().isBlank()) {
            throw ApiException.businessRule("DIAGNOSIS_REQUIRED",
                    "Renseignez le diagnostic avant de clôturer la consultation.");
        }
        consultation.setStatus(ConsultationStatus.COMPLETED);
        consultation.setCompletedAt(LocalDateTime.now(clock));
        Appointment appointment = consultation.getAppointment();
        if (appointment != null && appointment.getStatus() == AppointmentStatus.CONFIRMED) {
            appointment.changeStatus(AppointmentStatus.COMPLETED);
        }
        auditService.log(AuditAction.STATUS_CHANGE, "CONSULTATION", id, Map.of("to", ConsultationStatus.COMPLETED));
        return ConsultationResponse.from(consultation, true);
    }

    // ------------------------------------------------------------------ outils

    public Consultation find(Long id) {
        return consultationRepository.findWithDetailsById(id).orElseThrow(() -> ApiException.notFound("Consultation"));
    }

    /** Consultation dont le médecin connecté est l'auteur (seul habilité à la modifier). */
    public Consultation findOwned(Long id) {
        Doctor doctor = accessGuard.currentDoctor();
        Consultation consultation = find(id);
        if (!consultation.getDoctor().getId().equals(doctor.getId())) {
            if (accessGuard.doctorFollowsPatient(doctor.getId(), consultation.getPatient().getId())) {
                throw ApiException.forbidden("Seul le médecin auteur peut modifier cette consultation.");
            }
            throw ApiException.notFound("Consultation");
        }
        return consultation;
    }

    private static void applyContent(Consultation c, String reason, String symptoms, String diagnosis,
                                     String observations, String treatment, String notes) {
        c.setReason(reason.trim());
        c.setSymptoms(symptoms);
        c.setDiagnosis(diagnosis);
        c.setObservations(observations);
        c.setRecommendedTreatment(treatment);
        c.setPrivateNotes(notes);
    }

    private static List<String> changedFields(Consultation c, ConsultationUpdateRequest r) {
        List<String> changed = new ArrayList<>();
        if (!Objects.equals(c.getReason(), r.reason() == null ? null : r.reason().trim())) changed.add("motif");
        if (!Objects.equals(c.getSymptoms(), r.symptoms())) changed.add("symptomes");
        if (!Objects.equals(c.getDiagnosis(), r.diagnosis())) changed.add("diagnostic");
        if (!Objects.equals(c.getObservations(), r.observations())) changed.add("observations");
        if (!Objects.equals(c.getRecommendedTreatment(), r.recommendedTreatment())) changed.add("traitement");
        if (!Objects.equals(c.getPrivateNotes(), r.privateNotes())) changed.add("notes");
        return changed;
    }

    private static ApiException medicalForbidden() {
        return ApiException.forbidden("Les données médicales sont réservées au médecin traitant et au patient.");
    }
}
