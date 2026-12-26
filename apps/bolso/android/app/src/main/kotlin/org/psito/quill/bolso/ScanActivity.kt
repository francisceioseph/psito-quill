package org.psito.quill.bolso

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.RectF
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.media.Image
import android.media.ImageReader
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.util.Size
import android.view.Gravity
import android.view.Surface
import android.view.TextureView
import android.view.View
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import com.google.zxing.BinaryBitmap
import com.google.zxing.NotFoundException
import com.google.zxing.PlanarYUVLuminanceSource
import com.google.zxing.ReaderException
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader

/**
 * Lê o QR de parear com a câmera do Android (D-135). Cada imagem é olhada na
 * memória e jogada fora: nada se grava nem sai daqui. Só aceita um código do
 * Quill; o resultado volta à [MainActivity].
 */
class ScanActivity : Activity(), TextureView.SurfaceTextureListener {
    private lateinit var preview: TextureView
    private lateinit var hint: TextView
    private var thread: HandlerThread? = null
    private var camera: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var reader: ImageReader? = null
    private var size = Size(1280, 720)
    private var opening = false
    private var asked = false
    private val qr = QRCodeReader()
    private var luma = ByteArray(0)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        asked = savedInstanceState?.getBoolean(ASKED) ?: false
        val gap = (16 * resources.displayMetrics.density).toInt()
        preview = TextureView(this).also { it.surfaceTextureListener = this }
        hint = TextView(this).apply {
            text = intent.getStringExtra("aim")
            textSize = 18f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            setPadding(gap, gap, gap, gap)
            accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
        }
        val cancel = Button(this).apply {
            text = intent.getStringExtra("cancel")
            setOnClickListener { finish() }
        }
        val bar = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setBackgroundColor(Color.argb(200, 0, 0, 0))
            setPadding(gap, gap, gap, gap)
            addView(hint)
            addView(cancel, LinearLayout.LayoutParams(-2, -2))
            // Por cima dos botões do sistema, a barra cresce.
            setOnApplyWindowInsetsListener { v, insets ->
                @Suppress("DEPRECATION")
                v.setPadding(gap, gap, gap, gap + insets.systemWindowInsetBottom)
                insets
            }
        }
        setContentView(FrameLayout(this).apply {
            addView(preview, FrameLayout.LayoutParams(-1, -1))
            addView(bar, FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM))
        })
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putBoolean(ASKED, asked)
    }

    override fun onResume() {
        super.onResume()
        if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
            open()
        } else if (!asked) {
            asked = true
            requestPermissions(arrayOf(Manifest.permission.CAMERA), 1)
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<String>, results: IntArray) {
        // Vazio: a pergunta foi interrompida, e volta com a tela.
        if (results.isEmpty()) asked = false
        else if (results[0] != PackageManager.PERMISSION_GRANTED) end(DENIED)
    }

    override fun onPause() {
        close()
        super.onPause()
    }

    private fun end(code: Int, text: String? = null) {
        if (isFinishing) return
        setResult(code, text?.let { Intent().putExtra(CODE, it) })
        finish()
    }

    // ---------------------------------------------------------- a câmera --

    @SuppressLint("MissingPermission")
    private fun open() {
        if (opening || !preview.isAvailable || isFinishing) return
        if (checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) return
        opening = true
        val worker = HandlerThread("leitor").also { it.start() }
        thread = worker
        val work = Handler(worker.looper)
        try {
            val manager = getSystemService(Context.CAMERA_SERVICE) as CameraManager
            val id = manager.cameraIdList.firstOrNull {
                manager.getCameraCharacteristics(it).get(CameraCharacteristics.LENS_FACING) ==
                    CameraCharacteristics.LENS_FACING_BACK
            } ?: manager.cameraIdList.firstOrNull() ?: return end(FAILED)
            val traits = manager.getCameraCharacteristics(id)
            // Perto de 1280 × 720: chega para um QR, e não gasta à toa.
            size = traits.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
                ?.getOutputSizes(ImageFormat.YUV_420_888)
                ?.minByOrNull { Math.abs(it.width * it.height - 1280 * 720) } ?: size
            val images = ImageReader.newInstance(size.width, size.height, ImageFormat.YUV_420_888, 2)
            reader = images
            images.setOnImageAvailableListener({ r ->
                try {
                    r.acquireLatestImage()?.use { look(it) }
                } catch (e: IllegalStateException) {
                    // A tela fechou no meio da leitura.
                }
            }, work)
            val focus = traits.get(CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES)
                ?.contains(CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE) ?: false
            fit()
            manager.openCamera(id, object : CameraDevice.StateCallback() {
                override fun onOpened(device: CameraDevice) {
                    if (reader !== images) return device.close()
                    camera = device
                    start(device, images, focus)
                }

                override fun onDisconnected(device: CameraDevice) = device.close()

                override fun onError(device: CameraDevice, error: Int) {
                    device.close()
                    end(FAILED)
                }
            }, Handler(mainLooper))
        } catch (e: Exception) {
            // Outro app com a câmera, ou ela bloqueada pelo sistema.
            end(FAILED)
        }
    }

    private fun start(device: CameraDevice, images: ImageReader, focus: Boolean) {
        val texture = preview.surfaceTexture ?: return
        texture.setDefaultBufferSize(size.width, size.height)
        val screen = Surface(texture)
        try {
            @Suppress("DEPRECATION")
            device.createCaptureSession(listOf(screen, images.surface), object : CameraCaptureSession.StateCallback() {
                override fun onConfigured(s: CameraCaptureSession) {
                    if (camera !== device) return
                    session = s
                    try {
                        val ask = device.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW)
                        ask.addTarget(screen)
                        ask.addTarget(images.surface)
                        if (focus) {
                            ask.set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
                        }
                        s.setRepeatingRequest(ask.build(), null, null)
                    } catch (e: Exception) {
                        end(FAILED)
                    }
                }

                override fun onConfigureFailed(s: CameraCaptureSession) = end(FAILED)
            }, Handler(mainLooper))
        } catch (e: Exception) {
            end(FAILED)
        }
    }

    private fun close() {
        session = null
        camera?.close()
        camera = null
        thread?.quitSafely()
        thread?.join(500)
        thread = null
        reader?.close()
        reader = null
        opening = false
    }

    // -------------------------------------------------------- a leitura --

    /** Procura um QR em [image], só na claridade dela. Na thread do leitor. */
    private fun look(image: Image) {
        val plane = image.planes[0]
        val stride = plane.rowStride
        val bytes = plane.buffer
        if (luma.size != stride * image.height) luma = ByteArray(stride * image.height)
        // A última linha pode vir sem a sobra.
        bytes.get(luma, 0, minOf(bytes.remaining(), luma.size))
        val source = PlanarYUVLuminanceSource(luma, stride, image.height, 0, 0, image.width, image.height, false)
        val text = try {
            qr.decode(BinaryBitmap(HybridBinarizer(source))).text
        } catch (e: NotFoundException) {
            return
        } catch (e: ReaderException) {
            return
        } finally {
            qr.reset()
        }
        runOnUiThread {
            if (text.startsWith("psitoquill://")) end(RESULT_OK, text)
            else hint.text = intent.getStringExtra("wrong")
        }
    }

    // --------------------------------------------------------- a imagem --

    /** Enche a tela sem esticar: o que sobra fica de fora. */
    private fun fit() {
        val w = preview.width.toFloat()
        val h = preview.height.toFloat()
        if (w == 0f || h == 0f) return
        @Suppress("DEPRECATION")
        val turn = windowManager.defaultDisplay.rotation
        val sideways = turn == Surface.ROTATION_90 || turn == Surface.ROTATION_270
        val view = RectF(0f, 0f, w, h)
        val m = Matrix()
        // A imagem chega em pé na posição natural do aparelho, esticada na vista.
        val image = RectF(0f, 0f, size.height.toFloat(), size.width.toFloat())
        image.offset(view.centerX() - image.centerX(), view.centerY() - image.centerY())
        m.setRectToRect(view, image, Matrix.ScaleToFit.FILL)
        val (iw, ih) = if (sideways) image.height() to image.width() else image.width() to image.height()
        val scale = maxOf(w / iw, h / ih)
        m.postScale(scale, scale, view.centerX(), view.centerY())
        if (turn != Surface.ROTATION_0) {
            m.postRotate((360 - 90 * turn) % 360f, view.centerX(), view.centerY())
        }
        preview.setTransform(m)
    }

    override fun onSurfaceTextureAvailable(texture: SurfaceTexture, width: Int, height: Int) = open()

    override fun onSurfaceTextureSizeChanged(texture: SurfaceTexture, width: Int, height: Int) = fit()

    override fun onSurfaceTextureDestroyed(texture: SurfaceTexture) = true

    override fun onSurfaceTextureUpdated(texture: SurfaceTexture) {}

    companion object {
        const val CODE = "codigo"
        const val DENIED = RESULT_FIRST_USER
        const val FAILED = RESULT_FIRST_USER + 1
        private const val ASKED = "perguntou"
    }
}
