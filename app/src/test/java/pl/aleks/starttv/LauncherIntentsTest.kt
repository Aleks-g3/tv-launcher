package pl.aleks.starttv

import android.content.Intent
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class LauncherIntentsTest {

    @Test
    fun `youtube TV intent opens the stream in the YouTube TV package`() {
        val intent = LauncherIntents.youtubeTv()

        assertEquals(Intent.ACTION_VIEW, intent.action)
        assertEquals(LauncherIntents.YOUTUBE_TV_PACKAGE, intent.`package`)
        assertEquals(LauncherIntents.WPOLSCE24_STREAM_URL, intent.dataString)
    }

    @Test
    fun `generic stream intent has no package restriction`() {
        val intent = LauncherIntents.stream()

        assertEquals(Intent.ACTION_VIEW, intent.action)
        assertEquals(null, intent.`package`)
        assertEquals(LauncherIntents.WPOLSCE24_STREAM_URL, intent.dataString)
    }

    @Test
    fun `market intent targets the MagentaTV package`() {
        val intent = LauncherIntents.market()

        assertEquals(Intent.ACTION_VIEW, intent.action)
        assertEquals(
            "market://details?id=${LauncherIntents.MAGENTA_TV_PACKAGE}",
            intent.dataString,
        )
    }

    @Test
    fun `play store fallback is an https link to the package`() {
        val intent = LauncherIntents.playStore()

        assertEquals(Intent.ACTION_VIEW, intent.action)
        assertEquals(
            "https://play.google.com/store/apps/details?id=${LauncherIntents.MAGENTA_TV_PACKAGE}",
            intent.dataString,
        )
    }
}
