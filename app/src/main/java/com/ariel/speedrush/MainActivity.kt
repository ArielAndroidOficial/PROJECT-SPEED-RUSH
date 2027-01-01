package com.ariel.speedrush

import android.app.Activity
import android.os.Bundle
import android.view.MotionEvent
import android.view.View
import android.widget.FrameLayout
import android.widget.TextView
import android.graphics.Color
import android.opengl.GLES20
import android.opengl.GLSurfaceView
import android.opengl.Matrix
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.max
import kotlin.math.min

class MainActivity : Activity() {
    private lateinit var game: SpeedRushView
    private lateinit var speedText: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.systemUiVisibility = (View.SYSTEM_UI_FLAG_FULLSCREEN or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY)
        val root = FrameLayout(this)
        game = SpeedRushView(this)
        root.addView(game)
        speedText = TextView(this).apply {
            text = "000 KM/H"
            textSize = 22f
            setTextColor(Color.WHITE)
            setShadowLayer(5f, 2f, 2f, Color.BLACK)
            setPadding(24, 18, 18, 18)
        }
        root.addView(speedText)
        setContentView(root)
        game.onSpeed = { value -> runOnUiThread { speedText.text = "%03d KM/H".format(value) } }
    }

    override fun onResume() { super.onResume(); game.onResume() }
    override fun onPause() { game.onPause(); super.onPause() }
}

private class SpeedRushView(context: android.content.Context) : GLSurfaceView(context) {
    private val gameRenderer = TrackRenderer()
    var onSpeed: ((Int) -> Unit)? = null

    init {
        setEGLContextClientVersion(2)
        setRenderer(gameRenderer)
        renderMode = RENDERMODE_CONTINUOUSLY
        gameRenderer.speedCallback = { onSpeed?.invoke(it) }
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_MOVE -> {
                val x = event.x / width.coerceAtLeast(1)
                gameRenderer.steer = when { x < 0.34f -> -1f; x > 0.66f -> 1f; else -> 0f }
                gameRenderer.accelerating = event.y > height * 0.45f
                return true
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                gameRenderer.steer = 0f
                gameRenderer.accelerating = false
                return true
            }
        }
        return true
    }
}

private class TrackRenderer : GLSurfaceView.Renderer {
    @Volatile var steer = 0f
    @Volatile var accelerating = false
    var speedCallback: ((Int) -> Unit)? = null
    private var program = 0
    private var positionHandle = 0
    private var colorHandle = 0
    private var matrixHandle = 0
    private val projection = FloatArray(16)
    private val view = FloatArray(16)
    private val model = FloatArray(16)
    private val mvp = FloatArray(16)
    private var speed = 0f
    private var carX = 0f
    private var lastTime = System.nanoTime()
    private var lastHudUpdate = 0L
    private val vertices = floatArrayOf(
        -1f,-1f,1f, 1f,-1f,1f, 1f,1f,1f, -1f,-1f,1f, 1f,1f,1f, -1f,1f,1f,
        -1f,-1f,-1f, -1f,1f,-1f, 1f,1f,-1f, -1f,-1f,-1f, 1f,1f,-1f, 1f,-1f,-1f,
        -1f,-1f,-1f, -1f,-1f,1f, -1f,1f,1f, -1f,-1f,-1f, -1f,1f,1f, -1f,1f,-1f,
        1f,-1f,-1f, 1f,1f,-1f, 1f,1f,1f, 1f,-1f,-1f, 1f,1f,1f, 1f,-1f,1f,
        -1f,1f,-1f, -1f,1f,1f, 1f,1f,1f, -1f,1f,-1f, 1f,1f,1f, 1f,1f,-1f,
        -1f,-1f,-1f, 1f,-1f,-1f, 1f,-1f,1f, -1f,-1f,-1f, 1f,-1f,1f, -1f,-1f,1f
    )
    private val vertexShader = "attribute vec4 aPosition; uniform mat4 uMvp; void main(){ gl_Position=uMvp*aPosition; }"
    private val fragmentShader = "precision mediump float; uniform vec4 uColor; void main(){ gl_FragColor=uColor; }"

    override fun onSurfaceCreated(gl: javax.microedition.khronos.opengles.GL10?, config: javax.microedition.khronos.egl.EGLConfig?) {
        GLES20.glClearColor(0.45f, 0.72f, 0.92f, 1f)
        GLES20.glEnable(GLES20.GL_DEPTH_TEST)
        program = GLES20.glCreateProgram()
        GLES20.glAttachShader(program, compile(GLES20.GL_VERTEX_SHADER, vertexShader))
        GLES20.glAttachShader(program, compile(GLES20.GL_FRAGMENT_SHADER, fragmentShader))
        GLES20.glLinkProgram(program)
        positionHandle = GLES20.glGetAttribLocation(program, "aPosition")
        colorHandle = GLES20.glGetUniformLocation(program, "uColor")
        matrixHandle = GLES20.glGetUniformLocation(program, "uMvp")
    }

    override fun onSurfaceChanged(gl: javax.microedition.khronos.opengles.GL10?, width: Int, height: Int) {
        GLES20.glViewport(0, 0, width, height)
        Matrix.perspectiveM(projection, 0, 62f, width.toFloat() / max(1, height), 0.1f, 100f)
        Matrix.setLookAtM(view, 0, 0f, 4f, 8.5f, 0f, 0f, -8f, 0f, 1f, 0f)
    }

    override fun onDrawFrame(gl: javax.microedition.khronos.opengles.GL10?) {
        val now = System.nanoTime()
        val dt = min(0.05f, (now - lastTime) / 1_000_000_000f)
        lastTime = now
        speed = (speed + (if (accelerating) 42f else -28f) * dt).coerceIn(0f, 280f)
        carX = (carX + steer * dt * (1.2f + speed / 100f)).coerceIn(-2.2f, 2.2f)
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT or GLES20.GL_DEPTH_BUFFER_BIT)
        GLES20.glUseProgram(program)
        drawBox(0f, -1.05f, -12f, 14f, .12f, 34f, .16f, .40f, .17f)
        drawBox(0f, -.92f, -12f, 7.5f, .08f, 34f, .12f, .13f, .16f)
        for (z in -28..4 step 4) drawBox(0f, -.82f, z.toFloat(), .055f, .025f, 1.7f, .95f, .91f, .72f)
        drawBox(-3.75f, -.78f, -10f, .12f, .08f, 34f, .85f, .12f, .10f)
        drawBox(3.75f, -.78f, -10f, .12f, .08f, 34f, .85f, .12f, .10f)
        drawBox(carX, -.42f, 1f, .78f, .34f, 1.45f, .80f, .08f, .05f)
        drawBox(carX, -.08f, 1.05f, .48f, .28f, .72f, .08f, .16f, .28f)
        drawBox(carX - .57f, -.65f, 1.2f, .16f, .22f, .32f, .025f, .025f, .03f)
        drawBox(carX + .57f, -.65f, 1.2f, .16f, .22f, .32f, .025f, .025f, .03f)
        if (now - lastHudUpdate > 150_000_000L) {
            lastHudUpdate = now
            speedCallback?.invoke(speed.toInt())
        }
    }

    private fun drawBox(x: Float, y: Float, z: Float, w: Float, h: Float, d: Float, r: Float, g: Float, b: Float) {
        val buffer = ByteBuffer.allocateDirect(vertices.size * 4).order(ByteOrder.nativeOrder()).asFloatBuffer()
        buffer.put(vertices).position(0)
        Matrix.setIdentityM(model, 0)
        Matrix.translateM(model, 0, x, y, z)
        Matrix.scaleM(model, 0, w, h, d)
        val mv = FloatArray(16)
        Matrix.multiplyMM(mv, 0, view, 0, model, 0)
        Matrix.multiplyMM(mvp, 0, projection, 0, mv, 0)
        GLES20.glUniformMatrix4fv(matrixHandle, 1, false, mvp, 0)
        GLES20.glUniform4f(colorHandle, r, g, b, 1f)
        GLES20.glEnableVertexAttribArray(positionHandle)
        GLES20.glVertexAttribPointer(positionHandle, 3, GLES20.GL_FLOAT, false, 0, buffer)
        GLES20.glDrawArrays(GLES20.GL_TRIANGLES, 0, 36)
        GLES20.glDisableVertexAttribArray(positionHandle)
    }

    private fun compile(type: Int, source: String): Int {
        val shader = GLES20.glCreateShader(type)
        GLES20.glShaderSource(shader, source)
        GLES20.glCompileShader(shader)
        return shader
    }
}
