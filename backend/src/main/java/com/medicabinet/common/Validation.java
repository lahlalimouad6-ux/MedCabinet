package com.medicabinet.common;

/**
 * Expressions régulières de validation partagées par les DTO.
 */
public final class Validation {

    /** 8 à 72 caractères (limite BCrypt), au moins une lettre et un chiffre. */
    public static final String PASSWORD = "^(?=.*[A-Za-z])(?=.*\\d).{8,72}$";
    public static final String PASSWORD_MESSAGE =
            "Le mot de passe doit contenir 8 à 72 caractères, dont au moins une lettre et un chiffre.";

    /** Téléphone : chiffres, espaces, points, tirets, préfixe + facultatif. */
    public static final String PHONE = "^\\+?[0-9 .-]{8,20}$";
    public static final String PHONE_MESSAGE = "Numéro de téléphone invalide.";

    public static final String OPTIONAL_PHONE = "^$|" + PHONE;

    public static final String BLOOD_GROUP = "^(A|B|AB|O)[+-]$";

    private Validation() {
    }
}
