package com.zereboco.baselineprofile

import androidx.benchmark.macro.MacrobenchmarkScope
import androidx.benchmark.macro.junit4.BaselineProfileRule
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.uiautomator.By
import androidx.test.uiautomator.Direction
import androidx.test.uiautomator.Until
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Caminho mais comum de quem abre o app: Início, rolar as lojas, abrir uma loja, rolar a vitrine,
 * ir para a Busca. Sem conta e sem pedido (nada é gravado no servidor). Rode com:
 * ./gradlew :app:generateReleaseBaselineProfile (com um emulador ligado).
 */
@RunWith(AndroidJUnit4::class)
class BaselineProfileGenerator {
    @get:Rule
    val rule = BaselineProfileRule()

    @Test
    fun generate() = rule.collect(packageName = PACKAGE, includeInStartupProfile = true) {
        pressHome()
        startActivityAndWait()

        // Início: espera as categorias e rola até as lojas perto.
        device.wait(Until.hasObject(By.text("Categorias")), TIMEOUT)
        flingDown(2)

        // Uma loja: vitrine paginada (lista grande, imagens).
        device.findObject(By.textContains("Entrega"))?.let { store ->
            store.click()
            device.wait(Until.hasObject(By.textContains("Mínimo")), TIMEOUT)
            flingDown(2)
            device.pressBack()
            device.waitForIdle()
        }

        // Busca.
        device.findObject(By.text("Busca"))?.click()
        device.wait(Until.hasObject(By.textContains("Buscas populares")), TIMEOUT)
        device.waitForIdle()
    }

    /**
     * Rola a lista da tela. A lista é buscada de novo a cada gesto: o Compose recria o nó ao
     * carregar mais itens e o objeto antigo fica "stale".
     */
    private fun MacrobenchmarkScope.flingDown(times: Int) {
        repeat(times) {
            runCatching {
                device.findObject(By.scrollable(true))?.run {
                    setGestureMargin(device.displayWidth / 5)
                    fling(Direction.DOWN)
                }
            }
            device.waitForIdle()
        }
    }

    private companion object {
        const val PACKAGE = "com.zereboco.app.nativo"
        const val TIMEOUT = 10_000L
    }
}
