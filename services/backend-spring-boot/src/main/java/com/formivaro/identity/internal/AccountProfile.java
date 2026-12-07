package com.formivaro.identity.internal;

import java.util.UUID;

public record AccountProfile(UUID id, String status, boolean adultVerified,
                             String timeZone, String locale, String displayName, long version) {}
