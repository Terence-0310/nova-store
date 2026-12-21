package com.nova.common.error;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class LogSanitizingTest {

    @Test
    void lineBreaksCannotForgeExtraLogEntries() {
        assertThat(GlobalExceptionHandler.forLog("/api/v1/x\r\nINFO forged entry"))
                .isEqualTo("/api/v1/x__INFO forged entry")
                .doesNotContain("\n").doesNotContain("\r");
    }

    @Test
    void ordinaryValuesAndNullAreUnchanged() {
        assertThat(GlobalExceptionHandler.forLog("/api/v1/users/me/addresses/42")).isEqualTo("/api/v1/users/me/addresses/42");
        assertThat(GlobalExceptionHandler.forLog(null)).isNull();
    }
}
