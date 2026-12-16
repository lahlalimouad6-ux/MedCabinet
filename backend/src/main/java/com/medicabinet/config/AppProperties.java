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
        Mail mail) {

    public record Jwt(String secret,
                      @DefaultValue("medicabinet") String issuer,
                      @DefaultValue("PT15M") Duration accessTokenTtl,
                      @DefaultValue("P7D") Duration refreshTokenTtl) {
    }

    /**
     * @param logLink écrit le lien de réinitialisation dans les logs. Uniquement en développement,
     *                tant qu'aucun serveur SMTP n'est configuré : jamais en production.
     * @param resetUrlBase adresse de l'écran de réinitialisation, complétée par {@code ?token=...}
     */
    public record PasswordReset(@DefaultValue("PT30M") Duration tokenTtl,
                                @DefaultValue("http://localhost:5000/#/reset-password") String resetUrlBase,
                                @DefaultValue("false") boolean logLink) {
    }

    public record BootstrapAdmin(String email, String password) {
    }

    public record Cors(String allowedOrigins) {
    }

    public record Fcm(@DefaultValue("false") boolean enabled) {
    }

    /**
     * Serveur SMTP pour l'envoi des emails (mot de passe oublié). L'envoi est actif dès que
     * {@code host} est renseigné ; sinon aucun email n'est envoyé.
     *
     * @param from adresse d'expéditeur ; par défaut {@code username}
     */
    public record Mail(String host,
                       @DefaultValue("587") int port,
                       String username,
                       String password,
                       String from,
                       @DefaultValue("true") boolean starttls) {

        public boolean enabled() {
            return host != null && !host.isBlank();
        }
    }
}
