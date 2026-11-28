package com.medicabinet.config;

import java.time.Clock;
import java.time.ZoneId;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/**
 * Beans transverses. L'horloge est injectée (et non appelée via LocalDateTime.now())
 * pour pouvoir tester les règles temporelles ("pas de rendez-vous dans le passé").
 */
@Configuration
@EnableScheduling
public class CoreConfig {

    @Bean
    public Clock clock(AppProperties properties) {
        return Clock.system(ZoneId.of(properties.timezone()));
    }
}
