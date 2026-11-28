package com.medicabinet.demo;

import com.medicabinet.appointment.Appointment;
import com.medicabinet.appointment.AppointmentRepository;
import com.medicabinet.appointment.AppointmentStatus;
import com.medicabinet.common.DocumentNumberService;
import com.medicabinet.common.DocumentNumberService.DocumentType;
import com.medicabinet.consultation.Consultation;
import com.medicabinet.consultation.ConsultationRepository;
import com.medicabinet.consultation.ConsultationStatus;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.doctor.DoctorRepository;
import com.medicabinet.doctor.DoctorSchedule;
import com.medicabinet.doctor.DoctorScheduleRepository;
import com.medicabinet.invoice.Invoice;
import com.medicabinet.invoice.InvoiceRepository;
import com.medicabinet.notification.NotificationService;
import com.medicabinet.notification.NotificationType;
import com.medicabinet.patient.Gender;
import com.medicabinet.patient.MedicalRecord;
import com.medicabinet.patient.MedicalRecordRepository;
import com.medicabinet.patient.Patient;
import com.medicabinet.patient.PatientRepository;
import com.medicabinet.payment.Payment;
import com.medicabinet.payment.PaymentMethod;
import com.medicabinet.payment.PaymentRepository;
import com.medicabinet.prescription.Prescription;
import com.medicabinet.prescription.PrescriptionItem;
import com.medicabinet.prescription.PrescriptionRepository;
import com.medicabinet.prescription.PrescriptionStatus;
import com.medicabinet.settings.ClinicSettings;
import com.medicabinet.settings.ClinicSettingsRepository;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import com.medicabinet.user.UserRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Random;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.core.annotation.Order;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Jeu de données de DÉMONSTRATION entièrement fictif (noms inventés, emails en
 * "@demo.medicabinet.ma"). Actif uniquement si app.demo-data.enabled=true (profil dev),
 * exécuté une seule fois (si le compte de la secrétaire de démonstration n'existe pas).
 *
 * <p>Les données passées (rendez-vous terminés, consultations, paiements) sont insérées
 * directement via les repositories, car la règle métier interdit de créer un rendez-vous
 * dans le passé. Elles sont construites sans chevauchement.</p>
 */
@Slf4j
@Component
@Order(2)
@ConditionalOnProperty(prefix = "app.demo-data", name = "enabled", havingValue = "true")
@RequiredArgsConstructor
public class DemoDataSeeder implements ApplicationRunner {

    public static final String DEMO_PASSWORD = "Demo@2026";
    private static final String MARKER_EMAIL = "secretaire@demo.medicabinet.ma";

    private final UserRepository userRepository;
    private final DoctorRepository doctorRepository;
    private final DoctorScheduleRepository scheduleRepository;
    private final PatientRepository patientRepository;
    private final MedicalRecordRepository medicalRecordRepository;
    private final AppointmentRepository appointmentRepository;
    private final ConsultationRepository consultationRepository;
    private final PrescriptionRepository prescriptionRepository;
    private final InvoiceRepository invoiceRepository;
    private final PaymentRepository paymentRepository;
    private final ClinicSettingsRepository settingsRepository;
    private final DocumentNumberService documentNumberService;
    private final NotificationService notificationService;
    private final PasswordEncoder passwordEncoder;
    private final Clock clock;

    private final Random random = new Random(2026);

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        if (userRepository.existsByEmailIgnoreCase(MARKER_EMAIL)) {
            return;
        }
        log.info("Insertion des données de démonstration FICTIVES...");
        String hash = passwordEncoder.encode(DEMO_PASSWORD);

        ClinicSettings settings = settingsRepository.findById(ClinicSettings.SINGLETON_ID).orElseThrow();
        settings.setClinicName("Cabinet MediCabinet (démonstration)");
        settings.setAddress("12, rue Fictive, Quartier Démo, Casablanca");
        settings.setPhone("0522 00 00 00");
        settings.setEmail("contact@demo.medicabinet.ma");

        User secretary = user("secretaire@demo.medicabinet.ma", hash, Role.SECRETARY, "Salma", "Démo", "0600000001");

        List<Doctor> doctors = List.of(
                doctor("dr.alaoui@demo.medicabinet.ma", hash, "Karim", "Alaoui (démo)", "Médecine générale",
                        "DEMO-MG-001", 30, "250.00"),
                doctor("dr.bennani@demo.medicabinet.ma", hash, "Nadia", "Bennani (démo)", "Cardiologie",
                        "DEMO-CA-002", 30, "400.00"),
                doctor("dr.chraibi@demo.medicabinet.ma", hash, "Youssef", "Chraibi (démo)", "Pédiatrie",
                        "DEMO-PE-003", 20, "300.00"));
        for (Doctor d : doctors) {
            for (int day = 1; day <= 5; day++) {
                schedule(d, day, "09:00", "12:30");
                schedule(d, day, "14:00", "18:00");
            }
        }
        schedule(doctors.get(0), 6, "09:00", "12:00");

        List<Patient> patients = new ArrayList<>();
        User patientUser = user("patient@demo.medicabinet.ma", hash, Role.PATIENT, "Amine", "Patient-Démo", "0611111111");
        patients.add(patient(patientUser, "Amine", "Patient-Démo", LocalDate.of(1990, 5, 14), Gender.MALE,
                "0611111111", "patient@demo.medicabinet.ma", "O+"));
        String[][] names = {
                {"Fatima", "Démo-Amrani", "F"}, {"Omar", "Démo-Berrada", "M"}, {"Khadija", "Démo-Cherkaoui", "F"},
                {"Mehdi", "Démo-Douiri", "M"}, {"Imane", "Démo-El Fassi", "F"}, {"Hamza", "Démo-Filali", "M"},
                {"Sara", "Démo-Guessous", "F"}, {"Yassine", "Démo-Hajji", "M"}, {"Leila", "Démo-Iraqi", "F"},
                {"Anas", "Démo-Jettou", "M"}, {"Rania", "Démo-Kettani", "F"}};
        String[] bloodGroups = {"A+", "B+", "O-", "AB+", null, "A-", "O+", null, "B-", "O+", "A+"};
        for (int i = 0; i < names.length; i++) {
            patients.add(patient(null, names[i][0], names[i][1],
                    LocalDate.of(1955 + i * 6, 1 + i, 3 + i), names[i][2].equals("F") ? Gender.FEMALE : Gender.MALE,
                    "06%08d".formatted(20000000 + i), null, bloodGroups[i]));
        }
        MedicalRecord record = medicalRecordRepository.findByPatientId(patients.get(0).getId()).orElseThrow();
        record.setAllergies("Pénicilline (donnée fictive)");
        record.setChronicConditions("Asthme léger (donnée fictive)");
        record.setCurrentTreatments("Salbutamol à la demande (donnée fictive)");

        seedHistory(doctors, patients, secretary);
        seedUpcoming(doctors, patients, secretary);

        notificationService.notify(patientUser, NotificationType.APPOINTMENT_CONFIRMED, "Bienvenue (démo)",
                "Ceci est une notification de démonstration.", null, null);
        log.info("Données de démonstration insérées : {} médecins, {} patients. Mot de passe des comptes démo : voir README.",
                doctors.size(), patients.size());
    }

    /** Historique sur ~4 mois : rendez-vous terminés avec consultation, facture, paiement. */
    private void seedHistory(List<Doctor> doctors, List<Patient> patients, User secretary) {
        LocalDate today = LocalDate.now(clock);
        String[][] cases = {
                {"Fièvre et toux", "Toux sèche, fièvre 38,5 °C", "Rhinopharyngite virale", "Repos, hydratation"},
                {"Contrôle tension", "Céphalées matinales", "Hypertension artérielle stade 1", "Régime hyposodé"},
                {"Douleurs abdominales", "Douleurs épigastriques", "Gastrite", "Éviter les épices"},
                {"Bilan annuel", "Aucun symptôme", "Examen clinique normal", "Activité physique régulière"},
                {"Mal de gorge", "Odynophagie, fièvre", "Angine érythémateuse", "Antalgiques"}};
        int index = 0;
        for (int daysAgo = 120; daysAgo >= 1; daysAgo--) {
            LocalDate day = today.minusDays(daysAgo);
            if (day.getDayOfWeek() == DayOfWeek.SATURDAY || day.getDayOfWeek() == DayOfWeek.SUNDAY || daysAgo % 2 == 1) {
                continue;
            }
            for (int k = 0; k < 2; k++) {
                Doctor doctor = doctors.get((daysAgo + k) % doctors.size());
                Patient patient = patients.get((index * 5 + k) % patients.size());
                LocalDateTime start = day.atTime(k == 0 ? LocalTime.of(9, 30) : LocalTime.of(15, 0));
                int roll = random.nextInt(100);
                AppointmentStatus status = roll < 85 ? AppointmentStatus.COMPLETED
                        : roll < 95 ? AppointmentStatus.NO_SHOW : AppointmentStatus.CANCELLED;
                String[] c = cases[index % cases.length];
                Appointment appointment = appointment(patient, doctor, start, c[0], status, secretary);
                if (status == AppointmentStatus.COMPLETED) {
                    Consultation consultation = consultation(appointment, c);
                    if (index % 2 == 0) {
                        prescription(consultation);
                    }
                    invoice(consultation, secretary, index);
                }
                index++;
            }
        }
    }

    /** Rendez-vous à venir sur 2 semaines : confirmés et quelques demandes en attente. */
    private void seedUpcoming(List<Doctor> doctors, List<Patient> patients, User secretary) {
        LocalDate today = LocalDate.now(clock);
        int index = 0;
        for (int daysAhead = 1; daysAhead <= 14; daysAhead++) {
            LocalDate day = today.plusDays(daysAhead);
            if (day.getDayOfWeek() == DayOfWeek.SATURDAY || day.getDayOfWeek() == DayOfWeek.SUNDAY) {
                continue;
            }
            for (int k = 0; k < 3; k++) {
                Doctor doctor = doctors.get(k);
                Patient patient = patients.get((index + k * 4) % patients.size());
                LocalDateTime start = day.atTime(LocalTime.of(10 + k, 0));
                AppointmentStatus status = (index + k) % 5 == 0 ? AppointmentStatus.PENDING : AppointmentStatus.CONFIRMED;
                appointment(patient, doctor, start, k == 1 ? "Suivi cardiologique" : "Consultation de suivi",
                        status, secretary);
            }
            index++;
        }
    }

    // ------------------------------------------------------------------ constructeurs

    private User user(String email, String hash, Role role, String first, String last, String phone) {
        User user = new User();
        user.setEmail(email);
        user.setPasswordHash(hash);
        user.setRole(role);
        user.setFirstName(first);
        user.setLastName(last);
        user.setPhone(phone);
        return userRepository.save(user);
    }

    private Doctor doctor(String email, String hash, String first, String last, String specialty, String license,
                          int duration, String fee) {
        Doctor doctor = new Doctor();
        doctor.setUser(user(email, hash, Role.DOCTOR, first, last, "0661%06d".formatted(random.nextInt(1_000_000))));
        doctor.setSpecialty(specialty);
        doctor.setLicenseNumber(license);
        doctor.setConsultationDurationMin(duration);
        doctor.setConsultationFee(new BigDecimal(fee));
        return doctorRepository.save(doctor);
    }

    private void schedule(Doctor doctor, int day, String start, String end) {
        DoctorSchedule schedule = new DoctorSchedule();
        schedule.setDoctor(doctor);
        schedule.setDayOfWeek(day);
        schedule.setStartTime(LocalTime.parse(start));
        schedule.setEndTime(LocalTime.parse(end));
        scheduleRepository.save(schedule);
    }

    private Patient patient(User user, String first, String last, LocalDate birth, Gender gender, String phone,
                            String email, String bloodGroup) {
        Patient patient = new Patient();
        patient.setUser(user);
        patient.setFirstName(first);
        patient.setLastName(last);
        patient.setBirthDate(birth);
        patient.setGender(gender);
        patient.setPhone(phone);
        patient.setEmail(email);
        patient.setAddress("Adresse fictive de démonstration, Casablanca");
        patient.setBloodGroup(bloodGroup);
        patientRepository.save(patient);
        medicalRecordRepository.save(new MedicalRecord(patient));
        return patient;
    }

    private Appointment appointment(Patient patient, Doctor doctor, LocalDateTime start, String reason,
                                    AppointmentStatus status, User createdBy) {
        Appointment appointment = new Appointment();
        appointment.setPatient(patient);
        appointment.setDoctor(doctor);
        appointment.setStartAt(start);
        appointment.setEndAt(start.plusMinutes(doctor.getConsultationDurationMin()));
        appointment.setReason(reason);
        appointment.setStatus(status);
        appointment.setCreatedBy(createdBy);
        if (status == AppointmentStatus.CANCELLED) {
            appointment.setCancellationReason("Empêchement du patient (démo)");
        }
        return appointmentRepository.save(appointment);
    }

    private Consultation consultation(Appointment appointment, String[] c) {
        Consultation consultation = new Consultation();
        consultation.setPatient(appointment.getPatient());
        consultation.setDoctor(appointment.getDoctor());
        consultation.setAppointment(appointment);
        consultation.setConsultationDate(appointment.getStartAt().plusMinutes(5));
        consultation.setReason(c[0]);
        consultation.setSymptoms(c[1]);
        consultation.setDiagnosis(c[2]);
        consultation.setObservations("Constantes normales (données fictives).");
        consultation.setRecommendedTreatment(c[3]);
        consultation.setPrivateNotes("Note privée du médecin (démo).");
        consultation.setStatus(ConsultationStatus.COMPLETED);
        consultation.setCompletedAt(appointment.getEndAt());
        return consultationRepository.save(consultation);
    }

    private void prescription(Consultation consultation) {
        Prescription prescription = new Prescription();
        prescription.setNumber(documentNumberService.next(DocumentType.PRESCRIPTION));
        prescription.setConsultation(consultation);
        prescription.setPatient(consultation.getPatient());
        prescription.setDoctor(consultation.getDoctor());
        prescription.setPrescriptionDate(consultation.getConsultationDate().toLocalDate());
        prescription.setRecommendations("Revenir en consultation si les symptômes persistent.");
        prescription.setStatus(PrescriptionStatus.ISSUED);
        prescription.setIssuedAt(consultation.getCompletedAt());
        prescription.replaceItems(List.of(
                item("Paracétamol 1 g", "1 comprimé", "3 fois par jour", "5 jours", "Pendant les repas"),
                item("Vitamine C 500 mg", "1 comprimé", "1 fois par jour", "10 jours", null)));
        prescriptionRepository.save(prescription);
    }

    private static PrescriptionItem item(String name, String dosage, String frequency, String duration,
                                         String instructions) {
        PrescriptionItem item = new PrescriptionItem();
        item.setMedicationName(name);
        item.setDosage(dosage);
        item.setFrequency(frequency);
        item.setDuration(duration);
        item.setInstructions(instructions);
        return item;
    }

    /** Facture : 70 % payées, 15 % partiellement payées, 15 % impayées. */
    private void invoice(Consultation consultation, User secretary, int index) {
        Invoice invoice = new Invoice();
        invoice.setNumber(documentNumberService.next(DocumentType.INVOICE));
        invoice.setPatient(consultation.getPatient());
        invoice.setDoctor(consultation.getDoctor());
        invoice.setConsultation(consultation);
        invoice.setInvoiceDate(consultation.getConsultationDate().toLocalDate());
        invoice.setDescription("Consultation - " + consultation.getReason());
        invoice.changeTotal(consultation.getDoctor().getConsultationFee());
        invoice.setCreatedBy(secretary);
        invoiceRepository.save(invoice);

        int roll = index % 20;
        if (roll < 3) {
            return;
        }
        BigDecimal amount = roll < 6
                ? invoice.getTotalAmount().divide(BigDecimal.valueOf(2), 2, java.math.RoundingMode.HALF_UP)
                : invoice.getTotalAmount();
        invoice.applyPayment(amount);
        Payment payment = new Payment();
        payment.setInvoice(invoice);
        payment.setAmount(amount);
        payment.setMethod(index % 3 == 0 ? PaymentMethod.CARD : PaymentMethod.CASH);
        payment.setReference(index % 3 == 0 ? "TPE-DEMO-" + (1000 + index) : null);
        payment.setPaidAt(consultation.getCompletedAt().plusMinutes(10));
        payment.setReceivedBy(secretary);
        paymentRepository.save(payment);
    }
}
