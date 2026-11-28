package com.medicabinet.invoice;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import com.medicabinet.patient.Patient;
import com.medicabinet.support.IntegrationTest;
import com.medicabinet.support.TestDataFactory;
import com.medicabinet.user.Role;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
class BillingIntegrationTest {

    @Autowired MockMvc mvc;
    @Autowired TestDataFactory data;

    @Test
    @DisplayName("Facture partiellement payée : statut, reste à payer, historique et contrôle du dépassement")
    void partialPaymentFlow() throws Exception {
        Patient patient = data.patientWithAccount();
        String secretary = data.token(data.user(Role.SECRETARY));

        String created = mvc.perform(post("/api/invoices").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"patientId\":%d,\"totalAmount\":400.00,\"description\":\"Acte test\"}".formatted(patient.getId())))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("UNPAID"))
                .andExpect(jsonPath("$.currency").value("MAD"))
                .andExpect(jsonPath("$.number").value(org.hamcrest.Matchers.matchesPattern("FAC-\\d{4}-\\d{6}")))
                .andReturn().getResponse().getContentAsString();
        Integer id = JsonPath.read(created, "$.id");

        mvc.perform(post("/api/invoices/" + id + "/payments").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"amount\":150,\"method\":\"CASH\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("PARTIALLY_PAID"))
                .andExpect(jsonPath("$.paidAmount").value(150.0))
                .andExpect(jsonPath("$.remainingAmount").value(250.0));

        mvc.perform(post("/api/invoices/" + id + "/payments").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"amount\":250.01,\"method\":\"CARD\"}"))
                .andExpect(status().isUnprocessableContent())
                .andExpect(jsonPath("$.error").value("PAYMENT_EXCEEDS_REMAINING"));

        mvc.perform(get("/api/invoices?unpaid=true&patientId=" + patient.getId()).header(HttpHeaders.AUTHORIZATION, secretary))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalElements").value(1));

        // Le patient consulte sa facture (lecture seule)
        mvc.perform(get("/api/invoices/" + id).header(HttpHeaders.AUTHORIZATION, data.token(patient.getUser())))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.payments.length()").value(1));

        mvc.perform(post("/api/invoices/" + id + "/payments").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"amount\":250,\"method\":\"CARD\",\"reference\":\"TPE-42\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("PAID"))
                .andExpect(jsonPath("$.remainingAmount").value(0.0));
    }

    @Test
    @DisplayName("Un patient ne voit pas la facture d'un autre patient (404)")
    void patientCannotReadOtherInvoice() throws Exception {
        Patient owner = data.patientWithAccount();
        Patient other = data.patientWithAccount();
        String secretary = data.token(data.user(Role.SECRETARY));
        String created = mvc.perform(post("/api/invoices").header(HttpHeaders.AUTHORIZATION, secretary)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"patientId\":%d,\"totalAmount\":100}".formatted(owner.getId())))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        Integer id = JsonPath.read(created, "$.id");
        mvc.perform(get("/api/invoices/" + id).header(HttpHeaders.AUTHORIZATION, data.token(other.getUser())))
                .andExpect(status().isNotFound());
    }
}
