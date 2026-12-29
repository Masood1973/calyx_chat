# Keep WebRTC & Flutter WebRTC native/JNI classes when R8 minification is enabled
-keep class org.webrtc.** { *; }
-dontwarn org.webrtc.**
-keep class com.cloudwebrtc.webrtc.** { *; }
-dontwarn com.cloudwebrtc.webrtc.**
-keep class com.llfbandit.record.** { *; }
-dontwarn com.llfbandit.record.**
-keep class xyz.luan.audioplayers.** { *; }
-dontwarn xyz.luan.audioplayers.**
