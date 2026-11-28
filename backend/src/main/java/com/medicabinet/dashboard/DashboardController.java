package com.medicabinet.dashboard;

import com.medicabinet.dashboard.dto.DashboardDtos.AdminDashboard;
import com.medicabinet.dashboard.dto.DashboardDtos.DoctorDashboard;
import com.medicabinet.dashboard.dto.DashboardDtos.PatientDashboard;
import com.medicabinet.dashboard.dto.DashboardDtos.SecretaryDashboard;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "Tableaux de bord", description = "Indicateurs par rôle")
@RestController
@RequestMapping("/api/dashboard")
@RequiredArgsConstructor
public class DashboardController {

    private final DashboardService service;

    @Operation(summary = "Tableau de bord administrateur (avec série mensuelle de l'année)")
    @GetMapping("/admin")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminDashboard admin(@RequestParam(required = false) Integer year) {
        return service.admin(year);
    }

    @Operation(summary = "Tableau de bord médecin")
    @GetMapping("/doctor")
    @PreAuthorize("hasRole('DOCTOR')")
    public DoctorDashboard doctor() {
        return service.doctor();
    }

    @Operation(summary = "Tableau de bord secrétariat")
    @GetMapping("/secretary")
    @PreAuthorize("hasRole('SECRETARY')")
    public SecretaryDashboard secretary() {
        return service.secretary();
    }

    @Operation(summary = "Tableau de bord patient")
    @GetMapping("/patient")
    @PreAuthorize("hasRole('PATIENT')")
    public PatientDashboard patient() {
        return service.patient();
    }
}
