package com.medicabinet.exception;

import java.time.LocalDateTime;
import java.util.List;

/**
 * Format unique des réponses d'erreur de l'API.
 */
public record ApiError(
        LocalDateTime timestamp,
        int status,
        String error,
        String message,
        String path,
        List<FieldErrorItem> fieldErrors) {

    public record FieldErrorItem(String field, String message) {
    }

    public static ApiError of(int status, String code, String message, String path) {
        return new ApiError(LocalDateTime.now(), status, code, message, path, List.of());
    }
}
