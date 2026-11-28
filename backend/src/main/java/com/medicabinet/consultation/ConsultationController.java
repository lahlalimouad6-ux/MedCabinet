package com.medicabinet.consultation;

import com.medicabinet.common.PageResponse;
import com.medicabinet.consultation.dto.ConsultationDtos.ConsultationCreateRequest;
import com.medicabinet.consultation.dto.ConsultationDtos.ConsultationResponse;
import com.medicabinet.consultation.dto.ConsultationDtos.ConsultationUpdateRequest;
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

@Tag(name = "Consultations", description = "Consultations médicales (médecin, patient en lecture)")
@RestController
@RequestMapping("/api/consultations")
@RequiredArgsConstructor
@PreAuthorize("hasAnyRole('DOCTOR','PATIENT')")
public class ConsultationController {

    private final ConsultationService service;

    @Operation(summary = "Lister les consultations (médecin : les siennes ou l'historique d'un patient suivi)")
    @GetMapping
    public PageResponse<ConsultationResponse> search(
            @RequestParam(required = false) Long patientId,
            @RequestParam(required = false) ConsultationStatus status,
            @PageableDefault(size = 20, sort = "consultationDate", direction = Sort.Direction.DESC) Pageable pageable) {
        return service.search(patientId, status, pageable);
    }

    @Operation(summary = "Détail d'une consultation")
    @GetMapping("/{id}")
    public ConsultationResponse get(@PathVariable Long id) {
        return service.get(id);
    }

    @Operation(summary = "Ouvrir une consultation (médecin)")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasRole('DOCTOR')")
    public ConsultationResponse create(@Valid @RequestBody ConsultationCreateRequest request) {
        return service.create(request);
    }

    @Operation(summary = "Modifier une consultation (médecin auteur ; amendement tracé après clôture)")
    @PutMapping("/{id}")
    @PreAuthorize("hasRole('DOCTOR')")
    public ConsultationResponse update(@PathVariable Long id, @Valid @RequestBody ConsultationUpdateRequest request) {
        return service.update(id, request);
    }

    @Operation(summary = "Clôturer une consultation (diagnostic obligatoire)")
    @PatchMapping("/{id}/complete")
    @PreAuthorize("hasRole('DOCTOR')")
    public ConsultationResponse complete(@PathVariable Long id) {
        return service.complete(id);
    }
}
