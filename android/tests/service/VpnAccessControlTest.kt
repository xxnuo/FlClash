package com.follow.clash.service.models

import com.follow.clash.common.AccessControlMode
import com.google.gson.Gson
import org.junit.Assert.assertEquals
import org.junit.Test

private fun baseVpnOptions() = VpnOptions(
    enable = true,
    port = 7890,
    ipv6 = true,
    dnsHijacking = false,
    accessControlProps = AccessControlProps(
        enable = false,
        mode = AccessControlMode.ACCEPT_SELECTED,
        acceptList = emptyList(),
        rejectList = emptyList(),
    ),
    allowBypass = false,
    systemProxy = true,
    bypassDomain = emptyList(),
    routeAddress = emptyList(),
)

class AccessControlTest {
    private val selfPkg = "com.follow.clash"
    private val otherPkg = "com.example.other"

    private fun applyAccessControl(
        lazycatBypassSelf: Boolean,
        enable: Boolean,
        mode: AccessControlMode = AccessControlMode.ACCEPT_SELECTED,
        acceptList: List<String> = emptyList(),
        rejectList: List<String> = emptyList(),
    ): Pair<List<String>, List<String>> {
        val allowed = mutableListOf<String>()
        val disallowed = mutableListOf<String>()
        baseVpnOptions().copy(
            accessControlProps = AccessControlProps(
                enable = enable,
                mode = mode,
                acceptList = acceptList,
                rejectList = rejectList,
            ),
            lazycatBypassSelf = lazycatBypassSelf,
        ).configureAccessControl(
            selfPackage = selfPkg,
            addAllowed = allowed::add,
            addDisallowed = disallowed::add,
        )
        return allowed to disallowed
    }

    @Test
    fun `disabled bypass keeps existing behavior across all modes`() {
        assertEquals(
            emptyList<String>() to emptyList<String>(),
            applyAccessControl(lazycatBypassSelf = false, enable = false),
        )
        assertEquals(
            listOf(otherPkg, selfPkg) to emptyList<String>(),
            applyAccessControl(
                lazycatBypassSelf = false,
                enable = true,
                mode = AccessControlMode.ACCEPT_SELECTED,
                acceptList = listOf(otherPkg),
            ),
        )
        assertEquals(
            listOf(selfPkg, selfPkg) to emptyList<String>(),
            applyAccessControl(
                lazycatBypassSelf = false,
                enable = true,
                mode = AccessControlMode.ACCEPT_SELECTED,
                acceptList = listOf(selfPkg),
            ),
        )
        assertEquals(
            emptyList<String>() to listOf(otherPkg),
            applyAccessControl(
                lazycatBypassSelf = false,
                enable = true,
                mode = AccessControlMode.REJECT_SELECTED,
                rejectList = listOf(otherPkg, selfPkg),
            ),
        )
    }

    @Test
    fun `enabled bypass excludes self when access control is off`() {
        assertEquals(
            emptyList<String>() to listOf(selfPkg),
            applyAccessControl(lazycatBypassSelf = true, enable = false),
        )
    }

    @Test
    fun `enabled bypass removes self from accept list`() {
        assertEquals(
            listOf(otherPkg) to emptyList<String>(),
            applyAccessControl(
                lazycatBypassSelf = true,
                enable = true,
                mode = AccessControlMode.ACCEPT_SELECTED,
                acceptList = listOf(otherPkg, selfPkg),
            ),
        )
    }

    @Test
    fun `enabled bypass falls back to disallow self when accept list only has self or is empty`() {
        assertEquals(
            emptyList<String>() to listOf(selfPkg),
            applyAccessControl(
                lazycatBypassSelf = true,
                enable = true,
                mode = AccessControlMode.ACCEPT_SELECTED,
                acceptList = listOf(selfPkg),
            ),
        )
        assertEquals(
            emptyList<String>() to listOf(selfPkg),
            applyAccessControl(
                lazycatBypassSelf = true,
                enable = true,
                mode = AccessControlMode.ACCEPT_SELECTED,
                acceptList = emptyList(),
            ),
        )
    }

    @Test
    fun `enabled bypass appends self to reject list without duplicates`() {
        assertEquals(
            emptyList<String>() to listOf(otherPkg, selfPkg),
            applyAccessControl(
                lazycatBypassSelf = true,
                enable = true,
                mode = AccessControlMode.REJECT_SELECTED,
                rejectList = listOf(otherPkg),
            ),
        )
        assertEquals(
            emptyList<String>() to listOf(selfPkg, otherPkg),
            applyAccessControl(
                lazycatBypassSelf = true,
                enable = true,
                mode = AccessControlMode.REJECT_SELECTED,
                rejectList = listOf(selfPkg, otherPkg),
            ),
        )
    }

    @Test
    fun `lazycatBypassSelf defaults to false when absent from JSON`() {
        val gson = Gson()
        val legacyJson = gson.toJsonTree(baseVpnOptions()).asJsonObject.apply {
            remove("lazycatBypassSelf")
        }
        assertEquals(false, gson.fromJson(legacyJson, VpnOptions::class.java).lazycatBypassSelf)

        val enabledJson = gson.toJsonTree(baseVpnOptions().copy(lazycatBypassSelf = true))
        assertEquals(true, gson.fromJson(enabledJson, VpnOptions::class.java).lazycatBypassSelf)
    }
}
