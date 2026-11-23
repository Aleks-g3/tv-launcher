package pl.aleks.starttv

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.view.KeyEvent
import android.view.accessibility.AccessibilityEvent

class MenuKeyAccessibilityService : AccessibilityService() {

    private var isMenuKeyDownConsumed = false

    override fun onAccessibilityEvent(event: AccessibilityEvent?) = Unit

    override fun onInterrupt() = Unit

    override fun onKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode != KeyEvent.KEYCODE_MENU) return false

        if (event.action == KeyEvent.ACTION_DOWN) {
            if (event.repeatCount > 0) return isMenuKeyDownConsumed
            if (MainActivity.isInForeground) return false
            bringLauncherToFront()
            isMenuKeyDownConsumed = true
            return true
        }

        if (event.action != KeyEvent.ACTION_UP) return false
        val consumed = isMenuKeyDownConsumed
        isMenuKeyDownConsumed = false
        return consumed
    }

    private fun bringLauncherToFront() {
        startActivity(
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        )
    }
}
