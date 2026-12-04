package bf.fasoguardian.alertes;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import bf.fasoguardian.Acteurs;
import bf.fasoguardian.Acteurs.Parent;
import bf.fasoguardian.Acteurs.ParentAvecEnfant;
import bf.fasoguardian.TestIntegration;
import bf.fasoguardian.notifications.infrastructure.SmsBacASable;
import bf.fasoguardian.alertes.application.PasserelleFds;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.util.ReflectionTestUtils;

/**
 * Liaison directe avec l'espace des forces de sécurité : le dossier y est déposé dès le signalement. La liaison est
 * ouverte le temps de l'essai sur le serveur partagé (un serveur à part tirerait d'autres clés de chiffrement).
 */
class LiaisonDirecteFdsIT extends TestIntegration {

    private static final String FDS = "/api/v1/console/fds/signalements";

    @Autowired
    MockMvc mvc;

    @Autowired
    SmsBacASable sms;

    @Autowired
    JdbcTemplate jdbc;

    @Autowired
    PasserelleFds passerelle;

    Acteurs acteurs;

    @BeforeEach
    void preparer() {
        acteurs = new Acteurs(mvc, sms);
        ReflectionTestUtils.setField(passerelle, "ouverte", true);
    }

    @AfterEach
    void refermer() {
        ReflectionTestUtils.setField(passerelle, "ouverte", false);
    }

    @Test
    void leDossierArriveDansLaListeDesFdsEtSeTelechargeSansQueLeParentLeRemette() throws Exception {
        ParentAvecEnfant famille = acteurs.parentAvecEnfant();
        String alerte = signaler(famille);
        String reference = escalader(famille.parent(), alerte);
        String fds = acteurs.agent("[\"FDS\"]").jeton();

        // Le parent voit que le dossier est parti : il n'a rien à remettre.
        avec(get("/api/v1/alertes/" + alerte + "/signalement"), famille.parent().jeton()).andExpect(status().isOk())
                .andExpect(jsonPath("$.canal").value("PASSERELLE"));

        // L'agent le trouve dans la liste des dossiers reçus, le plus récent en tête, sans donnée de l'enfant.
        String liste = avec(get(FDS), fds).andExpect(status().isOk())
                .andExpect(header().string("Cache-Control", "no-store"))
                .andExpect(jsonPath("$[0].reference").value(reference))
                .andExpect(jsonPath("$[0].dossierConsultable").value(true))
                .andReturn().getResponse().getContentAsString();
        assertThat(liste).doesNotContain("Yacouba").doesNotContain(famille.enfantId());

        byte[] pdf = avec(get(FDS + "/" + reference + "/dossier"), fds).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        assertThat(new String(pdf, 0, 5, java.nio.charset.StandardCharsets.US_ASCII)).isEqualTo("%PDF-");
        avec(post(FDS + "/" + reference + "/accuse"), fds).andExpect(status().isOk()).andExpect(jsonPath("$.accuseLe").isNotEmpty());

        assertThat(jdbc.queryForObject("SELECT transmis_le IS NOT NULL FROM alertes.signalement_fds WHERE reference = ?", Boolean.class,
                reference)).isTrue();
        assertThat(jdbc.queryForObject("SELECT count(*) FROM audit.entree WHERE action = 'SIGNALEMENTS_RECUS_CONSULTES' AND role = 'FDS'",
                Integer.class)).isPositive();

        // La liste reste réservée au rôle FDS, et un dossier de plus de trente jours en sort.
        avec(get(FDS), acteurs.agent("[\"SUPPORT\"]").jeton()).andExpect(status().isForbidden());
        avec(get(FDS), famille.parent().jeton()).andExpect(status().isForbidden());
        jdbc.update("UPDATE alertes.signalement_fds SET cree_le = now() - INTERVAL '31 days' WHERE reference = ?", reference);
        assertThat(avec(get(FDS), fds).andExpect(status().isOk()).andReturn().getResponse().getContentAsString()).doesNotContain(reference);
    }

    // -------------------------------------------------------------------- aides

    private String signaler(ParentAvecEnfant famille) throws Exception {
        return Acteurs.extraire(avec(post("/api/v1/enfants/" + famille.enfantId() + "/signalement"), famille.parent().jeton())
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString(), "\"id\":\"([0-9a-f-]{36})\"");
    }

    private String escalader(Parent parent, String alerte) throws Exception {
        jdbc.update("DELETE FROM identite.code_usage_unique WHERE finalite = '2F_ESCALADER_FORCES_SECURITE'");
        avec(post("/api/v1/moi/second-facteur").contentType(MediaType.APPLICATION_JSON).content("{\"action\":\"ESCALADER_FORCES_SECURITE\"}"),
                parent.jeton()).andExpect(status().isAccepted());
        String corps = avec(post("/api/v1/alertes/" + alerte + "/escalade").contentType(MediaType.APPLICATION_JSON)
                .content("{\"codeSecondFacteur\":\"" + acteurs.dernierCodeDeConfirmation(parent.telephone()) + "\"}"), parent.jeton())
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        return Acteurs.extraire(corps, "\"reference\":\"([A-Z0-9-]+)\"");
    }

    private ResultActions avec(MockHttpServletRequestBuilder requete, String jeton) throws Exception {
        return mvc.perform(jeton == null ? requete : requete.header("Authorization", "Bearer " + jeton));
    }
}
