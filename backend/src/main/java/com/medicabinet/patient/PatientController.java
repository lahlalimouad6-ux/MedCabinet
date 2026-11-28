package com.medicabinet.patient;

import com.medicabinet.common.PageResponse;
import com.medicabinet.patient.dto.PatientDtos.ArchiveRequest;
import com.medicabinet.patient.dto.PatientDtos.MedicalRecordRequest;
import com.medicabinet.patient.dto.PatientDtos.MedicalRecordResponse;
import com.medicabinet.patient.dto.PatientDtos.PatientAccountRequest;
import com.medicabinet.patient.dto.PatientDtos.PatientRequest;
import com.medicabinet.patient.dto.PatientDtos.PatientResponse;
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

@Tag(name = "Patients", description = "Fiches patients et dossiers médicaux")
@RestController
@RequestMapping("/api/patients")
@RequiredArgsConstructor
public class PatientController {

    private final PatientService service;

    @Operation(summary = "Rechercher des patients (médecin : ses patients uniquement)")
    @GetMapping
    @PreAuthorize("hasAnyRole('ADMIN','SECRETARY','DOCTOR')")
    public PageResponse<PatientResponse> search(@RequestParam(required = false) String q,
                                                @RequestParam(required = false) Gender gender,
                                                @RequestParam(required = false) Boolean archived,
                                                @PageableDefault(sort = "lastName", direction = Sort.Direction.ASC)
                                                Pageable pageable) {
        return service.search(q, gender, archived, pageable);
    }

    @Operation(summary = "Ma fiche patient (PATIENT)")
    @GetMapping("/me")
    @PreAuthorize("hasRole('PATIENT')")
    public PatientResponse me() {
        return service.me();
    }

    @Operation(summary = "Détail d'une fiche patient")
    @GetMapping("/{id}")
    public PatientResponse get(@PathVariable Long id) {
        return service.get(id);
    }

    @Operation(summary = "Créer une fiche patient (ADMIN, SECRETARY)")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAnyRole('ADMIN','SECRETARY')")
    public PatientResponse create(@Valid @RequestBody PatientRequest request) {
        return service.create(request);
    }

    @Operation(summary = "Modifier une fiche patient (ADMIN, SECRETARY, ou le patient lui-même)")
    @PutMapping("/{id}")
    @PreAuthorize("hasAnyRole('ADMIN','SECRETARY','PATIENT')")
    public PatientResponse update(@PathVariable Long id, @Valid @RequestBody PatientRequest request) {
        return service.update(id, request);
    }

    @Operation(summary = "Archiver / désarchiver un patient (archivage logique)")
    @PatchMapping("/{id}/archive")
    @PreAuthorize("hasAnyRole('ADMIN','SECRETARY')")
    public PatientResponse archive(@PathVariable Long id, @Valid @RequestBody ArchiveRequest request) {
        return service.setArchived(id, request.archived());
    }

    @Operation(summary = "Créer l'accès en ligne d'un patient existant")
    @PostMapping("/{id}/account")
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAnyRole('ADMIN','SECRETARY')")
    public PatientResponse createAccount(@PathVariable Long id, @Valid @RequestBody PatientAccountRequest request) {
        return service.createAccount(id, request.password());
    }

    @Operation(summary = "Dossier médical (médecin traitant ou patient)")
    @GetMapping("/{id}/medical-record")
    @PreAuthorize("hasAnyRole('DOCTOR','PATIENT')")
    public MedicalRecordResponse medicalRecord(@PathVariable Long id) {
        return service.medicalRecord(id);
    }

    @Operation(summary = "Mettre à jour le dossier médical (médecin traitant)")
    @PutMapping("/{id}/medical-record")
    @PreAuthorize("hasRole('DOCTOR')")
    public MedicalRecordResponse updateMedicalRecord(@PathVariable Long id,
                                                     @Valid @RequestBody MedicalRecordRequest request) {
        return service.updateMedicalRecord(id, request);
    }
}
