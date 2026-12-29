package com.nova.identity;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Duration;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;

import org.junit.jupiter.api.Test;

import com.nova.support.IntegrationTest;

/** Refresh-token rotation, reuse detection, expiry and logout. */
class SessionLifecycleTest extends IntegrationTest {

    private static final String REFRESH = "/api/v1/auth/refresh";
    private static final String LOGOUT = "/api/v1/auth/logout";

    @Test
    void refreshRotatesTheTokenPair() throws Exception {
        Session first = register(uniqueEmail());

        Session second = refresh(first.refreshToken());

        assertThat(second.refreshToken()).isNotEqualTo(first.refreshToken());
        assertThat(second.userId()).isEqualTo(first.userId());
        assertThat(revokeReasonsOfFamily(first.userId())).containsExactly("ROTATED", null);
        refresh(second.refreshToken());   // the successor works
    }

    @Test
    void reusingARotatedTokenRevokesTheWholeSession() throws Exception {
        Session first = register(uniqueEmail());
        Session second = refresh(first.refreshToken());
        Session third = refresh(second.refreshToken());   // the client received the successor and used it

        postJson(REFRESH, refreshBody(first.refreshToken()))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("REFRESH_TOKEN_REUSED"));

        // the revocation was committed although the request failed: the legitimate successor is dead too
        postJson(REFRESH, refreshBody(third.refreshToken()))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("INVALID_REFRESH_TOKEN"));
        assertThat(revokeReasonsOfFamily(first.userId())).containsExactly("ROTATED", "ROTATED", "REUSE_DETECTED");
    }

    @Test
    void aClientThatLostTheAnswerMayRepeatTheRefresh() throws Exception {
        Session first = register(uniqueEmail());
        refresh(first.refreshToken());   // the app is killed before it stores this answer
        refresh(first.refreshToken());   // and once more

        clock.advance(Duration.ofSeconds(59));
        Session received = refresh(first.refreshToken());

        assertThat(revokeReasonsOfFamily(first.userId())).containsExactly("ROTATED", "ROTATED", "ROTATED", null);
        refresh(received.refreshToken());
    }

    @Test
    void theRefreshCannotBeRepeatedAfterTheRetryWindow() throws Exception {
        Session first = register(uniqueEmail());
        refresh(first.refreshToken());

        clock.advance(Duration.ofSeconds(60));

        expectReuse(first);
        assertThat(revokeReasonsOfFamily(first.userId())).containsExactly("ROTATED", "REUSE_DETECTED");
    }

    @Test
    void aStolenTokenUsedInTheRetryWindowIsDetectedWhenTheVictimRefreshes() throws Exception {
        Session stolen = register(uniqueEmail());
        Session victim = refresh(stolen.refreshToken());
        Session thief = refresh(stolen.refreshToken());

        expectReuse(victim);

        postJson(REFRESH, refreshBody(thief.refreshToken()))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("INVALID_REFRESH_TOKEN"));
    }

    @Test
    void theRetryWindowDoesNotReviveALoggedOutSession() throws Exception {
        Session first = register(uniqueEmail());
        Session second = refresh(first.refreshToken());
        postJson(LOGOUT, refreshBody(second.refreshToken())).andExpect(status().isNoContent());

        expectReuse(first);
    }

    @Test
    void concurrentRepeatsLeaveOnlyOneUsableToken() throws Exception {
        Session first = register(uniqueEmail());
        try (var pool = Executors.newFixedThreadPool(4)) {
            List<Callable<Session>> calls = Collections.nCopies(4, () -> refresh(first.refreshToken()));
            for (var result : pool.invokeAll(calls)) {
                result.get();
            }
        }

        assertThat(revokeReasonsOfFamily(first.userId())).hasSize(5).containsOnlyOnce((String) null);
    }

    @Test
    void reuseInOneSessionDoesNotTouchOtherDevices() throws Exception {
        String email = uniqueEmail();
        Session phone = register(email);
        Session laptop = login(email, PASSWORD);
        refresh(refresh(phone.refreshToken()).refreshToken());

        postJson(REFRESH, refreshBody(phone.refreshToken())).andExpect(status().isUnauthorized());

        refresh(laptop.refreshToken());
    }

    @Test
    void unknownRefreshTokenIsRejected() throws Exception {
        postJson(REFRESH, refreshBody("this-token-was-never-issued-by-nova-000000000"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("INVALID_REFRESH_TOKEN"));
    }

    @Test
    void expiredRefreshTokenIsRejected() throws Exception {
        Session session = register(uniqueEmail());

        clock.advance(Duration.ofDays(30).plusSeconds(1));

        postJson(REFRESH, refreshBody(session.refreshToken()))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("INVALID_REFRESH_TOKEN"));
    }

    @Test
    void disabledAccountCannotRefresh() throws Exception {
        String email = uniqueEmail();
        Session session = register(email);
        setStatus(email, "DISABLED");

        postJson(REFRESH, refreshBody(session.refreshToken()))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("ACCOUNT_DISABLED"));
    }

    @Test
    void logoutEndsOnlyThatSessionAndIsIdempotent() throws Exception {
        String email = uniqueEmail();
        Session phone = register(email);
        Session laptop = login(email, PASSWORD);

        postJson(LOGOUT, refreshBody(phone.refreshToken())).andExpect(status().isNoContent());
        postJson(LOGOUT, refreshBody(phone.refreshToken())).andExpect(status().isNoContent());
        postJson(LOGOUT, refreshBody("unknown-token-unknown-token-unknown-token-00")).andExpect(status().isNoContent());

        postJson(REFRESH, refreshBody(phone.refreshToken()))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("INVALID_REFRESH_TOKEN"));
        refresh(laptop.refreshToken());
    }

    @Test
    void refreshBodyIsValidated() throws Exception {
        postJson(REFRESH, "{\"refreshToken\":\"\"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.errors[0].field").value("refreshToken"));
    }

    private void expectReuse(Session session) throws Exception {
        postJson(REFRESH, refreshBody(session.refreshToken()))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("REFRESH_TOKEN_REUSED"));
    }

    /** Revoke reasons of the user's first session, oldest token first. */
    private List<String> revokeReasonsOfFamily(String userPublicId) {
        return jdbc.queryForList("""
                SELECT t.revoke_reason FROM nova.refresh_tokens t
                  JOIN nova.users u ON u.id = t.user_id
                 WHERE u.public_id = ?::uuid
                   AND t.family_id = (SELECT family_id FROM nova.refresh_tokens WHERE user_id = u.id ORDER BY id LIMIT 1)
                 ORDER BY t.id
                """, String.class, userPublicId);
    }
}
