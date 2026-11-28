package com.medicabinet.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.medicabinet.config.AppProperties;
import com.medicabinet.security.JwtService;
import com.medicabinet.support.IntegrationTest;
import com.medicabinet.support.TestDataFactory;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import com.medicabinet.user.UserRepository;
import java.time.Clock;
import java.time.Duration;
import java.time.ZoneId;
import java.util.UUID;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
class AuthIntegrationTest {

    @Autowired MockMvc mvc;
    @Autowired TestDataFactory data;
    @Autowired UserRepository userRepository;
    @Autowired AppProperties properties;

    private String login(String email, String password) throws Exception {
        return mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"%s\",\"password\":\"%s\"}".formatted(email, password)))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
    }

    @Test
    @DisplayName("Connexion invalide : 401 INVALID_CREDENTIALS, sans révéler si l'email existe")
    void invalidLogin() throws Exception {
        User user = data.user(Role.SECRETARY);
        mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"%s\",\"password\":\"Mauvais123\"}".formatted(user.getEmail())))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error").value("INVALID_CREDENTIALS"));
        mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"inconnu@test.ma\",\"password\":\"Mauvais123\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error").value("INVALID_CREDENTIALS"));
    }

    @Test
    @DisplayName("Inscription patient puis /me : rôle PATIENT et dossier créé ; mot de passe haché en base")
    void registerThenMe() throws Exception {
        String email = "inscription." + UUID.randomUUID() + "@test.ma";
        String body = mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON).content("""
                        {"firstName":"Sara","lastName":"Fictive","email":"%s","password":"Patient123",
                         "phone":"0612345678","birthDate":"1992-04-05","gender":"FEMALE"}""".formatted(email)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.user.role").value("PATIENT"))
                .andExpect(jsonPath("$.user.patientId").isNumber())
                .andReturn().getResponse().getContentAsString();
        String token = JsonPath.read(body, "$.accessToken");

        mvc.perform(get("/api/auth/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value(email));

        User saved = userRepository.findByEmailIgnoreCase(email).orElseThrow();
        assertThat(saved.getPasswordHash()).startsWith("$2").doesNotContain("Patient123");
    }

    @Test
    @DisplayName("Mot de passe trop faible : 400 avec le champ en erreur")
    void weakPasswordRejected() throws Exception {
        mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON).content("""
                        {"firstName":"A","lastName":"B","email":"faible@test.ma","password":"abc",
                         "phone":"0612345678","birthDate":"1992-04-05","gender":"MALE"}"""))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error").value("VALIDATION_ERROR"))
                .andExpect(jsonPath("$.fieldErrors[0].field").value("password"));
    }

    @Test
    @DisplayName("Token expiré : 401 TOKEN_EXPIRED")
    void expiredToken() throws Exception {
        User user = data.user(Role.ADMIN);
        Clock past = Clock.offset(Clock.system(ZoneId.of("Africa/Casablanca")), Duration.ofHours(-2));
        String expired = new JwtService(properties, past).generateAccessToken(user);
        mvc.perform(get("/api/auth/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + expired))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error").value("TOKEN_EXPIRED"));
    }

    @Test
    @DisplayName("Refresh : rotation, puis la réutilisation de l'ancien token révoque toute la session")
    void refreshRotationAndReuseDetection() throws Exception {
        User user = data.user(Role.SECRETARY);
        String first = JsonPath.read(login(user.getEmail(), TestDataFactory.PASSWORD), "$.refreshToken");

        String rotated = mvc.perform(post("/api/auth/refresh").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"%s\"}".formatted(first)))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        String second = JsonPath.read(rotated, "$.refreshToken");
        assertThat(second).isNotEqualTo(first);

        mvc.perform(post("/api/auth/refresh").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"%s\"}".formatted(first)))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error").value("REFRESH_TOKEN_REUSED"));
        mvc.perform(post("/api/auth/refresh").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"%s\"}".formatted(second)))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error").value("REFRESH_TOKEN_REVOKED"));
    }

    @Test
    @DisplayName("Déconnexion : le refresh token ne fonctionne plus")
    void logoutRevokesSession() throws Exception {
        User user = data.user(Role.SECRETARY);
        String refresh = JsonPath.read(login(user.getEmail(), TestDataFactory.PASSWORD), "$.refreshToken");
        mvc.perform(post("/api/auth/logout").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"%s\"}".formatted(refresh)))
                .andExpect(status().isNoContent());
        mvc.perform(post("/api/auth/refresh").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"%s\"}".formatted(refresh)))
                .andExpect(status().isUnauthorized());
    }

    @Test
    @DisplayName("Compte désactivé : connexion refusée (403) et access token existant rejeté (401)")
    void disabledAccount() throws Exception {
        User user = data.user(Role.SECRETARY);
        String token = data.token(user);
        user.setEnabled(false);
        userRepository.save(user);

        mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"%s\",\"password\":\"%s\"}".formatted(user.getEmail(), TestDataFactory.PASSWORD)))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error").value("ACCOUNT_DISABLED"));
        mvc.perform(get("/api/auth/me").header(HttpHeaders.AUTHORIZATION, token))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error").value("ACCOUNT_DISABLED"));
    }
}
