package com.formivaro;
import org.junit.jupiter.api.Test;
import org.springframework.modulith.core.ApplicationModules;
class ModuleBoundaryTest {
    @Test void verifiesModuleBoundaries() { ApplicationModules.of(FormivaroApplication.class).verify(); }
}
