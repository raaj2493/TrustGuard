package com.arete.app.arete

import android.app.admin.DeviceAdminReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent

/**
 * Optional Android Device Owner receiver enabling hardware kiosk LockTask mode
 * when provisioned via ADB (`dpm set-device-owner com.arete.app.arete/.AreteDeviceAdminReceiver`).
 * Consumer devices without Device Owner operate safely via Accessibility + Overlay enforcement.
 */
class AreteDeviceAdminReceiver : DeviceAdminReceiver() {
    companion object {
        fun getComponentName(context: Context): ComponentName {
            return ComponentName(context, AreteDeviceAdminReceiver::class.java)
        }
    }

    override fun onEnabled(context: Context, intent: Intent) {
        super.onEnabled(context, intent)
    }

    override fun onDisabled(context: Context, intent: Intent) {
        super.onDisabled(context, intent)
    }
}
