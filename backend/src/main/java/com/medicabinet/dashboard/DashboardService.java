package com.medicabinet.dashboard;

import com.medicabinet.appointment.AppointmentRepository;
import com.medicabinet.appointment.AppointmentStatus;
import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentResponse;
import com.medicabinet.consultation.ConsultationRepository;
import com.medicabinet.consultation.dto.ConsultationDtos.ConsultationResponse;
import com.medicabinet.dashboard.dto.DashboardDtos.AdminDashboard;
import com.medicabinet.dashboard.dto.DashboardDtos.DoctorDashboard;
import com.medicabinet.dashboard.dto.DashboardDtos.MonthlyPoint;
import com.medicabinet.dashboard.dto.DashboardDtos.PatientDashboard;
import com.medicabinet.dashboard.dto.DashboardDtos.SecretaryDashboard;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.doctor.DoctorRepository;
import com.medicabinet.invoice.InvoiceRepository;
import com.medicabinet.invoice.InvoiceService;
import com.medicabinet.patient.Patient;
import com.medicabinet.patient.PatientRepository;
import com.medicabinet.payment.PaymentRepository;
import com.medicabinet.prescription.PrescriptionRepository;
import com.medicabinet.prescription.PrescriptionStatus;
import com.medicabinet.prescription.dto.PrescriptionDtos.PrescriptionSummary;
import com.medicabinet.security.AccessGuard;
import com.medicabinet.user.Role;
import com.medicabinet.user.UserRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class DashboardService {

    private final PatientRepository patientRepository;
    private final DoctorRepository doctorRepository;
    private final UserRepository userRepository;
    private final AppointmentRepository appointmentRepository;
    private final ConsultationRepository consultationRepository;
    private final InvoiceRepository invoiceRepository;
    private final PaymentRepository paymentRepository;
    private final PrescriptionRepository prescriptionRepository;
    private final AccessGuard accessGuard;
    private final Clock clock;

    @Transactional(readOnly = true)
    public AdminDashboard admin(Integer year) {
        LocalDate today = LocalDate.now(clock);
        LocalDateTime monthStart = today.withDayOfMonth(1).atStartOfDay();
        LocalDateTime yearStart = today.withDayOfYear(1).atStartOfDay();
        return new AdminDashboard(
                patientRepository.countByArchivedAtIsNull(),
                doctorRepository.countByActiveTrue(),
                userRepository.countByRoleAndEnabledTrue(Role.SECRETARY),
                appointmentsOn(today, null),
                appointmentRepository.countByStatusAndStartAtGreaterThanEqual(AppointmentStatus.PENDING,
                        LocalDateTime.now(clock)),
                consultationRepository.countByConsultationDateGreaterThanEqualAndConsultationDateLessThan(
                        monthStart, monthStart.plusMonths(1)),
                paymentRepository.sumBetween(monthStart, monthStart.plusMonths(1)),
                paymentRepository.sumBetween(yearStart, yearStart.plusYears(1)),
                invoiceRepository.countByStatusIn(InvoiceService.OPEN),
                invoiceRepository.sumRemaining(InvoiceService.OPEN),
                monthly(year == null ? today.getYear() : year, null));
    }

    @Transactional(readOnly = true)
    public DoctorDashboard doctor() {
        Doctor doctor = accessGuard.currentDoctor();
        LocalDate today = LocalDate.now(clock);
        LocalDateTime monthStart = today.withDayOfMonth(1).atStartOfDay();
        List<AppointmentResponse> schedule = appointmentRepository
                .findByDoctorIdAndStartAtGreaterThanEqualAndStartAtLessThanOrderByStartAtAsc(
                        doctor.getId(), today.atStartOfDay(), today.plusDays(1).atStartOfDay())
                .stream().filter(a -> a.getStatus() != AppointmentStatus.CANCELLED)
                .map(AppointmentResponse::from).toList();
        List<ConsultationResponse> recent = consultationRepository.findTop5ByDoctorIdOrderByConsultationDateDesc(
                doctor.getId()).stream().map(c -> ConsultationResponse.from(c, true)).toList();
        return new DoctorDashboard(
                appointmentsOn(today, doctor.getId()),
                consultationRepository.countDistinctPatientsByDoctor(doctor.getId()),
                consultationRepository.countByDoctorIdAndConsultationDateGreaterThanEqualAndConsultationDateLessThan(
                        doctor.getId(), monthStart, monthStart.plusMonths(1)),
                consultationRepository.countByDoctorId(doctor.getId()),
                schedule, recent, monthly(today.getYear(), doctor.getId()));
    }

    @Transactional(readOnly = true)
    public SecretaryDashboard secretary() {
        LocalDate today = LocalDate.now(clock);
        List<AppointmentResponse> todayAppointments = appointmentRepository
                .search(null, null, null, today.atStartOfDay(), today.plusDays(1).atStartOfDay(),
                        org.springframework.data.domain.PageRequest.of(0, 100,
                                org.springframework.data.domain.Sort.by("startAt")))
                .map(AppointmentResponse::from).getContent();
        return new SecretaryDashboard(
                appointmentsOn(today, null),
                appointmentRepository.countByStatusAndStartAtGreaterThanEqual(AppointmentStatus.PENDING,
                        LocalDateTime.now(clock)),
                patientRepository.countByCreatedAtGreaterThanEqual(today.withDayOfMonth(1).atStartOfDay()),
                invoiceRepository.countByStatusIn(InvoiceService.OPEN),
                invoiceRepository.sumRemaining(InvoiceService.OPEN),
                todayAppointments);
    }

    @Transactional(readOnly = true)
    public PatientDashboard patient() {
        Patient patient = accessGuard.currentPatient();
        AppointmentResponse next = appointmentRepository
                .findFirstByPatientIdAndStatusInAndStartAtGreaterThanEqualOrderByStartAtAsc(
                        patient.getId(), AppointmentStatus.ACTIVE, LocalDateTime.now(clock))
                .map(AppointmentResponse::from).orElse(null);
        List<PrescriptionSummary> prescriptions = prescriptionRepository
                .findTop3ByPatientIdAndStatusOrderByPrescriptionDateDescIdDesc(patient.getId(), PrescriptionStatus.ISSUED)
                .stream().map(p -> new PrescriptionSummary(p.getId(), p.getNumber(), patient.getId(),
                        patient.getFullName(), p.getDoctor().getId(), p.getDoctor().getFullName(),
                        p.getPrescriptionDate(), p.getStatus()))
                .toList();
        return new PatientDashboard(next,
                appointmentRepository.countByPatientId(patient.getId()),
                prescriptions,
                invoiceRepository.countByPatientId(patient.getId()),
                invoiceRepository.countByPatientIdAndStatusIn(patient.getId(), InvoiceService.OPEN),
                invoiceRepository.sumRemainingByPatient(patient.getId(), InvoiceService.OPEN));
    }

    // ------------------------------------------------------------------ outils

    private long appointmentsOn(LocalDate day, Long doctorId) {
        LocalDateTime from = day.atStartOfDay();
        LocalDateTime to = day.plusDays(1).atStartOfDay();
        var statuses = java.util.EnumSet.of(AppointmentStatus.PENDING, AppointmentStatus.CONFIRMED,
                AppointmentStatus.COMPLETED);
        return doctorId == null
                ? appointmentRepository.countByStartAtGreaterThanEqualAndStartAtLessThanAndStatusIn(from, to, statuses)
                : appointmentRepository.countByDoctorIdAndStartAtGreaterThanEqualAndStartAtLessThanAndStatusIn(
                        doctorId, from, to, statuses);
    }

    /** Série mensuelle complète (12 points, les mois sans activité valent 0). */
    private List<MonthlyPoint> monthly(int year, Long doctorId) {
        LocalDateTime from = LocalDate.of(year, 1, 1).atStartOfDay();
        LocalDateTime to = from.plusYears(1);
        Map<Integer, Long> appointments = toCountMap(appointmentRepository.countByMonth(from, to, doctorId));
        Map<Integer, Long> consultations = toCountMap(consultationRepository.countByMonth(from, to, doctorId));
        Map<Integer, BigDecimal> revenue = new HashMap<>();
        for (Object[] row : paymentRepository.sumByMonth(from, to, doctorId)) {
            revenue.put(((Number) row[0]).intValue(), (BigDecimal) row[1]);
        }
        List<MonthlyPoint> points = new ArrayList<>(12);
        for (int month = 1; month <= 12; month++) {
            points.add(new MonthlyPoint(month, appointments.getOrDefault(month, 0L),
                    consultations.getOrDefault(month, 0L), revenue.getOrDefault(month, BigDecimal.ZERO)));
        }
        return points;
    }

    private static Map<Integer, Long> toCountMap(List<Object[]> rows) {
        Map<Integer, Long> map = new HashMap<>();
        for (Object[] row : rows) {
            map.put(((Number) row[0]).intValue(), ((Number) row[1]).longValue());
        }
        return map;
    }
}
