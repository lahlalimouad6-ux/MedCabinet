package com.medicabinet.notification;

import com.medicabinet.config.AppProperties;
import com.medicabinet.common.PageResponse;
import com.medicabinet.exception.ApiException;
import com.medicabinet.notification.dto.DeviceTokenRequest;
import com.medicabinet.notification.dto.NotificationResponse;
import com.medicabinet.security.CurrentUser;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import com.medicabinet.user.UserRepository;
import java.time.Clock;
import java.time.LocalDateTime;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Notifications internes stockées en base. L'envoi push (Firebase Cloud Messaging) est une
 * intégration optionnelle : tant que app.fcm.enabled=false, rien n'est envoyé aux appareils.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class NotificationService {

    private final NotificationRepository repository;
    private final DeviceTokenRepository deviceTokenRepository;
    private final UserRepository userRepository;
    private final AppProperties properties;
    private final Clock clock;

    @Transactional
    public void notify(User recipient, NotificationType type, String title, String message,
                       String entityType, Long entityId) {
        if (recipient == null || !recipient.isEnabled()) {
            return;
        }
        Notification notification = new Notification();
        notification.setUser(recipient);
        notification.setType(type);
        notification.setTitle(title);
        notification.setMessage(message);
        notification.setRelatedEntityType(entityType);
        notification.setRelatedEntityId(entityId);
        repository.save(notification);
        if (properties.fcm() != null && properties.fcm().enabled()) {
            log.info("FCM activé mais aucun client Firebase n'est configuré : voir docs/guides/firebase.md");
        }
    }

    /** Notifie tous les comptes actifs d'un rôle (ex. toutes les secrétaires). */
    @Transactional
    public void notifyRole(Role role, NotificationType type, String title, String message,
                           String entityType, Long entityId) {
        userRepository.findByRoleAndEnabledTrue(role)
                .forEach(u -> notify(u, type, title, message, entityType, entityId));
    }

    @Transactional(readOnly = true)
    public PageResponse<NotificationResponse> listMine(boolean unreadOnly, Pageable pageable) {
        Long userId = CurrentUser.get().id();
        return PageResponse.of(repository.findForUser(userId, unreadOnly, pageable), NotificationResponse::from);
    }

    @Transactional(readOnly = true)
    public long unreadCount() {
        return repository.countByUserIdAndReadAtIsNull(CurrentUser.get().id());
    }

    @Transactional
    public NotificationResponse markAsRead(Long id) {
        Notification notification = repository.findByIdAndUserId(id, CurrentUser.get().id())
                .orElseThrow(() -> ApiException.notFound("Notification"));
        if (notification.getReadAt() == null) {
            notification.setReadAt(LocalDateTime.now(clock));
        }
        return NotificationResponse.from(notification);
    }

    @Transactional
    public int markAllAsRead() {
        return repository.markAllAsRead(CurrentUser.get().id(), LocalDateTime.now(clock));
    }

    /** Enregistre le jeton FCM de l'appareil (utilisé uniquement si FCM est configuré). */
    @Transactional
    public void registerDevice(DeviceTokenRequest request) {
        User user = userRepository.getReferenceById(CurrentUser.get().id());
        DeviceToken token = deviceTokenRepository.findByFcmToken(request.token()).orElseGet(DeviceToken::new);
        token.setUser(user);
        token.setFcmToken(request.token());
        token.setPlatform(request.platform());
        deviceTokenRepository.save(token);
    }
}
