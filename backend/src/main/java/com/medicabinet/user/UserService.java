package com.medicabinet.user;

import com.medicabinet.audit.AuditAction;
import com.medicabinet.audit.AuditLogRepository;
import com.medicabinet.audit.AuditService;
import com.medicabinet.auth.PasswordResetTokenRepository;
import com.medicabinet.auth.RefreshTokenRepository;
import com.medicabinet.common.PageResponse;
import com.medicabinet.doctor.DoctorRepository;
import com.medicabinet.exception.ApiException;
import com.medicabinet.notification.DeviceTokenRepository;
import com.medicabinet.notification.NotificationRepository;
import com.medicabinet.patient.PatientRepository;
import com.medicabinet.payment.PaymentRepository;
import com.medicabinet.security.CurrentUser;
import com.medicabinet.user.dto.UserDtos.UserCreateRequest;
import com.medicabinet.user.dto.UserDtos.UserResponse;
import com.medicabinet.user.dto.UserDtos.UserUpdateRequest;
import java.time.Clock;
import java.time.LocalDateTime;
import java.util.Locale;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Gestion des comptes par l'administrateur.
 */
@Service
@RequiredArgsConstructor
public class UserService {

    private final UserRepository userRepository;
    private final DoctorRepository doctorRepository;
    private final PatientRepository patientRepository;
    private final PaymentRepository paymentRepository;
    private final AuditLogRepository auditLogRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordResetTokenRepository passwordResetTokenRepository;
    private final NotificationRepository notificationRepository;
    private final DeviceTokenRepository deviceTokenRepository;
    private final PasswordEncoder passwordEncoder;
    private final AuditService auditService;
    private final Clock clock;

    @Transactional(readOnly = true)
    public PageResponse<UserResponse> search(Role role, Boolean enabled, String q, Pageable pageable) {
        return PageResponse.of(userRepository.search(role, enabled, blankToNull(q), pageable), UserResponse::from);
    }

    @Transactional(readOnly = true)
    public UserResponse get(Long id) {
        return UserResponse.from(find(id));
    }

    @Transactional
    public UserResponse create(UserCreateRequest request) {
        if (request.role() == Role.DOCTOR || request.role() == Role.PATIENT) {
            throw ApiException.badRequest("USE_DEDICATED_ENDPOINT", request.role() == Role.DOCTOR
                    ? "Créez les médecins via /api/doctors (profil professionnel requis)."
                    : "Créez les patients via /api/patients puis /api/patients/{id}/account.");
        }
        User user = new User();
        user.setEmail(uniqueEmail(request.email(), null));
        user.setPasswordHash(passwordEncoder.encode(request.password()));
        user.setRole(request.role());
        user.setFirstName(request.firstName().trim());
        user.setLastName(request.lastName().trim());
        user.setPhone(blankToNull(request.phone()));
        userRepository.save(user);
        auditService.log(AuditAction.CREATE, "USER", user.getId(), Map.of("role", user.getRole()));
        return UserResponse.from(user);
    }

    @Transactional
    public UserResponse update(Long id, UserUpdateRequest request) {
        User user = find(id);
        user.setEmail(uniqueEmail(request.email(), user.getId()));
        user.setFirstName(request.firstName().trim());
        user.setLastName(request.lastName().trim());
        user.setPhone(blankToNull(request.phone()));
        if (request.newPassword() != null && !request.newPassword().isBlank()) {
            user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
            refreshTokenRepository.revokeAllForUser(user.getId(), LocalDateTime.now(clock));
        }
        auditService.log(AuditAction.UPDATE, "USER", user.getId());
        return UserResponse.from(user);
    }

    /** Activation / désactivation : un compte désactivé perd immédiatement toutes ses sessions. */
    @Transactional
    public UserResponse setEnabled(Long id, boolean enabled) {
        User user = find(id);
        if (!enabled && user.getId().equals(CurrentUser.get().id())) {
            throw ApiException.businessRule("CANNOT_DISABLE_SELF", "Vous ne pouvez pas désactiver votre propre compte.");
        }
        if (!enabled && user.getRole() == Role.ADMIN && userRepository.countByRoleAndEnabledTrue(Role.ADMIN) <= 1) {
            throw ApiException.businessRule("LAST_ADMIN", "Impossible de désactiver le dernier administrateur actif.");
        }
        user.setEnabled(enabled);
        if (!enabled) {
            refreshTokenRepository.revokeAllForUser(user.getId(), LocalDateTime.now(clock));
        }
        auditService.log(AuditAction.STATUS_CHANGE, "USER", user.getId(), Map.of("enabled", enabled));
        return UserResponse.from(user);
    }

    /**
     * Suppression définitive : autorisée uniquement pour un compte sans donnée métier liée.
     * Dans tous les autres cas, il faut désactiver le compte (les dossiers médicaux et la
     * traçabilité doivent être conservés).
     */
    @Transactional
    public void delete(Long id) {
        User user = find(id);
        if (user.getId().equals(CurrentUser.get().id())) {
            throw ApiException.businessRule("CANNOT_DELETE_SELF", "Vous ne pouvez pas supprimer votre propre compte.");
        }
        boolean linked = doctorRepository.findByUserId(id).isPresent()
                || patientRepository.findByUserId(id).isPresent()
                || paymentRepository.existsByReceivedById(id)
                || auditLogRepository.existsByActorId(id);
        if (linked) {
            throw ApiException.conflict("USER_HAS_LINKED_DATA",
                    "Ce compte est lié à des données du cabinet : désactivez-le plutôt que de le supprimer.");
        }
        refreshTokenRepository.deleteByUserId(id);
        passwordResetTokenRepository.deleteByUserId(id);
        notificationRepository.deleteByUserId(id);
        deviceTokenRepository.deleteByUserId(id);
        userRepository.delete(user);
        auditService.log(AuditAction.DELETE, "USER", id, Map.of("email", user.getEmail()));
    }

    private User find(Long id) {
        return userRepository.findById(id).orElseThrow(() -> ApiException.notFound("Utilisateur"));
    }

    /** Normalise l'email et vérifie son unicité (en excluant le compte en cours de modification). */
    public String uniqueEmail(String email, Long excludeUserId) {
        String normalized = email.trim().toLowerCase(Locale.ROOT);
        userRepository.findByEmailIgnoreCase(normalized)
                .filter(existing -> !existing.getId().equals(excludeUserId))
                .ifPresent(existing -> {
                    throw ApiException.conflict("EMAIL_ALREADY_USED", "Un compte existe déjà avec cet email.");
                });
        return normalized;
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}
