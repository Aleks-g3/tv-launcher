package pl.aleks.starttv

import android.content.Intent
import androidx.core.net.toUri

/**
 * Pure intent builders shared by the launcher UI and the unit tests.
 * Keeping them outside the activity makes the package/URI wiring testable.
 */
object LauncherIntents {
    const val MAGENTA_TV_PACKAGE = "com.pl.tmobile.magentatv"
    const val YOUTUBE_TV_PACKAGE = "com.google.android.youtube.tv"
    const val WPOLSCE24_STREAM_URL = "https://www.youtube.com/@TelewizjawPolsce24/live"

    fun youtubeTv(streamUrl: String = WPOLSCE24_STREAM_URL): Intent =
        Intent(Intent.ACTION_VIEW, streamUrl.toUri()).setPackage(YOUTUBE_TV_PACKAGE)

    fun stream(streamUrl: String = WPOLSCE24_STREAM_URL): Intent =
        Intent(Intent.ACTION_VIEW, streamUrl.toUri())

    fun market(packageName: String = MAGENTA_TV_PACKAGE): Intent =
        Intent(Intent.ACTION_VIEW, "market://details?id=$packageName".toUri())

    fun playStore(packageName: String = MAGENTA_TV_PACKAGE): Intent =
        Intent(
            Intent.ACTION_VIEW,
            "https://play.google.com/store/apps/details?id=$packageName".toUri(),
        )
}
