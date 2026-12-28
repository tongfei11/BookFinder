package com.tongfei11.bookfinder

import java.util.Locale

// Keep the persisted codes in sync with savedAppLocale in locale_resolution.dart.
internal fun liteLocaleOverride(code: String?): Locale? = when (code) {
    "en" -> Locale.ENGLISH
    "zh" -> Locale.SIMPLIFIED_CHINESE
    "zh_Hant" -> Locale.forLanguageTag("zh-Hant-TW")
    else -> null
}

internal fun hasMoreRankingBooks(items: List<*>, hasMore: Any?): Boolean =
    items.isNotEmpty() && hasMore == true
