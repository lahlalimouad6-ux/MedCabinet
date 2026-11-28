package com.medicabinet.prescription.dto;

import com.medicabinet.prescription.Prescription;
import com.medicabinet.prescription.PrescriptionItem;
import com.medicabinet.prescription.PrescriptionStatus;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

public final class PrescriptionDtos {

    private PrescriptionDtos() {
    }

    public record ItemRequest(
            @NotBlank(message = "Le nom du médicament est obligatoire.") @Size(max = 150) String medicationName,
            @NotBlank(message = "Le dosage est obligatoire.") @Size(max = 100) String dosage,
            @NotBlank(message = "La fréquence est obligatoire.") @Size(max = 100) String frequency,
            @NotBlank(message = "La durée est obligatoire.") @Size(max = 100) String duration,
            @Size(max = 255) String instructions) {
    }

    public record PrescriptionCreateRequest(
            @NotNull(message = "La consultation est obligatoire.") Long consultationId,
            @Size(max = 5000) String recommendations,
            @NotEmpty(message = "L'ordonnance doit contenir au moins un médicament.")
            @Size(max = 30, message = "30 médicaments maximum.") List<@Valid ItemRequest> items) {
    }

    public record PrescriptionUpdateRequest(
            @Size(max = 5000) String recommendations,
            @NotEmpty(message = "L'ordonnance doit contenir au moins un médicament.")
            @Size(max = 30, message = "30 médicaments maximum.") List<@Valid ItemRequest> items) {
    }

    public record ItemResponse(Long id, int position, String medicationName, String dosage, String frequency,
                               String duration, String instructions) {

        public static ItemResponse from(PrescriptionItem i) {
            return new ItemResponse(i.getId(), i.getPosition(), i.getMedicationName(), i.getDosage(),
                    i.getFrequency(), i.getDuration(), i.getInstructions());
        }
    }

    /** Résumé pour les listes (sans les lignes). */
    public record PrescriptionSummary(Long id, String number, Long patientId, String patientName, Long doctorId,
                                      String doctorName, LocalDate prescriptionDate, PrescriptionStatus status) {

        public static PrescriptionSummary from(Prescription p) {
            return new PrescriptionSummary(p.getId(), p.getNumber(), p.getPatient().getId(),
                    p.getPatient().getFullName(), p.getDoctor().getId(), p.getDoctor().getFullName(),
                    p.getPrescriptionDate(), p.getStatus());
        }
    }

    /**
     * Détail complet, suffisant pour générer le PDF côté Flutter (en-tête cabinet + médecin + patient).
     */
    public record PrescriptionResponse(Long id, String number, PrescriptionStatus status, LocalDate prescriptionDate,
                                       LocalDateTime issuedAt, Long consultationId, String diagnosis,
                                       Long patientId, String patientName, LocalDate patientBirthDate,
                                       Long doctorId, String doctorName, String doctorSpecialty,
                                       String doctorLicenseNumber, String recommendations,
                                       List<ItemResponse> items, String legalNotice) {

        public static final String LEGAL_NOTICE = "Document généré par MediCabinet à titre de démonstration. "
                + "Sa validité juridique nécessite la conformité aux exigences réglementaires applicables.";

        public static PrescriptionResponse from(Prescription p) {
            return new PrescriptionResponse(p.getId(), p.getNumber(), p.getStatus(), p.getPrescriptionDate(),
                    p.getIssuedAt(), p.getConsultation().getId(), p.getConsultation().getDiagnosis(),
                    p.getPatient().getId(), p.getPatient().getFullName(), p.getPatient().getBirthDate(),
                    p.getDoctor().getId(), p.getDoctor().getFullName(), p.getDoctor().getSpecialty(),
                    p.getDoctor().getLicenseNumber(), p.getRecommendations(),
                    p.getItems().stream().map(ItemResponse::from).toList(), LEGAL_NOTICE);
        }
    }
}
