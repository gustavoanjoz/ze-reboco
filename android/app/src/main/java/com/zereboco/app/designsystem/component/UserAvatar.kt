package com.zereboco.app.designsystem.component

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.Dp
import coil3.compose.AsyncImage
import java.io.File

/**
 * Foto de perfil quando houver; senão, as iniciais. A foto vem de um arquivo local pequeno
 * (384 px), então não depende de internet para aparecer.
 */
@Composable
fun UserAvatar(initials: String, photo: File?, size: Dp, modifier: Modifier = Modifier, onBrand: Boolean = false) {
    if (photo == null) {
        InitialsAvatar(initials, size = size, modifier = modifier, onBrand = onBrand)
        return
    }
    Box(modifier.size(size).clip(CircleShape).background(MaterialTheme.colorScheme.secondaryContainer)) {
        AsyncImage(
            model = photo,
            contentDescription = null,
            contentScale = ContentScale.Crop,
            modifier = Modifier.size(size),
        )
    }
}
