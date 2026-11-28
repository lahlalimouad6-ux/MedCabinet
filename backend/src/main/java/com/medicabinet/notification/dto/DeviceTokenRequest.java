package com.medicabinet.notification.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record DeviceTokenRequest(
        @NotBlank(message = "Le jeton est obligatoire.")
        @Size(max = 255, message = "Le jeton est trop long.")
        String token,

        @NotBlank(message = "La plateforme est obligatoire.")
        @Pattern(regexp = "ANDROID|IOS|WEB", message = "Plateforme invalide (ANDROID, IOS ou WEB).")
        String platform) {
}
