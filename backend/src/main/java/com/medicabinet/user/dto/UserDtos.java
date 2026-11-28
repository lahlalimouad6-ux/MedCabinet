package com.medicabinet.user.dto;

import com.medicabinet.common.Validation;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDateTime;

public final class UserDtos {

    private UserDtos() {
    }

    /** Création d'un compte ADMIN ou SECRETARY (les médecins passent par /api/doctors). */
    public record UserCreateRequest(
            @NotBlank(message = "L'email est obligatoire.") @Email(message = "Adresse email invalide.")
            @Size(max = 150) String email,
            @NotBlank(message = "Le mot de passe est obligatoire.")
            @Pattern(regexp = Validation.PASSWORD, message = Validation.PASSWORD_MESSAGE) String password,
            @NotNull(message = "Le rôle est obligatoire.") Role role,
            @NotBlank(message = "Le prénom est obligatoire.") @Size(max = 80) String firstName,
            @NotBlank(message = "Le nom est obligatoire.") @Size(max = 80) String lastName,
            @Pattern(regexp = Validation.OPTIONAL_PHONE, message = Validation.PHONE_MESSAGE) String phone) {
    }

    public record UserUpdateRequest(
            @NotBlank(message = "L'email est obligatoire.") @Email(message = "Adresse email invalide.")
            @Size(max = 150) String email,
            @NotBlank(message = "Le prénom est obligatoire.") @Size(max = 80) String firstName,
            @NotBlank(message = "Le nom est obligatoire.") @Size(max = 80) String lastName,
            @Pattern(regexp = Validation.OPTIONAL_PHONE, message = Validation.PHONE_MESSAGE) String phone,
            /** Facultatif : réinitialisation du mot de passe par l'administrateur. */
            @Pattern(regexp = "^$|" + Validation.PASSWORD, message = Validation.PASSWORD_MESSAGE) String newPassword) {
    }

    public record UserStatusRequest(@NotNull(message = "Le statut est obligatoire.") Boolean enabled) {
    }

    public record UserResponse(Long id, String email, Role role, String firstName, String lastName, String phone,
                               boolean enabled, LocalDateTime lastLoginAt, LocalDateTime createdAt) {

        public static UserResponse from(User u) {
            return new UserResponse(u.getId(), u.getEmail(), u.getRole(), u.getFirstName(), u.getLastName(),
                    u.getPhone(), u.isEnabled(), u.getLastLoginAt(), u.getCreatedAt());
        }
    }
}
