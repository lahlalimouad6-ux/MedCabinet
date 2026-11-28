package com.medicabinet.appointment;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.medicabinet.doctor.Doctor;
import com.medicabinet.doctor.DoctorSchedule;
import com.medicabinet.doctor.DoctorScheduleRepository;
import com.medicabinet.doctor.DoctorUnavailability;
import com.medicabinet.doctor.DoctorUnavailabilityRepository;
import com.medicabinet.exception.ApiException;
import com.medicabinet.patient.Patient;
import java.lang.reflect.Field;
import java.time.Clock;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * Tests unitaires des règles RDV-1 à RDV-4 (sans base de données : dépôts simulés avec Mockito).
 * Horloge fixée au mardi 10/03/2026 à 10:00 ; médecin disponible le mardi de 09:00 à 12:00.
 */
class AppointmentRulesTest {

    private static final ZoneId ZONE = ZoneId.of("Africa/Casablanca");
    private static final LocalDateTime NOW = LocalDateTime.of(2026, 3, 10, 10, 0);
    private static final LocalDateTime TUESDAY_11H = LocalDateTime.of(2026, 3, 17, 11, 0);

    private AppointmentRepository appointments;
    private DoctorScheduleRepository schedules;
    private DoctorUnavailabilityRepository unavailabilities;
    private AppointmentService service;
    private Doctor doctor;
    private Patient patient;

    @BeforeEach
    void setUp() throws Exception {
        appointments = mock(AppointmentRepository.class);
        schedules = mock(DoctorScheduleRepository.class);
        unavailabilities = mock(DoctorUnavailabilityRepository.class);
        Clock clock = Clock.fixed(NOW.atZone(ZONE).toInstant(), ZONE);
        service = new AppointmentService(appointments, null, null, schedules, unavailabilities, null, null, null,
                null, null, null, clock);

        doctor = new Doctor();
        setId(doctor, 1L);
        patient = new Patient();
        setId(patient, 2L);

        DoctorSchedule tuesdayMorning = new DoctorSchedule();
        tuesdayMorning.setDayOfWeek(2);
        tuesdayMorning.setStartTime(LocalTime.of(9, 0));
        tuesdayMorning.setEndTime(LocalTime.of(12, 0));
        when(schedules.findByDoctorIdAndDayOfWeekOrderByStartTimeAsc(eq(1L), anyInt())).thenAnswer(inv ->
                ((Integer) inv.getArgument(1)) == 2 ? List.of(tuesdayMorning) : List.of());
        when(unavailabilities.findOverlapping(anyLong(), any(), any())).thenReturn(List.of());
    }

    private void validate(LocalDateTime start, LocalDateTime end) {
        service.validateSlot(doctor, patient, start, end, null);
    }

    @Test
    @DisplayName("Créneau valide dans les horaires et sans conflit : accepté")
    void validSlot() {
        assertThatCode(() -> validate(TUESDAY_11H, TUESDAY_11H.plusMinutes(30))).doesNotThrowAnyException();
    }

    @Test
    @DisplayName("RDV-4 : un rendez-vous dans le passé est refusé")
    void pastRejected() {
        LocalDateTime earlierToday = NOW.minusHours(1);
        assertCode(() -> validate(earlierToday, earlierToday.plusMinutes(30)), "APPOINTMENT_IN_PAST");
    }

    @Test
    @DisplayName("RDV-3 : hors des horaires du médecin (mercredi, ou dépassement de 12:00) refusé")
    void outsideScheduleRejected() {
        LocalDateTime wednesday = TUESDAY_11H.plusDays(1);
        assertCode(() -> validate(wednesday, wednesday.plusMinutes(30)), "OUTSIDE_DOCTOR_SCHEDULE");
        LocalDateTime lateMorning = TUESDAY_11H.withMinute(45);
        assertCode(() -> validate(lateMorning, lateMorning.plusMinutes(30)), "OUTSIDE_DOCTOR_SCHEDULE");
    }

    @Test
    @DisplayName("RDV-3 : pendant une indisponibilité du médecin refusé")
    void unavailabilityRejected() {
        when(unavailabilities.findOverlapping(anyLong(), any(), any())).thenReturn(List.of(new DoctorUnavailability()));
        assertCode(() -> validate(TUESDAY_11H, TUESDAY_11H.plusMinutes(30)), "DOCTOR_UNAVAILABLE");
    }

    @Test
    @DisplayName("RDV-1 : chevauchement avec un rendez-vous du médecin refusé")
    void doctorOverlapRejected() {
        when(appointments.existsDoctorOverlap(eq(1L), any(), any(), any(), any())).thenReturn(true);
        assertCode(() -> validate(TUESDAY_11H, TUESDAY_11H.plusMinutes(30)), "APPOINTMENT_CONFLICT");
    }

    @Test
    @DisplayName("RDV-2 : le patient a déjà un rendez-vous simultané refusé")
    void patientOverlapRejected() {
        when(appointments.existsPatientOverlap(eq(2L), any(), any(), any(), any())).thenReturn(true);
        assertCode(() -> validate(TUESDAY_11H, TUESDAY_11H.plusMinutes(30)), "PATIENT_APPOINTMENT_CONFLICT");
    }

    @Test
    @DisplayName("Médecin inactif ou patient archivé : refusé")
    void inactiveDoctorOrArchivedPatient() {
        doctor.setActive(false);
        assertCode(() -> validate(TUESDAY_11H, TUESDAY_11H.plusMinutes(30)), "DOCTOR_INACTIVE");
        doctor.setActive(true);
        patient.setArchivedAt(NOW);
        assertCode(() -> validate(TUESDAY_11H, TUESDAY_11H.plusMinutes(30)), "PATIENT_ARCHIVED");
    }

    @Test
    @DisplayName("Fin avant début : refusé")
    void invalidRange() {
        assertCode(() -> validate(TUESDAY_11H, TUESDAY_11H.minusMinutes(5)), "INVALID_TIME_RANGE");
    }

    private static void assertCode(Runnable action, String code) {
        assertThatThrownBy(action::run).isInstanceOf(ApiException.class).extracting("code").isEqualTo(code);
    }

    private static void setId(Object entity, Long id) throws Exception {
        Field field = com.medicabinet.common.BaseEntity.class.getDeclaredField("id");
        field.setAccessible(true);
        field.set(entity, id);
    }
}
