package com.medicabinet.consultation.dto;

import com.medicabinet.consultation.Consultation;
import com.medicabinet.consultation.ConsultationStatus;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.time.LocalDateTime;

public final class ConsultationDtos {

    private ConsultationDtos() {
    }

    /**
     * @param appointmentId rendez-vous d'origine (recommandé)
     * @param patientId     obligatoire uniquement sans rendez-vous (urgence)
     */
    public record ConsultationCreateRequest(
            Long appointmentId,
            Long patientId,
            @NotBlank(message = "Le motif est obligatoire.") @Size(max = 255) String reason,
            @Size(max = 10000) String symptoms,
            @Size(max = 10000) String diagnosis,
            @Size(max = 10000) String observations,
            @Size(max = 10000) String recommendedTreatment,
            @Size(max = 10000) String privateNotes) {
    }

    public record ConsultationUpdateRequest(
            @NotBlank(message = "Le motif est obligatoire.") @Size(max = 255) String reason,
            @Size(max = 10000) String symptoms,
            @Size(max = 10000) String diagnosis,
            @Size(max = 10000) String observations,
            @Size(max = 10000) String recommendedTreatment,
            @Size(max = 10000) String privateNotes) {
    }

    /** privateNotes vaut null lorsque le lecteur n'est pas médecin (patient). */
    public record ConsultationResponse(Long id, Long patientId, String patientName, Long doctorId, String doctorName,
                                       String specialty, Long appointmentId, LocalDateTime consultationDate,
                                       String reason, String symptoms, String diagnosis, String observations,
                                       String recommendedTreatment, String privateNotes, ConsultationStatus status,
                                       LocalDateTime completedAt, LocalDateTime createdAt,
                                       LocalDateTime updatedAt) {

        public static ConsultationResponse from(Consultation c, boolean includePrivateNotes) {
            return new ConsultationResponse(c.getId(), c.getPatient().getId(), c.getPatient().getFullName(),
                    c.getDoctor().getId(), c.getDoctor().getFullName(), c.getDoctor().getSpecialty(),
                    c.getAppointment() == null ? null : c.getAppointment().getId(), c.getConsultationDate(),
                    c.getReason(), c.getSymptoms(), c.getDiagnosis(), c.getObservations(),
                    c.getRecommendedTreatment(), includePrivateNotes ? c.getPrivateNotes() : null, c.getStatus(),
                    c.getCompletedAt(), c.getCreatedAt(), c.getUpdatedAt());
        }
    }
}
