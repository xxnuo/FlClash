package com.follow.clash

import android.app.ActivityManager
import android.app.Application
import android.content.Context
import android.os.Build
import android.os.Process
import java.io.File

internal fun Context.isMainProcess(): Boolean {
    val processName = currentProcessName() ?: return true
    return processName == packageName
}

private fun Context.currentProcessName(): String? {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        return Application.getProcessName()
    }
    val cmdline = runCatching {
        File("/proc/self/cmdline").readText().substringBefore('\u0000').trim()
    }.getOrNull()?.takeIf { it.isNotEmpty() }
    if (cmdline != null) return cmdline
    val pid = Process.myPid()
    return getSystemService(ActivityManager::class.java)
        ?.runningAppProcesses
        ?.firstOrNull { it.pid == pid }
        ?.processName
}
