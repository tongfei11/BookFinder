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
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    companion object {
        private const val READERS_CHANNEL = "openlib/readers"
        private const val PLATFORM_CHANNEL = "bookfinder/platform"
        private const val REQUEST_CODE_SAF_TREE = 41001
        private const val KEYSTORE_PROVIDER = "AndroidKeyStore"
        private const val KEY_ALIAS = "bookfinder_creds_v1"
        private const val PREFS_NAME = "bookfinder_secure_prefs"
        private const val AES_GCM = "AES/GCM/NoPadding"
        private val BOOK_EXTENSIONS = setOf(
            "epub", "pdf", "mobi", "azw", "azw3", "fb2", "djvu", "cbr", "cbz"
        )
    }

    private var pendingSafResult: MethodChannel.Result? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, READERS_CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    val mime = call.argument<String>("mimeType")
                    require(!mime.isNullOrBlank()) { "A MIME type is required." }
                    when (call.method) {
                        "readers" -> result.success(readers(mime))
                        "open" -> {
                            val rawPath = call.argument<String>("path") ?: ""
                            val reader = call.argument<String>("reader") ?: "ask"
                            openExternalReader(rawPath, mime, reader)
                            result.success(null)
                        }
                        "decodeCharset" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val charsetName = call.argument<String>("charset") ?: "GB18030"
                        if (bytes == null) {
                            result.success("")
                        } else {
                            try {
                                val cs = java.nio.charset.Charset.forName(charsetName)
                                result.success(String(bytes, cs))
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
                            val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                            val memInfo = ActivityManager.MemoryInfo()
                            am.getMemoryInfo(memInfo)
                            result.success(memInfo.totalMem)
                        } catch (e: Exception) {
                            result.error("ram_query_failed", e.message, null)
                        }
                    }

                    "getAndroidSdkInt" -> {
                        result.success(Build.VERSION.SDK_INT)
                    }

                    "openLiteMode" -> {
                        LiteModePrefs.setUiMode(this, LiteModePrefs.MODE_LITE)
                        LiteModePrefs.setLiteOnboardingDone(this, true)
                        val intent = Intent(this, LiteActivity::class.java).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION)
                        }
                        startActivity(intent)
                        overridePendingTransition(0, 0)
                        finish()
                        result.success(true)
                    }

                    "openUrl" -> {
                        val rawUrl = call.argument<String>("url")
                        val uri = if (!rawUrl.isNullOrBlank()) runCatching { Uri.parse(rawUrl) }.getOrNull() else null
                        val scheme = uri?.scheme?.lowercase()
                        if (uri == null || (scheme != "http" && scheme != "https")) {
                            result.success(false)
                        } else {
                            try {
                                startActivity(Intent(Intent.ACTION_VIEW, uri))
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }

                    "shareFile" -> {
                        val path = call.argument<String>("path")
                        val mimeType = call.argument<String>("mimeType") ?: "text/plain"
                        val subject = call.argument<String>("subject")
                        val text = call.argument<String>("text")
                        val file = if (!path.isNullOrEmpty()) File(path) else null
                        if (file == null || !file.isFile) {
                            result.error("share_failed", "File not found", null)
                        } else {
                            try {
                                val uri = FileProvider.getUriForFile(
                                    this,
                                    "$packageName.fileprovider",
                                    file
                                )
                                val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                    type = mimeType
                                    putExtra(Intent.EXTRA_STREAM, uri)
                                    if (!subject.isNullOrEmpty()) {
                                        putExtra(Intent.EXTRA_SUBJECT, subject)
                                    }
                                    if (!text.isNullOrEmpty()) {
                                        putExtra(Intent.EXTRA_TEXT, text)
                                    }
                                    clipData = ClipData.newRawUri("Share", uri)
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                                startActivity(Intent.createChooser(shareIntent, null))
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("share_failed", e.message, null)
                            }
                        }
                    }

                    "secureWrite" -> {
                        val key = call.argument<String>("key")
                        val value = call.argument<String>("value")
                        if (key.isNullOrEmpty() || value == null) {
                            result.error("invalid_args", "key and value are required", null)
                        } else {
                            try {
                                writeEncryptedPref(key, value)
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("keystore_write_failed", e.message, null)
                            }
                        }
                    }

                    "secureRead" -> {
                        val key = call.argument<String>("key")
                        if (key.isNullOrEmpty()) {
                            result.success(null)
                        } else {
                            try {
                                result.success(readEncryptedPref(key))
                            } catch (e: Exception) {
                                result.success(null)
                            }
                        }
                    }

                    "secureDelete" -> {
                        val key = call.argument<String>("key")
                        if (!key.isNullOrEmpty()) {
                            getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                                .edit()
                                .remove(key)
                                .apply()
                        }
                        result.success(true)
                    }

                    "pickSafDirectory" -> {
                        if (pendingSafResult != null) {
                            result.error("in_progress", "SAF picker already active", null)
                            return@setMethodCallHandler
                        }
                        pendingSafResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                            )
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                putExtra(
                                    DocumentsContract.EXTRA_INITIAL_URI,
                                    Uri.parse("content://com.android.externalstorage.documents/document/primary:Download")
                                )
                            }
                        }
                        try {
                            startActivityForResult(intent, REQUEST_CODE_SAF_TREE)
                        } catch (e: Exception) {
                            pendingSafResult = null
                            result.error("saf_unavailable", e.message, null)
                        }
                    }

                    "ensureDownloadsFolder" -> {
                        val rawName = (call.argument<String>("folderName") ?: "BookFinder").trim()
                        val safeName = if (
                            rawName.isEmpty() ||
                            rawName.contains("/") ||
                            rawName.contains("\\") ||
                            rawName.contains("..")
                        ) {
                            "BookFinder"
                        } else {
                            rawName
                        }
                        Thread {
                            val resolvedPath = try {
                                @Suppress("DEPRECATION")
                                val downloadsDir = Environment.getExternalStoragePublicDirectory(
                                    Environment.DIRECTORY_DOWNLOADS
                                )
                                val targetDir = File(downloadsDir, safeName)
                                if (!targetDir.exists()) {
                                    targetDir.mkdirs()
                                }
                                if (targetDir.exists() && targetDir.isDirectory) {
                                    val probe = File(targetDir, ".bookfinder_write_probe")
                                    val writable = try {
                                        if (probe.exists()) probe.delete()
                                        val created = probe.createNewFile()
                                        if (created) probe.delete()
                                        created
                                    } catch (_: Exception) {
                                        false
                                    }
                                    if (writable) targetDir.absolutePath else null
                                } else {
                                    null
                                }
                            } catch (_: Exception) {
                                null
                            }
                            mainHandler.post { result.success(resolvedPath) }
                        }.start()
                    }

                    "copyFileToSaf" -> {
                        val treeUri = call.argument<String>("treeUri")
                        val fileName = call.argument<String>("fileName")
                        val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                        val sourcePath = call.argument<String>("sourcePath")
                        if (treeUri.isNullOrEmpty() || fileName.isNullOrEmpty() || sourcePath.isNullOrEmpty()) {
                            result.error("invalid_args", "treeUri, fileName, sourcePath required", null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            try {
                                val docUri = copyFileToSafTree(treeUri, fileName, mimeType, sourcePath)
                                mainHandler.post { result.success(docUri) }
                            } catch (e: Exception) {
                                mainHandler.post { result.error("saf_write_failed", e.message, null) }
                            }
                        }.start()
                    }

                    "deleteSafDocument" -> {
                        val docUri = call.argument<String>("docUri")
                        if (docUri.isNullOrEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        Thread {
                            try {
                                val deleted = DocumentsContract.deleteDocument(
                                    contentResolver,
                                    Uri.parse(docUri)
                                )
                                mainHandler.post { result.success(deleted) }
                            } catch (e: Exception) {
                                mainHandler.post { result.success(false) }
                            }
                        }.start()
                    }

                    "existsSafDocument" -> {
                        val docUri = call.argument<String>("docUri")
                        if (docUri.isNullOrEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        Thread {
                            val exists = try {
                                contentResolver.query(
                                    Uri.parse(docUri),
                                    arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID),
                                    null,
                                    null,
                                    null
                                )?.use { cursor -> cursor.moveToFirst() } ?: false
                            } catch (_: Exception) {
                                false
                            }
                            mainHandler.post { result.success(exists) }
                        }.start()
                    }

                    "listSafBooks" -> {
                        val treeUri = call.argument<String>("treeUri")
                        if (treeUri.isNullOrEmpty()) {
                            result.success(emptyList<Map<String, String>>())
                            return@setMethodCallHandler
                        }
                        Thread {
                            try {
                                val items = listSafTreeBooks(treeUri)
                                mainHandler.post { result.success(items) }
                            } catch (e: Exception) {
                                mainHandler.post {
                                    result.error("saf_list_failed", e.message, null)
                                }
                            }
                        }.start()
                    }

                    "writeSafTextFile" -> {
                        val treeUri = call.argument<String>("treeUri")
                        val fileName = call.argument<String>("fileName")
                        val content = call.argument<String>("content")
                        if (treeUri.isNullOrEmpty() || fileName.isNullOrEmpty() || content == null) {
                            result.error("invalid_args", "treeUri, fileName, content required", null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            try {
                                val ok = writeSafTreeTextFile(treeUri, fileName, content)
                                mainHandler.post { result.success(ok) }
                            } catch (e: Exception) {
                                mainHandler.post { result.success(false) }
                            }
                        }.start()
                    }

                    "readSafTextFile" -> {
                        val treeUri = call.argument<String>("treeUri")
                        val fileName = call.argument<String>("fileName")
                        if (treeUri.isNullOrEmpty() || fileName.isNullOrEmpty()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            try {
                                val text = readSafTreeTextFile(treeUri, fileName)
                                mainHandler.post { result.success(text) }
                            } catch (_: Exception) {
                                mainHandler.post { result.success(null) }
                            }
                        }.start()
                    }

                    "decodeCharset" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val charsetName = call.argument<String>("charset") ?: "GB18030"
                        if (bytes == null) {
                            result.success("")
                        } else {
                            try {
                                val cs = java.nio.charset.Charset.forName(charsetName)
                                result.success(String(bytes, cs))
                            } catch (_: Exception) {
                                result.success(String(bytes, Charsets.UTF_8))
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_CODE_SAF_TREE) {
            val callback = pendingSafResult
            pendingSafResult = null
            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                val treeUri = data.data!!
                try {
                    contentResolver.takePersistableUriPermission(
                        treeUri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                    )
                } catch (_: SecurityException) {
                    // Best-effort persistable grant; URI remains usable for the current grant.
                }
                callback?.success(treeUri.toString())
            } else {
                callback?.success(null)
            }
        }
    }

    private fun getOrCreateSecretKey(): SecretKey {
        val keyStore = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }
        val existing = keyStore.getKey(KEY_ALIAS, null)
        if (existing is SecretKey) return existing

        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE_PROVIDER)
        val spec = KeyGenParameterSpec.Builder(
            KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        generator.init(spec)
        return generator.generateKey()
    }

    private fun writeEncryptedPref(key: String, plainText: String) {
        val secretKey = getOrCreateSecretKey()
        val cipher = Cipher.getInstance(AES_GCM)
        cipher.init(Cipher.ENCRYPT_MODE, secretKey)
        val iv = cipher.iv
        val cipherBytes = cipher.doFinal(plainText.toByteArray(Charsets.UTF_8))
        val payload = ByteArray(1 + iv.size + cipherBytes.size)
        payload[0] = iv.size.toByte()
        System.arraycopy(iv, 0, payload, 1, iv.size)
        System.arraycopy(cipherBytes, 0, payload, 1 + iv.size, cipherBytes.size)
        val encoded = Base64.encodeToString(payload, Base64.NO_WRAP)
        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(key, encoded)
            .apply()
    }

    private fun readEncryptedPref(key: String): String? {
        val encoded = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).getString(key, null)
            ?: return null
        val payload = Base64.decode(encoded, Base64.NO_WRAP)
        if (payload.isEmpty()) return null
        val ivLen = payload[0].toInt() and 0xFF
        if (ivLen <= 0 || 1 + ivLen >= payload.size) return null
        val iv = payload.copyOfRange(1, 1 + ivLen)
        val cipherBytes = payload.copyOfRange(1 + ivLen, payload.size)
        val secretKey = getOrCreateSecretKey()
        val cipher = Cipher.getInstance(AES_GCM)
        cipher.init(Cipher.DECRYPT_MODE, secretKey, GCMParameterSpec(128, iv))
        return String(cipher.doFinal(cipherBytes), Charsets.UTF_8)
    }

    private fun queryDisplayName(uri: Uri): String? {
        if (uri.scheme != "content") {
            return uri.lastPathSegment
        }
        return try {
            contentResolver.query(
                uri,
                arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
                null,
                null,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getString(0) else null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun mimeForBookExtension(ext: String): String? = when (ext.lowercase()) {
        "epub" -> "application/epub+zip"
        "pdf" -> "application/pdf"
        "mobi", "prc", "azw", "azw3" -> "application/x-mobipocket-ebook"
        "fb2" -> "application/x-fictionbook+xml"
        "djvu" -> "image/vnd.djvu"
        "txt" -> "text/plain"
        "cbz" -> "application/vnd.comicbook+zip"
        "cbr" -> "application/vnd.comicbook-rar"
        else -> MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext.lowercase())
    }

    @Suppress("DEPRECATION")
    private fun openExternalReader(rawPath: String, requestedMime: String, reader: String) {
        val uri: Uri = if (rawPath.startsWith("content://")) {
            Uri.parse(rawPath)
        } else {
            val file = File(rawPath)
            require(file.isFile) { "The book file could not be found." }
            // The app already declares this FileProvider with
            // the same roots, so do not depend on the private
            // authority owned by the open_file plugin.
            FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file
            )
        }

        var effectiveMime = requestedMime
        if (effectiveMime.isBlank() ||
            effectiveMime == "*/*" ||
            effectiveMime == "application/octet-stream"
        ) {
            val resolvedType = runCatching { contentResolver.getType(uri) }.getOrNull()
            if (!resolvedType.isNullOrBlank() &&
                resolvedType != "*/*" &&
                resolvedType != "application/octet-stream" &&
                resolvedType != "application/x-bookfinder-ebook"
            ) {
                effectiveMime = resolvedType
            } else {
                val displayName = queryDisplayName(uri) ?: rawPath
                val ext = displayName.substringAfterLast('.', "").lowercase()
                val inferred = if (ext.isNotEmpty()) mimeForBookExtension(ext) else null
                effectiveMime = if (!inferred.isNullOrBlank()) inferred else "*/*"
            }
        }

        fun buildViewIntent(targetMime: String, targetPackage: String?): Intent {
            return Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, targetMime)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                clipData = ClipData.newRawUri("Book", uri)
                if (!targetPackage.isNullOrBlank() && targetPackage != "ask") {
                    setPackage(targetPackage)
                }
            }
        }

        if (reader != "ask") {
            try {
                startActivity(buildViewIntent(effectiveMime, reader))
                return
            } catch (_: Exception) {
                // Saved reader may have been uninstalled or refused this MIME; fall back to chooser.
            }
        }

        var chooserBase = buildViewIntent(effectiveMime, null)
        val matches = packageManager.queryIntentActivities(
            chooserBase,
            PackageManager.MATCH_DEFAULT_ONLY
        ).filter { it.activityInfo.packageName != packageName }
        if (matches.isEmpty() && effectiveMime != "*/*") {
            chooserBase = buildViewIntent("*/*", null)
        }
        startActivity(Intent.createChooser(chooserBase, null))
    }

    private fun copyFileToSafTree(
        treeUriStr: String,
        fileName: String,
        mimeType: String,
        sourcePath: String
    ): String {
        val treeUri = Uri.parse(treeUriStr)
        val parentDocUri = DocumentsContract.buildDocumentUriUsingTree(
            treeUri,
            DocumentsContract.getTreeDocumentId(treeUri)
        )
        val ext = fileName.substringAfterLast('.', "").lowercase()
        val systemMappedMime =
            if (ext.isNotEmpty()) MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) else null
        // Passing application/octet-stream to SAF causes Android 10+ to append `.bin`.
        // Use the system MimeTypeMap value when known or an unregistered custom MIME so
        // the e-book filename extension (`.epub`, `.mobi`, `.azw3`, etc.) is preserved.
        val effectiveCreateMime = when {
            ext.isEmpty() -> mimeType
            systemMappedMime != null -> systemMappedMime
            else -> "application/x-bookfinder-ebook"
        }
        val createdUri = DocumentsContract.createDocument(
            contentResolver,
            parentDocUri,
            effectiveCreateMime,
            fileName
        ) ?: throw IllegalStateException("Could not create document in selected folder")

        try {
            contentResolver.openOutputStream(createdUri, "w")?.use { output ->
                File(sourcePath).inputStream().use { input ->
                    input.copyTo(output)
                }
                output.flush()
            } ?: throw IllegalStateException("Could not open SAF output stream")
        } catch (e: Exception) {
            runCatching { DocumentsContract.deleteDocument(contentResolver, createdUri) }
            throw e
        }

        var finalUri = createdUri
        if (ext.isNotEmpty()) {
            val actualName = queryDisplayName(createdUri)
            if (!actualName.isNullOrBlank() && !actualName.endsWith(".$ext", ignoreCase = true)) {
                val renamedUri = runCatching {
                    DocumentsContract.renameDocument(contentResolver, createdUri, fileName)
                }.getOrNull()
                if (renamedUri != null) {
                    finalUri = renamedUri
                }
            }
        }

        return finalUri.toString()
    }

    private fun findSafChildByName(treeUri: Uri, fileName: String): Uri? {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(
            treeUri,
            DocumentsContract.getTreeDocumentId(treeUri)
        )
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME
        )
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            val idCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
            val nameCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
            while (cursor.moveToNext()) {
                if (idCol < 0 || nameCol < 0) continue
                val name = cursor.getString(nameCol) ?: continue
                if (name == fileName) {
                    val docId = cursor.getString(idCol) ?: continue
                    return DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                }
            }
        }
        return null
    }

    private fun writeSafTreeTextFile(
        treeUriStr: String,
        fileName: String,
        content: String
    ): Boolean {
        val treeUri = Uri.parse(treeUriStr)
        var targetUri = findSafChildByName(treeUri, fileName)
        if (targetUri == null) {
            val parentDocUri = DocumentsContract.buildDocumentUriUsingTree(
                treeUri,
                DocumentsContract.getTreeDocumentId(treeUri)
            )
            targetUri = DocumentsContract.createDocument(
                contentResolver,
                parentDocUri,
                "application/json",
                fileName
            ) ?: return false
        }
        val stream = contentResolver.openOutputStream(targetUri, "wt")
            ?: contentResolver.openOutputStream(targetUri, "w")
            ?: return false
        stream.use { output ->
            output.write(content.toByteArray(Charsets.UTF_8))
            output.flush()
        }
        return true
    }

    private fun readSafTreeTextFile(treeUriStr: String, fileName: String): String? {
        val treeUri = Uri.parse(treeUriStr)
        val targetUri = findSafChildByName(treeUri, fileName) ?: return null
        return contentResolver.openInputStream(targetUri)?.use { input ->
            input.readBytes().toString(Charsets.UTF_8)
        }
    }

    private fun listSafTreeBooks(treeUriStr: String): List<Map<String, String>> {
        val treeUri = Uri.parse(treeUriStr)
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(
            treeUri,
            DocumentsContract.getTreeDocumentId(treeUri)
        )
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME
        )
        val items = mutableListOf<Map<String, String>>()
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            val idCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
            val nameCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
            while (cursor.moveToNext()) {
                if (idCol < 0 || nameCol < 0) continue
                val docId = cursor.getString(idCol) ?: continue
                val name = cursor.getString(nameCol) ?: continue
                val ext = name.substringAfterLast('.', "").lowercase()
                if (ext !in BOOK_EXTENSIONS) continue
                val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                items.add(mapOf("name" to name, "uri" to docUri.toString()))
            }
        }
        return items
    }

    @Suppress("DEPRECATION")
    private fun readers(mime: String): List<Map<String, String>> {
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(Uri.parse("content://openlib/book"), mime)
        }
        return packageManager.queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY)
            .filter { it.activityInfo.packageName != packageName }
            .distinctBy { it.activityInfo.packageName }
            .map {
                mapOf(
                    "id" to it.activityInfo.packageName,
                    "label" to it.activityInfo.applicationInfo.loadLabel(packageManager).toString()
                )
            }
            .sortedBy { it["label"]!!.lowercase() }
    }
}
