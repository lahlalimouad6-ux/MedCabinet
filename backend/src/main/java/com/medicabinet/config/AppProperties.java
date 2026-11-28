package com.medicabinet.config;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

/**
 * Propriétés applicatives typées (préfixe "app" dans application.yml).
 */
@ConfigurationProperties(prefix = "app")
public record AppProperties(
        @DefaultValue("Africa/Casablanca") String timezone,
        Jwt jwt,
        PasswordReset passwordReset,
        BootstrapAdmin bootstrapAdmin,
        Cors cors,
        Fcm fcm,
        DemoData demoData) {

    public record Jwt(String secret,
                      @DefaultValue("medicabinet") String issuer,
                      @DefaultValue("PT15M") Duration accessTokenTtl,
                      @DefaultValue("P7D") Duration refreshTokenTtl) {
    }

    /**
     * @param logLink écrit le lien de réinitialisation dans les logs. Uniquement en développement,
     *                tant qu'aucun serveur SMTP n'est configuré : jamais en production.
     */
    public record PasswordReset(@DefaultValue("PT30M") Duration tokenTtl,
                                @DefaultValue("medicabinet://reset-password") String resetUrlBase,
                                @DefaultValue("false") boolean logLink) {
    }

    public record BootstrapAdmin(String email, String password) {
    }

    public record Cors(String allowedOrigins) {
    }

    public record Fcm(@DefaultValue("false") boolean enabled) {
    }

    public record DemoData(@DefaultValue("false") boolean enabled) {
    }
}
