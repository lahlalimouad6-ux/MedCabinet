package com.medicabinet.patient.dto;

import com.medicabinet.common.Validation;
import com.medicabinet.patient.Gender;
import com.medicabinet.patient.MedicalRecord;
import com.medicabinet.patient.Patient;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Past;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.time.LocalDateTime;

public final class PatientDtos {

    private PatientDtos() {
    }

    public record PatientRequest(
            @NotBlank(message = "Le prénom est obligatoire.") @Size(max = 80) String firstName,
            @NotBlank(message = "Le nom est obligatoire.") @Size(max = 80) String lastName,
            @NotNull(message = "La date de naissance est obligatoire.")
            @Past(message = "La date de naissance doit être dans le passé.") LocalDate birthDate,
            @NotNull(message = "Le sexe est obligatoire.") Gender gender,
            @NotBlank(message = "Le téléphone est obligatoire.")
            @Pattern(regexp = Validation.PHONE, message = Validation.PHONE_MESSAGE) String phone,
            @Email(message = "Adresse email invalide.") @Size(max = 150) String email,
            @Size(max = 255) String address,
            @Pattern(regexp = "^$|" + Validation.BLOOD_GROUP, message = "Groupe sanguin invalide (ex. A+, O-).")
            String bloodGroup,
            @Size(max = 120) String emergencyContactName,
            @Pattern(regexp = Validation.OPTIONAL_PHONE, message = Validation.PHONE_MESSAGE)
            String emergencyContactPhone) {
    }

    public record ArchiveRequest(@NotNull(message = "Le champ archived est obligatoire.") Boolean archived) {
    }

    /** Création de l'accès en ligne d'un patient existant (l'email de la fiche devient l'identifiant). */
    public record PatientAccountRequest(
            @NotBlank(message = "Le mot de passe initial est obligatoire.")
            @Pattern(regexp = Validation.PASSWORD, message = Validation.PASSWORD_MESSAGE) String password) {
    }

    public record PatientResponse(Long id, String firstName, String lastName, String fullName, LocalDate birthDate,
                                  int age, Gender gender, String phone, String email, String address,
                                  String bloodGroup, String emergencyContactName, String emergencyContactPhone,
                                  boolean archived, boolean hasAccount, LocalDateTime createdAt) {

        public static PatientResponse from(Patient p, LocalDate today) {
            return new PatientResponse(p.getId(), p.getFirstName(), p.getLastName(), p.getFullName(),
                    p.getBirthDate(), java.time.Period.between(p.getBirthDate(), today).getYears(), p.getGender(),
                    p.getPhone(), p.getEmail(), p.getAddress(), p.getBloodGroup(), p.getEmergencyContactName(),
                    p.getEmergencyContactPhone(), p.isArchived(), p.getUser() != null, p.getCreatedAt());
        }
    }

    public record MedicalRecordRequest(
            @Size(max = 5000) String allergies,
            @Size(max = 5000) String chronicConditions,
            @Size(max = 5000) String medicalHistory,
            @Size(max = 5000) String surgicalHistory,
            @Size(max = 5000) String familyHistory,
            @Size(max = 5000) String currentTreatments) {
    }

    public record MedicalRecordResponse(Long patientId, String patientName, String bloodGroup, String allergies,
                                        String chronicConditions, String medicalHistory, String surgicalHistory,
                                        String familyHistory, String currentTreatments, LocalDateTime updatedAt) {

        public static MedicalRecordResponse from(MedicalRecord r) {
            Patient p = r.getPatient();
            return new MedicalRecordResponse(p.getId(), p.getFullName(), p.getBloodGroup(), r.getAllergies(),
                    r.getChronicConditions(), r.getMedicalHistory(), r.getSurgicalHistory(), r.getFamilyHistory(),
                    r.getCurrentTreatments(), r.getUpdatedAt());
        }
    }
}
