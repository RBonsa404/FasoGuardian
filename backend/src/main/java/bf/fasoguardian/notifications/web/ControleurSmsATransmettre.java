package bf.fasoguardian.notifications.web;

import java.util.List;
import java.util.UUID;

import bf.fasoguardian.notifications.application.SmsATransmettre;
import bf.fasoguardian.notifications.application.SmsATransmettre.Message;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Messages à transmettre à la main (envoi manuel des SMS) : réservés à l'administrateur. Sans l'adaptateur
 * « manuel », ces routes n'existent pas (404) : la console affiche alors que l'envoi est automatique.
 */
@RestController
@RequestMapping("/api/v1/console/sms")
@ConditionalOnProperty(name = "fasoguardian.sms.adaptateur", havingValue = "manuel")
@PreAuthorize("hasRole('ADMIN')")
@SecurityRequirement(name = "jetonAcces")
@Tag(name = "Notifications")
class ControleurSmsATransmettre {

    private final SmsATransmettre boite;

    ControleurSmsATransmettre(SmsATransmettre boite) {
        this.boite = boite;
    }

    @Operation(summary = "Messages des 48 dernières heures, à transmettre à la main (consultation journalisée)")
    @GetMapping
    List<Message> messages(@AuthenticationPrincipal Jwt jeton) {
        return boite.consulter(UUID.fromString(jeton.getSubject()));
    }

    @Operation(summary = "Marque un message transmis")
    @PostMapping("/{id}/transmis")
    ResponseEntity<Message> transmis(@AuthenticationPrincipal Jwt jeton, @PathVariable UUID id) {
        return ResponseEntity.of(boite.marquerTransmis(UUID.fromString(jeton.getSubject()), id));
    }
}
