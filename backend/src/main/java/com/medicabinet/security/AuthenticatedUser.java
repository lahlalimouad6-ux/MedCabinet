package com.medicabinet.security;

import com.medicabinet.user.Role;

/**
 * Principal placé dans le SecurityContext après validation du JWT.
 */
public record AuthenticatedUser(Long id, String email, Role role) {

    public boolean is(Role expected) {
        return role == expected;
    }
}
