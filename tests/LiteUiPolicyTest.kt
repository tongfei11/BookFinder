package com.tongfei11.bookfinder

import java.util.Locale

fun main() {
    for (code in listOf(null, "", "fr")) check(liteLocaleOverride(code) == null)
    check(liteLocaleOverride("en") == Locale.ENGLISH)
    check(liteLocaleOverride("zh") == Locale.SIMPLIFIED_CHINESE)
    check(liteLocaleOverride("zh_Hant")?.script == "Hant")

    check(!hasMoreRankingBooks(emptyList<String>(), true))
    check(!hasMoreRankingBooks(listOf("book"), false))
    check(!hasMoreRankingBooks(listOf("book"), null))
    check(hasMoreRankingBooks(listOf("book"), true))
}
