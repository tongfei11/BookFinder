package com.tongfei11.bookfinder

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract

internal fun Context.findSafChildByName(treeUri: Uri, fileName: String): Uri? {
    val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(
        treeUri,
        DocumentsContract.getTreeDocumentId(treeUri)
    )
    val projection = arrayOf(
        DocumentsContract.Document.COLUMN_DOCUMENT_ID,
        DocumentsContract.Document.COLUMN_DISPLAY_NAME
    )
    contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
        val idCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
        val nameCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
        while (cursor.moveToNext()) {
            if (idCol < 0 || nameCol < 0) continue
            val name = cursor.getString(nameCol) ?: continue
            if (name == fileName) {
                val docId = cursor.getString(idCol) ?: continue
                return DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
            }
        }
    }
    return null
}

internal fun Context.writeSafTreeTextFile(
    treeUriStr: String,
    fileName: String,
    content: String
): Boolean {
    val treeUri = Uri.parse(treeUriStr)
    var targetUri = findSafChildByName(treeUri, fileName)
    if (targetUri == null) {
        val parentDocUri = DocumentsContract.buildDocumentUriUsingTree(
            treeUri,
            DocumentsContract.getTreeDocumentId(treeUri)
        )
        targetUri = DocumentsContract.createDocument(
            contentResolver,
            parentDocUri,
            "application/json",
            fileName
        ) ?: return false
    }
    val stream = contentResolver.openOutputStream(targetUri, "wt")
        ?: contentResolver.openOutputStream(targetUri, "w")
        ?: return false
    stream.use { output ->
        output.write(content.toByteArray(Charsets.UTF_8))
        output.flush()
    }
    return true
}
