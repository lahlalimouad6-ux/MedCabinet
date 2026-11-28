package com.medicabinet.appointment.dto;

import com.medicabinet.appointment.Appointment;
import com.medicabinet.appointment.AppointmentStatus;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.LocalDateTime;

public final class AppointmentDtos {

    private AppointmentDtos() {
    }

    /**
     * @param patientId obligatoire pour ADMIN/SECRETARY, ignoré pour un PATIENT (son propre dossier)
     * @param endAt     facultatif : par défaut, début + durée de consultation du médecin
     */
    public record AppointmentCreateRequest(
            Long patientId,
            @NotNull(message = "Le médecin est obligatoire.") Long doctorId,
            @NotNull(message = "La date et l'heure de début sont obligatoires.") LocalDateTime startAt,
            LocalDateTime endAt,
            @NotBlank(message = "Le motif est obligatoire.") @Size(max = 255) String reason) {
    }

    public record AppointmentUpdateRequest(
            @NotNull(message = "Le médecin est obligatoire.") Long doctorId,
            @NotNull(message = "La date et l'heure de début sont obligatoires.") LocalDateTime startAt,
            LocalDateTime endAt,
            @NotBlank(message = "Le motif est obligatoire.") @Size(max = 255) String reason) {
    }

    public record AppointmentStatusRequest(
            @NotNull(message = "Le statut est obligatoire.") AppointmentStatus status,
            @Size(max = 255) String reason) {
    }

    public record AppointmentResponse(Long id, Long patientId, String patientName, String patientPhone,
                                      Long doctorId, String doctorName, String specialty,
                                      LocalDateTime startAt, LocalDateTime endAt, String reason,
                                      AppointmentStatus status, String cancellationReason,
                                      LocalDateTime createdAt, Long consultationId) {

        /** Pour les listes : l'identifiant de consultation n'est pas calculé (null). */
        public static AppointmentResponse from(Appointment a) {
            return from(a, null);
        }

        /**
         * Pour le détail : consultationId permet d'ouvrir la consultation (médecin) ou de la
         * facturer (accueil). Ce n'est qu'un identifiant, sans aucun contenu médical.
         */
        public static AppointmentResponse from(Appointment a, Long consultationId) {
            return new AppointmentResponse(a.getId(), a.getPatient().getId(), a.getPatient().getFullName(),
                    a.getPatient().getPhone(), a.getDoctor().getId(), a.getDoctor().getFullName(),
                    a.getDoctor().getSpecialty(), a.getStartAt(), a.getEndAt(), a.getReason(), a.getStatus(),
                    a.getCancellationReason(), a.getCreatedAt(), consultationId);
        }
    }
}
