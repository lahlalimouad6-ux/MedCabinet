package com.medicabinet.auth;

import com.medicabinet.config.AppProperties;
import com.medicabinet.user.User;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Properties;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.mail.MailException;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.JavaMailSenderImpl;
import org.springframework.stereotype.Component;

/**
 * Envoie l'email « mot de passe oublié » par SMTP.
 *
 * <p>Le serveur est décrit par {@code app.mail.*} (variables SMTP_* du fichier .env). Sans
 * {@code SMTP_HOST}, l'envoi est désactivé : {@link #isEnabled()} renvoie {@code false} et
 * {@link AuthService} se rabat sur l'écriture du lien dans les logs (profil dev uniquement).
 *
 * <p>Un échec d'envoi n'est jamais renvoyé au client : la réponse de « mot de passe oublié »
 * doit rester identique, que le compte existe ou non (pas d'énumération des comptes).
 */
@Slf4j
@Component
public class PasswordResetMailer {

    private final JavaMailSender sender;
    private final String from;
    private final String resetUrlBase;
    private final Duration tokenTtl;

    @Autowired
    public PasswordResetMailer(AppProperties properties) {
        this(buildSender(properties.mail()), properties);
    }

    /** Constructeur de test : expéditeur fourni (simulé). */
    PasswordResetMailer(JavaMailSender sender, AppProperties properties) {
        AppProperties.Mail mail = properties.mail();
        this.sender = sender;
        this.from = mail == null || isBlank(mail.from()) ? (mail == null ? null : mail.username()) : mail.from();
        this.resetUrlBase = properties.passwordReset().resetUrlBase();
        this.tokenTtl = properties.passwordReset().tokenTtl();
    }

    public boolean isEnabled() {
        return sender != null;
    }

    /** Envoie le lien et le jeton de réinitialisation. Renvoie {@code false} en cas d'échec SMTP. */
    public boolean send(User user, String rawToken) {
        if (sender == null) {
            return false;
        }
        SimpleMailMessage message = new SimpleMailMessage();
        if (!isBlank(from)) {
            message.setFrom(from);
        }
        message.setTo(user.getEmail());
        message.setSubject("MediCabinet - Réinitialisation de votre mot de passe");
        message.setText(body(user, rawToken));
        try {
            sender.send(message);
            log.info("Email de réinitialisation envoyé à l'utilisateur {}", user.getId());
            return true;
        } catch (MailException e) {
            log.error("Échec de l'envoi de l'email de réinitialisation à l'utilisateur {} : {}",
                    user.getId(), e.getMessage());
            return false;
        }
    }

    String body(User user, String rawToken) {
        String link = resetUrlBase + (resetUrlBase.contains("?") ? "&" : "?")
                + "token=" + URLEncoder.encode(rawToken, StandardCharsets.UTF_8);
        return """
                Bonjour %s,

                Une réinitialisation du mot de passe de votre compte MediCabinet a été demandée.

                Ouvrez ce lien pour choisir un nouveau mot de passe :
                %s

                Ou, dans l'application, touchez « J'ai un jeton de réinitialisation » et collez ce jeton :
                %s

                Ce lien est valable %d minutes et ne peut servir qu'une fois.
                Si vous n'êtes pas à l'origine de cette demande, ignorez cet email : votre mot de passe reste inchangé.

                MediCabinet
                """.formatted(user.getFirstName(), link, rawToken, tokenTtl.toMinutes());
    }

    private static JavaMailSender buildSender(AppProperties.Mail mail) {
        if (mail == null || !mail.enabled()) {
            return null;
        }
        JavaMailSenderImpl impl = new JavaMailSenderImpl();
        impl.setHost(mail.host().trim());
        impl.setPort(mail.port());
        impl.setDefaultEncoding(StandardCharsets.UTF_8.name());
        Properties props = impl.getJavaMailProperties();
        if (!isBlank(mail.username())) {
            impl.setUsername(mail.username().trim());
            impl.setPassword(mail.password());
            props.put("mail.smtp.auth", "true");
        }
        props.put("mail.smtp.starttls.enable", String.valueOf(mail.starttls()));
        props.put("mail.smtp.starttls.required", String.valueOf(mail.starttls()));
        // Un serveur injoignable ne doit pas bloquer la requête HTTP indéfiniment.
        props.put("mail.smtp.connectiontimeout", "10000");
        props.put("mail.smtp.timeout", "10000");
        props.put("mail.smtp.writetimeout", "10000");
        log.info("Envoi d'emails activé via {}:{}", mail.host().trim(), mail.port());
        return impl;
    }

    private static boolean isBlank(String value) {
        return value == null || value.isBlank();
    }
}
