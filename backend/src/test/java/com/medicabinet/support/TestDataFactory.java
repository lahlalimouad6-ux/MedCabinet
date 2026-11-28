package com.medicabinet.support;

import com.medicabinet.doctor.Doctor;
import com.medicabinet.doctor.DoctorRepository;
import com.medicabinet.doctor.DoctorSchedule;
import com.medicabinet.doctor.DoctorScheduleRepository;
import com.medicabinet.patient.Gender;
import com.medicabinet.patient.MedicalRecord;
import com.medicabinet.patient.MedicalRecordRepository;
import com.medicabinet.patient.Patient;
import com.medicabinet.patient.PatientRepository;
import com.medicabinet.security.JwtService;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import com.medicabinet.user.UserRepository;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.annotation.Transactional;

/**
 * Création de données de test FICTIVES, chacune avec des identifiants uniques pour que les
 * tests restent indépendants les uns des autres.
 */
@TestComponent
@RequiredArgsConstructor
public class TestDataFactory {

    public static final String PASSWORD = "Password123";

    private final UserRepository userRepository;
    private final DoctorRepository doctorRepository;
    private final DoctorScheduleRepository scheduleRepository;
    private final PatientRepository patientRepository;
    private final MedicalRecordRepository medicalRecordRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    private String hash;

    @Transactional
    public User user(Role role) {
        User user = new User();
        user.setEmail(role.name().toLowerCase() + "." + UUID.randomUUID() + "@test.ma");
        user.setPasswordHash(passwordHash());
        user.setRole(role);
        user.setFirstName("Test");
        user.setLastName(role.name());
        return userRepository.save(user);
    }

    /** Médecin disponible tous les jours de 08:00 à 20:00, consultations de 30 minutes. */
    @Transactional
    public Doctor doctor() {
        Doctor doctor = new Doctor();
        doctor.setUser(user(Role.DOCTOR));
        doctor.setSpecialty("Médecine générale");
        doctor.setLicenseNumber("TEST-" + UUID.randomUUID().toString().substring(0, 12));
        doctor.setConsultationDurationMin(30);
        doctor.setConsultationFee(new BigDecimal("250.00"));
        doctorRepository.save(doctor);
        for (int day = 1; day <= 7; day++) {
            DoctorSchedule schedule = new DoctorSchedule();
            schedule.setDoctor(doctor);
            schedule.setDayOfWeek(day);
            schedule.setStartTime(LocalTime.of(8, 0));
            schedule.setEndTime(LocalTime.of(20, 0));
            scheduleRepository.save(schedule);
        }
        return doctor;
    }

    /** Patient avec compte utilisateur (rôle PATIENT). */
    @Transactional
    public Patient patientWithAccount() {
        return patient(user(Role.PATIENT));
    }

    @Transactional
    public Patient patient(User user) {
        Patient patient = new Patient();
        patient.setUser(user);
        patient.setFirstName("Patient");
        patient.setLastName("Fictif-" + UUID.randomUUID().toString().substring(0, 6));
        patient.setBirthDate(LocalDate.of(1990, 1, 1));
        patient.setGender(Gender.FEMALE);
        patient.setPhone("0600000000");
        patientRepository.save(patient);
        medicalRecordRepository.save(new MedicalRecord(patient));
        return patient;
    }

    public String token(User user) {
        return "Bearer " + jwtService.generateAccessToken(user);
    }

    private String passwordHash() {
        if (hash == null) {
            hash = passwordEncoder.encode(PASSWORD);
        }
        return hash;
    }
}
