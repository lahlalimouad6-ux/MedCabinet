package com.medicabinet.security;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.medicabinet.appointment.Appointment;
import com.medicabinet.appointment.AppointmentRepository;
import com.medicabinet.appointment.AppointmentStatus;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.patient.Patient;
import com.medicabinet.support.IntegrationTest;
import com.medicabinet.support.TestDataFactory;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import java.time.LocalDate;
import java.time.LocalTime;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

/**
 * Les permissions sont appliquées par le backend, quel que soit le client.
 */
@IntegrationTest
class PermissionIntegrationTest {

    @Autowired MockMvc mvc;
    @Autowired TestDataFactory data;
    @Autowired AppointmentRepository appointmentRepository;

    private Patient patientA;
    private Patient patientB;
    private Doctor doctorFollowing;
    private Doctor otherDoctor;
    private Appointment appointmentB;

    @BeforeEach
    void setUp() {
        patientA = data.patientWithAccount();
        patientB = data.patientWithAccount();
        doctorFollowing = data.doctor();
        otherDoctor = data.doctor();
        appointmentB = new Appointment();
        appointmentB.setPatient(patientB);
        appointmentB.setDoctor(doctorFollowing);
        appointmentB.setStartAt(LocalDate.now().plusDays(3).atTime(LocalTime.of(10, 0)));
        appointmentB.setEndAt(appointmentB.getStartAt().plusMinutes(30));
        appointmentB.setReason("Test permissions");
        appointmentB.setStatus(AppointmentStatus.CONFIRMED);
        appointmentRepository.save(appointmentB);
    }

    @Test
    @DisplayName("Sans authentification : 401")
    void anonymousRejected() throws Exception {
        mvc.perform(get("/api/patients")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/dashboard/admin")).andExpect(status().isUnauthorized());
    }

    @Test
    @DisplayName("Accès interdit selon le rôle : 403")
    void roleBasedForbidden() throws Exception {
        String patient = data.token(patientA.getUser());
        String secretary = data.token(data.user(Role.SECRETARY));
        String doctor = data.token(doctorFollowing.getUser());

        mvc.perform(get("/api/users").header(HttpHeaders.AUTHORIZATION, patient)).andExpect(status().isForbidden());
        mvc.perform(get("/api/users").header(HttpHeaders.AUTHORIZATION, doctor)).andExpect(status().isForbidden());
        mvc.perform(get("/api/dashboard/admin").header(HttpHeaders.AUTHORIZATION, secretary)).andExpect(status().isForbidden());
        mvc.perform(get("/api/audit-logs").header(HttpHeaders.AUTHORIZATION, secretary)).andExpect(status().isForbidden());
        mvc.perform(post("/api/invoices").header(HttpHeaders.AUTHORIZATION, patient)
                .contentType(MediaType.APPLICATION_JSON).content("{\"patientId\":1,\"totalAmount\":10}"))
                .andExpect(status().isForbidden());
    }

    @Test
    @DisplayName("Confidentialité médicale : ADMIN et SECRETARY n'accèdent jamais au dossier médical")
    void adminAndSecretaryHaveNoMedicalAccess() throws Exception {
        String admin = data.token(data.user(Role.ADMIN));
        String secretary = data.token(data.user(Role.SECRETARY));
        String path = "/api/patients/" + patientB.getId() + "/medical-record";
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, admin)).andExpect(status().isForbidden());
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, secretary)).andExpect(status().isForbidden());
        mvc.perform(get("/api/consultations").header(HttpHeaders.AUTHORIZATION, secretary)).andExpect(status().isForbidden());
    }

    @Test
    @DisplayName("Patient non autorisé : un patient ne voit ni la fiche ni les RDV d'un autre (404)")
    void patientCannotSeeOtherPatient() throws Exception {
        String patient = data.token(patientA.getUser());
        mvc.perform(get("/api/patients/" + patientB.getId()).header(HttpHeaders.AUTHORIZATION, patient))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/appointments/" + appointmentB.getId()).header(HttpHeaders.AUTHORIZATION, patient))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/patients/" + patientB.getId() + "/medical-record").header(HttpHeaders.AUTHORIZATION, patient))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/appointments").header(HttpHeaders.AUTHORIZATION, patient))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalElements").value(0));
    }

    @Test
    @DisplayName("Médecin : accès au dossier d'un patient suivi uniquement")
    void doctorAccessLimitedToFollowedPatients() throws Exception {
        String path = "/api/patients/" + patientB.getId() + "/medical-record";
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, data.token(doctorFollowing.getUser())))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.patientId").value(patientB.getId()));
        mvc.perform(get(path).header(HttpHeaders.AUTHORIZATION, data.token(otherDoctor.getUser())))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/appointments/" + appointmentB.getId())
                        .header(HttpHeaders.AUTHORIZATION, data.token(otherDoctor.getUser())))
                .andExpect(status().isNotFound());
    }

    @Test
    @DisplayName("Patient : accès à son propre dossier médical")
    void patientSeesOwnRecord() throws Exception {
        User user = patientB.getUser();
        mvc.perform(get("/api/patients/" + patientB.getId() + "/medical-record").header(HttpHeaders.AUTHORIZATION, data.token(user)))
                .andExpect(status().isOk());
    }
}
