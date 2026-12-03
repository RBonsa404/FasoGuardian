package bf.fasoguardian.plateforme.securite;

import java.io.IOException;
import java.time.Clock;
import java.util.List;
import java.util.stream.Stream;

import bf.fasoguardian.plateforme.erreurs.CodeErreur;
import bf.fasoguardian.plateforme.erreurs.Problemes;
import bf.fasoguardian.plateforme.idempotence.DepotIdempotence;
import bf.fasoguardian.plateforme.idempotence.FiltreIdempotence;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.MediaType;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.oauth2.server.resource.authentication.JwtGrantedAuthoritiesConverter;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.access.intercept.AuthorizationFilter;
import org.springframework.security.web.header.writers.CrossOriginOpenerPolicyHeaderWriter.CrossOriginOpenerPolicy;
import org.springframework.security.web.header.writers.CrossOriginResourcePolicyHeaderWriter.CrossOriginResourcePolicy;
import org.springframework.security.web.header.writers.ReferrerPolicyHeaderWriter.ReferrerPolicy;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import tools.jackson.databind.json.JsonMapper;

/**
 * Socle de sécurité HTTP : sans état, tout refusé par défaut, erreurs au format RFC 9457.
 * Les mécanismes d'authentification (JWT, MFA) sont apportés par le module identite.
 */
@Configuration
@EnableMethodSecurity
class ConfigurationSecurite {

    @Bean
    SecurityFilterChain chaineDeFiltres(HttpSecurity http, JsonMapper json, JournalisationRefus refus,
            DepotIdempotence idempotence, Clock horloge) throws Exception {
        http
                // Applications servies sous un autre nom que l'API (voir corsConfigurationSource) ; sans origine déclarée, rien.
                .cors(Customizer.withDefaults())
                // Écritures rejouées hors ligne : après l'autorisation, pour ranger chaque clé sous son compte.
                .addFilterAfter(new FiltreIdempotence(idempotence, json, horloge), AuthorizationFilter.class)
                // API sans état authentifiée par en-tête Authorization : pas de jeton CSRF nécessaire ici.
                // Les points utilisant un cookie (rafraîchissement) reçoivent leur propre protection dans identite.
                .csrf(AbstractHttpConfigurer::disable)
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .formLogin(AbstractHttpConfigurer::disable)
                .httpBasic(AbstractHttpConfigurer::disable)
                .logout(AbstractHttpConfigurer::disable)
                .headers(entetes -> entetes
                        .contentSecurityPolicy(csp -> csp.policyDirectives("default-src 'none'; frame-ancestors 'none'"))
                        .referrerPolicy(politique -> politique.policy(ReferrerPolicy.NO_REFERRER))
                        // Isolation contre les attaques par canal auxiliaire (Spectre) : aucune réponse n'est chargeable
                        // depuis une autre origine, et une fenêtre ouverte ailleurs ne garde pas de référence à la nôtre.
                        .crossOriginResourcePolicy(politique -> politique.policy(CrossOriginResourcePolicy.SAME_ORIGIN))
                        .crossOriginOpenerPolicy(politique -> politique.policy(CrossOriginOpenerPolicy.SAME_ORIGIN)))
                .authorizeHttpRequests(regles -> regles
                        .requestMatchers("/actuator/health/**", "/actuator/prometheus").permitAll()
                        .requestMatchers("/v3/api-docs/**", "/swagger-ui/**", "/swagger-ui.html").permitAll()
                        .requestMatchers("/api/v1/auth/**", "/api/v1/public/**").permitAll()
                        // Page publique QR : HTML sans compte ni script, limitée en débit par le module famille.
                        .requestMatchers("/q/**").permitAll()
                        // Outils de développement : les contrôleurs n'existent que sous le profil dev.
                        .requestMatchers("/api/v1/dev/**").permitAll()
                        .anyRequest().authenticated())
                .oauth2ResourceServer(ressources -> ressources
                        .jwt(jwt -> jwt.jwtAuthenticationConverter(convertisseur()))
                        .authenticationEntryPoint((requete, reponse, erreur) -> ecrire(reponse, json,
                                CodeErreur.NON_AUTHENTIFIE, "Jeton d'accès absent, invalide ou expiré.")))
                .exceptionHandling(erreurs -> erreurs
                        .authenticationEntryPoint((requete, reponse, erreur) -> ecrire(reponse, json,
                                CodeErreur.NON_AUTHENTIFIE, "Une authentification est requise pour accéder à cette ressource."))
                        .accessDeniedHandler((requete, reponse, erreur) -> {
                            refus.publier(requete);
                            ecrire(reponse, json, CodeErreur.ACCES_REFUSE,
                                    "Vous n'êtes pas autorisé à accéder à cette ressource.");
                        }));
        return http.build();
    }

    /**
     * Appels de l'application Parents et de la console quand elles sont servies sous un autre nom que l'API
     * (hébergement web d'un côté, serveur d'application de l'autre). Les deux origines restent du même site que
     * l'API, ce qui garde le cookie de rafraîchissement (SameSite=Strict). Les routes de la console et de
     * l'administration n'acceptent que l'origine de la console, comme le proxy le fait par nom (ADR 0040).
     * Sans origine déclarée (pile Docker derrière nginx, développement), aucun appel d'une autre origine n'est admis.
     */
    @Bean
    CorsConfigurationSource corsConfigurationSource(@Value("${fasoguardian.web.origine-parents:}") String parents,
            @Value("${fasoguardian.web.origine-console:}") String console) {
        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        List<String> consoleSeule = origines(console);
        List<String> toutes = Stream.concat(origines(parents).stream(), consoleSeule.stream()).toList();
        if (!consoleSeule.isEmpty()) {
            source.registerCorsConfiguration("/api/v1/console/**", cors(consoleSeule));
            source.registerCorsConfiguration("/api/v1/admin/**", cors(consoleSeule));
            source.registerCorsConfiguration("/api/v1/auth/agents/**", cors(consoleSeule));
        }
        if (!toutes.isEmpty()) {
            source.registerCorsConfiguration("/api/**", cors(toutes));
        }
        return source;
    }

    private static List<String> origines(String valeur) {
        return Stream.of(valeur.split(",")).map(String::strip).filter(origine -> !origine.isEmpty()).toList();
    }

    private static CorsConfiguration cors(List<String> origines) {
        CorsConfiguration configuration = new CorsConfiguration();
        configuration.setAllowedOrigins(origines);
        configuration.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE"));
        configuration.setAllowedHeaders(List.of("*"));
        configuration.setExposedHeaders(List.of("Content-Disposition", "Location", "Retry-After", "Idempotent-Replayed"));
        configuration.setAllowCredentials(true);
        configuration.setMaxAge(3600L);
        return configuration;
    }

    /** Les rôles du jeton (revendication « roles ») deviennent des autorités ROLE_*. */
    private static JwtAuthenticationConverter convertisseur() {
        JwtGrantedAuthoritiesConverter roles = new JwtGrantedAuthoritiesConverter();
        roles.setAuthoritiesClaimName("roles");
        roles.setAuthorityPrefix("ROLE_");
        JwtAuthenticationConverter convertisseur = new JwtAuthenticationConverter();
        convertisseur.setJwtGrantedAuthoritiesConverter(roles);
        return convertisseur;
    }

    @Bean
    Clock horloge() {
        return Clock.systemUTC();
    }

    private static void ecrire(HttpServletResponse reponse, JsonMapper json, CodeErreur code, String detail)
            throws IOException {
        reponse.setStatus(code.statut().value());
        reponse.setContentType(MediaType.APPLICATION_PROBLEM_JSON_VALUE);
        reponse.setCharacterEncoding("UTF-8");
        json.writeValue(reponse.getOutputStream(), Problemes.de(code, detail));
    }
}
