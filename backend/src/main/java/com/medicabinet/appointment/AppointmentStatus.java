package com.medicabinet.appointment;

import java.util.EnumSet;
import java.util.Set;

/**
 * Statuts d'un rendez-vous et transitions autorisées.
 */
public enum AppointmentStatus {
    PENDING,
    CONFIRMED,
    CANCELLED,
    COMPLETED,
    NO_SHOW;

    /** Statuts qui occupent un créneau dans le planning. */
    public static final Set<AppointmentStatus> ACTIVE = EnumSet.of(PENDING, CONFIRMED);

    public boolean canTransitionTo(AppointmentStatus target) {
        return switch (this) {
            case PENDING -> target == CONFIRMED || target == CANCELLED;
            case CONFIRMED -> target == CANCELLED || target == COMPLETED || target == NO_SHOW;
            case CANCELLED, COMPLETED, NO_SHOW -> false;
        };
    }

    public boolean isActive() {
        return ACTIVE.contains(this);
    }
}
