package com.medicabinet.auth.dto;

import com.medicabinet.common.Validation;
import com.medicabinet.patient.Gender;
import com.medicabinet.user.Role;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Past;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * DTO du module d'authentification, regroupés pour la lisibilité.
 */
public final class AuthDtos {

    private AuthDtos() {
    }

    public record RegisterRequest(
            @NotBlank(message = "Le prénom est obligatoire.") @Size(max = 80) String firstName,
            @NotBlank(message = "Le nom est obligatoire.") @Size(max = 80) String lastName,
            @NotBlank(message = "L'email est obligatoire.") @Email(message = "Adresse email invalide.")
            @Size(max = 150) String email,
            @NotBlank(message = "Le mot de passe est obligatoire.")
            @Pattern(regexp = Validation.PASSWORD, message = Validation.PASSWORD_MESSAGE) String password,
            @NotBlank(message = "Le téléphone est obligatoire.")
            @Pattern(regexp = Validation.PHONE, message = Validation.PHONE_MESSAGE) String phone,
            @NotNull(message = "La date de naissance est obligatoire.")
            @Past(message = "La date de naissance doit être dans le passé.") LocalDate birthDate,
            @NotNull(message = "Le sexe est obligatoire.") Gender gender) {
    }

    public record LoginRequest(
            @NotBlank(message = "L'email est obligatoire.") @Email(message = "Adresse email invalide.") String email,
            @NotBlank(message = "Le mot de passe est obligatoire.") String password,
            @Size(max = 255) String deviceInfo) {
    }

    public record RefreshRequest(@NotBlank(message = "Le refresh token est obligatoire.") String refreshToken) {
    }

    public record ForgotPasswordRequest(
            @NotBlank(message = "L'email est obligatoire.") @Email(message = "Adresse email invalide.") String email) {
    }

    public record ResetPasswordRequest(
            @NotBlank(message = "Le jeton est obligatoire.") String token,
            @NotBlank(message = "Le nouveau mot de passe est obligatoire.")
            @Pattern(regexp = Validation.PASSWORD, message = Validation.PASSWORD_MESSAGE) String newPassword) {
    }

    public record ChangePasswordRequest(
            @NotBlank(message = "Le mot de passe actuel est obligatoire.") String currentPassword,
            @NotBlank(message = "Le nouveau mot de passe est obligatoire.")
            @Pattern(regexp = Validation.PASSWORD, message = Validation.PASSWORD_MESSAGE) String newPassword) {
    }

    public record UpdateProfileRequest(
            @NotBlank(message = "Le prénom est obligatoire.") @Size(max = 80) String firstName,
            @NotBlank(message = "Le nom est obligatoire.") @Size(max = 80) String lastName,
            @Pattern(regexp = Validation.OPTIONAL_PHONE, message = Validation.PHONE_MESSAGE) String phone) {
    }

    public record MeResponse(Long id, String email, Role role, String firstName, String lastName, String phone,
                             Long doctorId, Long patientId, LocalDateTime lastLoginAt) {
    }

    public record AuthResponse(String accessToken, String refreshToken, String tokenType, long expiresIn,
                               MeResponse user) {
    }

    public record MessageResponse(String message) {
    }
}
