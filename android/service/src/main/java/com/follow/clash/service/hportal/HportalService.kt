package com.follow.clash.service.hportal

import android.app.Service
import android.content.Intent
import android.os.DeadObjectException
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Process
import com.follow.clash.common.GlobalState
import java.util.concurrent.atomic.AtomicBoolean

class HportalService : Service() {
    private val lifecycleLock = Any()
    private val polling = AtomicBoolean(false)
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var activeHandle: Long = 0L

    @Volatile
    private var activeConfigJson: String? = null

    @Volatile
    private var startedInProcess = false

    @Volatile
    private var pollThread: Thread? = null

    @Volatile
    private var callback: IHportalCallback? = null

    private val binder = object : IHportalService.Stub() {
        override fun isAvailable(): Boolean = LzcBridgeJni.isAvailable()

        override fun start(configJson: String?): String = synchronized(lifecycleLock) {
            val normalized = configJson.orEmpty()
            val existing = activeHandle
            if (existing != 0L && activeConfigJson == normalized) {
                return@synchronized LzcBridgeJni.getState(existing) ?: EMPTY_JSON
            }
            stopLocked()
            val handle = LzcBridgeJni.start(normalized)
            val state = try {
                LzcBridgeJni.getState(handle) ?: EMPTY_JSON
            } catch (error: Throwable) {
                LzcBridgeJni.stop(handle)
                throw error
            }
            activeHandle = handle
            activeConfigJson = normalized
            startedInProcess = true
            startPollingLocked(handle)
            state
        }

        override fun stop(): Boolean {
            val stopped = synchronized(lifecycleLock) {
                stopLocked()
            }
            stopSelf()
            return stopped
        }

        override fun getState(): String {
            val handle = activeHandle
            if (handle == 0L) return EMPTY_JSON
            return LzcBridgeJni.getState(handle) ?: EMPTY_JSON
        }

        override fun dispatchNetworkChanged(): Boolean {
            val handle = activeHandle
            if (handle == 0L) return false
            return LzcBridgeJni.dispatchNetworkChanged(handle) == 0
        }

        override fun callShellApi(method: String?, reqJson: String?, timeoutMs: Int): String {
            val handle = requireActiveHandle()
            val targetMethod = method?.takeIf { it.isNotEmpty() }
                ?: throw IllegalArgumentException("Missing method")
            return LzcBridgeJni.callShellApi(
                handle,
                targetMethod,
                reqJson ?: EMPTY_JSON,
                timeoutMs,
            ) ?: EMPTY_JSON
        }

        override fun subscribeStream(method: String?, reqJson: String?): String {
            val handle = requireActiveHandle()
            val targetMethod = method?.takeIf { it.isNotEmpty() }
                ?: throw IllegalArgumentException("Missing method")
            return LzcBridgeJni.subscribeStream(
                handle,
                targetMethod,
                reqJson ?: EMPTY_JSON,
            ).toULong().toString()
        }

        override fun cancelStream(streamId: String?): Boolean {
            val handle = activeHandle
            if (handle == 0L) return false
            val parsedId = parseUInt64(streamId, "streamId")
            return LzcBridgeJni.cancelStream(handle, parsedId) == 0
        }

        override fun resolveEvent(eventId: String?, resultJson: String?): Boolean {
            val handle = activeHandle
            if (handle == 0L) return false
            val parsedId = parseUInt64(eventId, "eventId")
            return LzcBridgeJni.resolveEvent(handle, parsedId, resultJson ?: EMPTY_JSON) == 0
        }

        override fun rejectEvent(eventId: String?, errJson: String?): Boolean {
            val handle = activeHandle
            if (handle == 0L) return false
            val parsedId = parseUInt64(eventId, "eventId")
            return LzcBridgeJni.rejectEvent(handle, parsedId, errJson ?: EMPTY_JSON) == 0
        }

        override fun setCallback(cb: IHportalCallback?) {
            callback = cb
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int = START_NOT_STICKY

    override fun onBind(intent: Intent?): IBinder = binder

    override fun onDestroy() {
        try {
            callback = null
            synchronized(lifecycleLock) {
                stopLocked()
            }
        } finally {
            super.onDestroy()
            // Exit the isolated :hportal process after stop so the next start gets a clean Go runtime.
            if (startedInProcess) {
                mainHandler.post { Process.killProcess(Process.myPid()) }
            }
        }
    }

    private fun requireActiveHandle(): Long {
        val handle = activeHandle
        check(handle != 0L) { "Hportal is not started" }
        return handle
    }

    private fun parseUInt64(raw: String?, fieldName: String): Long =
        raw?.toULongOrNull()?.toLong()
            ?: throw IllegalArgumentException("Invalid $fieldName: $raw")

    private fun startPollingLocked(handle: Long) {
        polling.set(true)
        val thread = Thread(
            { pollLoop(handle) },
            "hportal-event-poll",
        ).apply {
            isDaemon = true
        }
        pollThread = thread
        thread.start()
    }

    private fun pollLoop(handle: Long) {
        while (polling.get() && activeHandle == handle) {
            val eventJson = runCatching {
                LzcBridgeJni.pollEvent(handle, POLL_TIMEOUT_MS)
            }.getOrElse { error ->
                GlobalState.log("Hportal pollEvent failed: $error")
                break
            }
            if (eventJson.isNullOrEmpty()) continue
            dispatchEvent(eventJson)
        }
    }

    private fun dispatchEvent(eventJson: String) {
        val target = callback ?: return
        try {
            target.onEvent(eventJson)
        } catch (_: DeadObjectException) {
            callback = null
        } catch (error: Throwable) {
            GlobalState.log("Hportal callback delivery failed: $error")
        }
    }

    // Wait for the poll thread to exit its 250 ms poll window before destroying the handle.
    private fun stopLocked(): Boolean {
        val handle = activeHandle
        activeConfigJson = null
        if (handle == 0L) return true
        activeHandle = 0L
        polling.set(false)
        val thread = pollThread
        pollThread = null
        if (thread != null && thread !== Thread.currentThread()) {
            runCatching { thread.join(POLL_JOIN_TIMEOUT_MS) }
        }
        return LzcBridgeJni.stop(handle) == 0
    }

    private companion object {
        const val EMPTY_JSON = "{}"
        const val POLL_TIMEOUT_MS = 250
        const val POLL_JOIN_TIMEOUT_MS = 1_500L
    }
}
