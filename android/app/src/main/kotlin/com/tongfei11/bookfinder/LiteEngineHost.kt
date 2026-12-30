package com.tongfei11.bookfinder

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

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
    private var channels: PlatformChannels? = null

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        channels?.onActivityResult(requestCode, resultCode, data)
    }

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

    fun stopTransfer(activity: Activity) {
        if (activeActivityRef?.get() === activity) channels?.transfer?.close()
    }

    fun detachActivity(activity: Activity) {
        if (activeActivityRef?.get() === activity) {
            channels?.cancelPicker()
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
        channels = PlatformChannels(ctx) { activeActivityRef?.get() }.also { it.register(newEngine) }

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
}
