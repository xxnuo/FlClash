package com.follow.clash.service.hportal

internal object LzcBridgeJni {
    private val jniLoaded: Boolean = runCatching {
        System.loadLibrary("lzc_bridge_jni")
        true
    }.getOrDefault(false)

    private fun requireJniLoaded() {
        check(jniLoaded) { "liblzc_bridge_jni.so not loaded" }
    }

    fun isAvailable(): Boolean = jniLoaded && nativeIsAvailable()

    fun start(configJson: String): Long {
        requireJniLoaded()
        return nativeStart(configJson.toByteArray(Charsets.UTF_8))
    }

    fun stop(handle: Long): Int {
        if (!jniLoaded) return -1
        return nativeStop(handle)
    }

    fun getState(handle: Long): String? {
        requireJniLoaded()
        return nativeGetState(handle)?.toString(Charsets.UTF_8)
    }

    fun dispatchNetworkChanged(handle: Long): Int {
        requireJniLoaded()
        return nativeDispatchNetworkChanged(handle)
    }

    fun callShellApi(handle: Long, fullMethod: String, reqJson: String, timeoutMs: Int): String? {
        requireJniLoaded()
        return nativeCallShellApi(
            handle,
            fullMethod.toByteArray(Charsets.UTF_8),
            reqJson.toByteArray(Charsets.UTF_8),
            timeoutMs,
        )?.toString(Charsets.UTF_8)
    }

    fun subscribeStream(handle: Long, fullMethod: String, reqJson: String): Long {
        requireJniLoaded()
        return nativeSubscribeStream(
            handle,
            fullMethod.toByteArray(Charsets.UTF_8),
            reqJson.toByteArray(Charsets.UTF_8),
        )
    }

    fun cancelStream(handle: Long, streamId: Long): Int {
        requireJniLoaded()
        return nativeCancelStream(handle, streamId)
    }

    fun pollEvent(handle: Long, timeoutMs: Int): String? {
        if (!jniLoaded) return null
        return nativePollEvent(handle, timeoutMs)?.toString(Charsets.UTF_8)
    }

    fun resolveEvent(handle: Long, eventId: Long, resultJson: String): Int {
        requireJniLoaded()
        return nativeResolveEvent(handle, eventId, resultJson.toByteArray(Charsets.UTF_8))
    }

    fun rejectEvent(handle: Long, eventId: Long, errJson: String): Int {
        requireJniLoaded()
        return nativeRejectEvent(handle, eventId, errJson.toByteArray(Charsets.UTF_8))
    }

    private external fun nativeIsAvailable(): Boolean

    private external fun nativeStart(configJson: ByteArray): Long

    private external fun nativeStop(handle: Long): Int

    private external fun nativeGetState(handle: Long): ByteArray?

    private external fun nativeDispatchNetworkChanged(handle: Long): Int

    private external fun nativeCallShellApi(
        handle: Long,
        fullMethod: ByteArray,
        reqJson: ByteArray,
        timeoutMs: Int,
    ): ByteArray?

    private external fun nativeSubscribeStream(
        handle: Long,
        fullMethod: ByteArray,
        reqJson: ByteArray,
    ): Long

    private external fun nativeCancelStream(handle: Long, streamId: Long): Int

    private external fun nativePollEvent(handle: Long, timeoutMs: Int): ByteArray?

    private external fun nativeResolveEvent(
        handle: Long,
        eventId: Long,
        resultJson: ByteArray,
    ): Int

    private external fun nativeRejectEvent(
        handle: Long,
        eventId: Long,
        errJson: ByteArray,
    ): Int
}
