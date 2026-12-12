# Keep rules for the plugins this app ships with. Flutter and the Android
# Gradle plugin already add their own rules; these cover the audio stack, the
# local database and the secure storage, which reach into the platform through
# reflection.

-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod

# Background audio playback and its media session
-keep class com.ryanheise.** { *; }
-keep class androidx.media3.** { *; }
-keep class androidx.media.** { *; }
-keep class android.support.v4.media.** { *; }

# Local SQLite storage
-keep class org.sqlite.** { *; }
-keep class com.tekartik.** { *; }

# Encrypted preferences / keystore
-keep class androidx.security.crypto.** { *; }

# Voice recording
-keep class com.llfbandit.** { *; }

# Sharing and opening links
-keep class dev.fluttercommunity.plus.** { *; }

-dontwarn org.slf4j.**
-dontwarn javax.annotation.**
