package com.tongfei11.bookfinder

import android.app.Activity
import android.app.ActivityManager
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.Log
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.lang.ref.WeakReference
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Hosts a single headless [FlutterEngine] with NO [FlutterView] attached.
 *
 * Because no OpenGL/SurfaceView is ever created, GPU-less devices (SwiftShader
 * on KPW3/Kobo/Nook) never invoke 3D software rasterization while still
 * reusing 100% of BookFinder's Dart search, detail, download, and DB logic.
 */
object LiteEngineHost {
    private const val TAG = "LiteEngineHost"
    private const val LITE_CHANNEL = "bookfinder/lite"
    private const val PLATFORM_CHANNEL = "bookfinder/platform"
    private const val READERS_CHANNEL = "openlib/readers"
    private const val KEYSTORE_PROVIDER = "AndroidKeyStore"
    private const val KEY_ALIAS = "bookfinder_creds_v1"
    private const val PREFS_NAME = "bookfinder_secure_prefs"
    private const val AES_GCM = "AES/GCM/NoPadding"

    private val mainHandler = Handler(Looper.getMainLooper())
    private var engine: FlutterEngine? = null
    private var liteChannel: MethodChannel? = null
    private var activeActivityRef: WeakReference<Activity>? = null
    private var eventListener: ((Map<String, Any?>) -> Unit)? = null
    @Volatile
    private var dartReady: Boolean = false
    private val pendingReadyCallbacks = mutableListOf<() -> Unit>()

    fun attachActivity(activity: Activity) {
        activeActivityRef = WeakReference(activity)
        ensureStarted(activity.applicationContext)
    }

    fun detachActivity(activity: Activity) {
        if (activeActivityRef?.get() === activity) {
            activeActivityRef = null
        }
    }

    fun setEventListener(listener: ((Map<String, Any?>) -> Unit)?) {
        eventListener = listener
    }

    fun isReady(): Boolean = dartReady

    fun whenReady(callback: () -> Unit) {
        mainHandler.post {
            if (dartReady) {
                callback()
            } else {
                pendingReadyCallbacks.add(callback)
            }
        }
    }

    @Synchronized
    fun ensureStarted(appContext: Context) {
        if (engine != null) return
        val ctx = appContext.applicationContext
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(ctx)
        loader.ensureInitializationComplete(ctx, null)

        val newEngine = FlutterEngine(ctx)
        registerPlatformChannels(ctx, newEngine)

        val channel = MethodChannel(newEngine.dartExecutor.binaryMessenger, LITE_CHANNEL)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "ready" -> {
                    Log.i(TAG, "Dart liteMain ready!")
                    dartReady = true
                    mainHandler.post {
                        val copy = pendingReadyCallbacks.toList()
                        pendingReadyCallbacks.clear()
                        copy.forEach { it() }
                    }
                    result.success(true)
                }
                "event" -> {
                    @Suppress("UNCHECKED_CAST")
                    val payload = call.arguments as? Map<String, Any?>
                    if (payload != null) {
                        mainHandler.post {
                            eventListener?.invoke(payload)
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        liteChannel = channel
        engine = newEngine

        val entrypoint = DartExecutor.DartEntrypoint(
            loader.findAppBundlePath(),
            "liteMain"
        )
        Log.i(TAG, "Starting headless FlutterEngine at entrypoint liteMain")
        newEngine.dartExecutor.executeDartEntrypoint(entrypoint)
    }

    fun invoke(
        method: String,
        arguments: Any? = null,
        onSuccess: (Any?) -> Unit = {},
        onError: (String) -> Unit = {}
    ) {
        whenReady {
            val ch = liteChannel
            if (ch == null) {
                onError("Engine not initialized")
                return@whenReady
            }
            ch.invokeMethod(method, arguments, object : MethodChannel.Result {
                override fun success(result: Any?) {
                    onSuccess(result)
                }

                override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                    onError(errorMessage ?: errorCode)
                }

                override fun notImplemented() {
                    onError("Method not implemented: $method")
                }
            })
        }
    }

    private fun registerPlatformChannels(ctx: Context, flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, READERS_CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    val mime = call.argument<String>("mimeType")
                    require(!mime.isNullOrBlank()) { "A MIME type is required." }
                    when (call.method) {
                        "readers" -> result.success(readers(ctx, mime))
                        "open" -> {
                            val rawPath = call.argument<String>("path") ?: ""
                            val reader = call.argument<String>("reader") ?: "ask"
                            openExternalReader(ctx, rawPath, mime, reader)
                            result.success(null)
                        }
                        "decodeCharset" -> {
                            val bytes = call.argument<ByteArray>("bytes")
                            val charsetName = call.argument<String>("charset") ?: "GB18030"
                            if (bytes == null) {
                                result.success("")
                            } else {
                                try {
                                    result.success(String(bytes, java.nio.charset.Charset.forName(charsetName)))
                                } catch (_: Exception) {
                                    result.success(String(bytes, Charsets.UTF_8))
                                }
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("reader_unavailable", e.message, null)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PLATFORM_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getTotalRamBytes" -> {
                        try {
                            val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                            val memInfo = ActivityManager.MemoryInfo()
                            am.getMemoryInfo(memInfo)
                            result.success(memInfo.totalMem)
                        } catch (e: Exception) {
                            result.error("ram_query_failed", e.message, null)
                        }
                    }
                    "getAndroidSdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "decodeCharset" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val charsetName = call.argument<String>("charset") ?: "GB18030"
                        if (bytes == null) {
                            result.success("")
                        } else {
                            try {
                                result.success(String(bytes, java.nio.charset.Charset.forName(charsetName)))
                            } catch (_: Exception) {
                                result.success(String(bytes, Charsets.UTF_8))
                            }
                        }
                    }
                    "openUrl" -> {
                        val rawUrl = call.argument<String>("url")
                        val uri = if (!rawUrl.isNullOrBlank()) runCatching { Uri.parse(rawUrl) }.getOrNull() else null
                        if (uri == null) {
                            result.success(false)
                        } else {
                            try {
                                val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                (activeActivityRef?.get() ?: ctx).startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    "secureWrite" -> {
                        val key = call.argument<String>("key")
                        val value = call.argument<String>("value")
                        if (key.isNullOrBlank() || value == null) {
                            result.success(false)
                        } else {
                            result.success(runCatching { writeEncryptedPref(ctx, key, value); true }.getOrDefault(false))
                        }
                    }
                    "secureRead" -> {
                        val key = call.argument<String>("key")
                        result.success(if (key.isNullOrBlank()) null else runCatching { readEncryptedPref(ctx, key) }.getOrNull())
                    }
                    "secureDelete" -> {
                        val key = call.argument<String>("key")
                        if (!key.isNullOrBlank()) {
                            ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit().remove(key).apply()
                        }
                        result.success(true)
                    }
                    "ensureDownloadsFolder" -> {
                        val folderName = call.argument<String>("folderName") ?: "BookFinder"
                        try {
                            val downloadsDir = Environment.getExternalStoragePublicDirectory(
                                Environment.DIRECTORY_DOWNLOADS
                            )
                            val targetDir = File(downloadsDir, folderName)
                            if (!targetDir.exists()) targetDir.mkdirs()
                            if (targetDir.exists() && targetDir.isDirectory && targetDir.canWrite()) {
                                result.success(targetDir.absolutePath)
                            } else {
                                result.success(null)
                            }
                        } catch (_: Exception) {
                            result.success(null)
                        }
                    }
                    "existsSafDocument" -> {
                        val docUriStr = call.argument<String>("docUri")
                        val exists = if (docUriStr.isNullOrBlank()) false else runCatching {
                            ctx.contentResolver.query(
                                Uri.parse(docUriStr),
                                arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID),
                                null, null, null
                            )?.use { it.moveToFirst() } == true
                        }.getOrDefault(false)
                        result.success(exists)
                    }
                    "deleteSafDocument" -> {
                        val docUriStr = call.argument<String>("docUri")
                        val ok = if (docUriStr.isNullOrBlank()) false else runCatching {
                            DocumentsContract.deleteDocument(ctx.contentResolver, Uri.parse(docUriStr))
                        }.getOrDefault(false)
                        result.success(ok)
                    }
                    "readSafTextFile" -> result.success(null)
                    "writeSafTextFile" -> result.success(false)
                    "listSafBooks" -> result.success(emptyList<Map<String, String>>())
                    "copyFileToSaf" -> result.success(null)
                    "pickSafDirectory" -> result.success(null)
                    "shareFile" -> {
                        val path = call.argument<String>("path")
                        val mimeType = call.argument<String>("mimeType") ?: "text/plain"
                        val file = if (!path.isNullOrEmpty()) File(path) else null
                        if (file == null || !file.isFile) {
                            result.success(false)
                        } else {
                            try {
                                val uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.fileprovider", file)
                                val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                    type = mimeType
                                    putExtra(Intent.EXTRA_STREAM, uri)
                                    clipData = ClipData.newRawUri("Share", uri)
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                (activeActivityRef?.get() ?: ctx).startActivity(
                                    Intent.createChooser(shareIntent, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                )
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openExternalReader(ctx: Context, rawPath: String, requestedMime: String, reader: String) {
        val uri: Uri = if (rawPath.startsWith("content://")) {
            Uri.parse(rawPath)
        } else {
            val file = File(rawPath)
            require(file.exists() && file.isFile) { "File not found: $rawPath" }
            FileProvider.getUriForFile(ctx, "${ctx.packageName}.fileprovider", file)
        }
        val ext = rawPath.substringAfterLast('.', "").lowercase()
        val mime = if (requestedMime.isNotBlank() && requestedMime != "*/*") {
            requestedMime
        } else {
            MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "*/*"
        }
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mime)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (reader.isNotBlank() && reader != "ask") {
                setPackage(reader)
            }
        }
        val host = activeActivityRef?.get() ?: ctx
        try {
            if (reader == "ask" || reader.isBlank()) {
                host.startActivity(Intent.createChooser(intent, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } else {
                host.startActivity(intent)
            }
        } catch (_: Exception) {
            val fallback = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "*/*")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            host.startActivity(Intent.createChooser(fallback, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }

    private fun readers(ctx: Context, mime: String): List<Map<String, String>> {
        val probe = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(Uri.parse("content://${ctx.packageName}.fileprovider/probe"), mime)
        }
        val resolved = ctx.packageManager.queryIntentActivities(probe, PackageManager.MATCH_DEFAULT_ONLY)
        val seen = linkedMapOf<String, String>()
        for (info in resolved) {
            val pkg = info.activityInfo?.packageName ?: continue
            if (pkg == ctx.packageName || seen.containsKey(pkg)) continue
            val label = info.loadLabel(ctx.packageManager)?.toString()?.trim()
            seen[pkg] = if (label.isNullOrEmpty()) pkg else label
        }
        return seen.entries.map { mapOf("id" to it.key, "label" to it.value) }
    }

    private fun getOrCreateSecretKey(): SecretKey {
        val ks = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }
        val existing = ks.getKey(KEY_ALIAS, null) as? SecretKey
        if (existing != null) return existing
        val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE_PROVIDER)
        gen.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build()
        )
        return gen.generateKey()
    }

    private fun writeEncryptedPref(ctx: Context, key: String, plainText: String) {
        val cipher = Cipher.getInstance(AES_GCM)
        cipher.init(Cipher.ENCRYPT_MODE, getOrCreateSecretKey())
        val iv = cipher.iv
        val ct = cipher.doFinal(plainText.toByteArray(Charsets.UTF_8))
        val encoded = Base64.encodeToString(iv, Base64.NO_WRAP) + ":" +
            Base64.encodeToString(ct, Base64.NO_WRAP)
        ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit().putString(key, encoded).apply()
    }

    private fun readEncryptedPref(ctx: Context, key: String): String? {
        val stored = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).getString(key, null) ?: return null
        val parts = stored.split(":", limit = 2)
        if (parts.size != 2) return null
        val iv = Base64.decode(parts[0], Base64.NO_WRAP)
        val ct = Base64.decode(parts[1], Base64.NO_WRAP)
        val cipher = Cipher.getInstance(AES_GCM)
        cipher.init(Cipher.DECRYPT_MODE, getOrCreateSecretKey(), GCMParameterSpec(128, iv))
        return String(cipher.doFinal(ct), Charsets.UTF_8)
    }
}
