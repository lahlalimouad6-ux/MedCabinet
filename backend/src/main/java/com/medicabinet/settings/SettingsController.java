package com.medicabinet.settings;

import com.medicabinet.settings.dto.SettingsRequest;
import com.medicabinet.settings.dto.SettingsResponse;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "Paramètres", description = "Paramètres du cabinet")
@RestController
@RequestMapping("/api/settings")
@RequiredArgsConstructor
public class SettingsController {

    private final SettingsService service;

    @Operation(summary = "Paramètres publics du cabinet (nom, coordonnées, règles)")
    @GetMapping
    public SettingsResponse get() {
        return service.get();
    }

    @Operation(summary = "Modifier les paramètres du cabinet (ADMIN)")
    @PutMapping
    @PreAuthorize("hasRole('ADMIN')")
    public SettingsResponse update(@Valid @RequestBody SettingsRequest request) {
        return service.update(request);
    }
}
