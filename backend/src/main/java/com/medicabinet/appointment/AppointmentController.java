package com.medicabinet.appointment;

import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentCreateRequest;
import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentResponse;
import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentStatusRequest;
import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentUpdateRequest;
import com.medicabinet.common.PageResponse;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.time.LocalDate;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "Rendez-vous", description = "Prise, modification, confirmation et annulation des rendez-vous")
@RestController
@RequestMapping("/api/appointments")
@RequiredArgsConstructor
public class AppointmentController {

    private final AppointmentService service;

    @Operation(summary = "Rechercher des rendez-vous (filtrés selon le rôle)")
    @GetMapping
    public PageResponse<AppointmentResponse> search(
            @RequestParam(required = false) Long doctorId,
            @RequestParam(required = false) Long patientId,
            @RequestParam(required = false) AppointmentStatus status,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @PageableDefault(size = 50, sort = "startAt", direction = Sort.Direction.ASC) Pageable pageable) {
        return service.search(doctorId, patientId, status, from, to, pageable);
    }

    @Operation(summary = "Détail d'un rendez-vous")
    @GetMapping("/{id}")
    public AppointmentResponse get(@PathVariable Long id) {
        return service.get(id);
    }

    @Operation(summary = "Créer un rendez-vous (accueil : confirmé ; patient : demande en attente)")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAnyRole('ADMIN','SECRETARY','PATIENT')")
    public AppointmentResponse create(@Valid @RequestBody AppointmentCreateRequest request) {
        return service.create(request);
    }

    @Operation(summary = "Modifier / déplacer un rendez-vous")
    @PutMapping("/{id}")
    @PreAuthorize("hasAnyRole('ADMIN','SECRETARY','DOCTOR')")
    public AppointmentResponse update(@PathVariable Long id, @Valid @RequestBody AppointmentUpdateRequest request) {
        return service.update(id, request);
    }

    @Operation(summary = "Changer le statut (confirmer, annuler, terminer, absent)")
    @PatchMapping("/{id}/status")
    public AppointmentResponse changeStatus(@PathVariable Long id, @Valid @RequestBody AppointmentStatusRequest request) {
        return service.changeStatus(id, request);
    }
}
