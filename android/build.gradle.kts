// O Kotlin vem embutido no Android Gradle Plugin 9 (sem o plugin kotlin-android).
// Declarar o plugin do Compose aqui alinha a versão do Kotlin à do catálogo.
plugins {
    alias(libs.plugins.android.application) apply false
    alias(libs.plugins.android.test) apply false
    alias(libs.plugins.baselineprofile) apply false
    alias(libs.plugins.kotlin.compose) apply false
    alias(libs.plugins.kotlin.serialization) apply false
    alias(libs.plugins.ksp) apply false
    alias(libs.plugins.hilt) apply false
    alias(libs.plugins.room) apply false
}
