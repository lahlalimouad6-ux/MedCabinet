package com.medicabinet.settings.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;

public record SettingsRequest(
        @NotBlank(message = "Le nom du cabinet est obligatoire.")
        @Size(max = 150, message = "150 caractères maximum.")
        String clinicName,

        @Size(max = 255, message = "255 caractères maximum.")
        String address,

        @Pattern(regexp = "^$|^\\+?[0-9 .-]{8,20}$", message = "Numéro de téléphone invalide.")
        String phone,

        @Email(message = "Adresse email invalide.")
        @Size(max = 150)
        String email,

        @NotNull(message = "Le délai d'annulation est obligatoire.")
        @Min(value = 0, message = "Le délai ne peut pas être négatif.")
        @Max(value = 168, message = "Le délai ne peut pas dépasser 168 heures.")
        Integer patientCancelMinHours,

        @NotNull(message = "Le tarif par défaut est obligatoire.")
        @DecimalMin(value = "0.00", message = "Le tarif ne peut pas être négatif.")
        @Digits(integer = 8, fraction = 2, message = "Montant invalide.")
        BigDecimal defaultConsultationFee) {
}
