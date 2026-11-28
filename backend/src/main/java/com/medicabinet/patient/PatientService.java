package com.medicabinet.patient;

import com.medicabinet.audit.AuditAction;
import com.medicabinet.audit.AuditService;
import com.medicabinet.common.PageResponse;
import com.medicabinet.exception.ApiException;
import com.medicabinet.patient.dto.PatientDtos.MedicalRecordRequest;
import com.medicabinet.patient.dto.PatientDtos.MedicalRecordResponse;
import com.medicabinet.patient.dto.PatientDtos.PatientRequest;
import com.medicabinet.patient.dto.PatientDtos.PatientResponse;
import com.medicabinet.security.AccessGuard;
import com.medicabinet.security.AuthenticatedUser;
import com.medicabinet.security.CurrentUser;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import com.medicabinet.user.UserRepository;
import com.medicabinet.user.UserService;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Locale;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class PatientService {

    private final PatientRepository patientRepository;
    private final MedicalRecordRepository medicalRecordRepository;
    private final UserRepository userRepository;
    private final UserService userService;
    private final PasswordEncoder passwordEncoder;
    private final AccessGuard accessGuard;
    private final AuditService auditService;
    private final Clock clock;

    /**
     * Recherche paginée. Un médecin ne voit que ses patients ; un patient n'a pas accès à la liste.
     * Par défaut, les patients archivés sont masqués.
     */
    @Transactional(readOnly = true)
    public PageResponse<PatientResponse> search(String q, Gender gender, Boolean archived, Pageable pageable) {
        AuthenticatedUser user = CurrentUser.get();
        if (user.is(Role.PATIENT)) {
            throw ApiException.forbidden("La liste des patients n'est pas accessible aux patients.");
        }
        Long doctorId = accessGuard.currentDoctorIdOrNull();
        Boolean effectiveArchived = archived == null ? Boolean.FALSE : archived;
        LocalDate today = LocalDate.now(clock);
        return PageResponse.of(
                patientRepository.search(blankToNull(q), gender, effectiveArchived, doctorId, pageable),
                p -> PatientResponse.from(p, today));
    }

    @Transactional(readOnly = true)
    public PatientResponse get(Long id) {
        Patient patient = find(id);
        accessGuard.assertCanViewPatient(patient);
        return PatientResponse.from(patient, LocalDate.now(clock));
    }

    @Transactional(readOnly = true)
    public PatientResponse me() {
        return PatientResponse.from(accessGuard.currentPatient(), LocalDate.now(clock));
    }

    @Transactional
    public PatientResponse create(PatientRequest request) {
        Patient patient = new Patient();
        apply(patient, request);
        patientRepository.save(patient);
        medicalRecordRepository.save(new MedicalRecord(patient));
        auditService.log(AuditAction.CREATE, "PATIENT", patient.getId());
        return PatientResponse.from(patient, LocalDate.now(clock));
    }

    /** ADMIN et SECRETARY : toute fiche. PATIENT : uniquement la sienne (profil). */
    @Transactional
    public PatientResponse update(Long id, PatientRequest request) {
        Patient patient = find(id);
        AuthenticatedUser user = CurrentUser.get();
        if (user.is(Role.PATIENT) && !accessGuard.currentPatient().getId().equals(id)) {
            throw ApiException.notFound("Patient");
        }
        if (patient.getUser() != null && request.email() != null && !request.email().isBlank()) {
            // L'email de la fiche est aussi l'identifiant de connexion : il doit rester unique.
            String email = userService.uniqueEmail(request.email(), patient.getUser().getId());
            patient.getUser().setEmail(email);
        }
        apply(patient, request);
        if (patient.getUser() != null) {
            patient.getUser().setFirstName(patient.getFirstName());
            patient.getUser().setLastName(patient.getLastName());
            patient.getUser().setPhone(patient.getPhone());
        }
        auditService.log(AuditAction.UPDATE, "PATIENT", patient.getId());
        return PatientResponse.from(patient, LocalDate.now(clock));
    }

    /** Archivage logique : la fiche et tout l'historique médical sont conservés. */
    @Transactional
    public PatientResponse setArchived(Long id, boolean archived) {
        Patient patient = find(id);
        patient.setArchivedAt(archived ? LocalDateTime.now(clock) : null);
        if (patient.getUser() != null) {
            patient.getUser().setEnabled(!archived);
        }
        auditService.log(AuditAction.ARCHIVE, "PATIENT", id, Map.of("archived", archived));
        return PatientResponse.from(patient, LocalDate.now(clock));
    }

    /**
     * Crée l'accès en ligne d'un patient enregistré à l'accueil. C'est la seule façon de relier
     * un compte à une fiche existante (pas de liaison automatique par email : voir conception §4.5).
     */
    @Transactional
    public PatientResponse createAccount(Long id, String password) {
        Patient patient = find(id);
        if (patient.getUser() != null) {
            throw ApiException.conflict("ACCOUNT_ALREADY_EXISTS", "Ce patient possède déjà un accès en ligne.");
        }
        if (patient.getEmail() == null || patient.getEmail().isBlank()) {
            throw ApiException.businessRule("EMAIL_REQUIRED",
                    "Renseignez l'email du patient avant de créer son accès en ligne.");
        }
        User user = new User();
        user.setEmail(userService.uniqueEmail(patient.getEmail(), null));
        user.setPasswordHash(passwordEncoder.encode(password));
        user.setRole(Role.PATIENT);
        user.setFirstName(patient.getFirstName());
        user.setLastName(patient.getLastName());
        user.setPhone(patient.getPhone());
        user.setEnabled(!patient.isArchived());
        userRepository.save(user);
        patient.setUser(user);
        auditService.log(AuditAction.CREATE, "PATIENT_ACCOUNT", patient.getId());
        return PatientResponse.from(patient, LocalDate.now(clock));
    }

    // ------------------------------------------------------------------ dossier médical

    /** Lecture du dossier : médecin traitant ou patient lui-même. Chaque lecture médecin est tracée. */
    @Transactional
    public MedicalRecordResponse medicalRecord(Long patientId) {
        Patient patient = find(patientId);
        accessGuard.assertCanViewMedicalData(patient);
        MedicalRecord record = medicalRecordRepository.findByPatientId(patientId)
                .orElseGet(() -> medicalRecordRepository.save(new MedicalRecord(patient)));
        if (CurrentUser.get().is(Role.DOCTOR)) {
            auditService.log(AuditAction.READ_MEDICAL, "MEDICAL_RECORD", record.getId(), Map.of("patient", patientId));
        }
        return MedicalRecordResponse.from(record);
    }

    @Transactional
    public MedicalRecordResponse updateMedicalRecord(Long patientId, MedicalRecordRequest request) {
        Patient patient = find(patientId);
        accessGuard.currentDoctor();
        accessGuard.assertCanViewMedicalData(patient);
        MedicalRecord record = medicalRecordRepository.findByPatientId(patientId)
                .orElseGet(() -> new MedicalRecord(patient));
        record.setAllergies(request.allergies());
        record.setChronicConditions(request.chronicConditions());
        record.setMedicalHistory(request.medicalHistory());
        record.setSurgicalHistory(request.surgicalHistory());
        record.setFamilyHistory(request.familyHistory());
        record.setCurrentTreatments(request.currentTreatments());
        medicalRecordRepository.save(record);
        auditService.log(AuditAction.UPDATE, "MEDICAL_RECORD", record.getId(), Map.of("patient", patientId));
        return MedicalRecordResponse.from(record);
    }

    // ------------------------------------------------------------------ outils

    public Patient find(Long id) {
        return patientRepository.findById(id).orElseThrow(() -> ApiException.notFound("Patient"));
    }

    private static void apply(Patient patient, PatientRequest request) {
        patient.setFirstName(request.firstName().trim());
        patient.setLastName(request.lastName().trim());
        patient.setBirthDate(request.birthDate());
        patient.setGender(request.gender());
        patient.setPhone(request.phone().trim());
        patient.setEmail(request.email() == null || request.email().isBlank()
                ? null : request.email().trim().toLowerCase(Locale.ROOT));
        patient.setAddress(blankToNull(request.address()));
        patient.setBloodGroup(blankToNull(request.bloodGroup()));
        patient.setEmergencyContactName(blankToNull(request.emergencyContactName()));
        patient.setEmergencyContactPhone(blankToNull(request.emergencyContactPhone()));
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}
