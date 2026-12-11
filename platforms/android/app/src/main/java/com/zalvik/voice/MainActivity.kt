package com.zalvik.voice

import android.Manifest
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import android.os.Bundle
import android.speech.tts.TextToSpeech
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import com.zalvik.voice.ui.theme.ZalvikVoiceTheme
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.Locale

class MainActivity : ComponentActivity(), TextToSpeech.OnInitListener {
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var recorder: MediaRecorder? = null
    private var player: MediaPlayer? = null

    private val requestMicPermission = registerForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) {}

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        tts = TextToSpeech(this, this)
        setContent {
            ZalvikVoiceTheme {
                ZalvikAndroidApp()
            }
        }
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            tts?.language = Locale.US
            ttsReady = true
        }
    }

    override fun onDestroy() {
        tts?.shutdown()
        recorder?.release()
        player?.release()
        super.onDestroy()
    }

    @Composable
    private fun ZalvikAndroidApp() {
        var tab by remember { mutableIntStateOf(0) }
        var script by remember { mutableStateOf("Hello from Zalvik Voice on Android. Local offline TTS or LAN workstation synthesis.") }
        var serverUrl by remember { mutableStateOf("http://192.168.1.10:8765") }
        var token by remember { mutableStateOf("") }
        var useRemote by remember { mutableStateOf(false) }
        var statusMsg by remember { mutableStateOf("Ready") }
        var isBusy by remember { mutableStateOf(false) }
        var isRecording by remember { mutableStateOf(false) }
        var lastWav by remember { mutableStateOf<File?>(null) }
        val scope = rememberCoroutineScope()

        Scaffold(
            bottomBar = {
                NavigationBar {
                    NavigationBarItem(selected = tab == 0, onClick = { tab = 0 }, icon = { Icon(Icons.Default.Home, null) }, label = { Text("Create") })
                    NavigationBarItem(selected = tab == 1, onClick = { tab = 1 }, icon = { Icon(Icons.Default.Mic, null) }, label = { Text("Record") })
                    NavigationBarItem(selected = tab == 2, onClick = { tab = 2 }, icon = { Icon(Icons.Default.Settings, null) }, label = { Text("Server") })
                }
            }
        ) { padding ->
            Column(
                modifier = Modifier
                    .padding(padding)
                    .padding(16.dp)
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Text("Zalvik Voice Mobile", style = MaterialTheme.typography.headlineSmall)

                when (tab) {
                    0 -> {
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            FilterChip(selected = !useRemote, onClick = { useRemote = false }, label = { Text("On-Device Offline") })
                            FilterChip(selected = useRemote, onClick = { useRemote = true }, label = { Text("Workstation LAN") })
                        }
                        OutlinedTextField(
                            value = script,
                            onValueChange = { script = it },
                            label = { Text("Script") },
                            minLines = 4,
                            modifier = Modifier.fillMaxWidth()
                        )
                        Button(
                            enabled = !isBusy,
                            modifier = Modifier.fillMaxWidth(),
                            onClick = {
                                if (!useRemote) {
                                    if (ttsReady) {
                                        tts?.speak(script, TextToSpeech.QUEUE_FLUSH, null, "zalvik-tts")
                                        statusMsg = "Spoken via Android offline engine"
                                    } else {
                                        statusMsg = "Android TTS initializing"
                                    }
                                } else {
                                    scope.launch {
                                        isBusy = true
                                        statusMsg = "Synthesizing on workstation..."
                                        try {
                                            val outFile = synthesizeRemote(serverUrl, token, script)
                                            lastWav = outFile
                                            playAudioFile(outFile)
                                            statusMsg = "Played remote WAV (${outFile.length() / 1024} KB)"
                                        } catch (e: Exception) {
                                            statusMsg = "Error: ${e.message}"
                                        } finally {
                                            isBusy = false
                                        }
                                    }
                                }
                            }
                        ) {
                            Icon(Icons.Default.PlayArrow, null)
                            Spacer(Modifier.width(8.dp))
                            Text(if (useRemote) "Synthesize on Workstation" else "Speak Offline")
                        }
                        lastWav?.let { file ->
                            OutlinedButton(onClick = { playAudioFile(file) }, modifier = Modifier.fillMaxWidth()) {
                                Text("Replay Last Remote Clip")
                            }
                        }
                    }

                    1 -> {
                        Text("Record reference clip locally to this Android device.", style = MaterialTheme.typography.bodyMedium)
                        Button(
                            modifier = Modifier.fillMaxWidth(),
                            onClick = {
                                if (!isRecording) {
                                    if (ContextCompat.checkSelfPermission(this@MainActivity, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                                        requestMicPermission.launch(Manifest.permission.RECORD_AUDIO)
                                        statusMsg = "Granted permission? Tap Record again."
                                        return@Button
                                    }
                                    val dest = File(cacheDir, "zalvik_mic_${System.currentTimeMillis()}.m4a")
                                    recorder = (if (Build.VERSION.SDK_INT >= 31) MediaRecorder(this@MainActivity) else @Suppress("DEPRECATION") MediaRecorder()).apply {
                                        setAudioSource(MediaRecorder.AudioSource.MIC)
                                        setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                                        setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                                        setOutputFile(dest.absolutePath)
                                        prepare()
                                        start()
                                    }
                                    lastWav = dest
                                    isRecording = true
                                    statusMsg = "Recording locally..."
                                } else {
                                    recorder?.stop()
                                    recorder?.release()
                                    recorder = null
                                    isRecording = false
                                    statusMsg = "Saved ${lastWav?.name}"
                                }
                            }
                        ) {
                            Text(if (isRecording) "Stop Recording" else "Start Mic Recording")
                        }
                        lastWav?.let { f ->
                            OutlinedButton(onClick = { playAudioFile(f) }, modifier = Modifier.fillMaxWidth()) {
                                Text("Play Recording (${f.name})")
                            }
                        }
                    }

                    else -> {
                        OutlinedTextField(
                            value = serverUrl,
                            onValueChange = { serverUrl = it },
                            label = { Text("Workstation / Docker URL") },
                            modifier = Modifier.fillMaxWidth()
                        )
                        OutlinedTextField(
                            value = token,
                            onValueChange = { token = it },
                            label = { Text("Optional Bearer Token") },
                            visualTransformation = PasswordVisualTransformation(),
                            modifier = Modifier.fillMaxWidth()
                        )
                        Button(
                            modifier = Modifier.fillMaxWidth(),
                            onClick = {
                                scope.launch {
                                    statusMsg = checkServerHealth(serverUrl)
                                }
                            }
                        ) {
                            Text("Test Workstation Connection")
                        }
                        Text("Licensed under GNU AGPL-3.0. Audio stays on your device or local LAN server.", style = MaterialTheme.typography.bodySmall)
                    }
                }

                Text(statusMsg, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary)
            }
        }
    }

    private fun playAudioFile(file: File) {
        player?.release()
        player = MediaPlayer().apply {
            setDataSource(file.absolutePath)
            prepare()
            start()
        }
    }

    private suspend fun checkServerHealth(baseUrl: String): String = withContext(Dispatchers.IO) {
        try {
            val conn = URL("${baseUrl.trimEnd('/')}/health").openConnection() as HttpURLConnection
            conn.connectTimeout = 4000
            conn.readTimeout = 4000
            val code = conn.responseCode
            val body = conn.inputStream.bufferedReader().readText()
            if (code in 200..299) "Connected ($body)" else "HTTP $code"
        } catch (e: Exception) {
            "Unreachable: ${e.message}"
        }
    }

    private suspend fun synthesizeRemote(baseUrl: String, token: String, input: String): File = withContext(Dispatchers.IO) {
        val url = URL("${baseUrl.trimEnd('/')}/v1/audio/speech")
        val conn = url.openConnection() as HttpURLConnection
        conn.requestMethod = "POST"
        conn.doOutput = true
        conn.connectTimeout = 10000
        conn.readTimeout = 90000
        conn.setRequestProperty("Content-Type", "application/json")
        if (token.isNotBlank()) {
            conn.setRequestProperty("Authorization", "Bearer ${token.trim()}")
        }
        val json = JSONObject()
            .put("model", "kitten-tts-mini")
            .put("input", input)
            .put("voice", "kitten:Jasper")
            .put("fx_preset", "broadcast_warm")
            .put("response_format", "wav")
        conn.outputStream.use { it.write(json.toString().toByteArray(Charsets.UTF_8)) }
        if (conn.responseCode !in 200..299) {
            throw IllegalStateException("HTTP ${conn.responseCode}")
        }
        val out = File(cacheDir, "remote_${System.currentTimeMillis()}.wav")
        conn.inputStream.use { inp -> out.outputStream().use { inp.copyTo(it) } }
        out
    }
}
