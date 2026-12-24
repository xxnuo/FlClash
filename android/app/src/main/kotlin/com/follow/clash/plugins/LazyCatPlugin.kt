package com.follow.clash.plugins

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import com.follow.clash.common.Components
import com.follow.clash.common.GlobalState
import com.follow.clash.service.hportal.HportalService
import com.follow.clash.service.hportal.IHportalCallback
import com.follow.clash.service.hportal.IHportalService
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.Result
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withTimeout

class LazyCatPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private lateinit var scope: CoroutineScope
    private var appContext: Context? = null

    private val mainHandler = Handler(Looper.getMainLooper())
    private val bindMutex = Mutex()

    @Volatile
    private var boundService: IHportalService? = null

    @Volatile
    private var isBound = false

    @Volatile
    private var connectDeferred: CompletableDeferred<IHportalService>? = null

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    private val hportalCallback = object : IHportalCallback.Stub() {
        override fun onEvent(eventJson: String?) {
            if (eventJson.isNullOrEmpty()) return
            mainHandler.post {
                eventSink?.success(eventJson)
            }
        }
    }

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, service: IBinder?) {
            val proxy = IHportalService.Stub.asInterface(service)
            if (proxy == null) {
                failBinding("HportalService returned an empty binder")
                return
            }
            boundService = proxy
            runCatching { proxy.setCallback(hportalCallback) }
                .onFailure { GlobalState.log("Failed to register Hportal callback: $it") }
            connectDeferred?.complete(proxy)
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            boundService = null
            connectDeferred?.completeExceptionally(IllegalStateException("HportalService disconnected"))
        }

        override fun onBindingDied(name: ComponentName?) {
            failBinding("HportalService binding died")
        }

        override fun onNullBinding(name: ComponentName?) {
            failBinding("HportalService returned a null binding")
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
        methodChannel = MethodChannel(binding.binaryMessenger, METHOD_CHANNEL)
        methodChannel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, EVENT_CHANNEL)
        eventChannel.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
        scope.cancel()
        unbindNow()
        appContext = null
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        val service = boundService
        if (service != null && service.asBinder().isBinderAlive) {
            scope.launch {
                runCatching { service.setCallback(hportalCallback) }
            }
        }
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "isAvailable" -> launchCall(result) {
                ensureBound().isAvailable
            }

            "start" -> {
                val configJson = call.argument<String>("configJson")
                if (configJson == null) {
                    result.error(ERROR_INVALID_ARGS, "Missing configJson", null)
                    return
                }
                launchCall(result) {
                    ensureBound().start(configJson)
                }
            }

            "stop" -> launchCall(result) {
                stopAndUnbind()
            }

            "getState" -> launchCall(result) {
                ensureBound().state
            }

            "dispatchNetworkChanged" -> launchCall(result) {
                ensureBound().dispatchNetworkChanged()
            }

            "callShellApi" -> {
                val method = call.argument<String>("method")
                if (method == null) {
                    result.error(ERROR_INVALID_ARGS, "Missing method", null)
                    return
                }
                val reqJson = call.argument<String>("reqJson") ?: EMPTY_JSON
                val timeoutMs = call.argument<Number>("timeoutMs")?.toInt() ?: DEFAULT_TIMEOUT_MS
                launchCall(result) {
                    ensureBound().callShellApi(method, reqJson, timeoutMs)
                }
            }

            "subscribeStream" -> {
                val method = call.argument<String>("method")
                if (method == null) {
                    result.error(ERROR_INVALID_ARGS, "Missing method", null)
                    return
                }
                val reqJson = call.argument<String>("reqJson") ?: EMPTY_JSON
                launchCall(result) {
                    ensureBound().subscribeStream(method, reqJson)
                }
            }

            "cancelStream" -> {
                val streamId = call.argument<String>("streamId")
                if (streamId == null) {
                    result.error(ERROR_INVALID_ARGS, "Missing streamId", null)
                    return
                }
                launchCall(result) {
                    ensureBound().cancelStream(streamId)
                }
            }

            "resolveEvent" -> {
                val eventId = call.argument<String>("eventId")
                if (eventId == null) {
                    result.error(ERROR_INVALID_ARGS, "Missing eventId", null)
                    return
                }
                val resultJson = call.argument<String>("resultJson") ?: EMPTY_JSON
                launchCall(result) {
                    ensureBound().resolveEvent(eventId, resultJson)
                }
            }

            "rejectEvent" -> {
                val eventId = call.argument<String>("eventId")
                if (eventId == null) {
                    result.error(ERROR_INVALID_ARGS, "Missing eventId", null)
                    return
                }
                val errJson = call.argument<String>("errJson") ?: EMPTY_JSON
                launchCall(result) {
                    ensureBound().rejectEvent(eventId, errJson)
                }
            }

            else -> result.notImplemented()
        }
    }

    private fun launchCall(result: Result, block: suspend () -> Any?) {
        scope.launch {
            runCatching { block() }
                .onSuccess { value ->
                    mainHandler.post { result.success(value) }
                }
                .onFailure { error ->
                    val message = error.message ?: error.toString()
                    mainHandler.post { result.error(ERROR_LAZYCAT, message, null) }
                }
        }
    }

    private suspend fun ensureBound(): IHportalService = bindMutex.withLock {
        val current = boundService
        if (current != null && current.asBinder().isBinderAlive) {
            return current
        }
        val ctx = appContext ?: throw IllegalStateException("LazyCatPlugin is detached")
        if (isBound) {
            unbindNow()
        }
        val deferred = CompletableDeferred<IHportalService>()
        connectDeferred = deferred
        val intent = Intent(ctx, HportalService::class.java)
        val bound = ctx.bindService(intent, connection, Context.BIND_AUTO_CREATE)
        if (!bound) {
            connectDeferred = null
            throw IllegalStateException("Failed to bind HportalService")
        }
        isBound = true
        try {
            withTimeout(BIND_TIMEOUT_MS) {
                deferred.await()
            }
        } catch (error: Throwable) {
            unbindNow()
            throw error
        }
    }

    private suspend fun stopAndUnbind(): Boolean = bindMutex.withLock {
        val current = boundService
        val stopped = if (current != null && current.asBinder().isBinderAlive) {
            runCatching { current.stop() }.getOrDefault(false)
        } else {
            true
        }
        unbindNow()
        stopped
    }

    private fun failBinding(message: String) {
        boundService = null
        connectDeferred?.completeExceptionally(IllegalStateException(message))
        connectDeferred = null
        if (isBound) {
            isBound = false
            val ctx = appContext ?: return
            runCatching { ctx.unbindService(connection) }
        }
    }

    private fun unbindNow() {
        val service = boundService
        boundService = null
        runCatching { service?.setCallback(null) }
        connectDeferred?.cancel(CancellationException("HportalService unbound"))
        connectDeferred = null
        if (!isBound) return
        isBound = false
        val ctx = appContext ?: return
        if (Looper.myLooper() == Looper.getMainLooper()) {
            runCatching { ctx.unbindService(connection) }
                .onFailure { GlobalState.log("Unable to unbind HportalService: $it") }
        } else {
            mainHandler.post {
                runCatching { ctx.unbindService(connection) }
                    .onFailure { GlobalState.log("Unable to unbind HportalService: $it") }
            }
        }
    }

    private companion object {
        const val METHOD_CHANNEL = "${Components.PACKAGE_NAME}/lazycat"
        const val EVENT_CHANNEL = "${Components.PACKAGE_NAME}/lazycat_events"
        const val ERROR_INVALID_ARGS = "INVALID_ARGS"
        const val ERROR_LAZYCAT = "LAZYCAT_ERROR"
        const val EMPTY_JSON = "{}"
        const val DEFAULT_TIMEOUT_MS = 15_000
        const val BIND_TIMEOUT_MS = 10_000L
    }
}
