package com.medicabinet.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.security.SecurityRequirement;
import io.swagger.v3.oas.models.security.SecurityScheme;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Documentation OpenAPI : http://localhost:8080/swagger-ui.html
 * Bouton "Authorize" : coller l'accessToken obtenu via POST /api/auth/login.
 */
@Configuration
public class OpenApiConfig {

    private static final String BEARER = "bearerAuth";

    @Bean
    public OpenAPI medicabinetOpenApi() {
        return new OpenAPI()
                .info(new Info()
                        .title("MediCabinet API")
                        .version("1.0.0")
                        .description("API REST de gestion de cabinet médical. "
                                + "Authentification : POST /api/auth/login, puis bouton Authorize avec l'accessToken."))
                .addSecurityItem(new SecurityRequirement().addList(BEARER))
                .components(new Components().addSecuritySchemes(BEARER, new SecurityScheme()
                        .type(SecurityScheme.Type.HTTP)
                        .scheme("bearer")
                        .bearerFormat("JWT")));
    }
}
