package com.medicabinet.security;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import org.springframework.http.MediaType;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.web.AuthenticationEntryPoint;
import org.springframework.security.web.access.AccessDeniedHandler;
import org.springframework.stereotype.Component;

/**
 * Réponses JSON homogènes pour 401 (non authentifié) et 403 (accès refusé) émises par la
 * chaîne de filtres Spring Security, avant d'atteindre les contrôleurs.
 */
@Component
public class RestAuthenticationEntryPoint implements AuthenticationEntryPoint, AccessDeniedHandler {

    @Override
    public void commence(HttpServletRequest request, HttpServletResponse response,
                         AuthenticationException authException) throws IOException {
        Object code = request.getAttribute(JwtAuthenticationFilter.AUTH_ERROR_ATTRIBUTE);
        String error = code == null ? "UNAUTHORIZED" : code.toString();
        String message = switch (error) {
            case "TOKEN_EXPIRED" -> "Session expirée, veuillez renouveler le token.";
            case "TOKEN_INVALID" -> "Token d'authentification invalide.";
            case "ACCOUNT_DISABLED" -> "Ce compte est désactivé.";
            default -> "Authentification requise.";
        };
        write(response, request, 401, error, message);
    }

    @Override
    public void handle(HttpServletRequest request, HttpServletResponse response,
                       AccessDeniedException accessDeniedException) throws IOException {
        write(response, request, 403, "FORBIDDEN", "Vous n'avez pas les droits nécessaires pour cette action.");
    }

    private static void write(HttpServletResponse response, HttpServletRequest request, int status,
                              String error, String message) throws IOException {
        response.setStatus(status);
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        response.setCharacterEncoding(StandardCharsets.UTF_8.name());
        String json = """
                {"timestamp":"%s","status":%d,"error":"%s","message":"%s","path":"%s","fieldErrors":[]}"""
                .formatted(LocalDateTime.now(), status, error, message, escape(request.getRequestURI()));
        response.getWriter().write(json);
    }

    private static String escape(String value) {
        return value == null ? "" : value.replace("\\", "\\\\").replace("\"", "\\\"");
    }
}
