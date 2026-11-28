package com.medicabinet.settings;

import com.medicabinet.audit.AuditAction;
import com.medicabinet.audit.AuditService;
import com.medicabinet.settings.dto.SettingsRequest;
import com.medicabinet.settings.dto.SettingsResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class SettingsService {

    private final ClinicSettingsRepository repository;
    private final AuditService auditService;

    @Transactional(readOnly = true)
    public ClinicSettings current() {
        return repository.findById(ClinicSettings.SINGLETON_ID)
                .orElseThrow(() -> new IllegalStateException("Paramètres du cabinet absents (migration V2)."));
    }

    @Transactional(readOnly = true)
    public SettingsResponse get() {
        return SettingsResponse.from(current());
    }

    @Transactional
    public SettingsResponse update(SettingsRequest request) {
        ClinicSettings settings = current();
        settings.setClinicName(request.clinicName().trim());
        settings.setAddress(request.address());
        settings.setPhone(request.phone());
        settings.setEmail(request.email());
        settings.setPatientCancelMinHours(request.patientCancelMinHours());
        settings.setDefaultConsultationFee(request.defaultConsultationFee());
        auditService.log(AuditAction.UPDATE, "SETTINGS", settings.getId());
        return SettingsResponse.from(settings);
    }
}
