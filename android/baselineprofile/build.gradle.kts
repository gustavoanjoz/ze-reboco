// Gera o Baseline Profile do app: abre o app num aparelho (emulador do CI), percorre o caminho
// mais comum (Início, rolar lojas, loja, busca) e grava quais classes e métodos são usados.
// O Android compila esse código antes de abrir pela primeira vez: abre mais rápido e rola sem
// engasgos, o que pesa mais nos aparelhos baratos do nosso público.
plugins {
    alias(libs.plugins.android.test)
    alias(libs.plugins.baselineprofile)
}

android {
    namespace = "com.zereboco.baselineprofile"
    compileSdk {
        version = release(37) { minorApiLevel = 1 }
    }

    defaultConfig {
        // Gerar perfil exige Android 9+ (no aparelho que gera; o perfil vale para todos).
        minSdk = 28
        targetSdk = 36
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    targetProjectPath = ":app"
    // O teste roda no próprio processo e controla o app por UiAutomator.
    experimentalProperties["android.experimental.self-instrumenting"] = true
}

baselineProfile {
    // Usa o emulador já ligado no CI (sem baixar imagens de aparelho gerenciado).
    useConnectedDevices = true
}

dependencies {
    implementation(libs.androidx.test.junit)
    implementation(libs.androidx.uiautomator)
    implementation(libs.androidx.benchmark.macro)
}
