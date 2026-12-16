package com.medicabinet.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;

import com.medicabinet.config.AppProperties;
import com.medicabinet.user.User;
import java.time.Duration;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.mail.MailSendException;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;

class PasswordResetMailerTest {

    private static AppProperties properties(String host, String from) {
        return new AppProperties("Africa/Casablanca", null,
                new AppProperties.PasswordReset(Duration.ofMinutes(30), "http://localhost:5000/#/reset-password", false),
                null, null, null,
                new AppProperties.Mail(host, 587, "cabinet@exemple.ma", "secret", from, true));
    }

    private static User user() {
        User user = new User();
        user.setEmail("salma@exemple.ma");
        user.setFirstName("Salma");
        return user;
    }

    @Test
    void sansHoteSmtpLEnvoiEstDesactive() {
        PasswordResetMailer mailer = new PasswordResetMailer(properties("", null));
        assertThat(mailer.isEnabled()).isFalse();
        assertThat(mailer.send(user(), "jeton")).isFalse();
    }

    @Test
    void avecHoteSmtpLEnvoiEstActif() {
        assertThat(new PasswordResetMailer(properties("smtp.exemple.ma", null)).isEnabled()).isTrue();
    }

    @Test
    void lEmailContientLeLienLeJetonEtLaDureeDeValidite() {
        JavaMailSender sender = mock(JavaMailSender.class);
        PasswordResetMailer mailer = new PasswordResetMailer(sender, properties("smtp.exemple.ma", "MediCabinet <noreply@exemple.ma>"));

        assertThat(mailer.send(user(), "abc+/=")).isTrue();

        ArgumentCaptor<SimpleMailMessage> captor = ArgumentCaptor.forClass(SimpleMailMessage.class);
        verify(sender).send(captor.capture());
        SimpleMailMessage message = captor.getValue();
        assertThat(message.getTo()).containsExactly("salma@exemple.ma");
        assertThat(message.getFrom()).isEqualTo("MediCabinet <noreply@exemple.ma>");
        assertThat(message.getText())
                .contains("Bonjour Salma")
                .contains("http://localhost:5000/#/reset-password?token=abc%2B%2F%3D")
                .contains("abc+/=")
                .contains("30 minutes");
    }

    @Test
    void sansExpediteurExpliciteLeNomDUtilisateurSmtpEstUtilise() {
        JavaMailSender sender = mock(JavaMailSender.class);
        new PasswordResetMailer(sender, properties("smtp.exemple.ma", "")).send(user(), "jeton");
        ArgumentCaptor<SimpleMailMessage> captor = ArgumentCaptor.forClass(SimpleMailMessage.class);
        verify(sender).send(captor.capture());
        assertThat(captor.getValue().getFrom()).isEqualTo("cabinet@exemple.ma");
    }

    @Test
    void unEchecSmtpNEstPasPropageAuClient() {
        JavaMailSender sender = mock(JavaMailSender.class);
        doThrow(new MailSendException("Serveur injoignable")).when(sender).send(any(SimpleMailMessage.class));
        assertThat(new PasswordResetMailer(sender, properties("smtp.exemple.ma", null)).send(user(), "jeton")).isFalse();
    }
}
