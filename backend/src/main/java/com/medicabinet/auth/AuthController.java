package com.medicabinet.auth;

import com.medicabinet.auth.dto.AuthDtos.AuthResponse;
import com.medicabinet.auth.dto.AuthDtos.ChangePasswordRequest;
import com.medicabinet.auth.dto.AuthDtos.ForgotPasswordRequest;
import com.medicabinet.auth.dto.AuthDtos.LoginRequest;
import com.medicabinet.auth.dto.AuthDtos.MeResponse;
import com.medicabinet.auth.dto.AuthDtos.MessageResponse;
import com.medicabinet.auth.dto.AuthDtos.RefreshRequest;
import com.medicabinet.auth.dto.AuthDtos.RegisterRequest;
import com.medicabinet.auth.dto.AuthDtos.ResetPasswordRequest;
import com.medicabinet.auth.dto.AuthDtos.UpdateProfileRequest;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "Authentification", description = "Inscription, connexion, session et mot de passe")
@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;
    private final PasswordResetMailer passwordResetMailer;

    @Operation(summary = "Inscription d'un patient (connecte automatiquement)")
    @PostMapping("/register")
    @ResponseStatus(HttpStatus.CREATED)
    public AuthResponse register(@Valid @RequestBody RegisterRequest request) {
        return authService.register(request);
    }

    @Operation(summary = "Connexion : renvoie un access token (15 min) et un refresh token")
    @PostMapping("/login")
    public AuthResponse login(@Valid @RequestBody LoginRequest request) {
        return authService.login(request);
    }

    @Operation(summary = "Renouveler la session (rotation du refresh token)")
    @PostMapping("/refresh")
    public AuthResponse refresh(@Valid @RequestBody RefreshRequest request) {
        return authService.refresh(request.refreshToken());
    }

    @Operation(summary = "Déconnexion : révoque la session")
    @PostMapping("/logout")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void logout(@Valid @RequestBody RefreshRequest request) {
        authService.logout(request.refreshToken());
    }

    @Operation(summary = "Profil de l'utilisateur connecté")
    @GetMapping("/me")
    public MeResponse me() {
        return authService.me();
    }

    @Operation(summary = "Modifier son profil")
    @PutMapping("/me")
    public MeResponse updateProfile(@Valid @RequestBody UpdateProfileRequest request) {
        return authService.updateProfile(request);
    }

    @Operation(summary = "Changer son mot de passe (révoque toutes les sessions)")
    @PutMapping("/me/password")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void changePassword(@Valid @RequestBody ChangePasswordRequest request) {
        authService.changePassword(request);
    }

    @Operation(summary = "Mot de passe oublié (réponse identique que l'email existe ou non)")
    @PostMapping("/forgot-password")
    public MessageResponse forgotPassword(@Valid @RequestBody ForgotPasswordRequest request) {
        authService.forgotPassword(request);
        // Le message dépend seulement de la configuration du serveur, jamais de l'existence du compte.
        return new MessageResponse(passwordResetMailer.isEnabled()
                ? "Si un compte correspond à cet email, un lien de réinitialisation valable 30 minutes vient d'y être envoyé."
                : "Demande enregistrée. L'envoi d'emails n'est pas configuré sur ce serveur : "
                        + "contactez l'administrateur du cabinet pour obtenir votre lien de réinitialisation.");
    }

    @Operation(summary = "Réinitialiser le mot de passe avec le jeton reçu")
    @PostMapping("/reset-password")
    public MessageResponse resetPassword(@Valid @RequestBody ResetPasswordRequest request) {
        authService.resetPassword(request);
        return new MessageResponse("Mot de passe réinitialisé. Vous pouvez vous connecter.");
    }
}
