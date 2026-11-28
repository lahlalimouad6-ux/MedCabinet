package com.medicabinet.auth;

import com.medicabinet.config.AppProperties;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import com.medicabinet.user.UserRepository;
import java.util.Locale;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Crée le compte administrateur initial à partir des variables ADMIN_EMAIL / ADMIN_PASSWORD
 * s'il n'existe pas encore. Le mot de passe n'est jamais écrit dans les logs.
 */
@Slf4j
@Component
@Order(1)
@RequiredArgsConstructor
public class BootstrapAdminInitializer implements ApplicationRunner {

    private final AppProperties properties;
    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        AppProperties.BootstrapAdmin admin = properties.bootstrapAdmin();
        if (admin == null || isBlank(admin.email()) || isBlank(admin.password())) {
            if (userRepository.countByRoleAndEnabledTrue(Role.ADMIN) == 0) {
                log.warn("Aucun administrateur actif et ADMIN_EMAIL/ADMIN_PASSWORD non définis (voir .env.example).");
            }
            return;
        }
        String email = admin.email().trim().toLowerCase(Locale.ROOT);
        if (userRepository.existsByEmailIgnoreCase(email)) {
            return;
        }
        User user = new User();
        user.setEmail(email);
        user.setPasswordHash(passwordEncoder.encode(admin.password()));
        user.setRole(Role.ADMIN);
        user.setFirstName("Administrateur");
        user.setLastName("Cabinet");
        userRepository.save(user);
        log.info("Compte administrateur initial créé : {}", email);
    }

    private static boolean isBlank(String value) {
        return value == null || value.isBlank();
    }
}
