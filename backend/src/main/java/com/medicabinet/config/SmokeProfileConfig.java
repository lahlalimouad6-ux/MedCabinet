package com.medicabinet.config;

import org.springframework.boot.flyway.autoconfigure.FlywayMigrationStrategy;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;
import org.springframework.core.env.Environment;

/**
 * Profil {@code smoke} : serveur lancé pour le script {@code scripts/smoke-test.mjs}.
 *
 * <p>Le schéma de la base de TEST est vidé puis recréé à chaque démarrage, pour que les tests
 * de bout en bout n'écrivent jamais dans la base réelle du cabinet. Par sécurité, le nettoyage
 * est refusé si l'URL ne désigne pas une base dont le nom se termine par {@code _test}.
 */
@Configuration
@Profile("smoke")
public class SmokeProfileConfig {

    @Bean
    public FlywayMigrationStrategy smokeCleanMigrateStrategy(Environment environment) {
        return flyway -> {
            String url = environment.getProperty("spring.datasource.url");
            String database = url == null ? "" : url.replaceFirst("\\?.*$", "");
            if (!database.endsWith("_test")) {
                throw new IllegalStateException("Profil smoke : nettoyage refusé, la base " + database
                        + " n'est pas une base de test (nom attendu : ..._test).");
            }
            flyway.clean();
            flyway.migrate();
        };
    }
}
