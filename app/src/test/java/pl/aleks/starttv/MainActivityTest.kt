package pl.aleks.starttv

import android.content.ComponentName
import android.content.Intent
import android.content.IntentFilter
import android.view.View
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.android.controller.ActivityController
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], qualifiers = "w960dp-h540dp-land")
class MainActivityTest {

    private lateinit var controller: ActivityController<MainActivity>
    private lateinit var activity: MainActivity

    @Before
    fun setUp() {
        controller = Robolectric.buildActivity(MainActivity::class.java).setup()
        activity = controller.get()
    }

    @Test
    fun `wPOLSCE24 tile opens the stream in the YouTube TV app`() {
        activity.findViewById<View>(R.id.tile_wpolsce24).performClick()

        val started = shadowOf(activity).nextStartedActivity

        assertNotNull(started)
        assertEquals(Intent.ACTION_VIEW, started.action)
        assertEquals(LauncherIntents.YOUTUBE_TV_PACKAGE, started.`package`)
        assertEquals(LauncherIntents.WPOLSCE24_STREAM_URL, started.dataString)
    }

    @Test
    fun `MagentaTV tile starts the installed app when it resolves`() {
        val component = ComponentName(
            LauncherIntents.MAGENTA_TV_PACKAGE,
            "com.pl.tmobile.magentatv.MainActivity",
        )
        val packageManager = shadowOf(activity.packageManager)
        packageManager.addActivityIfNotPresent(component)
        packageManager.addIntentFilterForActivity(
            component,
            IntentFilter(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_LAUNCHER)
            },
        )

        activity.findViewById<View>(R.id.tile_magenta_tv).performClick()

        val started = shadowOf(activity).nextStartedActivity

        assertNotNull(started)
        assertEquals(LauncherIntents.MAGENTA_TV_PACKAGE, started.`package`)
    }

    @Test
    fun `MagentaTV tile falls back to the market when the app is missing`() {
        activity.findViewById<View>(R.id.tile_magenta_tv).performClick()

        val started = shadowOf(activity).nextStartedActivity

        assertNotNull(started)
        assertEquals(
            "market://details?id=${LauncherIntents.MAGENTA_TV_PACKAGE}",
            started.dataString,
        )
    }

    @Test
    fun `back press does not finish the launcher`() {
        activity.onBackPressedDispatcher.onBackPressed()

        assertFalse(activity.isFinishing)
    }

    @Test
    fun `foreground flag follows the activity lifecycle`() {
        assertTrue(MainActivity.isInForeground)

        controller.pause()
        assertFalse(MainActivity.isInForeground)

        controller.resume()
        assertTrue(MainActivity.isInForeground)
    }
}
