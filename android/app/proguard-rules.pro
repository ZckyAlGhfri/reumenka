# Keep Flutter & audio_service / media classes intact during R8 shrinking
-keep class com.reumenka.reumenka.** { *; }
-keep class com.ryanheise.audioservice.** { *; }
-keep class androidx.media.** { *; }
-dontwarn java.lang.invoke.StringConcatFactory
