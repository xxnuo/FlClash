package com.follow.clash.plugins

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.RemoteException
import java.net.InetAddress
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
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withTimeout

// Keeps the :lzc_bridge service bound across MainActivity recreations so background VPN traffic
// stays connected until LazyCat is explicitly stopped.
private object HportalClientHost {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val bindMutex = Mutex()

    @Volatile
    private var appContext: Context? = null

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

    fun attachContext(context: Context) {
        appContext = context.applicationContext
    }

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
        if (sink == null) return
        val service = boundService
        if (service != null && service.asBinder().isBinderAlive) {
            runCatching { service.setCallback(hportalCallback) }
        }
    }

    suspend fun <T> withService(block: (IHportalService) -> T): T {
        val first = ensureBound()
        return try {
            block(first)
        } catch (_: RemoteException) {
            unbindNow()
            delay(200)
            block(ensureBound())
        }
    }

    suspend fun start(configJson: String): String {
        val ctx = appContext ?: throw IllegalStateException("LazyCatPlugin is detached")
        runCatching { ctx.startService(Intent(ctx, HportalService::class.java)) }
        return withService { service ->
            runCatching { service.setCallback(hportalCallback) }
            service.start(configJson)
        }
    }

    suspend fun stopAndUnbind(): Boolean = bindMutex.withLock {
        val current = boundService
        val stopped = if (current != null && current.asBinder().isBinderAlive) {
            runCatching { current.stop() }.getOrDefault(false)
        } else {
            true
        }
        unbindNowLocked()
        val ctx = appContext
        if (ctx != null) {
            runCatching { ctx.stopService(Intent(ctx, HportalService::class.java)) }
        }
        stopped
    }

    private suspend fun ensureBound(): IHportalService = bindMutex.withLock {
        val current = boundService
        if (current != null && current.asBinder().isBinderAlive) {
            return current
        }
        val ctx = appContext ?: throw IllegalStateException("LazyCatPlugin is detached")
        if (isBound) {
            unbindNowLocked()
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
            unbindNowLocked()
            throw error
        }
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

    private suspend fun unbindNow() = bindMutex.withLock {
        unbindNowLocked()
    }

    private fun unbindNowLocked() {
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

    private const val BIND_TIMEOUT_MS = 10_000L
}

class LazyCatPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private lateinit var appContext: Context
    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private lateinit var scope: CoroutineScope

    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        HportalClientHost.attachContext(binding.applicationContext)
        scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
        methodChannel = MethodChannel(binding.binaryMessenger, METHOD_CHANNEL)
        methodChannel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, EVENT_CHANNEL)
        eventChannel.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        HportalClientHost.setEventSink(null)
        scope.cancel()
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        HportalClientHost.setEventSink(events)
    }

    override fun onCancel(arguments: Any?) {
        HportalClientHost.setEventSink(null)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "isAvailable" -> launchCall(result) {
                HportalClientHost.withService { it.isAvailable }
            }

            "isExternalVpnActive" -> launchCall(result) {
                isExternalLazyCatVpnActive()
            }

            "start" -> {
                val configJson = call.argument<String>("configJson")
                if (configJson == null) {
                    result.error(ERROR_INVALID_ARGS, "Missing configJson", null)
                    return
                }
                launchCall(result) {
                    HportalClientHost.start(configJson)
                }
            }

            "stop" -> launchCall(result) {
                HportalClientHost.stopAndUnbind()
            }

            "getState" -> launchCall(result) {
                HportalClientHost.withService { it.state }
            }

            "dispatchNetworkChanged" -> launchCall(result) {
                HportalClientHost.withService { it.dispatchNetworkChanged() }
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
                    HportalClientHost.withService { it.callShellApi(method, reqJson, timeoutMs) }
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
                    HportalClientHost.withService { it.subscribeStream(method, reqJson) }
                }
            }

            "cancelStream" -> {
                val streamId = call.argument<String>("streamId")
                if (streamId == null) {
                    result.error(ERROR_INVALID_ARGS, "Missing streamId", null)
                    return
                }
                launchCall(result) {
                    HportalClientHost.withService { it.cancelStream(streamId) }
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
                    HportalClientHost.withService { it.resolveEvent(eventId, resultJson) }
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
                    HportalClientHost.withService { it.rejectEvent(eventId, errJson) }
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

    private fun isExternalLazyCatVpnActive(): Boolean {
        val cm = appContext.getSystemService(ConnectivityManager::class.java) ?: return false
        val officialDns = runCatching { InetAddress.getByName(OFFICIAL_VPN_DNS) }.getOrNull()
            ?: return false
        @Suppress("DEPRECATION")
        return cm.allNetworks.any { network ->
            val caps = cm.getNetworkCapabilities(network) ?: return@any false
            if (!caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) return@any false
            val link = cm.getLinkProperties(network) ?: return@any false
            link.dnsServers.any { it == officialDns }
        }
    }

    private companion object {
        const val METHOD_CHANNEL = "${Components.PACKAGE_NAME}/lazycat"
        const val EVENT_CHANNEL = "${Components.PACKAGE_NAME}/lazycat_events"
        const val OFFICIAL_VPN_DNS = "fc03:1136:3800::1"
        const val ERROR_INVALID_ARGS = "INVALID_ARGS"
        const val ERROR_LAZYCAT = "LAZYCAT_ERROR"
        const val EMPTY_JSON = "{}"
        const val DEFAULT_TIMEOUT_MS = 15_000
    }
}
