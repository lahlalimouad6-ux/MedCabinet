package com.medicabinet.audit;

import com.medicabinet.common.PageResponse;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.time.LocalDate;
import java.time.LocalDateTime;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "Audit", description = "Journal des actions sensibles (ADMIN)")
@RestController
@RequestMapping("/api/audit-logs")
@RequiredArgsConstructor
@PreAuthorize("hasRole('ADMIN')")
public class AuditController {

    private final AuditLogRepository repository;

    public record AuditLogResponse(Long id, Long actorId, String actorName, String actorRole, String action,
                                   String entityType, Long entityId, String details, String ipAddress,
                                   LocalDateTime createdAt) {
    }

    @Operation(summary = "Consulter le journal d'audit")
    @GetMapping
    @Transactional(readOnly = true)
    public PageResponse<AuditLogResponse> search(
            @RequestParam(required = false) String entityType,
            @RequestParam(required = false) Long actorId,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @PageableDefault(size = 30, sort = "createdAt", direction = Sort.Direction.DESC) Pageable pageable) {
        return PageResponse.of(repository.search(entityType, actorId,
                        from == null ? null : from.atStartOfDay(),
                        to == null ? null : to.plusDays(1).atStartOfDay(), pageable),
                a -> new AuditLogResponse(a.getId(),
                        a.getActor() == null ? null : a.getActor().getId(),
                        a.getActor() == null ? "Système" : a.getActor().getFullName(),
                        a.getActorRole(), a.getAction(), a.getEntityType(), a.getEntityId(),
                        a.getDetails(), a.getIpAddress(), a.getCreatedAt()));
    }
}
