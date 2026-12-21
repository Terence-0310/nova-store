package com.nova.common.error;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class LogSanitizingTest {

    @Test
    void lineBreaksCannotForgeExtraLogEntries() {
        assertThat(GlobalExceptionHandler.forLog("/api/v1/x\r\nINFO forged entry"))
                .isEqualTo("/api/v1/x_INFO forged entry");
        assertThat(GlobalExceptionHandler.forLog("a\nb\rc\u2028d\u0085e")).isEqualTo("a_b_c_d_e");
    }

    @Test
    void ordinaryValuesAndNullAreUnchanged() {
        assertThat(GlobalExceptionHandler.forLog("/api/v1/users/me/addresses/42")).isEqualTo("/api/v1/users/me/addresses/42");
        assertThat(GlobalExceptionHandler.forLog(null)).isNull();
    }
}
