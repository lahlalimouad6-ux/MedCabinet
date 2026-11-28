package com.medicabinet.support;

import org.springframework.boot.flyway.autoconfigure.FlywayMigrationStrategy;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;

/**
 * Repart d'un schéma vide à chaque démarrage du contexte de test : les tests ne dépendent
 * jamais de données laissées par une exécution précédente.
 */
@TestConfiguration
public class TestDatabaseConfig {

    @Bean
    public FlywayMigrationStrategy cleanMigrateStrategy() {
        return flyway -> {
            flyway.clean();
            flyway.migrate();
        };
    }
}
