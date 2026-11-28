package com.medicabinet.notification.dto;

import com.medicabinet.notification.Notification;
import com.medicabinet.notification.NotificationType;
import java.time.LocalDateTime;

public record NotificationResponse(Long id, NotificationType type, String title, String message,
                                   String relatedEntityType, Long relatedEntityId, boolean read,
                                   LocalDateTime readAt, LocalDateTime createdAt) {

    public static NotificationResponse from(Notification n) {
        return new NotificationResponse(n.getId(), n.getType(), n.getTitle(), n.getMessage(),
                n.getRelatedEntityType(), n.getRelatedEntityId(), n.getReadAt() != null,
                n.getReadAt(), n.getCreatedAt());
    }
}
