package com.medicabinet;

import java.util.TimeZone;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;

/**
 * Point d'entrée de l'API MediCabinet.
 *
 * <p>Le fuseau horaire de la JVM est forcé sur celui du cabinet (Africa/Casablanca) afin que
 * toutes les dates "locales" (rendez-vous, horaires) soient interprétées de manière cohérente,
 * quel que soit le poste qui exécute le serveur.</p>
 */
@SpringBootApplication
@ConfigurationPropertiesScan
public class MediCabinetApplication {

    public static final String CLINIC_TIMEZONE = "Africa/Casablanca";

    public static void main(String[] args) {
        TimeZone.setDefault(TimeZone.getTimeZone(CLINIC_TIMEZONE));
        SpringApplication.run(MediCabinetApplication.class, args);
    }
}
