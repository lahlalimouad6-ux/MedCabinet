package com.medicabinet.security;

import com.medicabinet.config.AppProperties;
import com.medicabinet.user.Role;
import com.medicabinet.user.User;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.ExpiredJwtException;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.io.Decoders;
import io.jsonwebtoken.security.Keys;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Date;
import javax.crypto.SecretKey;
import org.springframework.stereotype.Service;

/**
 * Émission et vérification des access tokens JWT (HS256, durée courte).
 */
@Service
public class JwtService {

    /** Résultat de la validation d'un token. */
    public sealed interface Validation {
        record Valid(AuthenticatedUser user) implements Validation {
        }

        record Expired() implements Validation {
        }

        record Invalid() implements Validation {
        }
    }

    private final SecretKey key;
    private final String issuer;
    private final Duration accessTokenTtl;
    private final Clock clock;

    public JwtService(AppProperties properties, Clock clock) {
        AppProperties.Jwt jwt = properties.jwt();
        if (jwt == null || jwt.secret() == null || jwt.secret().isBlank()) {
            throw new IllegalStateException(
                    "JWT_SECRET n'est pas défini : renseignez-le dans backend/.env (voir .env.example).");
        }
        byte[] secretBytes = Decoders.BASE64.decode(jwt.secret());
        if (secretBytes.length < 32) {
            throw new IllegalStateException("JWT_SECRET doit contenir au moins 32 octets (256 bits) en Base64.");
        }
        this.key = Keys.hmacShaKeyFor(secretBytes);
        this.issuer = jwt.issuer();
        this.accessTokenTtl = jwt.accessTokenTtl();
        this.clock = clock;
    }

    public String generateAccessToken(User user) {
        Instant now = clock.instant();
        return Jwts.builder()
                .issuer(issuer)
                .subject(String.valueOf(user.getId()))
                .claim("email", user.getEmail())
                .claim("role", user.getRole().name())
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plus(accessTokenTtl)))
                .signWith(key)
                .compact();
    }

    public long accessTokenTtlSeconds() {
        return accessTokenTtl.toSeconds();
    }

    public Validation validate(String token) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(key)
                    .requireIssuer(issuer)
                    .clock(() -> Date.from(clock.instant()))
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            return new Validation.Valid(new AuthenticatedUser(
                    Long.valueOf(claims.getSubject()),
                    claims.get("email", String.class),
                    Role.valueOf(claims.get("role", String.class))));
        } catch (ExpiredJwtException e) {
            return new Validation.Expired();
        } catch (JwtException | IllegalArgumentException e) {
            return new Validation.Invalid();
        }
    }
}
