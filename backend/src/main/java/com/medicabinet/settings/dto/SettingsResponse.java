package com.medicabinet.settings.dto;

import com.medicabinet.settings.ClinicSettings;
import java.math.BigDecimal;

public record SettingsResponse(String clinicName, String address, String phone, String email,
                               Integer patientCancelMinHours, BigDecimal defaultConsultationFee,
                               String currency) {

    public static SettingsResponse from(ClinicSettings s) {
        return new SettingsResponse(s.getClinicName(), s.getAddress(), s.getPhone(), s.getEmail(),
                s.getPatientCancelMinHours(), s.getDefaultConsultationFee(), "MAD");
    }
}
