package com.medicabinet.appointment;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.medicabinet.exception.ApiException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

class AppointmentStatusTest {

    @ParameterizedTest(name = "{0} -> {1} : {2}")
    @CsvSource({
            "PENDING, CONFIRMED, true",
            "PENDING, CANCELLED, true",
            "PENDING, COMPLETED, false",
            "PENDING, NO_SHOW, false",
            "CONFIRMED, COMPLETED, true",
            "CONFIRMED, NO_SHOW, true",
            "CONFIRMED, CANCELLED, true",
            "CONFIRMED, PENDING, false",
            "CANCELLED, CONFIRMED, false",
            "COMPLETED, CANCELLED, false",
            "NO_SHOW, COMPLETED, false"
    })
    @DisplayName("Transitions de statut autorisées")
    void transitions(AppointmentStatus from, AppointmentStatus to, boolean allowed) {
        assertThat(from.canTransitionTo(to)).isEqualTo(allowed);
    }

    @Test
    @DisplayName("Seuls PENDING et CONFIRMED occupent un créneau")
    void activeStatuses() {
        assertThat(AppointmentStatus.ACTIVE).containsExactlyInAnyOrder(AppointmentStatus.PENDING, AppointmentStatus.CONFIRMED);
    }

    @Test
    @DisplayName("Une transition interdite lève INVALID_STATUS_TRANSITION")
    void invalidTransitionThrows() {
        Appointment appointment = new Appointment();
        appointment.setStatus(AppointmentStatus.CANCELLED);
        assertThatThrownBy(() -> appointment.changeStatus(AppointmentStatus.CONFIRMED))
                .isInstanceOf(ApiException.class)
                .extracting("code").isEqualTo("INVALID_STATUS_TRANSITION");
    }
}
