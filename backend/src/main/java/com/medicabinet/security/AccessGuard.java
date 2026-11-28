package com.medicabinet.security;

import com.medicabinet.appointment.AppointmentRepository;
import com.medicabinet.consultation.ConsultationRepository;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.doctor.DoctorRepository;
import com.medicabinet.exception.ApiException;
import com.medicabinet.patient.Patient;
import com.medicabinet.patient.PatientRepository;
import com.medicabinet.user.Role;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Contrôles d'accès "par propriété de la donnée", complémentaires des contrôles par rôle.
 * Ils empêchent par exemple un patient de lire le rendez-vous d'un autre patient en
 * changeant simplement l'identifiant dans l'URL (attaque IDOR).
 */
@Component
@RequiredArgsConstructor
public class AccessGuard {

    private final DoctorRepository doctorRepository;
    private final PatientRepository patientRepository;
    private final AppointmentRepository appointmentRepository;
    private final ConsultationRepository consultationRepository;

    /** Profil médecin de l'utilisateur connecté (rôle DOCTOR obligatoire). */
    public Doctor currentDoctor() {
        AuthenticatedUser user = CurrentUser.get();
        if (!user.is(Role.DOCTOR)) {
            throw ApiException.forbidden("Action réservée aux médecins.");
        }
        return doctorRepository.findByUserId(user.id())
                .orElseThrow(() -> ApiException.forbidden("Aucun profil médecin associé à ce compte."));
    }

    /** Dossier patient de l'utilisateur connecté (rôle PATIENT obligatoire). */
    public Patient currentPatient() {
        AuthenticatedUser user = CurrentUser.get();
        if (!user.is(Role.PATIENT)) {
            throw ApiException.forbidden("Action réservée aux patients.");
        }
        return patientRepository.findByUserId(user.id())
                .orElseThrow(() -> ApiException.forbidden("Aucun dossier patient associé à ce compte."));
    }

    public Long currentDoctorIdOrNull() {
        return CurrentUser.get().is(Role.DOCTOR) ? currentDoctor().getId() : null;
    }

    public Long currentPatientIdOrNull() {
        return CurrentUser.get().is(Role.PATIENT) ? currentPatient().getId() : null;
    }

    /**
     * Un médecin n'accède au dossier d'un patient que s'il existe un lien de soin :
     * au moins un rendez-vous ou une consultation entre eux.
     */
    public boolean doctorFollowsPatient(Long doctorId, Long patientId) {
        return appointmentRepository.existsByDoctorIdAndPatientId(doctorId, patientId)
                || consultationRepository.existsByDoctorIdAndPatientId(doctorId, patientId);
    }

    /**
     * Vérifie que l'utilisateur courant peut consulter la fiche administrative du patient.
     * Renvoie 404 (et non 403) pour un patient tiers afin de ne pas révéler son existence.
     */
    public void assertCanViewPatient(Patient patient) {
        AuthenticatedUser user = CurrentUser.get();
        switch (user.role()) {
            case ADMIN, SECRETARY -> {
            }
            case DOCTOR -> {
                if (!doctorFollowsPatient(currentDoctor().getId(), patient.getId())) {
                    throw ApiException.notFound("Patient");
                }
            }
            case PATIENT -> {
                if (!currentPatient().getId().equals(patient.getId())) {
                    throw ApiException.notFound("Patient");
                }
            }
        }
    }

    /**
     * Accès au contenu médical : jamais pour ADMIN ni SECRETARY (besoin d'en connaître).
     */
    public void assertCanViewMedicalData(Patient patient) {
        AuthenticatedUser user = CurrentUser.get();
        switch (user.role()) {
            case ADMIN, SECRETARY -> throw ApiException.forbidden(
                    "Les données médicales sont réservées au médecin traitant et au patient.");
            case DOCTOR -> {
                if (!doctorFollowsPatient(currentDoctor().getId(), patient.getId())) {
                    throw ApiException.notFound("Dossier médical");
                }
            }
            case PATIENT -> {
                if (!currentPatient().getId().equals(patient.getId())) {
                    throw ApiException.notFound("Dossier médical");
                }
            }
        }
    }
}
