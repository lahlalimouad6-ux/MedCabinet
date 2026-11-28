package com.medicabinet.prescription;

import com.medicabinet.common.PageResponse;
import com.medicabinet.prescription.dto.PrescriptionDtos.PrescriptionCreateRequest;
import com.medicabinet.prescription.dto.PrescriptionDtos.PrescriptionResponse;
import com.medicabinet.prescription.dto.PrescriptionDtos.PrescriptionSummary;
import com.medicabinet.prescription.dto.PrescriptionDtos.PrescriptionUpdateRequest;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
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

@Tag(name = "Ordonnances", description = "Prescriptions médicales")
@RestController
@RequestMapping("/api/prescriptions")
@RequiredArgsConstructor
@PreAuthorize("hasAnyRole('DOCTOR','PATIENT')")
public class PrescriptionController {

    private final PrescriptionService service;

    @Operation(summary = "Lister les ordonnances (patient : émises uniquement)")
    @GetMapping
    public PageResponse<PrescriptionSummary> search(
            @RequestParam(required = false) Long patientId,
            @RequestParam(required = false) Long consultationId,
            @PageableDefault(size = 20, sort = "prescriptionDate", direction = Sort.Direction.DESC) Pageable pageable) {
        return service.search(patientId, consultationId, pageable);
    }

    @Operation(summary = "Détail d'une ordonnance (données pour le PDF)")
    @GetMapping("/{id}")
    public PrescriptionResponse get(@PathVariable Long id) {
        return service.get(id);
    }

    @Operation(summary = "Rédiger une ordonnance (brouillon)")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasRole('DOCTOR')")
    public PrescriptionResponse create(@Valid @RequestBody PrescriptionCreateRequest request) {
        return service.create(request);
    }

    @Operation(summary = "Modifier un brouillon d'ordonnance")
    @PutMapping("/{id}")
    @PreAuthorize("hasRole('DOCTOR')")
    public PrescriptionResponse update(@PathVariable Long id, @Valid @RequestBody PrescriptionUpdateRequest request) {
        return service.update(id, request);
    }

    @Operation(summary = "Émettre l'ordonnance (visible par le patient)")
    @PatchMapping("/{id}/issue")
    @PreAuthorize("hasRole('DOCTOR')")
    public PrescriptionResponse issue(@PathVariable Long id) {
        return service.issue(id);
    }

    @Operation(summary = "Annuler une ordonnance")
    @PatchMapping("/{id}/cancel")
    @PreAuthorize("hasRole('DOCTOR')")
    public PrescriptionResponse cancel(@PathVariable Long id) {
        return service.cancel(id);
    }
}
