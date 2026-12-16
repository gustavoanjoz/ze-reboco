package com.zereboco.app.ui.account

import androidx.annotation.DrawableRes
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.hilt.lifecycle.viewmodel.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.zereboco.app.BuildConfig
import com.zereboco.app.core.data.Appearance
import com.zereboco.app.core.network.Server
import com.zereboco.app.designsystem.component.FormError
import com.zereboco.app.designsystem.component.PrimaryButton
import com.zereboco.app.designsystem.component.ZeTextButton
import com.zereboco.app.designsystem.icon.ZeIcon
import com.zereboco.app.designsystem.icon.ZeIcons
import com.zereboco.app.designsystem.theme.Spacing
import com.zereboco.app.designsystem.theme.ZeTheme
import com.zereboco.app.ui.common.ZeTopBar
import java.util.Locale

/**
 * Conta: perfil e menu; cada opção abre a sua subtela (regra do Gustavo: não juntar tudo numa
 * tela só). Funciona sem internet com a cópia do perfil guardada no aparelho.
 */
@Composable
fun AccountScreen(
    onBack: () -> Unit,
    onSignIn: () -> Unit,
    onOpenProfile: () -> Unit,
    onOpenAddresses: () -> Unit,
    onOpenAppearance: () -> Unit,
    onOpenServer: () -> Unit,
    onOpenStorage: () -> Unit,
    onOpenMerchant: () -> Unit,
    viewModel: AccountViewModel = hiltViewModel(),
) {
    val session by viewModel.session.collectAsStateWithLifecycle()
    val appearance by viewModel.appearance.collectAsStateWithLifecycle()
    val server by viewModel.server.collectAsStateWithLifecycle()
    val cacheBytes by viewModel.cacheBytes.collectAsStateWithLifecycle()
    val loggingOut by viewModel.loggingOut.collectAsStateWithLifecycle()
    val address by viewModel.address.collectAsStateWithLifecycle()
    val photo by viewModel.photo.collectAsStateWithLifecycle()
    val photoBusy by viewModel.photoBusy.collectAsStateWithLifecycle()
    val photoError by viewModel.photoError.collectAsStateWithLifecycle()
    var confirmLogout by rememberSaveable { mutableStateOf(false) }
    val user = session?.user

    if (confirmLogout) {
        AlertDialog(
            onDismissRequest = { confirmLogout = false },
            title = { Text("Sair da conta?") },
            text = { Text("Seu carrinho continua neste aparelho.") },
            confirmButton = {
                TextButton(
                    onClick = { confirmLogout = false; viewModel.logout() },
                    colors = ButtonDefaults.textButtonColors(contentColor = ZeTheme.colors.dangerText),
                ) { Text("Sair") }
            },
            dismissButton = { ZeTextButton("Cancelar", onClick = { confirmLogout = false }) },
        )
    }

    Scaffold(topBar = { ZeTopBar("Conta", onBack = onBack) }) { padding ->
        Column(
            Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Spacing.md)
                .navigationBarsPadding()
                .padding(bottom = Spacing.lg),
            verticalArrangement = Arrangement.spacedBy(Spacing.lg),
        ) {
            Column(
                Modifier.fillMaxWidth().padding(vertical = Spacing.md),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(Spacing.sm),
            ) {
                ProfilePhoto(
                    initials = user?.initials.orEmpty(),
                    photo = photo,
                    signedIn = session != null,
                    busy = photoBusy,
                    onPick = viewModel::uploadPhoto,
                    onRemove = viewModel::removePhoto,
                )
                photoError?.let { FormError(it) }
                if (session != null) {
                    Text(
                        user?.name?.takeIf { it.isNotBlank() } ?: "Sua conta",
                        style = MaterialTheme.typography.headlineSmall,
                        textAlign = TextAlign.Center,
                    )
                    user?.contactLine?.let {
                        Text(it, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                } else {
                    Text("Você não entrou", style = MaterialTheme.typography.headlineSmall)
                    Text(
                        "Entre para fazer pedidos e acompanhar a entrega.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        textAlign = TextAlign.Center,
                    )
                    PrimaryButton("Entrar ou criar conta", onClick = onSignIn, modifier = Modifier.padding(top = Spacing.xs))
                }
            }

            MenuCard {
                if (session != null) {
                    MenuRow(ZeIcons.User, "Seus dados", detail = null, onClick = onOpenProfile)
                    MenuDivider()
                }
                // Endereços funcionam sem conta (ficam no aparelho e vão para a conta quando entrar).
                MenuRow(ZeIcons.MapPin, "Endereços", detail = address?.shortLine, onClick = onOpenAddresses)
            }

            // Lojista (role merchant no servidor) cuida dos pedidos da loja por aqui.
            if (user?.isMerchant == true) {
                MenuCard { MenuRow(ZeIcons.Store, "Minha loja", detail = null, onClick = onOpenMerchant) }
            }

            MenuCard {
                MenuRow(ZeIcons.Auto, "Aparência", detail = appearance.title, onClick = onOpenAppearance)
                MenuDivider()
                MenuRow(ZeIcons.Gear, "Servidor", detail = server.shortTitle, onClick = onOpenServer)
                MenuDivider()
                MenuRow(ZeIcons.Package, "Dados no aparelho", detail = cacheBytes?.let(::formatBytes), onClick = onOpenStorage)
            }

            MenuCard {
                Row(Modifier.fillMaxWidth().heightIn(min = 56.dp).padding(horizontal = Spacing.md), verticalAlignment = Alignment.CenterVertically) {
                    ZeIcon(ZeIcons.Info, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
                    Column(Modifier.padding(start = Spacing.md, top = Spacing.sm, bottom = Spacing.sm)) {
                        Text("Zé Reboco para Android", style = MaterialTheme.typography.bodyLarge)
                        Text(
                            "Versão ${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE}) · versão de teste",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
            }

            if (session != null) {
                MenuCard {
                    TextButton(
                        onClick = { confirmLogout = true },
                        enabled = !loggingOut,
                        modifier = Modifier.fillMaxWidth().heightIn(min = 52.dp),
                        colors = ButtonDefaults.textButtonColors(contentColor = ZeTheme.colors.dangerText),
                    ) {
                        Text(if (loggingOut) "Saindo…" else "Sair da conta", style = MaterialTheme.typography.labelLarge)
                    }
                }
            }
        }
    }
}

/** Conta > Aparência. */
@Composable
fun AppearanceScreen(onBack: () -> Unit, viewModel: AccountViewModel = hiltViewModel()) {
    val appearance by viewModel.appearance.collectAsStateWithLifecycle()
    SubScreen("Aparência", onBack) {
        Section(null) {
            Appearance.entries.forEach { option ->
                RadioRow(
                    title = option.title,
                    subtitle = if (option == Appearance.System) "Segue o modo escuro do celular" else null,
                    icon = when (option) {
                        Appearance.System -> ZeIcons.Auto
                        Appearance.Light -> ZeIcons.Sun
                        Appearance.Dark -> ZeIcons.Moon
                    },
                    selected = appearance == option,
                    onSelect = { viewModel.setAppearance(option) },
                )
            }
        }
    }
}

/** Conta > Servidor (para testes: nuvem ou o PC com o emulador). */
@Composable
fun ServerScreen(onBack: () -> Unit, viewModel: AccountViewModel = hiltViewModel()) {
    val server by viewModel.server.collectAsStateWithLifecycle()
    SubScreen("Servidor", onBack) {
        Section(null) {
            Server.entries.forEach { option ->
                RadioRow(
                    title = option.title,
                    subtitle = option.url.removeSuffix("/"),
                    icon = ZeIcons.Gear,
                    selected = server == option,
                    onSelect = { viewModel.setServer(option) },
                )
            }
        }
        Text(
            "Trocar de servidor apaga o catálogo guardado e sai da conta, porque cada servidor tem os seus dados.",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(horizontal = Spacing.xs),
        )
    }
}

/** Conta > Dados no aparelho: quanto o cache ocupa e como limpar. */
@Composable
fun StorageScreen(onBack: () -> Unit, viewModel: AccountViewModel = hiltViewModel()) {
    val cacheBytes by viewModel.cacheBytes.collectAsStateWithLifecycle()
    val clearing by viewModel.clearing.collectAsStateWithLifecycle()
    SubScreen("Dados no aparelho", onBack) {
        Section(null) {
            Row(
                Modifier.fillMaxWidth().padding(Spacing.md),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(Spacing.md),
            ) {
                Column(Modifier.weight(1f)) {
                    Text("Lojas, produtos e fotos", style = MaterialTheme.typography.bodyLarge)
                    Text(
                        cacheBytes?.let { "${formatBytes(it)} · abrem mesmo sem internet" } ?: "Calculando…",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
                OutlinedButton(
                    onClick = viewModel::clearCache,
                    enabled = !clearing,
                    colors = ButtonDefaults.outlinedButtonColors(contentColor = ZeTheme.colors.brandText),
                ) {
                    Text(if (clearing) "Limpando…" else "Limpar")
                }
            }
        }
        Text(
            "Guardar o catálogo economiza internet e deixa o app abrir sem sinal. Limpar não apaga o carrinho nem a conta.",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(horizontal = Spacing.xs),
        )
    }
}

@Composable
private fun SubScreen(title: String, onBack: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    Scaffold(topBar = { ZeTopBar(title, onBack = onBack) }) { padding ->
        Column(
            Modifier
                .padding(padding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Spacing.md)
                .navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(Spacing.md),
            content = content,
        )
    }
}

@Composable
private fun MenuCard(content: @Composable ColumnScope.() -> Unit) {
    Surface(shape = MaterialTheme.shapes.medium, color = MaterialTheme.colorScheme.surfaceContainer) {
        Column(content = content)
    }
}

@Composable
private fun MenuDivider() {
    HorizontalDivider(Modifier.padding(start = 56.dp), color = MaterialTheme.colorScheme.outlineVariant)
}

@Composable
private fun MenuRow(@DrawableRes icon: Int, title: String, detail: String?, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 56.dp)
            .clickable(onClick = onClick, role = Role.Button)
            .padding(horizontal = Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Spacing.md),
    ) {
        ZeIcon(icon, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
        // O título nunca quebra no meio ("Endere-ços"): quem encolhe é o detalhe à direita.
        // Sem peso, o título é medido primeiro e fica inteiro; o detalhe ocupa o resto, alinhado à direita.
        Text(title, style = MaterialTheme.typography.bodyLarge, maxLines = 1, softWrap = false)
        Box(Modifier.weight(1f), contentAlignment = Alignment.CenterEnd) {
            if (detail != null) {
                Text(
                    detail,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
        ZeIcon(ZeIcons.CaretRight, contentDescription = null, size = 16.dp, tint = MaterialTheme.colorScheme.outline)
    }
}

@Composable
private fun Section(title: String?, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(Spacing.sm), modifier = Modifier.padding(top = Spacing.sm)) {
        if (title != null) {
            Text(
                title,
                style = MaterialTheme.typography.titleSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(start = Spacing.xs).semantics { heading() },
            )
        }
        Surface(shape = MaterialTheme.shapes.medium, color = MaterialTheme.colorScheme.surfaceContainer) {
            Column(Modifier.selectableGroup()) { content() }
        }
    }
}

@Composable
private fun RadioRow(title: String, subtitle: String?, @DrawableRes icon: Int, selected: Boolean, onSelect: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 56.dp)
            .selectable(selected = selected, onClick = onSelect, role = Role.RadioButton)
            .padding(horizontal = Spacing.md, vertical = Spacing.sm),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Spacing.md),
    ) {
        ZeIcon(icon, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.bodyLarge)
            if (subtitle != null) {
                Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        RadioButton(
            selected = selected,
            onClick = null,
            colors = RadioButtonDefaults.colors(selectedColor = ZeTheme.colors.brand),
        )
    }
}

private fun formatBytes(bytes: Long): String = when {
    bytes < 1024 * 1024 -> "${bytes / 1024} KB"
    else -> String.format(Locale.ROOT, "%.1f MB", bytes / (1024.0 * 1024.0)).replace('.', ',')
}
