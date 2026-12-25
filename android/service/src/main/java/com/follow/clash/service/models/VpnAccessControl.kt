package com.follow.clash.service.models

import com.follow.clash.common.AccessControlMode

internal fun VpnOptions.configureAccessControl(
    selfPackage: String,
    addAllowed: (String) -> Unit,
    addDisallowed: (String) -> Unit,
) {
    val accessControl = accessControlProps
    if (!lazycatBypassSelf) {
        if (!accessControl.enable) return
        when (accessControl.mode) {
            AccessControlMode.ACCEPT_SELECTED -> {
                (accessControl.acceptList + selfPackage).forEach(addAllowed)
            }

            AccessControlMode.REJECT_SELECTED -> {
                (accessControl.rejectList - selfPackage).forEach(addDisallowed)
            }
        }
        return
    }
    if (!accessControl.enable) {
        addDisallowed(selfPackage)
        return
    }
    when (accessControl.mode) {
        AccessControlMode.ACCEPT_SELECTED -> {
            val allowed = accessControl.acceptList.filterNot { it == selfPackage }
            if (allowed.isEmpty()) {
                addDisallowed(selfPackage)
            } else {
                allowed.forEach(addAllowed)
            }
        }

        AccessControlMode.REJECT_SELECTED -> {
            (accessControl.rejectList + selfPackage).distinct().forEach(addDisallowed)
        }
    }
}
