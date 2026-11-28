package com.medicabinet.doctor;

import com.medicabinet.appointment.AppointmentRepository;
import com.medicabinet.appointment.AppointmentStatus;
import com.medicabinet.audit.AuditAction;
import com.medicabinet.audit.AuditService;
import com.medicabinet.common.PageResponse;
import com.medicabinet.consultation.ConsultationRepository;
import com.medicabinet.doctor.dto.DoctorDtos.AvailabilityResponse;
import com.medicabinet.doctor.dto.DoctorDtos.DoctorCreateRequest;
import com.medicabinet.doctor.dto.DoctorDtos.DoctorResponse;
import com.medicabinet.doctor.dto.DoctorDtos.DoctorStatsResponse;
import com.medicabinet.doctor.dto.DoctorDtos.DoctorUpdateRequest;
import com.medicabinet.doctor.dto.DoctorDtos.ScheduleItem;
import com.medicabinet.doctor.dto.DoctorDtos.UnavailabilityRequest;
import com.medicabinet.doctor.dto.DoctorDtos.UnavailabilityResponse;
import com.medicabinet.exception.ApiException;
import com.medicabinet.payment.PaymentRepository;
import com.medicabinet.security.AuthenticatedUser;
import com.medicabinet.security.CurrentUser;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import com.medicabinet.user.UserRepository;
import com.medicabinet.user.UserService;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class DoctorService {

    private final DoctorRepository doctorRepository;
    private final DoctorScheduleRepository scheduleRepository;
    private final DoctorUnavailabilityRepository unavailabilityRepository;
    private final UserRepository userRepository;
    private final UserService userService;
    private final AppointmentRepository appointmentRepository;
    private final ConsultationRepository consultationRepository;
    private final PaymentRepository paymentRepository;
    private final AvailabilityService availabilityService;
    private final PasswordEncoder passwordEncoder;
    private final AuditService auditService;
    private final Clock clock;

    // ------------------------------------------------------------------ consultation

    /** Liste des médecins : les non-administrateurs ne voient que les médecins actifs. */
    @Transactional(readOnly = true)
    public PageResponse<DoctorResponse> search(String q, String specialty, Boolean active, Pageable pageable) {
        Boolean effectiveActive = CurrentUser.get().is(Role.ADMIN) ? active : Boolean.TRUE;
        return PageResponse.of(doctorRepository.search(effectiveActive, blankToNull(specialty), blankToNull(q), pageable),
                d -> DoctorResponse.from(d, null));
    }

    @Transactional(readOnly = true)
    public List<String> specialties() {
        return doctorRepository.findActiveSpecialties();
    }

    @Transactional(readOnly = true)
    public DoctorResponse get(Long id) {
        Doctor doctor = find(id);
        if (!doctor.isActive() && !CurrentUser.get().is(Role.ADMIN)) {
            throw ApiException.notFound("Médecin");
        }
        return DoctorResponse.from(doctor, scheduleRepository.findByDoctorIdOrderByDayOfWeekAscStartTimeAsc(id));
    }

    // ------------------------------------------------------------------ gestion (ADMIN)

    @Transactional
    public DoctorResponse create(DoctorCreateRequest request) {
        if (doctorRepository.existsByLicenseNumberIgnoreCase(request.licenseNumber().trim())) {
            throw ApiException.conflict("LICENSE_ALREADY_USED", "Ce numéro professionnel est déjà enregistré.");
        }
        User user = new User();
        user.setEmail(userService.uniqueEmail(request.email(), null));
        user.setPasswordHash(passwordEncoder.encode(request.password()));
        user.setRole(Role.DOCTOR);
        user.setFirstName(request.firstName().trim());
        user.setLastName(request.lastName().trim());
        user.setPhone(request.phone().trim());
        userRepository.save(user);

        Doctor doctor = new Doctor();
        doctor.setUser(user);
        doctor.setSpecialty(request.specialty().trim());
        doctor.setLicenseNumber(request.licenseNumber().trim());
        doctor.setConsultationDurationMin(request.consultationDurationMin());
        doctor.setConsultationFee(request.consultationFee());
        doctorRepository.save(doctor);
        auditService.log(AuditAction.CREATE, "DOCTOR", doctor.getId());
        return DoctorResponse.from(doctor, List.of());
    }

    @Transactional
    public DoctorResponse update(Long id, DoctorUpdateRequest request) {
        Doctor doctor = find(id);
        if (doctorRepository.existsByLicenseNumberIgnoreCaseAndIdNot(request.licenseNumber().trim(), id)) {
            throw ApiException.conflict("LICENSE_ALREADY_USED", "Ce numéro professionnel est déjà enregistré.");
        }
        User user = doctor.getUser();
        user.setEmail(userService.uniqueEmail(request.email(), user.getId()));
        user.setFirstName(request.firstName().trim());
        user.setLastName(request.lastName().trim());
        user.setPhone(request.phone().trim());
        doctor.setSpecialty(request.specialty().trim());
        doctor.setLicenseNumber(request.licenseNumber().trim());
        doctor.setConsultationDurationMin(request.consultationDurationMin());
        doctor.setConsultationFee(request.consultationFee());
        doctor.setActive(request.active());
        auditService.log(AuditAction.UPDATE, "DOCTOR", doctor.getId(), Map.of("active", doctor.isActive()));
        return DoctorResponse.from(doctor, scheduleRepository.findByDoctorIdOrderByDayOfWeekAscStartTimeAsc(id));
    }

    // ------------------------------------------------------------------ horaires (ADMIN ou le médecin)

    @Transactional(readOnly = true)
    public List<ScheduleItem> schedules(Long doctorId) {
        find(doctorId);
        return scheduleRepository.findByDoctorIdOrderByDayOfWeekAscStartTimeAsc(doctorId).stream()
                .map(ScheduleItem::from).toList();
    }

    /** Remplace l'ensemble des plages hebdomadaires. Les plages d'un même jour ne doivent pas se chevaucher. */
    @Transactional
    public List<ScheduleItem> replaceSchedules(Long doctorId, List<ScheduleItem> items) {
        Doctor doctor = findManageable(doctorId);
        List<ScheduleItem> sorted = items.stream()
                .sorted(Comparator.comparing(ScheduleItem::dayOfWeek).thenComparing(ScheduleItem::startTime))
                .toList();
        for (int i = 0; i < sorted.size(); i++) {
            ScheduleItem item = sorted.get(i);
            if (!item.startTime().isBefore(item.endTime())) {
                throw ApiException.businessRule("INVALID_SCHEDULE",
                        "Plage invalide le jour " + item.dayOfWeek() + " : l'heure de fin doit suivre l'heure de début.");
            }
            if (i > 0) {
                ScheduleItem previous = sorted.get(i - 1);
                if (previous.dayOfWeek().equals(item.dayOfWeek()) && item.startTime().isBefore(previous.endTime())) {
                    throw ApiException.businessRule("OVERLAPPING_SCHEDULE",
                            "Deux plages se chevauchent le jour " + item.dayOfWeek() + ".");
                }
            }
        }
        scheduleRepository.deleteByDoctorId(doctorId);
        scheduleRepository.flush();
        for (ScheduleItem item : sorted) {
            DoctorSchedule schedule = new DoctorSchedule();
            schedule.setDoctor(doctor);
            schedule.setDayOfWeek(item.dayOfWeek());
            schedule.setStartTime(item.startTime());
            schedule.setEndTime(item.endTime());
            scheduleRepository.save(schedule);
        }
        auditService.log(AuditAction.UPDATE, "DOCTOR_SCHEDULE", doctorId, Map.of("plages", sorted.size()));
        return sorted;
    }

    @Transactional(readOnly = true)
    public List<UnavailabilityResponse> unavailabilities(Long doctorId) {
        find(doctorId);
        return unavailabilityRepository.findUpcoming(doctorId, LocalDate.now(clock).atStartOfDay()).stream()
                .map(UnavailabilityResponse::from).toList();
    }

    @Transactional
    public UnavailabilityResponse addUnavailability(Long doctorId, UnavailabilityRequest request) {
        Doctor doctor = findManageable(doctorId);
        if (!request.startAt().isBefore(request.endAt())) {
            throw ApiException.businessRule("INVALID_PERIOD", "La fin doit suivre le début.");
        }
        DoctorUnavailability unavailability = new DoctorUnavailability();
        unavailability.setDoctor(doctor);
        unavailability.setStartAt(request.startAt());
        unavailability.setEndAt(request.endAt());
        unavailability.setReason(request.reason());
        unavailabilityRepository.save(unavailability);
        auditService.log(AuditAction.CREATE, "DOCTOR_UNAVAILABILITY", unavailability.getId());
        return UnavailabilityResponse.from(unavailability);
    }

    @Transactional
    public void deleteUnavailability(Long doctorId, Long unavailabilityId) {
        findManageable(doctorId);
        DoctorUnavailability unavailability = unavailabilityRepository.findById(unavailabilityId)
                .filter(u -> u.getDoctor().getId().equals(doctorId))
                .orElseThrow(() -> ApiException.notFound("Indisponibilité"));
        unavailabilityRepository.delete(unavailability);
        auditService.log(AuditAction.DELETE, "DOCTOR_UNAVAILABILITY", unavailabilityId);
    }

    // ------------------------------------------------------------------ disponibilités / statistiques

    @Transactional(readOnly = true)
    public AvailabilityResponse availability(Long doctorId, LocalDate date) {
        Doctor doctor = find(doctorId);
        return new AvailabilityResponse(doctorId, date, doctor.getConsultationDurationMin(),
                availabilityService.freeSlots(doctor, date));
    }

    @Transactional(readOnly = true)
    public DoctorStatsResponse stats(Long doctorId) {
        AuthenticatedUser user = CurrentUser.get();
        Doctor doctor = find(doctorId);
        if (user.is(Role.DOCTOR) && !doctor.getUser().getId().equals(user.id())) {
            throw ApiException.forbidden("Vous ne pouvez consulter que vos propres statistiques.");
        }
        LocalDate today = LocalDate.now(clock);
        LocalDateTime monthStart = today.withDayOfMonth(1).atStartOfDay();
        LocalDateTime monthEnd = monthStart.plusMonths(1);
        return new DoctorStatsResponse(doctorId,
                appointmentRepository.countByDoctorIdAndStartAtGreaterThanEqualAndStartAtLessThanAndStatusIn(
                        doctorId, today.atStartOfDay(), today.plusDays(1).atStartOfDay(), AppointmentStatus.ACTIVE),
                appointmentRepository.countByDoctorIdAndStartAtGreaterThanEqualAndStartAtLessThanAndStatusIn(
                        doctorId, LocalDateTime.now(clock), LocalDateTime.now(clock).plusYears(1),
                        AppointmentStatus.ACTIVE),
                consultationRepository.countDistinctPatientsByDoctor(doctorId),
                consultationRepository.countByDoctorId(doctorId),
                consultationRepository.countByDoctorIdAndConsultationDateGreaterThanEqualAndConsultationDateLessThan(
                        doctorId, monthStart, monthEnd),
                paymentRepository.sumBetweenForDoctor(doctorId, monthStart, monthEnd));
    }

    // ------------------------------------------------------------------ outils

    public Doctor find(Long id) {
        return doctorRepository.findWithUserById(id).orElseThrow(() -> ApiException.notFound("Médecin"));
    }

    /** ADMIN : tout médecin. DOCTOR : uniquement lui-même. */
    private Doctor findManageable(Long doctorId) {
        Doctor doctor = find(doctorId);
        AuthenticatedUser user = CurrentUser.get();
        boolean allowed = user.is(Role.ADMIN) || (user.is(Role.DOCTOR) && doctor.getUser().getId().equals(user.id()));
        if (!allowed) {
            throw ApiException.forbidden("Seul l'administrateur ou le médecin concerné peut modifier ses horaires.");
        }
        return doctor;
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}
