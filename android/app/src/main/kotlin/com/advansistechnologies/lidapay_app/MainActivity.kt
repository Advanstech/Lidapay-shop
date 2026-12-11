package com.advansistechnologies.lidapay_app

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity

/**
 * Flutter host for LidaPay.
 *
 * Privacy hardening: the window is marked FLAG_SECURE whenever the activity
 * leaves the foreground, so the OS cannot snapshot balances, OTP screens or
 * receipts into the recents thumbnail (and OEM screen-share tools cannot
 * mirror them). The flag is cleared in onResume, so screenshots taken while
 * the customer is actively using the app keep working.
 */
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Secure until the first onResume clears it.
        setRecentsProtection(true)
    }

    override fun onResume() {
        super.onResume()
        setRecentsProtection(false)
    }

    override fun onPause() {
        setRecentsProtection(true)
        super.onPause()
    }

    private fun setRecentsProtection(enabled: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_SECURE
        if (enabled) {
            window.setFlags(flag, flag)
        } else {
            window.clearFlags(flag)
        }
    }
}
