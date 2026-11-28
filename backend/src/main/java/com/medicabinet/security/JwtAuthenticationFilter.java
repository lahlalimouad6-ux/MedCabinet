package com.medicabinet.security;

import com.medicabinet.user.UserRepository;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpHeaders;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.authentication.WebAuthenticationDetailsSource;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * Lit l'en-tête "Authorization: Bearer ..." et authentifie la requête.
 *
 * <p>Le compte est relu en base à chaque requête : un compte désactivé perd immédiatement
 * l'accès, sans attendre l'expiration de son access token.</p>
 */
@Component
@RequiredArgsConstructor
public class JwtAuthenticationFilter extends OncePerRequestFilter {

    /** Attribut de requête lu par {@link RestAuthenticationEntryPoint} pour préciser l'erreur 401. */
    public static final String AUTH_ERROR_ATTRIBUTE = "medicabinet.auth.error";

    private final JwtService jwtService;
    private final UserRepository userRepository;

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                    FilterChain chain) throws ServletException, IOException {
        String header = request.getHeader(HttpHeaders.AUTHORIZATION);
        if (header != null && header.startsWith("Bearer ")) {
            String token = header.substring(7).trim();
            switch (jwtService.validate(token)) {
                case JwtService.Validation.Valid valid -> authenticate(valid.user(), request);
                case JwtService.Validation.Expired expired ->
                        request.setAttribute(AUTH_ERROR_ATTRIBUTE, "TOKEN_EXPIRED");
                case JwtService.Validation.Invalid invalid ->
                        request.setAttribute(AUTH_ERROR_ATTRIBUTE, "TOKEN_INVALID");
            }
        }
        chain.doFilter(request, response);
    }

    private void authenticate(AuthenticatedUser user, HttpServletRequest request) {
        boolean active = userRepository.findById(user.id())
                .map(u -> u.isEnabled() && u.getRole() == user.role())
                .orElse(false);
        if (!active) {
            request.setAttribute(AUTH_ERROR_ATTRIBUTE, "ACCOUNT_DISABLED");
            return;
        }
        var authentication = new UsernamePasswordAuthenticationToken(
                user, null, List.of(new SimpleGrantedAuthority("ROLE_" + user.role().name())));
        authentication.setDetails(new WebAuthenticationDetailsSource().buildDetails(request));
        SecurityContextHolder.getContext().setAuthentication(authentication);
    }
}
