package com.zereboco.app.ui.account

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.unit.dp
import com.zereboco.app.designsystem.component.UserAvatar
import com.zereboco.app.designsystem.component.ZeTextButton
import com.zereboco.app.designsystem.icon.ZeIcon
import com.zereboco.app.designsystem.icon.ZeIcons
import com.zereboco.app.designsystem.theme.ZeTheme
import java.io.File

/**
 * Avatar grande da Conta. Com conta: tocar escolhe uma foto (seletor do sistema, sem pedir
 * permissão de galeria); com foto, pergunta se troca ou remove. Sem conta: só as iniciais.
 */
@Composable
fun ProfilePhoto(
    initials: String,
    photo: File?,
    signedIn: Boolean,
    busy: Boolean,
    onPick: (Uri) -> Unit,
    onRemove: () -> Unit,
) {
    var asking by rememberSaveable { mutableStateOf(false) }
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) onPick(uri)
    }
    val pick = { picker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }

    if (asking) {
        AlertDialog(
            onDismissRequest = { asking = false },
            title = { Text("Foto de perfil") },
            text = { Text("A loja e o entregador veem essa foto no seu pedido.") },
            confirmButton = { ZeTextButton("Trocar foto", onClick = { asking = false; pick() }) },
            dismissButton = {
                TextButton(
                    onClick = { asking = false; onRemove() },
                    colors = ButtonDefaults.textButtonColors(contentColor = ZeTheme.colors.dangerText),
                ) { Text("Remover") }
            },
        )
    }

    val description = when {
        !signedIn -> "Foto de perfil"
        photo == null -> "Adicionar foto de perfil"
        else -> "Trocar foto de perfil"
    }
    Box(
        Modifier
            .size(96.dp)
            .then(
                if (signedIn && !busy) {
                    Modifier.clip(CircleShape).clickable(role = Role.Button) { if (photo == null) pick() else asking = true }
                } else {
                    Modifier
                },
            )
            .clearAndSetSemantics {
                contentDescription = if (busy) "$description, enviando" else description
                if (signedIn) role = Role.Button
            },
        contentAlignment = Alignment.Center,
    ) {
        UserAvatar(initials, photo = photo, size = 88.dp)
        if (busy) {
            Box(Modifier.size(88.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.35f)), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = Color.White, strokeWidth = 3.dp, modifier = Modifier.size(32.dp))
            }
        } else if (signedIn) {
            // Selo de câmera: deixa claro que a foto pode ser trocada.
            Box(
                Modifier
                    .align(Alignment.BottomEnd)
                    .offset(x = (-2).dp, y = (-2).dp)
                    .size(30.dp)
                    .clip(CircleShape)
                    .background(MaterialTheme.colorScheme.surface)
                    .border(1.dp, MaterialTheme.colorScheme.outlineVariant, CircleShape),
                contentAlignment = Alignment.Center,
            ) {
                ZeIcon(ZeIcons.Camera, contentDescription = null, size = 16.dp, tint = MaterialTheme.colorScheme.onSurface)
            }
        }
    }
}
