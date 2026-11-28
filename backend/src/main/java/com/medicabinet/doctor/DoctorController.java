package com.medicabinet.doctor;

import com.medicabinet.common.PageResponse;
import com.medicabinet.doctor.dto.DoctorDtos.AvailabilityResponse;
import com.medicabinet.doctor.dto.DoctorDtos.DoctorCreateRequest;
import com.medicabinet.doctor.dto.DoctorDtos.DoctorResponse;
import com.medicabinet.doctor.dto.DoctorDtos.DoctorStatsResponse;
import com.medicabinet.doctor.dto.DoctorDtos.DoctorUpdateRequest;
import com.medicabinet.doctor.dto.DoctorDtos.ScheduleItem;
import com.medicabinet.doctor.dto.DoctorDtos.ScheduleRequest;
import com.medicabinet.doctor.dto.DoctorDtos.UnavailabilityRequest;
import com.medicabinet.doctor.dto.DoctorDtos.UnavailabilityResponse;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.time.LocalDate;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "Médecins", description = "Médecins, horaires, disponibilités")
@RestController
@RequestMapping("/api/doctors")
@RequiredArgsConstructor
public class DoctorController {

    private final DoctorService service;

    @Operation(summary = "Rechercher des médecins (actifs uniquement hors ADMIN)")
    @GetMapping
    public PageResponse<DoctorResponse> search(@RequestParam(required = false) String q,
                                               @RequestParam(required = false) String specialty,
                                               @RequestParam(required = false) Boolean active,
                                               @PageableDefault(size = 50, sort = "specialty",
                                                       direction = Sort.Direction.ASC) Pageable pageable) {
        return service.search(q, specialty, active, pageable);
    }

    @Operation(summary = "Spécialités disponibles")
    @GetMapping("/specialties")
    public List<String> specialties() {
        return service.specialties();
    }

    @Operation(summary = "Détail d'un médecin avec ses horaires")
    @GetMapping("/{id}")
    public DoctorResponse get(@PathVariable Long id) {
        return service.get(id);
    }

    @Operation(summary = "Créer un médecin et son compte (ADMIN)")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasRole('ADMIN')")
    public DoctorResponse create(@Valid @RequestBody DoctorCreateRequest request) {
        return service.create(request);
    }

    @Operation(summary = "Modifier un médecin (ADMIN)")
    @PutMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public DoctorResponse update(@PathVariable Long id, @Valid @RequestBody DoctorUpdateRequest request) {
        return service.update(id, request);
    }

    @Operation(summary = "Horaires hebdomadaires")
    @GetMapping("/{id}/schedules")
    public List<ScheduleItem> schedules(@PathVariable Long id) {
        return service.schedules(id);
    }

    @Operation(summary = "Remplacer les horaires hebdomadaires (ADMIN ou le médecin)")
    @PutMapping("/{id}/schedules")
    @PreAuthorize("hasAnyRole('ADMIN','DOCTOR')")
    public List<ScheduleItem> replaceSchedules(@PathVariable Long id, @Valid @RequestBody ScheduleRequest request) {
        return service.replaceSchedules(id, request.schedules());
    }

    @Operation(summary = "Indisponibilités à venir")
    @GetMapping("/{id}/unavailabilities")
    @PreAuthorize("hasAnyRole('ADMIN','DOCTOR','SECRETARY')")
    public List<UnavailabilityResponse> unavailabilities(@PathVariable Long id) {
        return service.unavailabilities(id);
    }

    @Operation(summary = "Déclarer une indisponibilité (ADMIN ou le médecin)")
    @PostMapping("/{id}/unavailabilities")
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAnyRole('ADMIN','DOCTOR')")
    public UnavailabilityResponse addUnavailability(@PathVariable Long id,
                                                    @Valid @RequestBody UnavailabilityRequest request) {
        return service.addUnavailability(id, request);
    }

    @Operation(summary = "Supprimer une indisponibilité (ADMIN ou le médecin)")
    @DeleteMapping("/{id}/unavailabilities/{unavailabilityId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @PreAuthorize("hasAnyRole('ADMIN','DOCTOR')")
    public void deleteUnavailability(@PathVariable Long id, @PathVariable Long unavailabilityId) {
        service.deleteUnavailability(id, unavailabilityId);
    }

    @Operation(summary = "Créneaux libres d'un médecin pour une date")
    @GetMapping("/{id}/availability")
    public AvailabilityResponse availability(@PathVariable Long id,
                                             @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        return service.availability(id, date);
    }

    @Operation(summary = "Statistiques d'un médecin (ADMIN, ou le médecin lui-même)")
    @GetMapping("/{id}/stats")
    @PreAuthorize("hasAnyRole('ADMIN','DOCTOR')")
    public DoctorStatsResponse stats(@PathVariable Long id) {
        return service.stats(id);
    }
}
