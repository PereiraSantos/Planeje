package com.example.planeje

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream

class BackupFileHandler(private val activity: Activity) {
    companion object {
        const val CHANNEL = "com.br.planeje/backup"
        private const val REQUEST_CODE_CREATE_BACKUP = 4102
        private const val REQUEST_CODE_PICK_BACKUP = 4103
        private val SQLITE_HEADER = "SQLite format 3\u0000".toByteArray(Charsets.US_ASCII)
    }

    private var pendingResult: MethodChannel.Result? = null
    private var pendingSourcePath: String? = null
    private var pendingFileName: String? = null

    fun register(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                handleMethodCall(call, result)
            }
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "saveBackup" -> {
                if (pendingResult != null) {
                    result.error("ALREADY_ACTIVE", "Já existe uma operação de backup em andamento.", null)
                    return
                }

                val fileName = call.argument<String>("fileName") ?: "backup.db"
                val sourcePath = call.argument<String>("sourcePath")
                val sourceFile = resolveDatabaseFile(sourcePath)

                if (!sourceFile.exists()) {
                    result.error("DB_NOT_FOUND", "Banco de dados não encontrado.", null)
                    return
                }

                pendingResult = result
                pendingSourcePath = sourceFile.absolutePath
                pendingFileName = fileName

                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/octet-stream"
                    putExtra(Intent.EXTRA_TITLE, fileName)
                }

                try {
                    activity.startActivityForResult(intent, REQUEST_CODE_CREATE_BACKUP)
                } catch (e: Exception) {
                    clearPending()
                    result.error("INTENT_ERROR", "Não foi possível abrir o seletor de pastas: ${e.message}", null)
                }
            }

            "deleteBackup" -> {
                val uriString = call.argument<String>("uri")
                if (uriString.isNullOrEmpty()) {
                    result.success(false)
                    return
                }

                try {
                    val uri = Uri.parse(uriString)
                    val deleted = DocumentsContract.deleteDocument(activity.contentResolver, uri)
                    result.success(deleted)
                } catch (_: Exception) {
                    result.success(false)
                }
            }

            "shareBackup" -> {
                val uriString = call.argument<String>("uri")
                if (uriString.isNullOrEmpty()) {
                    result.error("INVALID_URI", "URI de backup inválida.", null)
                    return
                }

                try {
                    val uri = Uri.parse(uriString)
                    val shareIntent = Intent(Intent.ACTION_SEND).apply {
                        type = "application/octet-stream"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    activity.startActivity(Intent.createChooser(shareIntent, "Compartilhar backup"))
                    result.success(true)
                } catch (e: Exception) {
                    result.error("SHARE_ERROR", "Erro ao compartilhar backup: ${e.message}", null)
                }
            }

            "pickBackup" -> {
                if (pendingResult != null) {
                    result.error("ALREADY_ACTIVE", "Já existe uma operação de arquivo em andamento.", null)
                    return
                }

                pendingResult = result

                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val downloadsUri = Uri.parse("content://com.android.externalstorage.documents/document/primary%3ADownload")
                        putExtra(DocumentsContract.EXTRA_INITIAL_URI, downloadsUri)
                    }
                }

                try {
                    activity.startActivityForResult(intent, REQUEST_CODE_PICK_BACKUP)
                } catch (e: Exception) {
                    clearPending()
                    result.error("INTENT_ERROR", "Não foi possível abrir o seletor de arquivos: ${e.message}", null)
                }
            }

            "restoreBackup" -> {
                val uriString = call.argument<String>("uri")
                val targetPath = call.argument<String>("targetPath")

                if (uriString.isNullOrEmpty()) {
                    result.error("INVALID_URI", "Nenhum arquivo de backup selecionado.", null)
                    return
                }

                restoreDatabaseFromUri(Uri.parse(uriString), targetPath, result)
            }

            else -> result.notImplemented()
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == REQUEST_CODE_PICK_BACKUP) {
            handlePickBackupResult(resultCode, data)
            return true
        }
        if (requestCode != REQUEST_CODE_CREATE_BACKUP) return false

        val result = pendingResult
        val sourcePath = pendingSourcePath
        val fallbackFileName = pendingFileName ?: "backup.db"
        clearPending()

        if (result == null) return true

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(null)
            return true
        }

        val uri = data.data!!

        try {
            val sourceFile = resolveDatabaseFile(sourcePath)
            if (!sourceFile.exists()) {
                result.error("DB_NOT_FOUND", "Banco de dados não encontrado.", null)
                return true
            }

            try {
                val takeFlags = data.flags and (
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                )
                if (takeFlags != 0) {
                    activity.contentResolver.takePersistableUriPermission(uri, takeFlags)
                }
            } catch (_: SecurityException) {
                // Alguns provedores externos não suportam permissão persistente; o salvamento continua normalmente.
            }

            activity.contentResolver.openOutputStream(uri, "wt")?.use { outputStream ->
                FileInputStream(sourceFile).use { inputStream ->
                    inputStream.copyTo(outputStream)
                }
                outputStream.flush()
            } ?: run {
                result.error("OUTPUT_STREAM_ERROR", "Não foi possível abrir o destino para salvar o backup.", null)
                return true
            }

            val displayName = queryDisplayName(uri) ?: fallbackFileName
            result.success(
                mapOf(
                    "uri" to uri.toString(),
                    "name" to displayName,
                )
            )
        } catch (e: Exception) {
            result.error("BACKUP_ERROR", "Erro ao salvar backup: ${e.message}", null)
        }

        return true
    }

    private fun handlePickBackupResult(resultCode: Int, data: Intent?) {
        val result = pendingResult
        clearPending()

        if (result == null) return

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(null)
            return
        }

        val uri = data.data!!

        try {
            val takeFlags = data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
            if (takeFlags != 0) {
                activity.contentResolver.takePersistableUriPermission(uri, takeFlags)
            }
        } catch (_: SecurityException) {
            // Alguns provedores não suportam permissão persistente; a leitura temporária continua válida.
        }

        val displayName = queryDisplayName(uri) ?: "backup.db"
        result.success(
            mapOf(
                "uri" to uri.toString(),
                "name" to displayName,
            )
        )
    }

    private fun restoreDatabaseFromUri(uri: Uri, targetPath: String?, result: MethodChannel.Result) {
        val targetFile = resolveTargetDatabaseFile(targetPath)
        targetFile.parentFile?.mkdirs()
        val tempFile = File(targetFile.parentFile, "${targetFile.name}.restore_tmp")

        try {
            activity.contentResolver.openInputStream(uri)?.use { inputStream ->
                FileOutputStream(tempFile).use { outputStream ->
                    inputStream.copyTo(outputStream)
                    outputStream.flush()
                }
            } ?: run {
                tempFile.delete()
                result.error("INPUT_STREAM_ERROR", "Não foi possível ler o arquivo selecionado.", null)
                return
            }

            if (!isValidSqliteFile(tempFile)) {
                tempFile.delete()
                result.error("INVALID_DB", "O arquivo selecionado não é um banco de dados SQLite válido.", null)
                return
            }

            File("${targetFile.absolutePath}-wal").delete()
            File("${targetFile.absolutePath}-shm").delete()
            File("${targetFile.absolutePath}-journal").delete()

            if (targetFile.exists()) {
                targetFile.delete()
            }

            if (!tempFile.renameTo(targetFile)) {
                FileInputStream(tempFile).use { input ->
                    FileOutputStream(targetFile).use { output ->
                        input.copyTo(output)
                        output.flush()
                    }
                }
                tempFile.delete()
            }

            result.success(true)
        } catch (e: Exception) {
            tempFile.delete()
            result.error("RESTORE_ERROR", "Erro ao restaurar banco de dados: ${e.message}", null)
        }
    }

    private fun isValidSqliteFile(file: File): Boolean {
        if (!file.exists() || file.length() < SQLITE_HEADER.size) return false
        val header = ByteArray(SQLITE_HEADER.size)
        FileInputStream(file).use { input ->
            val read = input.read(header)
            if (read != SQLITE_HEADER.size) return false
        }
        return header.contentEquals(SQLITE_HEADER)
    }

    private fun resolveTargetDatabaseFile(targetPath: String?): File {
        if (!targetPath.isNullOrEmpty()) {
            return File(targetPath)
        }
        return activity.getDatabasePath("app_database.db")
    }

    private fun resolveDatabaseFile(sourcePath: String?): File {
        if (!sourcePath.isNullOrEmpty()) {
            val file = File(sourcePath)
            if (file.exists()) return file
        }
        return activity.getDatabasePath("app_database.db")
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            activity.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (index >= 0) cursor.getString(index) else null
                } else {
                    null
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun clearPending() {
        pendingResult = null
        pendingSourcePath = null
        pendingFileName = null
    }
}
