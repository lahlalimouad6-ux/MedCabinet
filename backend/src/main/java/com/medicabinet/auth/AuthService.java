package com.medicabinet.auth;

import com.medicabinet.audit.AuditAction;
import com.medicabinet.audit.AuditService;
import com.medicabinet.auth.dto.AuthDtos.AuthResponse;
import com.medicabinet.auth.dto.AuthDtos.ChangePasswordRequest;
import com.medicabinet.auth.dto.AuthDtos.ForgotPasswordRequest;
import com.medicabinet.auth.dto.AuthDtos.LoginRequest;
import com.medicabinet.auth.dto.AuthDtos.MeResponse;
import com.medicabinet.auth.dto.AuthDtos.RegisterRequest;
import com.medicabinet.auth.dto.AuthDtos.ResetPasswordRequest;
import com.medicabinet.auth.dto.AuthDtos.UpdateProfileRequest;
import com.medicabinet.config.AppProperties;
import com.medicabinet.doctor.DoctorRepository;
import com.medicabinet.exception.ApiException;
import com.medicabinet.patient.MedicalRecord;
import com.medicabinet.patient.MedicalRecordRepository;
import com.medicabinet.patient.Patient;
import com.medicabinet.patient.PatientRepository;
import com.medicabinet.security.CurrentUser;
import com.medicabinet.security.JwtService;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import com.medicabinet.user.UserRepository;
import java.time.Clock;
import java.time.LocalDateTime;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * Inscription, connexion, rotation des refresh tokens, déconnexion et gestion du mot de passe.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class AuthService {

    /** Hachage BCrypt factice : rend le temps de réponse identique que l'email existe ou non. */
    private volatile String dummyHash;

    private final UserRepository userRepository;
    private final PatientRepository patientRepository;
    private final MedicalRecordRepository medicalRecordRepository;
    private final DoctorRepository doctorRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordResetTokenRepository passwordResetTokenRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final AuditService auditService;
    private final AppProperties properties;
    private final PasswordResetMailer passwordResetMailer;
    private final Clock clock;

    // ------------------------------------------------------------------ inscription / connexion

    /** Auto-inscription d'un patient : crée le compte, la fiche patient et le dossier médical vide. */
    @Transactional
    public AuthResponse register(RegisterRequest request) {
        String email = normalizeEmail(request.email());
        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw ApiException.conflict("EMAIL_ALREADY_USED", "Un compte existe déjà avec cet email.");
        }
        User user = new User();
        user.setEmail(email);
        user.setPasswordHash(passwordEncoder.encode(request.password()));
        user.setRole(Role.PATIENT);
        user.setFirstName(request.firstName().trim());
        user.setLastName(request.lastName().trim());
        user.setPhone(request.phone().trim());
        user.setLastLoginAt(now());
        userRepository.save(user);

        Patient patient = new Patient();
        patient.setUser(user);
        patient.setFirstName(user.getFirstName());
        patient.setLastName(user.getLastName());
        patient.setEmail(email);
        patient.setPhone(user.getPhone());
        patient.setBirthDate(request.birthDate());
        patient.setGender(request.gender());
        patientRepository.save(patient);
        medicalRecordRepository.save(new MedicalRecord(patient));

        auditService.logForUser(user, AuditAction.CREATE, "PATIENT", patient.getId(), Map.of("source", "register"));
        return issueTokens(user, UUID.randomUUID().toString(), "register");
    }

    @Transactional(noRollbackFor = ApiException.class)
    public AuthResponse login(LoginRequest request) {
        String email = normalizeEmail(request.email());
        User user = userRepository.findByEmailIgnoreCase(email).orElse(null);
        if (user == null) {
            passwordEncoder.matches(request.password(), dummyHash());
            throw invalidCredentials();
        }
        if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            auditService.logForUser(user, AuditAction.LOGIN_FAILED, "USER", user.getId(), Map.of());
            throw invalidCredentials();
        }
        if (!user.isEnabled()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "ACCOUNT_DISABLED",
                    "Ce compte est désactivé. Contactez l'administration du cabinet.");
        }
        user.setLastLoginAt(now());
        auditService.logForUser(user, AuditAction.LOGIN, "USER", user.getId(), Map.of());
        return issueTokens(user, UUID.randomUUID().toString(), request.deviceInfo());
    }

    // ------------------------------------------------------------------ refresh / logout

    /**
     * Rotation : chaque refresh token n'est utilisable qu'une fois. Présenter un token déjà
     * remplacé signifie qu'il a probablement été volé : toute la famille (la session) est révoquée.
     * noRollbackFor garantit que cette révocation est bien enregistrée malgré l'erreur 401.
     */
    @Transactional(noRollbackFor = ApiException.class)
    public AuthResponse refresh(String rawToken) {
        RefreshToken token = refreshTokenRepository.findByTokenHashForUpdate(TokenGenerator.sha256(rawToken))
                .orElseThrow(() -> ApiException.unauthorized("REFRESH_TOKEN_INVALID", "Session invalide."));
        LocalDateTime now = now();
        if (token.getRevokedAt() != null) {
            if (token.getReplacedById() != null) {
                refreshTokenRepository.revokeFamily(token.getFamilyId(), now);
                auditService.logForUser(token.getUser(), AuditAction.TOKEN_REUSE_DETECTED, "USER",
                        token.getUser().getId(), Map.of("family", token.getFamilyId()));
                log.warn("Réutilisation d'un refresh token détectée pour l'utilisateur {}", token.getUser().getId());
                throw ApiException.unauthorized("REFRESH_TOKEN_REUSED",
                        "Session révoquée pour raison de sécurité. Veuillez vous reconnecter.");
            }
            throw ApiException.unauthorized("REFRESH_TOKEN_REVOKED", "Session terminée. Veuillez vous reconnecter.");
        }
        if (!token.getExpiresAt().isAfter(now)) {
            throw ApiException.unauthorized("REFRESH_TOKEN_EXPIRED", "Session expirée. Veuillez vous reconnecter.");
        }
        User user = token.getUser();
        if (!user.isEnabled()) {
            refreshTokenRepository.revokeFamily(token.getFamilyId(), now);
            throw new ApiException(HttpStatus.FORBIDDEN, "ACCOUNT_DISABLED", "Ce compte est désactivé.");
        }
        AuthResponse response = issueTokens(user, token.getFamilyId(), token.getDeviceInfo());
        RefreshToken replacement = refreshTokenRepository.findByTokenHash(TokenGenerator.sha256(response.refreshToken()))
                .orElseThrow();
        token.setRevokedAt(now);
        token.setReplacedById(replacement.getId());
        return response;
    }

    /** Déconnexion : révoque la session (famille du token). Idempotent. */
    @Transactional
    public void logout(String rawToken) {
        refreshTokenRepository.findByTokenHash(TokenGenerator.sha256(rawToken)).ifPresent(token -> {
            refreshTokenRepository.revokeFamily(token.getFamilyId(), now());
            auditService.logForUser(token.getUser(), AuditAction.LOGOUT, "USER", token.getUser().getId(), Map.of());
        });
    }

    // ------------------------------------------------------------------ profil

    @Transactional(readOnly = true)
    public MeResponse me() {
        return toMe(currentUserEntity());
    }

    @Transactional
    public MeResponse updateProfile(UpdateProfileRequest request) {
        User user = currentUserEntity();
        user.setFirstName(request.firstName().trim());
        user.setLastName(request.lastName().trim());
        user.setPhone(blankToNull(request.phone()));
        if (user.getRole() == Role.PATIENT) {
            patientRepository.findByUserId(user.getId()).ifPresent(p -> {
                p.setFirstName(user.getFirstName());
                p.setLastName(user.getLastName());
                if (user.getPhone() != null) {
                    p.setPhone(user.getPhone());
                }
            });
        }
        auditService.log(AuditAction.UPDATE, "USER", user.getId(), Map.of("fields", "profile"));
        return toMe(user);
    }

    /** Changement de mot de passe : toutes les sessions sont révoquées par sécurité. */
    @Transactional
    public void changePassword(ChangePasswordRequest request) {
        User user = currentUserEntity();
        if (!passwordEncoder.matches(request.currentPassword(), user.getPasswordHash())) {
            throw ApiException.badRequest("INVALID_CURRENT_PASSWORD", "Le mot de passe actuel est incorrect.");
        }
        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        refreshTokenRepository.revokeAllForUser(user.getId(), now());
        auditService.log(AuditAction.PASSWORD_CHANGED, "USER", user.getId());
    }

    // ------------------------------------------------------------------ mot de passe oublié

    /**
     * Toujours la même réponse, que l'email existe ou non (pas d'énumération des comptes).
     * Sans SMTP configuré, le lien n'est écrit dans les logs qu'en profil dev.
     */
    @Transactional
    public void forgotPassword(ForgotPasswordRequest request) {
        userRepository.findByEmailIgnoreCase(normalizeEmail(request.email()))
                .filter(User::isEnabled)
                .ifPresent(user -> {
                    passwordResetTokenRepository.invalidateAllForUser(user.getId(), now());
                    String raw = TokenGenerator.newToken();
                    PasswordResetToken token = new PasswordResetToken();
                    token.setUser(user);
                    token.setTokenHash(TokenGenerator.sha256(raw));
                    token.setExpiresAt(now().plus(properties.passwordReset().tokenTtl()));
                    passwordResetTokenRepository.save(token);
                    if (passwordResetMailer.isEnabled()) {
                        // Envoi après la validation de la transaction : le jeton existe en base
                        // quand l'utilisateur ouvre l'email, et la connexion SMTP ne retient pas la transaction.
                        afterCommit(() -> passwordResetMailer.send(user, raw));
                    } else if (properties.passwordReset().logLink()) {
                        log.warn("[DEV - aucun SMTP configuré] Lien de réinitialisation pour {} : {}?token={}",
                                user.getEmail(), properties.passwordReset().resetUrlBase(), raw);
                    } else {
                        log.warn("Demande de réinitialisation pour l'utilisateur {} : aucun email envoyé "
                                + "(SMTP_HOST non configuré, voir backend/README.md).", user.getId());
                    }
                });
    }

    @Transactional
    public void resetPassword(ResetPasswordRequest request) {
        PasswordResetToken token = passwordResetTokenRepository.findByTokenHash(TokenGenerator.sha256(request.token()))
                .filter(t -> t.isUsable(now()))
                .orElseThrow(() -> ApiException.badRequest("RESET_TOKEN_INVALID",
                        "Lien de réinitialisation invalide ou expiré."));
        User user = token.getUser();
        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        token.setUsedAt(now());
        refreshTokenRepository.revokeAllForUser(user.getId(), now());
        auditService.logForUser(user, AuditAction.PASSWORD_RESET, "USER", user.getId(), Map.of());
    }

    // ------------------------------------------------------------------ outils

    private static void afterCommit(Runnable action) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    action.run();
                }
            });
        } else {
            action.run();
        }
    }

    private AuthResponse issueTokens(User user, String familyId, String deviceInfo) {
        String raw = TokenGenerator.newToken();
        RefreshToken refreshToken = new RefreshToken();
        refreshToken.setUser(user);
        refreshToken.setTokenHash(TokenGenerator.sha256(raw));
        refreshToken.setFamilyId(familyId);
        refreshToken.setExpiresAt(now().plus(properties.jwt().refreshTokenTtl()));
        refreshToken.setDeviceInfo(deviceInfo == null ? null : truncate(deviceInfo, 255));
        refreshTokenRepository.save(refreshToken);
        return new AuthResponse(jwtService.generateAccessToken(user), raw, "Bearer",
                jwtService.accessTokenTtlSeconds(), toMe(user));
    }

    private MeResponse toMe(User user) {
        Long doctorId = user.getRole() == Role.DOCTOR
                ? doctorRepository.findByUserId(user.getId()).map(d -> d.getId()).orElse(null) : null;
        Long patientId = user.getRole() == Role.PATIENT
                ? patientRepository.findByUserId(user.getId()).map(Patient::getId).orElse(null) : null;
        return new MeResponse(user.getId(), user.getEmail(), user.getRole(), user.getFirstName(),
                user.getLastName(), user.getPhone(), doctorId, patientId, user.getLastLoginAt());
    }

    private User currentUserEntity() {
        return userRepository.findById(CurrentUser.get().id())
                .orElseThrow(() -> ApiException.unauthorized("UNAUTHORIZED", "Compte introuvable."));
    }

    private String dummyHash() {
        if (dummyHash == null) {
            dummyHash = passwordEncoder.encode(TokenGenerator.newToken());
        }
        return dummyHash;
    }

    private static ApiException invalidCredentials() {
        return ApiException.unauthorized("INVALID_CREDENTIALS", "Email ou mot de passe incorrect.");
    }

    private LocalDateTime now() {
        return LocalDateTime.now(clock);
    }

    static String normalizeEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }

    private static String truncate(String value, int max) {
        return value.length() <= max ? value : value.substring(0, max);
    }
}
