package com.medicabinet.audit;

import com.medicabinet.security.AuthenticatedUser;
import com.medicabinet.user.User;
import com.medicabinet.user.UserRepository;
import jakarta.servlet.http.HttpServletRequest;
import java.util.Map;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

/**
 * Journalisation des actions sensibles (accès et modifications des données médicales,
 * changements de statut, paiements, connexions). L'entrée est écrite dans la même
 * transaction que l'action : si l'action échoue, aucune trace mensongère n'est conservée.
 */
@Service
@RequiredArgsConstructor
public class AuditService {

    private final AuditLogRepository repository;
    private final UserRepository userRepository;

    @Transactional
    public void log(AuditAction action, String entityType, Long entityId, Map<String, ?> details) {
        AuthenticatedUser current = currentUserOrNull();
        User actor = current == null ? null : userRepository.getReferenceById(current.id());
        write(actor, current == null ? null : current.role().name(), action, entityType, entityId, details);
    }

    @Transactional
    public void log(AuditAction action, String entityType, Long entityId) {
        log(action, entityType, entityId, Map.of());
    }

    /** Variante utilisée avant authentification (connexion, réinitialisation). */
    @Transactional
    public void logForUser(User actor, AuditAction action, String entityType, Long entityId,
                           Map<String, ?> details) {
        write(actor, actor == null ? null : actor.getRole().name(), action, entityType, entityId, details);
    }

    private void write(User actor, String role, AuditAction action, String entityType, Long entityId,
                       Map<String, ?> details) {
        AuditLog log = new AuditLog();
        log.setActor(actor);
        log.setActorRole(role);
        log.setAction(action.name());
        log.setEntityType(entityType);
        log.setEntityId(entityId);
        log.setDetails(toText(details));
        log.setIpAddress(currentIp());
        repository.save(log);
    }

    /** Sérialisation simple "clé=valeur" : jamais de contenu médical, seulement des métadonnées. */
    private static String toText(Map<String, ?> details) {
        if (details == null || details.isEmpty()) {
            return null;
        }
        return details.entrySet().stream()
                .map(e -> e.getKey() + "=" + e.getValue())
                .collect(Collectors.joining("; "));
    }

    private static AuthenticatedUser currentUserOrNull() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth != null && auth.getPrincipal() instanceof AuthenticatedUser user) {
            return user;
        }
        return null;
    }

    private static String currentIp() {
        if (RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes attrs) {
            HttpServletRequest request = attrs.getRequest();
            return request.getRemoteAddr();
        }
        return null;
    }
}
