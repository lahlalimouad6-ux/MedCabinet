package com.medicabinet.user;

import com.medicabinet.common.PageResponse;
import com.medicabinet.user.dto.UserDtos.UserCreateRequest;
import com.medicabinet.user.dto.UserDtos.UserResponse;
import com.medicabinet.user.dto.UserDtos.UserStatusRequest;
import com.medicabinet.user.dto.UserDtos.UserUpdateRequest;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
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

@Tag(name = "Comptes", description = "Gestion des comptes utilisateurs (ADMIN)")
@RestController
@RequestMapping("/api/users")
@RequiredArgsConstructor
@PreAuthorize("hasRole('ADMIN')")
public class UserController {

    private final UserService service;

    @Operation(summary = "Rechercher des comptes")
    @GetMapping
    public PageResponse<UserResponse> search(@RequestParam(required = false) Role role,
                                             @RequestParam(required = false) Boolean enabled,
                                             @RequestParam(required = false) String q,
                                             @PageableDefault(sort = "lastName", direction = Sort.Direction.ASC)
                                             Pageable pageable) {
        return service.search(role, enabled, q, pageable);
    }

    @Operation(summary = "Détail d'un compte")
    @GetMapping("/{id}")
    public UserResponse get(@PathVariable Long id) {
        return service.get(id);
    }

    @Operation(summary = "Créer un compte ADMIN ou SECRETARY")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public UserResponse create(@Valid @RequestBody UserCreateRequest request) {
        return service.create(request);
    }

    @Operation(summary = "Modifier un compte")
    @PutMapping("/{id}")
    public UserResponse update(@PathVariable Long id, @Valid @RequestBody UserUpdateRequest request) {
        return service.update(id, request);
    }

    @Operation(summary = "Activer ou désactiver un compte")
    @PatchMapping("/{id}/status")
    public UserResponse setStatus(@PathVariable Long id, @Valid @RequestBody UserStatusRequest request) {
        return service.setEnabled(id, request.enabled());
    }

    @Operation(summary = "Supprimer un compte sans données liées (sinon : désactiver)")
    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@PathVariable Long id) {
        service.delete(id);
    }
}
