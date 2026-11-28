package com.medicabinet.appointment;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentCreateRequest;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.exception.ApiException;
import com.medicabinet.patient.Patient;
import com.medicabinet.security.AuthenticatedUser;
import com.medicabinet.support.IntegrationTest;
import com.medicabinet.support.TestDataFactory;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
class AppointmentIntegrationTest {

    @Autowired MockMvc mvc;
    @Autowired TestDataFactory data;
    @Autowired AppointmentService appointmentService;
    @Autowired AppointmentRepository appointmentRepository;

    private static String json(Long patientId, Long doctorId, LocalDateTime start) {
        return """
                {"patientId":%s,"doctorId":%d,"startAt":"%s","reason":"Test"}"""
                .formatted(patientId == null ? "null" : patientId, doctorId, start);
    }

    @Test
    @DisplayName("Rendez-vous en conflit : même médecin (409) puis même patient chez un autre médecin (409)")
    void conflicts() throws Exception {
        Doctor doctor = data.doctor();
        Doctor otherDoctor = data.doctor();
        Patient p1 = data.patientWithAccount();
        Patient p2 = data.patientWithAccount();
        String secretary = data.token(data.user(Role.SECRETARY));
        LocalDateTime start = LocalDate.now().plusDays(5).atTime(LocalTime.of(9, 0));

        mvc.perform(post("/api/appointments").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON).content(json(p1.getId(), doctor.getId(), start)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("CONFIRMED"))
                .andExpect(jsonPath("$.endAt").value(start.plusMinutes(30).toString() + ":00"));

        // Chevauchement partiel : 09:15 tombe dans 09:00-09:30
        mvc.perform(post("/api/appointments").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON).content(json(p2.getId(), doctor.getId(), start.plusMinutes(15))))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error").value("APPOINTMENT_CONFLICT"));

        mvc.perform(post("/api/appointments").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON).content(json(p1.getId(), otherDoctor.getId(), start)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error").value("PATIENT_APPOINTMENT_CONFLICT"));

        // Créneau contigu (09:30) : accepté
        mvc.perform(post("/api/appointments").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON).content(json(p2.getId(), doctor.getId(), start.plusMinutes(30))))
                .andExpect(status().isCreated());
    }

    @Test
    @DisplayName("Un créneau libéré par une annulation peut être réservé à nouveau")
    void cancelledSlotIsFreed() throws Exception {
        Doctor doctor = data.doctor();
        Patient p1 = data.patientWithAccount();
        Patient p2 = data.patientWithAccount();
        String secretary = data.token(data.user(Role.SECRETARY));
        LocalDateTime start = LocalDate.now().plusDays(6).atTime(LocalTime.of(14, 0));

        String created = mvc.perform(post("/api/appointments").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON).content(json(p1.getId(), doctor.getId(), start)))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        Integer id = JsonPath.read(created, "$.id");
        mvc.perform(patch("/api/appointments/" + id + "/status").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"status\":\"CANCELLED\",\"reason\":\"Test\"}"))
                .andExpect(status().isOk());
        mvc.perform(post("/api/appointments").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON).content(json(p2.getId(), doctor.getId(), start)))
                .andExpect(status().isCreated());
    }

    @Test
    @DisplayName("Demande patient : PENDING ; annulation en ligne refusée à moins de 24 h")
    void patientRequestAndLateCancellation() throws Exception {
        Doctor doctor = data.doctor();
        Patient patient = data.patientWithAccount();
        String token = data.token(patient.getUser());
        LocalDateTime soon = LocalDateTime.now().plusHours(3).withMinute(0).withSecond(0).withNano(0);
        if (soon.getHour() < 8 || soon.getHour() > 19) {
            soon = LocalDate.now().plusDays(1).atTime(8, 0); // hors plage : on prend demain 08:00 (< 24 h si possible)
        }
        String created = mvc.perform(post("/api/appointments").header(HttpHeaders.AUTHORIZATION, token)
                        .contentType(MediaType.APPLICATION_JSON).content(json(null, doctor.getId(), soon)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("PENDING"))
                .andExpect(jsonPath("$.patientId").value(patient.getId()))
                .andReturn().getResponse().getContentAsString();
        Integer id = JsonPath.read(created, "$.id");
        boolean within24h = soon.isBefore(LocalDateTime.now().plusHours(24));
        var result = mvc.perform(patch("/api/appointments/" + id + "/status").header(HttpHeaders.AUTHORIZATION, token)
                .contentType(MediaType.APPLICATION_JSON).content("{\"status\":\"CANCELLED\"}"));
        if (within24h) {
            result.andExpect(status().isUnprocessableContent())
                    .andExpect(jsonPath("$.error").value("CANCELLATION_TOO_LATE"));
        } else {
            result.andExpect(status().isOk());
        }
    }

    @Test
    @DisplayName("Concurrence : 8 réservations simultanées du même créneau -> une seule réussit")
    void concurrentBookingsOnSameSlot() throws Exception {
        Doctor doctor = data.doctor();
        User secretary = data.user(Role.SECRETARY);
        List<Patient> patients = new ArrayList<>();
        for (int i = 0; i < 8; i++) {
            patients.add(data.patientWithAccount());
        }
        LocalDateTime start = LocalDate.now().plusDays(7).atTime(LocalTime.of(11, 0));
        AuthenticatedUser principal = new AuthenticatedUser(secretary.getId(), secretary.getEmail(), Role.SECRETARY);

        CountDownLatch ready = new CountDownLatch(patients.size());
        CountDownLatch go = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(patients.size());
        List<Future<String>> futures = new ArrayList<>();
        for (Patient p : patients) {
            Callable<String> task = () -> {
                SecurityContextHolder.getContext().setAuthentication(new UsernamePasswordAuthenticationToken(
                        principal, null, List.of(new SimpleGrantedAuthority("ROLE_SECRETARY"))));
                ready.countDown();
                go.await();
                try {
                    appointmentService.create(new AppointmentCreateRequest(p.getId(), doctor.getId(), start, null, "Course"));
                    return "OK";
                } catch (ApiException e) {
                    return e.getCode();
                } finally {
                    SecurityContextHolder.clearContext();
                }
            };
            futures.add(pool.submit(task));
        }
        ready.await();
        go.countDown();
        List<String> outcomes = new ArrayList<>();
        for (Future<String> f : futures) {
            outcomes.add(f.get());
        }
        pool.shutdown();

        assertThat(outcomes).filteredOn("OK"::equals).hasSize(1);
        assertThat(outcomes).filteredOn("APPOINTMENT_CONFLICT"::equals).hasSize(7);
        assertThat(appointmentRepository.existsDoctorOverlap(doctor.getId(), start, start.plusMinutes(30),
                AppointmentStatus.ACTIVE, null)).isTrue();
    }
}
