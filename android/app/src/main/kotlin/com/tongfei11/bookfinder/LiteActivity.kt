package com.tongfei11.bookfinder

import android.app.Activity
import android.app.AlertDialog
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.database.sqlite.SQLiteDatabase
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.StateListDrawable
import android.os.Bundle
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.CheckBox
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min

/**
 * Pure-native Android 2D View UI for E-Ink & ultra-low-RAM (<1.5 GiB / SwiftShader)
 * devices (KPW3/4/5, Kobo on Android, Nook GlowLight, etc.).
 *
 * Mirrors the latest BookFinder layout:
 * - Bottom 3 tabs: 首页 / 榜单 / 设置
 * - 首页: Search bar + 书库(history/downloads) button + localized trending paged list
 * - 榜单: 2-column grouped ranking boards (微信读书 / 豆瓣读书 / 番茄小说 / 轻小说)
 * - 设置: 2-column enabled source cards + 书源管理 / 镜像更新 / 界面模式切换
 */
class LiteActivity : Activity() {

    private enum class Screen { ONBOARDING, TABS, RANKING_BOOKS, LIBRARY, SOURCES, RESULTS, DETAIL }

    private var currentScreen = Screen.TABS
    private var previousScreen = Screen.TABS
    private var currentTab = 0 // 0=首页, 1=榜单, 2=设置

    // Root containers
    private lateinit var rootLayout: LinearLayout
    private lateinit var contentHost: FrameLayout
    private lateinit var bottomBar: LinearLayout
    private val tabButtons = mutableListOf<TextView>()

    // Tab 0: Home (Search bar + History/Library button + Trending paged list)
    private lateinit var homeSearchInput: EditText
    private lateinit var homeLibraryBtn: TextView
    private lateinit var homeListContainer: LinearLayout
    private lateinit var homePageLabel: TextView
    private lateinit var homePrevBtn: TextView
    private lateinit var homeNextBtn: TextView
    private var trendingItems: List<Map<String, Any?>> = emptyList()
    private var homePageIndex = 0
    private var trendingLoaded = false

    // Tab 1: Rankings (2-column grouped boards)
    private lateinit var rankingsContainer: LinearLayout
    private var rankingGroups: List<Map<String, Any?>> = emptyList()
    private var rankingsLoaded = false

    // Sub-screen: Ranking Books (paginated list for a selected board)
    private lateinit var rankingBooksTitle: TextView
    private lateinit var rankingBooksContainer: LinearLayout
    private lateinit var rankingBooksPageLabel: TextView
    private lateinit var rankingBooksPrevBtn: TextView
    private lateinit var rankingBooksNextBtn: TextView
    private var rankingBooksTag = ""
    private var rankingGeneration = 0L
    private var rankingPageSize = 20
    // A server batch can end with a partial screen. Never refill an already viewed page.
    private val rankingPageStarts = mutableListOf<Int>()
    private var rankingBooksServerPage = 0
    private var rankingBooksHasMore = false
    private var rankingBooksLoadingMore = false
    private var rankingBooksList: MutableList<Map<String, Any?>> = mutableListOf()
    private var rankingBooksPageIndex = 0
    private var rankingBooksLoaded = false

    // Tab 2: Settings (2-column source cards + compact groups)
    private lateinit var settingsSourceGrid: LinearLayout
    private lateinit var settingsSourcesCountLabel: TextView
    private var sourcesList: List<Map<String, Any?>> = emptyList()
    private var sourcesLoaded = false
    private var zlibAccount: Map<String, Any?> = emptyMap()

    // Sub-screen: Sources Manager
    private lateinit var sourcesListContainer: LinearLayout

    // Sub-screen: Library & Downloads
    private lateinit var libraryActiveContainer: LinearLayout
    private lateinit var libraryListContainer: LinearLayout
    private lateinit var libraryPageLabel: TextView
    private lateinit var libraryPrevBtn: TextView
    private lateinit var libraryNextBtn: TextView
    private var libraryBooks: List<Map<String, Any?>> = emptyList()
    private var activeTasks: List<Map<String, Any?>> = emptyList()
    private var libraryPageIndex = 0

    // Sub-screen: Search Results
    private lateinit var resultsSearchInput: EditText
    private lateinit var resultsStatusChips: LinearLayout
    private lateinit var resultsListContainer: LinearLayout
    private lateinit var resultsPageLabel: TextView
    private lateinit var resultsPrevBtn: TextView
    private lateinit var resultsNextBtn: TextView
    private var currentQuery = ""
    private var activeSearchSeq = 0
    private var searchBooks: List<Map<String, Any?>> = emptyList()
    private var searchStatuses: List<Map<String, Any?>> = emptyList()
    private var searchComplete = false
    private var selectedSourceFilter: String? = null
    private var resultsPageIndex = 0

    // Sub-screen: Book Detail
    private lateinit var detailTitleView: TextView
    private lateinit var detailMetaView: TextView
    private lateinit var detailDescView: TextView
    private lateinit var detailStatusView: TextView
    private lateinit var detailActionsContainer: LinearLayout
    private var currentDetailInfo: Map<String, Any?>? = null
    private var currentDetailSummary: Map<String, Any?> = emptyMap()
    private var currentDetailLink: String = ""

    // Views
    private lateinit var onboardingView: View
    private lateinit var homeView: View
    private lateinit var rankingsView: View
    private lateinit var settingsView: View
    private lateinit var rankingBooksView: View
    private lateinit var libraryView: View
    private lateinit var sourcesView: View
    private lateinit var resultsView: View
    private lateinit var detailView: View

    override fun attachBaseContext(base: Context) {
        // Lite can cold-start without the Flutter UI. Read the same preference
        // before constructing any views, without creating or migrating the DB.
        val file = base.getDatabasePath("mylibrary.db")
        val code = if (!file.isFile) null else try {
            SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READONLY) {
                // Leave corruption recovery to the database owner (sqflite).
            }.use { db ->
                db.rawQuery("SELECT value FROM preferences WHERE name = 'locale'", null).use {
                    if (it.moveToFirst()) it.getString(0) else null
                }
            }
        } catch (_: android.database.SQLException) {
            null
        }
        val locale = liteLocaleOverride(code)
        val context = if (locale == null) base else base.createConfigurationContext(
            Configuration().apply { setLocale(locale) }
        )
        super.attachBaseContext(context)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        LiteEngineHost.attachActivity(this)
        LiteEngineHost.setEventListener { payload -> handleEngineEvent(payload) }

        buildUi()
        setContentView(rootLayout)
        if (!LiteModePrefs.isLiteOnboardingDone(this)) {
            currentScreen = Screen.ONBOARDING
            showScreen(onboardingView, showBottomBar = false)
        } else {
            showTab(0)
        }

        LiteEngineHost.whenReady {
            loadTrending()
            loadSources()
            loadZlibAccount()
            loadLibrary(silent = true)
        }
    }

    private val delayedUpdate = Runnable {
        if (hasWindowFocus() && currentScreen == Screen.TABS) checkForUpdates(automatic = true)
    }

    private fun scheduleUpdate() {
        rootLayout.removeCallbacks(delayedUpdate)
        rootLayout.postDelayed(delayedUpdate, 10_000)
    }

    override fun onPause() {
        rootLayout.removeCallbacks(delayedUpdate)
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        scheduleUpdate()
        LiteEngineHost.attachActivity(this)
        LiteEngineHost.setEventListener { payload -> handleEngineEvent(payload) }
        if (LiteEngineHost.isReady() && currentScreen == Screen.LIBRARY) {
            loadLibrary()
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        LiteEngineHost.onActivityResult(requestCode, resultCode, data)
    }

    override fun onStop() {
        LiteEngineHost.stopTransfer(this)
        super.onStop()
    }

    override fun onDestroy() {
        passwordLoginBusy = false
        rankingGeneration++
        LiteEngineHost.setEventListener(null)
        LiteEngineHost.detachActivity(this)
        super.onDestroy()
    }

    override fun onBackPressed() {
        when (currentScreen) {
            Screen.DETAIL -> {
                currentScreen = Screen.RESULTS
                showScreen(resultsView, showBottomBar = false)
            }
            Screen.RESULTS -> {
                LiteEngineHost.invoke("cancelSearch")
                if (previousScreen == Screen.RANKING_BOOKS) {
                    currentScreen = Screen.RANKING_BOOKS
                    showScreen(rankingBooksView, showBottomBar = false)
                } else {
                    currentScreen = Screen.TABS
                    showTab(currentTab)
                }
            }
            Screen.RANKING_BOOKS, Screen.LIBRARY, Screen.SOURCES -> {
                rankingGeneration++
                currentScreen = Screen.TABS
                showTab(currentTab)
            }
            Screen.ONBOARDING -> super.onBackPressed()
            Screen.TABS -> {
                if (currentTab != 0) {
                    showTab(0)
                } else {
                    super.onBackPressed()
                }
            }
        }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        return when (keyCode) {
            KeyEvent.KEYCODE_VOLUME_UP, KeyEvent.KEYCODE_PAGE_UP -> {
                turnPage(-1)
                true
            }
            KeyEvent.KEYCODE_VOLUME_DOWN, KeyEvent.KEYCODE_PAGE_DOWN -> {
                turnPage(1)
                true
            }
            else -> super.onKeyDown(keyCode, event)
        }
    }

    private fun turnPage(delta: Int) {
        when (currentScreen) {
            Screen.RESULTS -> {
                val total = totalPages(filteredSearchBooks().size, resultsPerPage())
                val next = (resultsPageIndex + delta).coerceIn(0, total - 1)
                if (next != resultsPageIndex) {
                    resultsPageIndex = next
                    renderResultsPage()
                }
            }
            Screen.RANKING_BOOKS -> {
                val total = rankingPageStarts.size.coerceAtLeast(1)
                if (delta > 0 && rankingBooksPageIndex + 1 >= total && rankingBooksHasMore) {
                    loadMoreRankingBooks()
                } else {
                    val next = (rankingBooksPageIndex + delta).coerceIn(0, total - 1)
                    if (next != rankingBooksPageIndex) {
                        rankingBooksPageIndex = next
                        renderRankingBooksPage()
                    }
                }
            }
            Screen.LIBRARY -> {
                val total = totalPages(libraryBooks.size, libraryPerPage())
                val next = (libraryPageIndex + delta).coerceIn(0, total - 1)
                if (next != libraryPageIndex) {
                    libraryPageIndex = next
                    renderLibraryPage()
                }
            }
            Screen.TABS -> if (currentTab == 0) {
                val total = totalPages(trendingItems.size, homePerPage())
                val next = (homePageIndex + delta).coerceIn(0, total - 1)
                if (next != homePageIndex) {
                    homePageIndex = next
                    renderHomePage()
                }
            }
            else -> Unit
        }
    }

    // =========================================================================
    // Root & Bottom Navigation (首页 / 榜单 / 设置)
    // =========================================================================

    private fun buildUi() {
        rootLayout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        }

        contentHost = FrameLayout(this).apply {
            setBackgroundColor(Color.WHITE)
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }

        onboardingView = buildOnboardingView()
        homeView = buildHomeView()
        rankingsView = buildRankingsView()
        settingsView = buildSettingsView()
        rankingBooksView = buildRankingBooksView()
        libraryView = buildLibraryView()
        sourcesView = buildSourcesView()
        resultsView = buildResultsView()
        detailView = buildDetailView()

        bottomBar = buildBottomBar()
        rootLayout.addView(contentHost)
        rootLayout.addView(bottomBar)
    }

    private fun buildBottomBar(): LinearLayout {
        val wrapper = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        }
        wrapper.addView(makeDivider())

        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setBackgroundColor(Color.WHITE)
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(54)
            )
        }

        val labels = listOf(getString(R.string.lite_home), getString(R.string.lite_rankings), getString(R.string.lite_settings))
        tabButtons.clear()
        labels.forEachIndexed { idx, label ->
            val btn = TextView(this).apply {
                text = label
                gravity = Gravity.CENTER
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                typeface = Typeface.DEFAULT_BOLD
                layoutParams = LinearLayout.LayoutParams(
                    0,
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    1f
                ).apply { setMargins(dp(6), dp(6), dp(6), dp(6)) }
                setOnClickListener { showTab(idx) }
            }
            tabButtons.add(btn)
            bar.addView(btn)
        }
        wrapper.addView(bar)
        return wrapper
    }

    private fun updateTabBarHighlight() {
        tabButtons.forEachIndexed { idx, btn ->
            val selected = idx == currentTab
            btn.background = makeButtonBg(selected = selected, bordered = true)
            btn.setTextColor(if (selected) Color.WHITE else Color.BLACK)
        }
    }

    private fun showScreen(view: View, showBottomBar: Boolean) {
        contentHost.removeAllViews()
        contentHost.addView(
            view,
            FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        )
        bottomBar.visibility = if (showBottomBar) View.VISIBLE else View.GONE
    }

    private fun showTab(index: Int) {
        currentScreen = Screen.TABS
        previousScreen = Screen.TABS
        currentTab = index
        updateTabBarHighlight()
        when (index) {
            0 -> {
                showScreen(homeView, showBottomBar = true)
                if (!trendingLoaded && LiteEngineHost.isReady()) loadTrending()
            }
            1 -> {
                showScreen(rankingsView, showBottomBar = true)
                if (!rankingsLoaded && LiteEngineHost.isReady()) loadRankings()
            }
            2 -> {
                showScreen(settingsView, showBottomBar = true)
                if (LiteEngineHost.isReady()) loadZlibAccount()
                if (!sourcesLoaded && LiteEngineHost.isReady()) loadSources() else renderSettingsSummary()
            }
        }
    }

    // =========================================================================
    // First-Launch Onboarding (极速版 / 完整版)
    // =========================================================================

    private fun buildOnboardingView(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundColor(Color.WHITE)
            setPadding(dp(24), dp(24), dp(24), dp(24))
        }
        root.addView(TextView(this).apply {
            text = getString(R.string.lite_choose_ui)
            gravity = Gravity.CENTER
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
            typeface = Typeface.DEFAULT_BOLD
        })
        root.addView(TextView(this).apply {
            text = getString(R.string.lite_recommend_lite, LiteModePrefs.describeDevice(this@LiteActivity))
            gravity = Gravity.CENTER
            setTextColor(Color.DKGRAY)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setPadding(0, dp(10), 0, dp(24))
        })

        fun makeChoiceCard(title: String, desc: String, primary: Boolean, onClick: () -> Unit): View {
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                background = makeButtonBg(selected = primary, bordered = true)
                setPadding(dp(16), dp(16), dp(16), dp(16))
                layoutParams = LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT
                ).apply { bottomMargin = dp(14) }
                setOnClickListener { onClick() }
            }
            card.addView(TextView(this).apply {
                text = title
                setTextColor(if (primary) Color.WHITE else Color.BLACK)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
                typeface = Typeface.DEFAULT_BOLD
            })
            card.addView(TextView(this).apply {
                text = desc
                setTextColor(if (primary) Color.LTGRAY else Color.DKGRAY)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                setPadding(0, dp(6), 0, 0)
            })
            return card
        }

        root.addView(makeChoiceCard(
            getString(R.string.lite_lite_recommended),
            getString(R.string.lite_lite_description),
            primary = true
        ) {
            LiteModePrefs.setUiMode(this, LiteModePrefs.MODE_LITE)
            LiteModePrefs.setLiteOnboardingDone(this, true)
            showTab(0)
            scheduleUpdate()
        })

        root.addView(makeChoiceCard(
            getString(R.string.lite_full),
            getString(R.string.lite_full_description),
            primary = false
        ) {
            LiteModePrefs.setUiMode(this, LiteModePrefs.MODE_FULL)
            LiteModePrefs.setLiteOnboardingDone(this, true)
            startActivity(Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION)
            })
            overridePendingTransition(0, 0)
            finish()
        })

        return root
    }

    // =========================================================================
    // Tab 0: 首页 (Search Bar + 书库 Button + Chinese Trending Paged List)
    // =========================================================================

    private fun buildHomeView(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
        }

        val searchRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(10), dp(12), dp(8))
        }
        homeSearchInput = EditText(this).apply {
            hint = getString(R.string.lite_search_hint)
            setHintTextColor(Color.DKGRAY)
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            isSingleLine = true
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            background = makeBorderedBox(Color.WHITE)
            setPadding(dp(10), dp(8), dp(10), dp(8))
            layoutParams = LinearLayout.LayoutParams(0, dp(44), 1f)
            setOnEditorActionListener { _, actionId, _ ->
                if (actionId == EditorInfo.IME_ACTION_SEARCH || actionId == EditorInfo.IME_ACTION_DONE) {
                    startSearch(text.toString(), fromScreen = Screen.TABS)
                    true
                } else false
            }
        }
        val searchBtn = makeActionButton(getString(R.string.lite_search), primary = true) {
            startSearch(homeSearchInput.text.toString(), fromScreen = Screen.TABS)
        }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(58), dp(44)).apply { leftMargin = dp(6) }
        }
        homeLibraryBtn = makeActionButton(getString(R.string.lite_library), primary = false) {
            openLibraryScreen()
        }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(58), dp(44)).apply { leftMargin = dp(6) }
        }
        searchRow.addView(homeSearchInput)
        searchRow.addView(searchBtn)
        searchRow.addView(homeLibraryBtn)
        root.addView(searchRow)
        root.addView(makeDivider())

        homeListContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        root.addView(homeListContainer)

        val (footer, prevBtn, label, nextBtn) = makePagerFooter(
            onPrev = { turnPage(-1) },
            onNext = { turnPage(1) }
        )
        homePrevBtn = prevBtn
        homePageLabel = label
        homeNextBtn = nextBtn
        root.addView(footer)
        renderHomePage()
        return root
    }

    private fun updateHomeLibraryBadge() {
        val activeCount = activeTasks.count {
            val st = it["status"]?.toString() ?: ""
            st != "completed" && st != "cancelled" && st != "failed"
        }
        homeLibraryBtn.text = if (activeCount > 0) getString(R.string.lite_library_count, activeCount) else getString(R.string.lite_library)
    }

    private fun loadTrending() {
        homeListContainer.removeAllViews()
        homeListContainer.addView(makeEmptyText(getString(R.string.lite_loading_recs)))
        LiteEngineHost.invoke(
            "getTrending",
            mapOf("lang" to resources.configuration.let {
                @Suppress("DEPRECATION")
                if (android.os.Build.VERSION.SDK_INT >= 24) it.locales[0].language else it.locale.language
            }),
            onSuccess = { res ->
                trendingLoaded = true
                @Suppress("UNCHECKED_CAST")
                trendingItems = (res as? List<Map<String, Any?>>) ?: emptyList()
                homePageIndex = 0
                renderHomePage()
            },
            onError = { msg ->
                trendingLoaded = true
                trendingItems = emptyList()
                homeListContainer.removeAllViews()
                homeListContainer.addView(makeEmptyText(getString(R.string.lite_recs_error, msg)))
                homeListContainer.addView(makeActionButton(getString(R.string.lite_tap_retry), primary = false) {
                    loadTrending()
                }.apply {
                    layoutParams = LinearLayout.LayoutParams(dp(120), dp(40)).apply {
                        gravity = Gravity.CENTER_HORIZONTAL
                    }
                })
            }
        )
    }

    private fun renderHomePage() {
        homeListContainer.removeAllViews()
        if (trendingItems.isEmpty()) {
            homeListContainer.addView(
                makeEmptyText(if (trendingLoaded) getString(R.string.lite_no_recs) else getString(R.string.lite_starting))
            )
            homePageLabel.text = getString(R.string.lite_first_page)
            homePrevBtn.isEnabled = false
            homeNextBtn.isEnabled = false
            return
        }
        val perPage = homePerPage()
        val total = totalPages(trendingItems.size, perPage)
        homePageIndex = homePageIndex.coerceIn(0, total - 1)
        val start = homePageIndex * perPage
        val end = min(start + perPage, trendingItems.size)
        for (i in start until end) {
            val item = trendingItems[i]
            val title = item["title"]?.toString() ?: ""
            val author = item["author"]?.toString() ?: ""
            val query = item["query"]?.toString()?.ifBlank { title } ?: title
            homeListContainer.addView(makeBookRow(title, author, null) {
                startSearch(query, fromScreen = Screen.TABS)
            })
            homeListContainer.addView(makeDivider())
        }
        homePageLabel.text = getString(R.string.lite_page, homePageIndex + 1, total)
        homePrevBtn.isEnabled = homePageIndex > 0
        homeNextBtn.isEnabled = homePageIndex + 1 < total
    }

    // =========================================================================
    // Tab 1: 榜单 (2-column grouped boards: 微信读书 / 豆瓣读书 / 番茄小说 / 轻小说)
    // =========================================================================

    private fun buildRankingsView(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
        }
        root.addView(TextView(this).apply {
            text = getString(R.string.lite_rankings)
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(14), dp(12), dp(14), dp(8))
        })
        root.addView(makeDivider())

        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        rankingsContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), dp(8), dp(12), dp(16))
        }
        scroll.addView(rankingsContainer)
        root.addView(scroll)
        return root
    }

    private fun loadRankings() {
        rankingsContainer.removeAllViews()
        rankingsContainer.addView(makeEmptyText(getString(R.string.lite_loading_rankings)))
        LiteEngineHost.invoke(
            "getRankings",
            null,
            onSuccess = { res ->
                rankingsLoaded = true
                @Suppress("UNCHECKED_CAST")
                rankingGroups = (res as? List<Map<String, Any?>>) ?: emptyList()
                renderRankings()
            },
            onError = { msg ->
                rankingsContainer.removeAllViews()
                rankingsContainer.addView(makeEmptyText(getString(R.string.lite_rankings_error, msg)))
            }
        )
    }

    private fun renderRankings() {
        rankingsContainer.removeAllViews()
        if (rankingGroups.isEmpty()) {
            rankingsContainer.addView(makeEmptyText(getString(R.string.lite_no_rankings)))
            return
        }
        for (group in rankingGroups) {
            val groupName = group["group"]?.toString() ?: ""
            @Suppress("UNCHECKED_CAST")
            val items = (group["items"] as? List<Map<String, Any?>>) ?: continue
            if (items.isEmpty()) continue

            rankingsContainer.addView(TextView(this).apply {
                text = groupName
                setTextColor(Color.BLACK)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                typeface = Typeface.DEFAULT_BOLD
                setPadding(dp(2), dp(10), dp(2), dp(6))
            })

            var i = 0
            while (i < items.size) {
                val row = LinearLayout(this).apply {
                    orientation = LinearLayout.HORIZONTAL
                    layoutParams = LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT,
                        ViewGroup.LayoutParams.WRAP_CONTENT
                    ).apply { bottomMargin = dp(8) }
                }
                for (col in 0..1) {
                    val idx = i + col
                    if (idx < items.size) {
                        val item = items[idx]
                        val fullTitle = item["title"]?.toString() ?: ""
                        val cardLabel = item["label"]?.toString()?.ifEmpty { fullTitle } ?: fullTitle
                        val tag = item["tag"]?.toString() ?: ""
                        val btn = TextView(this).apply {
                            text = cardLabel
                            gravity = Gravity.CENTER_VERTICAL or Gravity.START
                            setTextColor(Color.BLACK)
                            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                            typeface = Typeface.DEFAULT_BOLD
                            background = makeButtonBg(selected = false, bordered = true)
                            setPadding(dp(12), dp(10), dp(12), dp(10))
                            maxLines = 1
                            ellipsize = TextUtils.TruncateAt.END
                            layoutParams = LinearLayout.LayoutParams(
                                0,
                                dp(44),
                                1f
                            ).apply {
                                if (col == 0) rightMargin = dp(6) else leftMargin = dp(6)
                            }
                            setOnClickListener { openRankingBoard(fullTitle, tag) }
                        }
                        row.addView(btn)
                    } else {
                        row.addView(View(this).apply {
                            layoutParams = LinearLayout.LayoutParams(0, dp(44), 1f).apply {
                                leftMargin = dp(6)
                            }
                        })
                    }
                }
                rankingsContainer.addView(row)
                i += 2
            }
        }
    }

    // ---- Sub-screen: Ranking Board Books ----

    private fun buildRankingBooksView(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
        }
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(8), dp(10), dp(8))
        }
        val backBtn = makeActionButton(getString(R.string.lite_back), primary = false) { onBackPressed() }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(66), dp(40))
        }
        rankingBooksTitle = TextView(this).apply {
            text = getString(R.string.lite_rankings)
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
            typeface = Typeface.DEFAULT_BOLD
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            setPadding(dp(10), 0, 0, 0)
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        topRow.addView(backBtn)
        topRow.addView(rankingBooksTitle)
        root.addView(topRow)
        root.addView(makeDivider())

        rankingBooksContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        root.addView(rankingBooksContainer)

        val (footer, prevBtn, label, nextBtn) = makePagerFooter(
            onPrev = { turnPage(-1) },
            onNext = { turnPage(1) }
        )
        rankingBooksPrevBtn = prevBtn
        rankingBooksPageLabel = label
        rankingBooksNextBtn = nextBtn
        root.addView(footer)
        return root
    }

    private fun openRankingBoard(title: String, tag: String) {
        currentScreen = Screen.RANKING_BOOKS
        rankingBooksTitle.text = title
        val generation = ++rankingGeneration
        rankingBooksTag = tag
        rankingPageStarts.clear()
        val rows = homePerPage()
        rankingPageSize = if (tag.startsWith("douban:")) {
            (20 / rows).coerceAtLeast(1) * rows
        } else 20
        rankingBooksNextBtn.text = getString(R.string.lite_next)
        rankingBooksServerPage = 0
        rankingBooksHasMore = false
        rankingBooksLoadingMore = false
        rankingBooksList = mutableListOf()
        rankingBooksPageIndex = 0
        rankingBooksLoaded = false
        showScreen(rankingBooksView, showBottomBar = false)
        rankingBooksContainer.removeAllViews()
        rankingBooksContainer.addView(makeEmptyText(getString(R.string.lite_loading_title, title)))
        rankingBooksPageLabel.text = getString(R.string.lite_first_page)
        rankingBooksPrevBtn.isEnabled = false
        rankingBooksNextBtn.isEnabled = false

        LiteEngineHost.invoke(
            "getRankingBooks",
            mapOf("tag" to tag, "page" to 0, "pageSize" to rankingPageSize),
            onSuccess = { res ->
                if (generation != rankingGeneration) return@invoke
                rankingBooksLoaded = true
                @Suppress("UNCHECKED_CAST")
                val map = res as? Map<String, Any?> ?: emptyMap()
                @Suppress("UNCHECKED_CAST")
                val items = (map["items"] as? List<Map<String, Any?>>) ?: emptyList()
                rankingBooksHasMore = hasMoreRankingBooks(items, map["hasMore"])
                rankingBooksList = items.toMutableList()
                rankingPageStarts.addAll(items.indices step homePerPage())
                rankingBooksPageIndex = 0
                renderRankingBooksPage()
            },
            onError = { msg ->
                if (generation != rankingGeneration) return@invoke
                rankingBooksLoaded = true
                rankingBooksContainer.removeAllViews()
                rankingBooksContainer.addView(makeEmptyText(getString(R.string.lite_load_error, msg)))
            }
        )
    }

    private fun loadMoreRankingBooks() {
        if (rankingBooksLoadingMore || !rankingBooksHasMore || rankingBooksTag.isEmpty()) return
        rankingBooksLoadingMore = true
        rankingBooksNextBtn.text = getString(R.string.lite_loading)
        rankingBooksNextBtn.isEnabled = false
        val generation = rankingGeneration
        val requestedFrom = rankingBooksPageIndex
        val tag = rankingBooksTag
        val nextServerPage = rankingBooksServerPage + 1
        LiteEngineHost.invoke(
            "getRankingBooks",
            mapOf("tag" to tag, "page" to nextServerPage, "pageSize" to rankingPageSize),
            onSuccess = { res ->
                if (generation != rankingGeneration) return@invoke
                rankingBooksLoadingMore = false
                rankingBooksNextBtn.text = getString(R.string.lite_next)
                @Suppress("UNCHECKED_CAST")
                val map = res as? Map<String, Any?> ?: emptyMap()
                @Suppress("UNCHECKED_CAST")
                val items = (map["items"] as? List<Map<String, Any?>>) ?: emptyList()
                rankingBooksHasMore = hasMoreRankingBooks(items, map["hasMore"])
                if (items.isEmpty()) {
                    Toast.makeText(this, getString(R.string.lite_no_new_books), Toast.LENGTH_SHORT).show()
                } else {
                    rankingBooksServerPage = nextServerPage
                    val nextPage = rankingPageStarts.size
                    val first = rankingBooksList.size
                    rankingBooksList.addAll(items)
                    rankingPageStarts.addAll(first until rankingBooksList.size step homePerPage())
                    if (rankingBooksPageIndex == requestedFrom) rankingBooksPageIndex = nextPage
                }
                renderRankingBooksPage()
            },
            onError = { msg ->
                if (generation != rankingGeneration) return@invoke
                rankingBooksLoadingMore = false
                rankingBooksNextBtn.text = getString(R.string.lite_next)
                Toast.makeText(this, getString(R.string.lite_more_error, msg), Toast.LENGTH_SHORT).show()
                renderRankingBooksPage()
            }
        )
    }

    private fun renderRankingBooksPage() {
        rankingBooksContainer.removeAllViews()
        if (rankingBooksList.isEmpty()) {
            rankingBooksContainer.addView(makeEmptyText(if (rankingBooksLoaded) getString(R.string.lite_no_books) else getString(R.string.lite_loading)))
            rankingBooksPageLabel.text = getString(R.string.lite_first_page)
            rankingBooksPrevBtn.isEnabled = false
            rankingBooksNextBtn.isEnabled = false
            return
        }
        val total = rankingPageStarts.size
        val start = rankingPageStarts[rankingBooksPageIndex]
        val end = rankingPageStarts.getOrNull(rankingBooksPageIndex + 1) ?: rankingBooksList.size
        for (i in start until end) {
            val item = rankingBooksList[i]
            val title = item["title"]?.toString() ?: ""
            val author = item["author"]?.toString() ?: ""
            val query = item["query"]?.toString()?.ifBlank { title } ?: title
            rankingBooksContainer.addView(makeBookRow("${i + 1}. $title", author, null) {
                startSearch(query, fromScreen = Screen.RANKING_BOOKS)
            })
            rankingBooksContainer.addView(makeDivider())
        }
        val suffix = if (rankingBooksHasMore) "+" else ""
        rankingBooksPageLabel.text = getString(R.string.lite_page_more, rankingBooksPageIndex + 1, total, suffix)
        rankingBooksPrevBtn.isEnabled = rankingBooksPageIndex > 0
        rankingBooksNextBtn.isEnabled = (rankingBooksPageIndex + 1 < total) || (rankingBooksHasMore && !rankingBooksLoadingMore)
    }

    // =========================================================================
    // Tab 2: 设置 (2-column source cards + compact groups matching latest UI)
    // =========================================================================

    private fun buildSettingsView(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
        }

        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(14), dp(10), dp(14), dp(8))
        }
        topRow.addView(TextView(this).apply {
            text = getString(R.string.lite_settings)
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
            typeface = Typeface.DEFAULT_BOLD
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        })
        topRow.addView(makeActionButton(getString(R.string.lite_mirrors), primary = false) {
            Toast.makeText(this, getString(R.string.lite_updating_mirrors), Toast.LENGTH_SHORT).show()
            LiteEngineHost.invoke(
                "refreshMirrors",
                null,
                onSuccess = { refreshed ->
                    loadSources()
                    val label = if (refreshed == true) R.string.lite_mirrors_updated else R.string.lite_no_catalogue
                    Toast.makeText(this, getString(label), Toast.LENGTH_SHORT).show()
                },
                onError = { msg -> Toast.makeText(this, getString(R.string.lite_refresh_error, msg), Toast.LENGTH_SHORT).show() }
            )
        }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(82), dp(36)).apply { rightMargin = dp(6) }
        })
        topRow.addView(makeActionButton(getString(R.string.lite_probe), primary = false) {
            Toast.makeText(this, getString(R.string.lite_probing), Toast.LENGTH_SHORT).show()
            LiteEngineHost.invoke(
                "probeAll",
                null,
                onSuccess = {
                    loadSources()
                    Toast.makeText(this, getString(R.string.lite_probed), Toast.LENGTH_SHORT).show()
                },
                onError = { msg -> Toast.makeText(this, getString(R.string.lite_probe_error, msg), Toast.LENGTH_SHORT).show() }
            )
        }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(58), dp(36))
        })
        root.addView(topRow)
        root.addView(makeDivider())

        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), dp(10), dp(12), dp(20))
        }

        settingsSourceGrid = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        body.addView(settingsSourceGrid)

        // Compact group card matching latest SettingsPage
        val sourcesRow = makeSettingsNavRow(getString(R.string.lite_sources), getString(R.string.lite_wait)) {
            openSourcesScreen()
        }
        settingsSourcesCountLabel = sourcesRow.second
        body.addView(sourcesRow.first)

        body.addView(makeSettingsNavRow(getString(R.string.lite_library_downloads), getString(R.string.lite_library_summary)) {
            openLibraryScreen()
        }.first)

        val pkgVer = runCatching {
            val pi = packageManager.getPackageInfo(packageName, 0)
            val build = pi.versionCode.let { if (it >= 1000) it % 1000 else it }
            "${pi.versionName}+$build"
        }.getOrDefault("")
        body.addView(makeSettingsNavRow(getString(R.string.lite_about), getString(R.string.lite_version, pkgVer)) {
            checkForUpdates()
        }.first)
        val auto = CheckBox(this).apply {
            text = getString(R.string.lite_auto_update)
            setTextColor(Color.BLACK)
            isEnabled = false
        }
        body.addView(auto)
        LiteEngineHost.invoke("getAutoUpdate", onSuccess = { enabled ->
            auto.isChecked = enabled == true
            auto.isEnabled = true
            auto.setOnClickListener {
                auto.isEnabled = false
                LiteEngineHost.invoke("setAutoUpdate", auto.isChecked,
                    onSuccess = { auto.isEnabled = true },
                    onError = {
                        auto.isChecked = !auto.isChecked
                        auto.isEnabled = true
                    })
            }
        })

        // Interface mode switcher: 极速版 / 完整版
        val modeBox = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = makeBorderedBox(Color.WHITE)
            setPadding(dp(12), dp(10), dp(12), dp(10))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(10) }
        }
        modeBox.addView(TextView(this).apply {
            text = getString(R.string.lite_appearance)
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
        })
        modeBox.addView(TextView(this).apply {
            text = LiteModePrefs.describeDevice(this@LiteActivity)
            setTextColor(Color.DKGRAY)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            setPadding(0, dp(3), 0, dp(8))
        })
        val modeRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        modeRow.addView(makeActionButton(getString(R.string.lite_lite), primary = true) {
            LiteModePrefs.setUiMode(this, LiteModePrefs.MODE_LITE)
            Toast.makeText(this, getString(R.string.lite_already_lite), Toast.LENGTH_SHORT).show()
        }.apply {
            layoutParams = LinearLayout.LayoutParams(0, dp(40), 1f).apply { rightMargin = dp(6) }
        })
        modeRow.addView(makeActionButton(getString(R.string.lite_full), primary = false) {
            LiteModePrefs.setUiMode(this, LiteModePrefs.MODE_FULL)
            startActivity(Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION)
            })
            overridePendingTransition(0, 0)
            finish()
        }.apply {
            layoutParams = LinearLayout.LayoutParams(0, dp(40), 1f).apply { leftMargin = dp(6) }
        })
        modeBox.addView(modeRow)
        body.addView(modeBox)

        scroll.addView(body)
        root.addView(scroll)
        return root
    }

    private fun makeSettingsNavRow(title: String, subtitle: String, onClick: () -> Unit): Pair<View, TextView> {
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            background = makeButtonBg(selected = false, bordered = true)
            setPadding(dp(12), dp(10), dp(12), dp(10))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(8) }
            setOnClickListener { onClick() }
        }
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        col.addView(TextView(this).apply {
            text = title
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
        })
        val subView = TextView(this).apply {
            text = subtitle
            setTextColor(Color.DKGRAY)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            setPadding(0, dp(2), 0, 0)
        }
        col.addView(subView)
        box.addView(col)
        box.addView(TextView(this).apply {
            text = ">"
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            typeface = Typeface.DEFAULT_BOLD
        })
        return Pair(box, subView)
    }

    private var sourceRequest = 0L

    private fun loadSources() {
        val request = ++sourceRequest
        LiteEngineHost.invoke(
            "getSources",
            null,
            onSuccess = { res ->
                if (request != sourceRequest) return@invoke
                sourcesLoaded = true
                @Suppress("UNCHECKED_CAST")
                sourcesList = (res as? List<Map<String, Any?>>) ?: emptyList()
                renderSettingsSummary()
                if (currentScreen == Screen.SOURCES) renderSourcesList()
            }
        )
    }

    private fun checkForUpdates(automatic: Boolean = false) {
        if (!automatic) Toast.makeText(this, getString(R.string.lite_checking_updates), Toast.LENGTH_SHORT).show()
        LiteEngineHost.invoke(
            if (automatic) "autoCheckUpdate" else "checkUpdate",
            null,
            onSuccess = { res ->
                @Suppress("UNCHECKED_CAST")
                val map = res as? Map<String, Any?> ?: emptyMap()
                if (isFinishing || isDestroyed || (automatic && (!hasWindowFocus() || currentScreen != Screen.TABS))) return@invoke
                val hasUpdate = map["hasUpdate"] == true
                val current = map["currentVersion"]?.toString() ?: ""
                val latest = map["latestVersion"]?.toString() ?: ""
                val url = map["releaseUrl"]?.toString() ?: ""
                val notes = map["releaseNotes"]?.toString() ?: ""
                if (!hasUpdate) {
                    if (!automatic) Toast.makeText(this, getString(R.string.lite_latest, current), Toast.LENGTH_SHORT).show()
                } else {
                    AlertDialog.Builder(this)
                        .setTitle(getString(R.string.lite_update_available, latest))
                        .setMessage(notes.ifBlank { "$current → $latest" })
                        .apply {
                            if (automatic) setNeutralButton(R.string.lite_skip_version) { _, _ ->
                                LiteEngineHost.invoke("skipUpdate", latest)
                            }
                        }
                        .setPositiveButton(if (automatic) R.string.lite_update_now else R.string.lite_download) { _, _ ->
                            if (url.isNotBlank()) {
                                runCatching {
                                    startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)))
                                }
                            }
                        }
                        .setNegativeButton(if (automatic) R.string.lite_remind_later else R.string.lite_cancel, null)
                        .show()
                }
            },
            onError = { msg ->
                if (!automatic) Toast.makeText(this, getString(R.string.lite_update_error, msg), Toast.LENGTH_SHORT).show()
            }
        )
    }

    private fun loadZlibAccount() {
        LiteEngineHost.invoke(
            "getZlibAccount",
            null,
            onSuccess = { res ->
                @Suppress("UNCHECKED_CAST")
                zlibAccount = (res as? Map<String, Any?>) ?: emptyMap()
                if (currentScreen == Screen.TABS && currentTab == 2) {
                    renderSettingsSummary()
                }
            }
        )
    }

    private var loginProgress: AlertDialog? = null
    private var passwordLoginBusy = false
        set(value) {
            field = value
            if (!value) {
                loginProgress?.dismiss()
                loginProgress = null
            }
        }

    private fun showZlibAccountDialog() {
        if (passwordLoginBusy) {
            Toast.makeText(this, getString(R.string.lite_signing_in), Toast.LENGTH_SHORT).show()
            return
        }
        val loggedIn = zlibAccount["loggedIn"] == true
        if (loggedIn) {
            val email = zlibAccount["email"]?.toString() ?: ""
            val rem = (zlibAccount["remaining"] as? Number)?.toInt()
            val lim = (zlibAccount["dailyLimit"] as? Number)?.toInt()
            val quotaLine = if (rem != null && lim != null) getString(R.string.lite_quota, rem, lim) else getString(R.string.lite_quota_hint)
            AlertDialog.Builder(this)
                .setTitle(getString(R.string.lite_account))
                .setMessage(getString(R.string.lite_account_summary, email, quotaLine))
                .setPositiveButton(getString(R.string.lite_refresh_quota)) { _, _ ->
                    Toast.makeText(this, getString(R.string.lite_refreshing_quota), Toast.LENGTH_SHORT).show()
                    LiteEngineHost.invoke(
                        "refreshZlibQuota",
                        null,
                        onSuccess = { res ->
                            @Suppress("UNCHECKED_CAST")
                            zlibAccount = (res as? Map<String, Any?>) ?: emptyMap()
                            renderSettingsSummary()
                            Toast.makeText(this, getString(R.string.lite_quota_updated), Toast.LENGTH_SHORT).show()
                        },
                        onError = { msg -> Toast.makeText(this, getString(R.string.lite_refresh_error, msg), Toast.LENGTH_SHORT).show() }
                    )
                }
                .setNegativeButton(getString(R.string.lite_sign_out)) { _, _ ->
                    LiteEngineHost.invoke("logoutZlib", null, onSuccess = {
                        zlibAccount = mapOf("loggedIn" to false)
                        renderSettingsSummary()
                        Toast.makeText(this, getString(R.string.lite_signed_out), Toast.LENGTH_SHORT).show()
                    }, onError = {
                        Toast.makeText(this, getString(R.string.lite_logout_failed), Toast.LENGTH_LONG).show()
                    })
                }
                .setNeutralButton(getString(R.string.lite_close), null)
                .show()
            return
        }

        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(12), dp(18), dp(4))
        }
        val emailInput = EditText(this).apply {
            hint = getString(R.string.lite_email)
            isSingleLine = true
        }
        val pwdInput = EditText(this).apply {
            hint = getString(R.string.lite_password)
            isSingleLine = true
            inputType = android.text.InputType.TYPE_CLASS_TEXT or
                android.text.InputType.TYPE_TEXT_VARIATION_PASSWORD
        }
        box.addView(emailInput)
        box.addView(pwdInput)

        AlertDialog.Builder(this)
            .setTitle(getString(R.string.lite_sign_in_title))
            .setView(box)
            .setPositiveButton(getString(R.string.lite_sign_in)) { _, _ ->
                val email = emailInput.text.toString().trim()
                val pwd = pwdInput.text.toString()
                if (email.isEmpty() || pwd.isEmpty()) {
                    Toast.makeText(this, getString(R.string.lite_missing_credentials), Toast.LENGTH_SHORT).show()
                    return@setPositiveButton
                }
                loginWithMirrors(email, pwd)
            }
            .setNeutralButton(getString(R.string.lite_use_token)) { _, _ -> showZlibTokenDialog() }
            .setNegativeButton(getString(R.string.lite_cancel), null)
            .show()
    }

    private fun loginWithMirrors(email: String, password: String, confirmed: List<String>? = null) {
        passwordLoginBusy = true
        val message = if (confirmed == null) getString(R.string.lite_checking_mirrors) else getString(R.string.lite_retrying)
        loginProgress = AlertDialog.Builder(this).setMessage(message)
            .setNegativeButton(getString(R.string.lite_close), null).show()
        LiteEngineHost.invoke(
            "loginZlibPassword",
            mapOf("email" to email, "password" to password, "confirmedOrigins" to confirmed),
            onSuccess = { res ->
                passwordLoginBusy = false
                if (isFinishing || isDestroyed) return@invoke
                @Suppress("UNCHECKED_CAST")
                val reply = res as? Map<String, Any?> ?: emptyMap()
                val origins = (reply["retryOrigins"] as? List<*>)?.filterIsInstance<String>().orEmpty()
                if (origins.isNotEmpty() && confirmed == null) {
                    val first = reply["failedOrigin"]
                    AlertDialog.Builder(this)
                        .setTitle(getString(R.string.lite_confirm_mirrors))
                        .setMessage(getString(R.string.lite_mirrors_warning, first) +
                            origins.joinToString("\n"))
                        .setPositiveButton(getString(R.string.lite_retry_mirrors)) { _, _ -> loginWithMirrors(email, password, origins) }
                        .setNegativeButton(getString(R.string.lite_cancel), null)
                        .show()
                } else if (reply["loggedIn"] == true) {
                    zlibAccount = reply
                    renderSettingsSummary()
                    Toast.makeText(this, getString(R.string.lite_signed_in_zlib), Toast.LENGTH_SHORT).show()
                }
            },
            onError = { msg ->
                passwordLoginBusy = false
                if (!isFinishing && !isDestroyed) {
                    Toast.makeText(this, getString(R.string.lite_login_error, msg), Toast.LENGTH_LONG).show()
                }
            }
        )
    }

    private fun showZlibTokenDialog() {
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(12), dp(18), dp(4))
        }
        val idInput = EditText(this).apply {
            hint = "remix_userid"
            isSingleLine = true
        }
        val keyInput = EditText(this).apply {
            hint = "remix_userkey"
            isSingleLine = true
        }
        box.addView(idInput)
        box.addView(keyInput)

        AlertDialog.Builder(this)
            .setTitle(getString(R.string.lite_token_title))
            .setView(box)
            .setPositiveButton(getString(R.string.lite_save_token)) { _, _ ->
                val uid = idInput.text.toString().trim()
                val ukey = keyInput.text.toString().trim()
                if (uid.isEmpty() || ukey.isEmpty()) {
                    Toast.makeText(this, getString(R.string.lite_missing_token), Toast.LENGTH_SHORT).show()
                    return@setPositiveButton
                }
                Toast.makeText(this, getString(R.string.lite_checking_token), Toast.LENGTH_SHORT).show()
                LiteEngineHost.invoke(
                    "loginZlibToken",
                    mapOf("userId" to uid, "userKey" to ukey),
                    onSuccess = { res ->
                        @Suppress("UNCHECKED_CAST")
                        zlibAccount = (res as? Map<String, Any?>) ?: emptyMap()
                        renderSettingsSummary()
                        Toast.makeText(this, getString(R.string.lite_token_ok), Toast.LENGTH_SHORT).show()
                    },
                    onError = { msg ->
                        Toast.makeText(this, getString(R.string.lite_token_failed, msg), Toast.LENGTH_LONG).show()
                    }
                )
            }
            .setNegativeButton(getString(R.string.lite_cancel), null)
            .show()
    }

    private fun renderSettingsSummary() {
        val enabled = sourcesList.filter { it["enabled"] == true }
        settingsSourcesCountLabel.text = getString(R.string.lite_enabled_sources, enabled.size, sourcesList.size)
        settingsSourceGrid.removeAllViews()
        var i = 0
        while (i < enabled.size) {
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                layoutParams = LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT
                ).apply { bottomMargin = dp(8) }
            }
            for (col in 0..1) {
                val idx = i + col
                if (idx < enabled.size) {
                    val srcId = enabled[idx]["id"]?.toString() ?: ""
                    val name = enabled[idx]["name"]?.toString() ?: ""
                    val latency = enabled[idx]["latency"] as? Number
                    val online = (enabled[idx]["online"] as? Number)?.toInt() ?: 0
                    val statusText = when (enabled[idx]["status"]) {
                        "reachable" -> getString(R.string.lite_available) +
                            (latency?.let { " · " + it + "ms" } ?: "")
                        "online" -> if (online > 0) getString(R.string.lite_nodes, online)
                            else getString(R.string.lite_online)
                        "challenge" -> getString(R.string.lite_verification).trim()
                        "unavailable" -> getString(R.string.lite_unavailable)
                        else -> getString(R.string.lite_untested)
                    }
                    val hostText = enabled[idx]["host"]?.toString() ?: ""
                    val isZlib = srcId == "zlibrary"
                    val subLine = if (isZlib) {
                        val acct = if (zlibAccount["loggedIn"] == true) {
                            val rem = (zlibAccount["remaining"] as? Number)?.toInt()
                            val lim = (zlibAccount["dailyLimit"] as? Number)?.toInt()
                            if (rem != null && lim != null) getString(R.string.lite_remaining, rem, lim) else getString(R.string.lite_signed_in)
                        } else {
                            getString(R.string.lite_login_hint)
                        }
                        "$statusText\n$acct"
                    } else {
                        when {
                            hostText.isNotEmpty() -> "$statusText\n$hostText"
                            enabled[idx]["status"] == "unavailable" ->
                                "$statusText\n" + getString(R.string.lite_no_mirrors)
                            else -> statusText
                        }
                    }
                    val card = LinearLayout(this).apply {
                        orientation = LinearLayout.VERTICAL
                        background = if (isZlib) makeButtonBg(selected = false, bordered = true) else makeBorderedBox(Color.WHITE)
                        setPadding(dp(10), dp(8), dp(10), dp(8))
                        layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.MATCH_PARENT, 1f).apply {
                            if (col == 0) rightMargin = dp(4) else leftMargin = dp(4)
                        }
                        if (isZlib) {
                            setOnClickListener { showZlibAccountDialog() }
                        }
                    }
                    card.addView(TextView(this).apply {
                        text = name
                        setTextColor(Color.BLACK)
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                        typeface = Typeface.DEFAULT_BOLD
                        maxLines = 1
                        ellipsize = TextUtils.TruncateAt.END
                    })
                    card.addView(TextView(this).apply {
                        text = subLine
                        minLines = 2
                        maxLines = 2
                        ellipsize = TextUtils.TruncateAt.END
                        setTextColor(if (isZlib) Color.BLACK else Color.DKGRAY)
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
                        setPadding(0, dp(2), 0, 0)
                    })
                    row.addView(card)
                } else {
                    row.addView(View(this).apply {
                        layoutParams = LinearLayout.LayoutParams(0, dp(1), 1f).apply { leftMargin = dp(4) }
                    })
                }
            }
            settingsSourceGrid.addView(row)
            i += 2
        }
    }

    // ---- Sub-screen: Sources Manager ----

    private fun buildSourcesView(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
        }
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(8), dp(10), dp(8))
        }
        topRow.addView(makeActionButton(getString(R.string.lite_back), primary = false) { onBackPressed() }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(66), dp(40))
        })
        topRow.addView(TextView(this).apply {
            text = getString(R.string.lite_sources)
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(12), 0, 0, 0)
        })
        root.addView(topRow)
        root.addView(makeDivider())

        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f)
        }
        sourcesListContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), dp(6), dp(12), dp(20))
        }
        scroll.addView(sourcesListContainer)
        root.addView(scroll)
        return root
    }

    private fun openSourcesScreen() {
        currentScreen = Screen.SOURCES
        showScreen(sourcesView, showBottomBar = false)
        if (!sourcesLoaded) loadSources() else renderSourcesList()
    }

    private fun renderSourcesList() {
        sourcesListContainer.removeAllViews()
        for (src in sourcesList) {
            val id = src["id"]?.toString() ?: continue
            val name = src["name"]?.toString() ?: id
            val enabled = src["enabled"] == true
            val cb = CheckBox(this).apply {
                text = name
                isChecked = enabled
                setTextColor(Color.BLACK)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
                background = makeListItemBg()
                setPadding(dp(8), dp(10), dp(8), dp(10))
                setOnCheckedChangeListener { _, checked ->
                    LiteEngineHost.invoke(
                        "setSourceEnabled",
                        mapOf("id" to id, "enabled" to checked),
                        onSuccess = {
                            rankingsLoaded = false
                            loadSources()
                        }
                    )
                }
            }
            sourcesListContainer.addView(cb)
            sourcesListContainer.addView(makeDivider())
        }
    }

    // =========================================================================
    // Sub-screen: 我的书库与下载
    // =========================================================================

    private fun buildLibraryView(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
        }
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(8), dp(10), dp(8))
        }
        topRow.addView(makeActionButton(getString(R.string.lite_back), primary = false) { onBackPressed() }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(66), dp(40))
        })
        topRow.addView(TextView(this).apply {
            text = getString(R.string.lite_library_downloads)
            setSingleLine()
            ellipsize = android.text.TextUtils.TruncateAt.END
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(10), 0, 0, 0)
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        })
        topRow.addView(makeActionButton(getString(R.string.transfer_title), primary = false) {
            LiteEngineHost.invoke("wifiTransfer", onSuccess = { loadLibrary() }, onError = {
                Toast.makeText(this, R.string.transfer_error, Toast.LENGTH_LONG).show()
            })
        }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(106), dp(38)).apply { marginEnd = dp(6) }
        })
        topRow.addView(makeActionButton(getString(R.string.lite_refresh), primary = false) { loadLibrary() }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(64), dp(38))
        })
        root.addView(topRow)
        root.addView(makeDivider())

        libraryActiveContainer = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        root.addView(libraryActiveContainer)

        libraryListContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f)
        }
        root.addView(libraryListContainer)

        val (footer, prevBtn, label, nextBtn) = makePagerFooter(
            onPrev = { turnPage(-1) },
            onNext = { turnPage(1) }
        )
        libraryPrevBtn = prevBtn
        libraryPageLabel = label
        libraryNextBtn = nextBtn
        root.addView(footer)
        return root
    }

    private fun openLibraryScreen() {
        currentScreen = Screen.LIBRARY
        showScreen(libraryView, showBottomBar = false)
        loadLibrary()
    }

    private fun loadLibrary(silent: Boolean = false) {
        LiteEngineHost.invoke(
            "getLibrary",
            null,
            onSuccess = { res ->
                @Suppress("UNCHECKED_CAST")
                val map = res as? Map<String, Any?> ?: emptyMap()
                @Suppress("UNCHECKED_CAST")
                libraryBooks = (map["books"] as? List<Map<String, Any?>>) ?: emptyList()
                @Suppress("UNCHECKED_CAST")
                activeTasks = (map["tasks"] as? List<Map<String, Any?>>) ?: emptyList()
                updateHomeLibraryBadge()
                if (currentScreen == Screen.LIBRARY) renderLibraryPage()
            },
            onError = { msg ->
                if (!silent) Toast.makeText(this, getString(R.string.lite_library_error, msg), Toast.LENGTH_SHORT).show()
            }
        )
    }

    private fun renderLibraryPage() {
        libraryActiveContainer.removeAllViews()
        val ongoing = activeTasks.filter {
            val st = it["status"]?.toString() ?: ""
            st != "completed" && st != "cancelled"
        }
        for (t in ongoing) {
            val id = t["id"]?.toString() ?: ""
            val title = t["title"]?.toString() ?: ""
            val progress = (t["progress"] as? Number)?.toInt() ?: 0
            val status = t["status"]?.toString() ?: ""
            val err = t["error"]?.toString() ?: ""
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                setPadding(dp(12), dp(8), dp(12), dp(8))
                setBackgroundColor(Color.parseColor("#F0F0F0"))
            }
            row.addView(TextView(this).apply {
                text = if (status == "failed") getString(R.string.lite_failed, title, err) else getString(R.string.lite_downloading_title, progress, title)
                setTextColor(Color.BLACK)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                maxLines = 2
                ellipsize = TextUtils.TruncateAt.END
                layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            })
            row.addView(makeActionButton(getString(R.string.lite_cancel), primary = false) {
                LiteEngineHost.invoke("cancelDownload", mapOf("taskId" to id), onSuccess = { loadLibrary() })
            }.apply {
                layoutParams = LinearLayout.LayoutParams(dp(60), dp(34)).apply { leftMargin = dp(8) }
            })
            libraryActiveContainer.addView(row)
            libraryActiveContainer.addView(makeDivider())
        }

        libraryListContainer.removeAllViews()
        if (libraryBooks.isEmpty()) {
            libraryListContainer.addView(makeEmptyText(getString(R.string.lite_empty_library)))
            libraryPageLabel.text = getString(R.string.lite_first_page)
            libraryPrevBtn.isEnabled = false
            libraryNextBtn.isEnabled = false
            return
        }
        val perPage = libraryPerPage()
        val total = totalPages(libraryBooks.size, perPage)
        libraryPageIndex = libraryPageIndex.coerceIn(0, total - 1)
        val start = libraryPageIndex * perPage
        val end = min(start + perPage, libraryBooks.size)
        for (i in start until end) {
            val book = libraryBooks[i]
            val id = book["id"]?.toString() ?: ""
            val title = book["title"]?.toString() ?: ""
            val author = book["author"]?.toString() ?: ""
            val format = (book["format"]?.toString() ?: "epub").uppercase()
            val source = book["source"]?.toString() ?: ""
            val fileName = book["fileName"]?.toString() ?: ""

            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                background = makeListItemBg()
                setPadding(dp(12), dp(10), dp(12), dp(10))
                setOnClickListener { openLocalBook(id, title, format.lowercase(), fileName) }
            }
            val col = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            }
            col.addView(TextView(this).apply {
                text = title
                setTextColor(Color.BLACK)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
                typeface = Typeface.DEFAULT_BOLD
                maxLines = 2
                ellipsize = TextUtils.TruncateAt.END
            })
            col.addView(TextView(this).apply {
                val sourceTag = if (source.isNotBlank()) "[$source]" else ""
                text = listOf(sourceTag, format, author).filter { it.isNotBlank() }.joinToString(" · ")
                setTextColor(Color.DKGRAY)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                maxLines = 1
                ellipsize = TextUtils.TruncateAt.END
            })
            row.addView(col)
            row.addView(makeActionButton(getString(R.string.lite_delete), primary = false) {
                confirmDeleteBook(id, title)
            }.apply {
                layoutParams = LinearLayout.LayoutParams(dp(58), dp(34)).apply { leftMargin = dp(8) }
            })
            libraryListContainer.addView(row)
            libraryListContainer.addView(makeDivider())
        }
        libraryPageLabel.text = getString(R.string.lite_page, libraryPageIndex + 1, total)
        libraryPrevBtn.isEnabled = libraryPageIndex > 0
        libraryNextBtn.isEnabled = libraryPageIndex + 1 < total
    }

    private fun openLocalBook(id: String, title: String, format: String, fileName: String) {
        LiteEngineHost.invoke(
            "openBook",
            mapOf("id" to id, "title" to title, "format" to format, "fileName" to fileName),
            onError = { msg -> Toast.makeText(this, getString(R.string.lite_open_error, msg), Toast.LENGTH_SHORT).show() }
        )
    }

    private fun confirmDeleteBook(id: String, title: String) {
        AlertDialog.Builder(this)
            .setTitle(getString(R.string.lite_delete_book))
            .setMessage(getString(R.string.lite_confirm_delete, title))
            .setPositiveButton(getString(R.string.lite_delete)) { _, _ ->
                LiteEngineHost.invoke("deleteBook", mapOf("id" to id),
                    onSuccess = { synced ->
                        loadLibrary()
                        if (synced != true) Toast.makeText(this, getString(R.string.lite_history_failed), Toast.LENGTH_LONG).show()
                    },
                    onError = { msg -> Toast.makeText(this, getString(R.string.lite_delete_error, msg), Toast.LENGTH_LONG).show() }
                )
            }
            .setNegativeButton(getString(R.string.lite_cancel), null)
            .show()
    }

    // =========================================================================
    // Sub-screen: Search Results & Book Detail
    // =========================================================================

    private fun buildResultsView(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
        }
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(8), dp(8), dp(8), dp(8))
        }
        topRow.addView(makeActionButton(getString(R.string.lite_back), primary = false) { onBackPressed() }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(64), dp(42))
        })
        resultsSearchInput = EditText(this).apply {
            hint = getString(R.string.lite_search_short)
            setHintTextColor(Color.DKGRAY)
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            isSingleLine = true
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            background = makeBorderedBox(Color.WHITE)
            setPadding(dp(10), dp(6), dp(10), dp(6))
            layoutParams = LinearLayout.LayoutParams(0, dp(42), 1f).apply {
                leftMargin = dp(6)
                rightMargin = dp(6)
            }
            setOnEditorActionListener { _, actionId, _ ->
                if (actionId == EditorInfo.IME_ACTION_SEARCH || actionId == EditorInfo.IME_ACTION_DONE) {
                    startSearch(text.toString(), fromScreen = previousScreen)
                    true
                } else false
            }
        }
        topRow.addView(resultsSearchInput)
        topRow.addView(makeActionButton(getString(R.string.lite_search), primary = true) {
            startSearch(resultsSearchInput.text.toString(), fromScreen = previousScreen)
        }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(64), dp(42))
        })
        root.addView(topRow)

        val chipScroll = HorizontalScrollView(this).apply {
            isHorizontalScrollBarEnabled = false
            setPadding(dp(8), dp(2), dp(8), dp(6))
        }
        resultsStatusChips = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        chipScroll.addView(resultsStatusChips)
        root.addView(chipScroll)
        root.addView(makeDivider())

        resultsListContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f)
        }
        root.addView(resultsListContainer)

        val (footer, prevBtn, label, nextBtn) = makePagerFooter(
            onPrev = { turnPage(-1) },
            onNext = { turnPage(1) }
        )
        resultsPrevBtn = prevBtn
        resultsPageLabel = label
        resultsNextBtn = nextBtn
        root.addView(footer)
        return root
    }

    private fun startSearch(raw: String, fromScreen: Screen) {
        val q = raw.trim()
        if (q.isEmpty()) return
        hideKeyboard()
        previousScreen = fromScreen
        currentQuery = q
        homeSearchInput.setText(q)
        resultsSearchInput.setText(q)
        searchBooks = emptyList()
        searchStatuses = emptyList()
        searchComplete = false
        selectedSourceFilter = null
        resultsPageIndex = 0
        currentScreen = Screen.RESULTS
        showScreen(resultsView, showBottomBar = false)
        renderResultsChips()
        renderResultsPage()

        LiteEngineHost.invoke(
            "search",
            mapOf("query" to q),
            onSuccess = { seq ->
                activeSearchSeq = (seq as? Number)?.toInt() ?: activeSearchSeq
            },
            onError = { msg ->
                searchComplete = true
                Toast.makeText(this, getString(R.string.lite_search_error, msg), Toast.LENGTH_SHORT).show()
                renderResultsPage()
            }
        )
    }

    private fun filteredSearchBooks(): List<Map<String, Any?>> {
        val filter = selectedSourceFilter ?: return searchBooks
        return searchBooks.filter { (it["source"]?.toString() ?: "") == filter }
    }

    private fun renderResultsChips() {
        resultsStatusChips.removeAllViews()
        resultsStatusChips.addView(makeChip(getString(R.string.lite_all, searchBooks.size), selectedSourceFilter == null) {
            selectedSourceFilter = null
            resultsPageIndex = 0
            renderResultsChips()
            renderResultsPage()
        })
        for (st in searchStatuses) {
            val name = st["name"]?.toString() ?: continue
            val phase = st["phase"]?.toString() ?: ""
            val count = (st["count"] as? Number)?.toInt() ?: 0
            val suffix = when (phase) {
                "searching" -> "…"
                "completed" -> " $count"
                "rateLimited" -> getString(R.string.lite_limited)
                "challengeRequired" -> getString(R.string.lite_verification)
                "failed" -> " ×"
                else -> ""
            }
            resultsStatusChips.addView(makeChip("$name$suffix", selectedSourceFilter == name) {
                selectedSourceFilter = name
                resultsPageIndex = 0
                renderResultsChips()
                renderResultsPage()
            })
        }
    }

    private fun renderResultsPage() {
        resultsListContainer.removeAllViews()
        val list = filteredSearchBooks()
        if (list.isEmpty()) {
            resultsListContainer.addView(makeEmptyText(if (!searchComplete) getString(R.string.lite_searching) else getString(R.string.lite_no_matches)))
            resultsPageLabel.text = getString(R.string.lite_first_page)
            resultsPrevBtn.isEnabled = false
            resultsNextBtn.isEnabled = false
            return
        }
        val perPage = resultsPerPage()
        val total = totalPages(list.size, perPage)
        resultsPageIndex = resultsPageIndex.coerceIn(0, total - 1)
        val start = resultsPageIndex * perPage
        val end = min(start + perPage, list.size)
        for (i in start until end) {
            val b = list[i]
            val title = b["title"]?.toString() ?: ""
            val author = b["author"]?.toString() ?: ""
            val source = b["source"]?.toString() ?: ""
            val info = b["info"]?.toString() ?: ""
            val sub = listOf(author, info).filter { it.isNotBlank() }.joinToString(" · ")
            resultsListContainer.addView(makeBookRow(title, sub, source) {
                openBookDetail(b)
            })
            resultsListContainer.addView(makeDivider())
        }
        resultsPageLabel.text = getString(R.string.lite_page, resultsPageIndex + 1, total)
        resultsPrevBtn.isEnabled = resultsPageIndex > 0
        resultsNextBtn.isEnabled = resultsPageIndex + 1 < total
    }

    private fun buildDetailView(): View {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
        }
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(8), dp(10), dp(8))
        }
        topRow.addView(makeActionButton(getString(R.string.lite_back), primary = false) { onBackPressed() }.apply {
            layoutParams = LinearLayout.LayoutParams(dp(70), dp(40))
        })
        topRow.addView(TextView(this).apply {
            text = getString(R.string.lite_detail)
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(12), 0, 0, 0)
        })
        root.addView(topRow)
        root.addView(makeDivider())

        val scroll = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f)
        }
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(20))
        }
        detailTitleView = TextView(this).apply {
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
            typeface = Typeface.DEFAULT_BOLD
        }
        detailMetaView = TextView(this).apply {
            setTextColor(Color.DKGRAY)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setPadding(0, dp(8), 0, dp(10))
        }
        detailStatusView = TextView(this).apply {
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(0, dp(4), 0, dp(10))
        }
        detailActionsContainer = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        detailDescView = TextView(this).apply {
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setLineSpacing(dp(4).toFloat(), 1f)
            setPadding(0, dp(14), 0, 0)
        }
        body.addView(detailTitleView)
        body.addView(detailMetaView)
        body.addView(detailStatusView)
        body.addView(detailActionsContainer)
        body.addView(detailDescView)
        scroll.addView(body)
        root.addView(scroll)
        return root
    }

    private fun openBookDetail(summary: Map<String, Any?>) {
        val link = summary["link"]?.toString() ?: ""
        val title = summary["title"]?.toString() ?: ""
        val author = summary["author"]?.toString() ?: ""
        currentDetailLink = link
        currentDetailSummary = summary
        currentDetailInfo = null
        currentScreen = Screen.DETAIL
        showScreen(detailView, showBottomBar = false)

        detailTitleView.text = title
        detailMetaView.text = author
        detailStatusView.text = getString(R.string.lite_loading_detail)
        detailDescView.text = ""
        detailActionsContainer.removeAllViews()

        LiteEngineHost.invoke(
            "getBookInfo",
            mapOf("link" to link),
            onSuccess = { res ->
                if (currentDetailLink != link) return@invoke
                @Suppress("UNCHECKED_CAST")
                val info = res as? Map<String, Any?> ?: emptyMap()
                currentDetailInfo = info
                renderDetailInfo(info)
            },
            onError = { msg ->
                if (currentDetailLink != link) return@invoke
                detailStatusView.text = getString(R.string.lite_detail_error, msg)
                detailActionsContainer.removeAllViews()
                detailActionsContainer.addView(makeActionButton(getString(R.string.lite_retry), primary = true) {
                    openBookDetail(summary)
                }.apply {
                    layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(44))
                })
            }
        )
    }

    private fun renderDetailInfo(info: Map<String, Any?>) {
        val title = info["title"]?.toString() ?: ""
        val author = (info["author"]?.toString() ?: "").ifBlank {
            currentDetailSummary["author"]?.toString() ?: ""
        }
        val rawPub = (info["publisher"]?.toString() ?: "").ifBlank {
            currentDetailSummary["publisher"]?.toString() ?: ""
        }
        val publisher = if (rawPub.trim().equals("unknown", ignoreCase = true)) "" else rawPub.trim()
        val source = currentDetailSummary["source"]?.toString() ?: ""
        val metaInfo = info["info"]?.toString() ?: ""
        val format = (info["format"]?.toString() ?: "epub").uppercase()
        val desc = info["description"]?.toString() ?: ""
        val link = info["link"]?.toString() ?: ""
        val isChapter = info["isChapterSource"] == true
        val isDownloaded = info["isDownloaded"] == true
        val md5 = info["md5"]?.toString() ?: ""
        val fileName = info["fileName"]?.toString() ?: ""

        detailTitleView.text = title
        detailMetaView.text = listOf(
            if (author.isNotBlank()) getString(R.string.lite_author, author) else "",
            getString(R.string.lite_publisher, publisher.ifBlank { getString(R.string.lite_unknown) }),
            if (source.isNotBlank()) getString(R.string.lite_source, source) else "",
            if (metaInfo.isNotBlank()) getString(R.string.lite_info, metaInfo) else getString(R.string.lite_format, format)
        ).filter { it.isNotBlank() }.joinToString("\n")
        detailDescView.text = desc

        val active = activeTasks.firstOrNull {
            val tid = it["id"]?.toString() ?: ""
            tid == md5 || tid.startsWith("${md5}_")
        }
        detailStatusView.text = when {
            active != null && active["status"] == "downloading" -> getString(R.string.lite_progress, active["progress"])
            active != null && active["status"] == "failed" -> getString(R.string.lite_download_error, active["error"])
            isDownloaded -> getString(R.string.lite_saved)
            else -> ""
        }

        detailActionsContainer.removeAllViews()
        if (isDownloaded) {
            detailActionsContainer.addView(makeActionButton(getString(R.string.lite_open_reader), primary = true) {
                openLocalBook(md5, title, format.lowercase(), fileName)
            }.apply { layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(46)) })
        } else if (isChapter) {
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            row.addView(makeActionButton(getString(R.string.lite_epub), primary = true) {
                triggerDownload(info, "epub")
            }.apply { layoutParams = LinearLayout.LayoutParams(0, dp(46), 1f) })
            row.addView(makeActionButton(getString(R.string.lite_txt), primary = false) {
                triggerDownload(info, "txt")
            }.apply { layoutParams = LinearLayout.LayoutParams(0, dp(46), 1f).apply { leftMargin = dp(8) } })
            detailActionsContainer.addView(row)
        } else {
            detailActionsContainer.addView(makeActionButton(getString(R.string.lite_download_format, format), primary = true) {
                triggerDownload(info, format.lowercase())
            }.apply { layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(46)) })
        }

        if (link.isNotBlank()) {
            detailActionsContainer.addView(makeActionButton(getString(R.string.lite_copy_link), primary = false) {
                val cm = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                cm.setPrimaryClip(ClipData.newPlainText("BookLink", link))
                Toast.makeText(this, getString(R.string.lite_copied), Toast.LENGTH_SHORT).show()
            }.apply {
                layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(42)).apply {
                    topMargin = dp(8)
                }
            })
        }
    }

    private fun triggerDownload(info: Map<String, Any?>, format: String) {
        val payload = HashMap(info)
        payload["format"] = format
        detailStatusView.text = getString(R.string.lite_queued)
        LiteEngineHost.invoke(
            "downloadBook",
            payload,
            onSuccess = { Toast.makeText(this, getString(R.string.lite_background), Toast.LENGTH_SHORT).show() },
            onError = { msg -> detailStatusView.text = getString(R.string.lite_download_start_error, msg) }
        )
    }

    // =========================================================================
    // Engine Events
    // =========================================================================

    private fun handleEngineEvent(payload: Map<String, Any?>) {
        when (payload["type"]?.toString()) {
            "login_waiting_mirrors" -> loginProgress?.setMessage(getString(R.string.lite_waiting_mirrors))
            "search_update" -> {
                val seq = (payload["seq"] as? Number)?.toInt() ?: 0
                if (seq != activeSearchSeq) return
                @Suppress("UNCHECKED_CAST")
                searchBooks = (payload["books"] as? List<Map<String, Any?>>) ?: emptyList()
                @Suppress("UNCHECKED_CAST")
                searchStatuses = (payload["statuses"] as? List<Map<String, Any?>>) ?: emptyList()
                searchComplete = payload["isComplete"] == true
                if (currentScreen == Screen.RESULTS) {
                    renderResultsChips()
                    renderResultsPage()
                }
            }
            "search_error" -> {
                val seq = (payload["seq"] as? Number)?.toInt() ?: 0
                if (seq != activeSearchSeq) return
                searchComplete = true
                if (currentScreen == Screen.RESULTS) renderResultsPage()
            }
            "downloads_update" -> {
                @Suppress("UNCHECKED_CAST")
                activeTasks = (payload["tasks"] as? List<Map<String, Any?>>) ?: emptyList()
                updateHomeLibraryBadge()
                val completedNow = activeTasks.any { it["status"] == "completed" }
                if (currentScreen == Screen.LIBRARY) {
                    if (completedNow) loadLibrary() else renderLibraryPage()
                } else if (currentScreen == Screen.DETAIL) {
                    val info = currentDetailInfo
                    if (info != null) {
                        val md5 = info["md5"]?.toString() ?: ""
                        val task = activeTasks.firstOrNull {
                            val tid = it["id"]?.toString() ?: ""
                            tid == md5 || tid.startsWith("${md5}_")
                        }
                        if (task != null) {
                            when (task["status"]?.toString()) {
                                "completed" -> {
                                    val updated = HashMap(info)
                                    updated["isDownloaded"] = true
                                    currentDetailInfo = updated
                                    renderDetailInfo(updated)
                                }
                                "failed" -> detailStatusView.text = getString(R.string.lite_download_error, task["error"])
                                else -> detailStatusView.text = getString(R.string.lite_progress, task["progress"])
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // Reusable E-Ink View Builders
    // =========================================================================

    private fun makeBookRow(title: String, subtitle: String, badge: String?, onClick: () -> Unit): View {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = makeListItemBg()
            setPadding(dp(14), dp(10), dp(14), dp(10))
            setOnClickListener { onClick() }
        }
        row.addView(TextView(this).apply {
            text = title
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            maxLines = 2
            ellipsize = TextUtils.TruncateAt.END
        })
        val subText = listOfNotNull(
            badge?.takeIf { it.isNotBlank() }?.let { "[$it]" },
            subtitle.takeIf { it.isNotBlank() }
        ).joinToString(" ")
        if (subText.isNotBlank()) {
            row.addView(TextView(this).apply {
                text = subText
                setTextColor(Color.DKGRAY)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                maxLines = 1
                ellipsize = TextUtils.TruncateAt.END
                setPadding(0, dp(3), 0, 0)
            })
        }
        return row
    }

    private fun makeChip(label: String, selected: Boolean, onClick: () -> Unit): TextView {
        return TextView(this).apply {
            text = label
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = if (selected) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            setTextColor(if (selected) Color.WHITE else Color.BLACK)
            background = makeButtonBg(selected = selected, bordered = true)
            setPadding(dp(10), dp(6), dp(10), dp(6))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            ).apply { rightMargin = dp(6) }
            setOnClickListener { onClick() }
        }
    }

    private fun makeActionButton(label: String, primary: Boolean, onClick: () -> Unit): TextView {
        return TextView(this).apply {
            text = label
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(if (primary) Color.WHITE else Color.BLACK)
            background = makeButtonBg(selected = primary, bordered = true)
            setOnClickListener { onClick() }
        }
    }

    private data class PagerViews(
        val container: LinearLayout,
        val prev: TextView,
        val label: TextView,
        val next: TextView
    )

    private fun makePagerFooter(onPrev: () -> Unit, onNext: () -> Unit): PagerViews {
        val wrapper = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
        }
        wrapper.addView(makeDivider())
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(6), dp(12), dp(6))
        }
        val prevBtn = makeActionButton(getString(R.string.lite_previous), primary = false, onClick = onPrev).apply {
            layoutParams = LinearLayout.LayoutParams(dp(92), dp(40))
        }
        val pageLabel = TextView(this).apply {
            text = getString(R.string.lite_first_page)
            gravity = Gravity.CENTER
            setTextColor(Color.BLACK)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = Typeface.DEFAULT_BOLD
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }
        val nextBtn = makeActionButton(getString(R.string.lite_next), primary = false, onClick = onNext).apply {
            layoutParams = LinearLayout.LayoutParams(dp(92), dp(40))
        }
        row.addView(prevBtn)
        row.addView(pageLabel)
        row.addView(nextBtn)
        wrapper.addView(row)
        return PagerViews(wrapper, prevBtn, pageLabel, nextBtn)
    }

    private fun makeEmptyText(message: String): TextView {
        return TextView(this).apply {
            text = message
            gravity = Gravity.CENTER
            setTextColor(Color.DKGRAY)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            setPadding(dp(20), dp(40), dp(20), dp(40))
        }
    }

    private fun makeDivider(): View {
        return View(this).apply {
            setBackgroundColor(Color.BLACK)
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(1))
        }
    }

    private fun makeBorderedBox(fillColor: Int): GradientDrawable {
        return GradientDrawable().apply {
            setColor(fillColor)
            setStroke(dp(1), Color.BLACK)
        }
    }

    private fun makeListItemBg(): StateListDrawable {
        return StateListDrawable().apply {
            addState(intArrayOf(android.R.attr.state_pressed), makeBorderedBox(Color.parseColor("#CCCCCC")).apply { setStroke(0, Color.TRANSPARENT) })
            addState(intArrayOf(), makeBorderedBox(Color.WHITE).apply { setStroke(0, Color.TRANSPARENT) })
        }
    }

    private fun makeButtonBg(selected: Boolean, bordered: Boolean): StateListDrawable {
        val normalColor = if (selected) Color.BLACK else Color.WHITE
        val pressedColor = if (selected) Color.DKGRAY else Color.parseColor("#CCCCCC")
        val normal = GradientDrawable().apply {
            setColor(normalColor)
            if (bordered) setStroke(dp(1), Color.BLACK)
        }
        val pressed = GradientDrawable().apply {
            setColor(pressedColor)
            if (bordered) setStroke(dp(1), Color.BLACK)
        }
        val disabled = GradientDrawable().apply {
            setColor(Color.parseColor("#F2F2F2"))
            if (bordered) setStroke(dp(1), Color.GRAY)
        }
        return StateListDrawable().apply {
            addState(intArrayOf(-android.R.attr.state_enabled), disabled)
            addState(intArrayOf(android.R.attr.state_pressed), pressed)
            addState(intArrayOf(), normal)
        }
    }

    private fun dp(value: Int): Int {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            resources.displayMetrics
        ).toInt()
    }

    private fun homePerPage(): Int {
        val screenDp = resources.displayMetrics.heightPixels / resources.displayMetrics.density
        return max(4, ((screenDp - 190) / 62).toInt())
    }

    private fun libraryPerPage(): Int {
        val screenDp = resources.displayMetrics.heightPixels / resources.displayMetrics.density
        return max(4, ((screenDp - 210) / 68).toInt())
    }

    private fun resultsPerPage(): Int {
        val screenDp = resources.displayMetrics.heightPixels / resources.displayMetrics.density
        return max(4, ((screenDp - 190) / 68).toInt())
    }

    private fun totalPages(count: Int, perPage: Int): Int {
        if (count <= 0) return 1
        return max(1, ceil(count.toDouble() / perPage.toDouble()).toInt())
    }

    private fun hideKeyboard() {
        val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
        currentFocus?.windowToken?.let { imm?.hideSoftInputFromWindow(it, 0) }
    }
}
