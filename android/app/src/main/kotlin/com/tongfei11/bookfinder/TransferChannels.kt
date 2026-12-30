package com.tongfei11.bookfinder

import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import android.view.WindowManager
import android.widget.Toast
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.InputStream
import java.net.Inet4Address
import java.util.concurrent.Executors

internal class TransferChannels(private val context: Context, private val activity: () -> Activity?) {
    private companion object {
        val io = Executors.newSingleThreadExecutor()
    }
    private var dialog: AlertDialog? = null
    private var input: InputStream? = null
    private val buffer by lazy { ByteArray(128 * 1024) }

    fun close() {
        dialog?.dismiss()
        io.execute { closeInput() }
    }

    private fun closeInput() {
        runCatching { input?.close() }
        input = null
    }

    private fun wifiAddress(): String? {
        val cm = context.getSystemService(ConnectivityManager::class.java)
        for (network in cm.allNetworks) {
            if (cm.getNetworkCapabilities(network)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) != true) continue
            val address = cm.getLinkProperties(network)?.linkAddresses
                ?.map { it.address }?.firstOrNull { it is Inet4Address && it.isSiteLocalAddress }
            if (address != null) return address.hostAddress
        }
        return null
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "transferStartForeground") {
            val address = call.argument<String>("address") ?: ""
            runCatching { WifiTransferService.start(context, address) }
            result.success(null)
            return
        }
        if (call.method == "transferStopForeground") {
            runCatching { WifiTransferService.stop(context) }
            result.success(null)
            return
        }
        if (call.method == "transferAddress" || call.method == "showTransfer") {
            try {
                val host = activity()?.takeUnless { it.isFinishing || it.isDestroyed || !it.hasWindowFocus() }
                    ?: return result.success(null)
                val ip = wifiAddress()
                if (ip == null) {
                    Toast.makeText(host, R.string.transfer_wifi, Toast.LENGTH_LONG).show()
                    return result.success(null)
                }
                if (call.method == "transferAddress") return result.success(ip)
                val address = call.argument<String>("address")!!
                if (!address.startsWith("http://$ip:")) return result.success(null)
                dialog = AlertDialog.Builder(host, android.R.style.Theme_DeviceDefault_Light_Dialog_Alert)
                    .setTitle(R.string.transfer_title)
                    .setMessage(host.getString(R.string.transfer_message, address, call.argument<String>("pin")))
                    .setPositiveButton(R.string.transfer_stop, null)
                    .setOnDismissListener { dialog = null; result.success(null) }
                    .show().also { it.window?.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) }
            } catch (e: Exception) {
                result.error("transfer", e.message, null)
            }
            return
        }
        io.execute {
            try {
                when (call.method) {
                    "transferBooks" -> result.success(listBooks(Uri.parse(call.argument<String>("treeUri")!!)))
                    "transferOpen" -> {
                        closeInput()
                        input = checkNotNull(context.contentResolver.openInputStream(Uri.parse(call.argument<String>("uri")!!)))
                        result.success(null)
                    }
                    "transferRead" -> {
                        val n = checkNotNull(input).read(buffer)
                        result.success(if (n < 0) null else buffer.copyOf(n))
                    }
                    "transferClose" -> { closeInput(); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("transfer_io", e.message, null)
            }
        }
    }

    private fun listBooks(tree: Uri): List<Map<String, Any>> {
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
        val columns = arrayOf(Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME,
            Document.COLUMN_LAST_MODIFIED, Document.COLUMN_SIZE, Document.COLUMN_MIME_TYPE)
        val rows = mutableListOf<Map<String, Any>>()
        checkNotNull(context.contentResolver.query(children, columns, null, null, null)).use { cursor ->
            while (cursor.moveToNext()) {
                if (cursor.getString(4) == Document.MIME_TYPE_DIR) continue
                val uri = DocumentsContract.buildDocumentUriUsingTree(tree, cursor.getString(0))
                rows.add(mapOf("name" to (cursor.getString(1) ?: continue), "uri" to uri.toString(),
                    "time" to cursor.getLong(2), "size" to cursor.getLong(3)))
            }
        }
        return rows
    }
}