# MediaPipe Tasks: native code (JNI) and protobuf-lite reflection look up
# classes/fields by name (e.g. "platform_"), so R8 must not rename or strip them.
-keep class com.google.mediapipe.** { *; }
-keep class com.google.protobuf.** { *; }
-keepclassmembers class * extends com.google.protobuf.GeneratedMessageLite { <fields>; }
-dontwarn com.google.mediapipe.**
-dontwarn com.google.protobuf.**

# Annotation-processor classes MediaPipe references but doesn't ship at runtime.
-dontwarn javax.annotation.processing.**
-dontwarn javax.lang.model.**
-dontwarn com.google.auto.value.**
