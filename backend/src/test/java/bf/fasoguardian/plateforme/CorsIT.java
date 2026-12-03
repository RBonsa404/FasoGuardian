package bf.fasoguardian.plateforme;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import bf.fasoguardian.TestIntegration;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/**
 * Applications servies sous un autre nom que l'API (hébergement web d'un côté, serveur d'application de l'autre) :
 * seules leurs origines sont admises, avec le cookie ; les routes de la console n'admettent que la console.
 */
@TestPropertySource(properties = {
        "fasoguardian.web.origine-parents=https://fasoguardian.exemple.bf",
        "fasoguardian.web.origine-console=https://console.fasoguardian.exemple.bf" })
class CorsIT extends TestIntegration {

    private static final String PARENTS = "https://fasoguardian.exemple.bf";
    private static final String CONSOLE = "https://console.fasoguardian.exemple.bf";

    @Autowired
    MockMvc mvc;

    @Test
    void lApplicationParentsPeutAppelerLApiAvecSonCookie() throws Exception {
        mvc.perform(options("/api/v1/auth/rafraichir").header("Origin", PARENTS)
                        .header("Access-Control-Request-Method", "POST")
                        .header("Access-Control-Request-Headers", "x-fg-requete, content-type"))
                .andExpect(status().isOk())
                .andExpect(header().string("Access-Control-Allow-Origin", PARENTS))
                .andExpect(header().string("Access-Control-Allow-Credentials", "true"));

        mvc.perform(options("/api/v1/moi").header("Origin", PARENTS).header("Access-Control-Request-Method", "GET")
                        .header("Access-Control-Request-Headers", "authorization"))
                .andExpect(status().isOk())
                .andExpect(header().string("Access-Control-Allow-Origin", PARENTS));
    }

    @Test
    void lesRoutesDeLaConsoleNAdmettentQueLaConsole() throws Exception {
        mvc.perform(options("/api/v1/console/parc").header("Origin", CONSOLE).header("Access-Control-Request-Method", "GET"))
                .andExpect(status().isOk())
                .andExpect(header().string("Access-Control-Allow-Origin", CONSOLE));
        mvc.perform(options("/api/v1/console/parc").header("Origin", PARENTS).header("Access-Control-Request-Method", "GET"))
                .andExpect(status().isForbidden());
        mvc.perform(options("/api/v1/auth/agents/connexion").header("Origin", PARENTS)
                        .header("Access-Control-Request-Method", "POST"))
                .andExpect(status().isForbidden());
    }

    @Test
    void uneAutreOrigineEstRefusee() throws Exception {
        mvc.perform(options("/api/v1/moi").header("Origin", "https://pirate.exemple.com")
                        .header("Access-Control-Request-Method", "GET"))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/public/offres").header("Origin", "https://pirate.exemple.com"))
                .andExpect(header().doesNotExist("Access-Control-Allow-Origin"));
    }
}
