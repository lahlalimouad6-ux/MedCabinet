package com.medicabinet.security;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.medicabinet.config.AppProperties;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import java.lang.reflect.Field;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.util.Base64;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

class JwtServiceTest {

    private static final String SECRET = Base64.getEncoder()
            .encodeToString("une-cle-de-test-suffisamment-longue-pour-hs256!!".getBytes());
    private static final Instant NOW = Instant.parse("2026-03-10T10:00:00Z");

    private static JwtService service(String secret, Instant now) {
        AppProperties props = new AppProperties("Africa/Casablanca",
                new AppProperties.Jwt(secret, "medicabinet", Duration.ofMinutes(15), Duration.ofDays(7)),
                null, null, null, null, null);
        return new JwtService(props, Clock.fixed(now, ZoneId.of("Africa/Casablanca")));
    }

    private static User user() throws Exception {
        User user = new User();
        user.setEmail("doc@test.ma");
        user.setRole(Role.DOCTOR);
        Field id = user.getClass().getSuperclass().getDeclaredField("id");
        id.setAccessible(true);
        id.set(user, 42L);
        return user;
    }

    @Test
    @DisplayName("Un token valide restitue l'identifiant, l'email et le rôle")
    void validToken() throws Exception {
        JwtService jwt = service(SECRET, NOW);
        JwtService.Validation result = jwt.validate(jwt.generateAccessToken(user()));
        assertThat(result).isInstanceOf(JwtService.Validation.Valid.class);
        AuthenticatedUser principal = ((JwtService.Validation.Valid) result).user();
        assertThat(principal.id()).isEqualTo(42L);
        assertThat(principal.email()).isEqualTo("doc@test.ma");
        assertThat(principal.role()).isEqualTo(Role.DOCTOR);
    }

    @Test
    @DisplayName("Un token expiré (16 min plus tard) est reconnu comme expiré")
    void expiredToken() throws Exception {
        String token = service(SECRET, NOW).generateAccessToken(user());
        JwtService later = service(SECRET, NOW.plus(Duration.ofMinutes(16)));
        assertThat(later.validate(token)).isInstanceOf(JwtService.Validation.Expired.class);
    }

    @Test
    @DisplayName("Un token signé avec une autre clé ou modifié est invalide")
    void tamperedToken() throws Exception {
        String other = Base64.getEncoder().encodeToString("autre-cle-de-test-suffisamment-longue-hs256!!!!".getBytes());
        String foreign = service(other, NOW).generateAccessToken(user());
        JwtService jwt = service(SECRET, NOW);
        assertThat(jwt.validate(foreign)).isInstanceOf(JwtService.Validation.Invalid.class);
        String genuine = jwt.generateAccessToken(user());
        assertThat(jwt.validate(genuine.substring(0, genuine.length() - 3) + "abc"))
                .isInstanceOf(JwtService.Validation.Invalid.class);
        assertThat(jwt.validate("n'importe quoi")).isInstanceOf(JwtService.Validation.Invalid.class);
    }

    @Test
    @DisplayName("Démarrage refusé si le secret est absent ou trop court")
    void secretIsMandatory() {
        assertThatThrownBy(() -> service("", NOW)).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> service(Base64.getEncoder().encodeToString("court".getBytes()), NOW))
                .isInstanceOf(IllegalStateException.class);
    }
}
