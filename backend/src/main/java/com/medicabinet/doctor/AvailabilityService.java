package com.medicabinet.doctor;

import com.medicabinet.appointment.Appointment;
import com.medicabinet.appointment.AppointmentRepository;
import com.medicabinet.appointment.AppointmentStatus;
import com.medicabinet.doctor.dto.DoctorDtos.TimeSlot;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Calcul des créneaux libres d'un médecin pour une date : plages horaires découpées selon la
 * durée de consultation, moins les rendez-vous actifs, les indisponibilités et les créneaux passés.
 *
 * <p>Ce calcul sert à l'affichage. La réservation revérifie toujours les règles sous verrou
 * (AppointmentService) car un créneau affiché libre peut être pris entre-temps.</p>
 */
@Service
@RequiredArgsConstructor
public class AvailabilityService {

    private final DoctorScheduleRepository scheduleRepository;
    private final DoctorUnavailabilityRepository unavailabilityRepository;
    private final AppointmentRepository appointmentRepository;
    private final Clock clock;

    @Transactional(readOnly = true)
    public List<TimeSlot> freeSlots(Doctor doctor, LocalDate date) {
        LocalDateTime now = LocalDateTime.now(clock);
        if (!doctor.isActive() || date.isBefore(now.toLocalDate())) {
            return List.of();
        }
        int duration = doctor.getConsultationDurationMin();
        LocalDateTime dayStart = date.atStartOfDay();
        LocalDateTime dayEnd = date.plusDays(1).atStartOfDay();

        List<Appointment> booked = appointmentRepository.findDoctorAppointmentsBetween(
                doctor.getId(), dayStart, dayEnd, AppointmentStatus.ACTIVE);
        List<DoctorUnavailability> absences = unavailabilityRepository.findOverlapping(
                doctor.getId(), dayStart, dayEnd);

        List<TimeSlot> slots = new ArrayList<>();
        for (DoctorSchedule plage : scheduleRepository.findByDoctorIdAndDayOfWeekOrderByStartTimeAsc(
                doctor.getId(), date.getDayOfWeek().getValue())) {
            LocalDateTime start = date.atTime(plage.getStartTime());
            LocalDateTime limit = date.atTime(plage.getEndTime());
            while (!start.plusMinutes(duration).isAfter(limit)) {
                LocalDateTime end = start.plusMinutes(duration);
                if (start.isAfter(now) && isFree(start, end, booked, absences)) {
                    slots.add(new TimeSlot(start, end));
                }
                start = end;
            }
        }
        return slots;
    }

    private static boolean isFree(LocalDateTime start, LocalDateTime end, List<Appointment> booked,
                                  List<DoctorUnavailability> absences) {
        boolean overlapsAppointment = booked.stream()
                .anyMatch(a -> a.getStartAt().isBefore(end) && a.getEndAt().isAfter(start));
        boolean overlapsAbsence = absences.stream()
                .anyMatch(u -> u.getStartAt().isBefore(end) && u.getEndAt().isAfter(start));
        return !overlapsAppointment && !overlapsAbsence;
    }
}
