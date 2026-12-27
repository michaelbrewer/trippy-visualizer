import Foundation
import OpenGL.GL3

public struct ShaderError: Error, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}

public enum OverlayBlendMode: String, CaseIterable, Sendable {
    case lumaKey = "Crisp"
    case screen = "Screen"
    case additive = "Glow"

    var shaderModeIndex: Int32 {
        switch self {
        case .lumaKey: return 1
        case .screen: return 2
        case .additive: return 3
        }
    }
}

public struct ShaderUniforms {
    public var resolution: (Float, Float)
    public var time: Float
    public var audioTime: Float
    public var bass: Float
    public var mid: Float
    public var treble: Float
    public var drum: Float
    public var beatCount: Float
    public var spectrum: [Float] // 24 floats
}

/// Minimal OpenGL 4.1 Core fullscreen-triangle fragment shader runner for custom `.glsl` visualizations.
/// Supports both opaque base rendering and GPU-blended overlay rendering on top of MilkDrop or another shader.
public final class GLShaderRenderer {
    public static let vertexShaderSource = """
    #version 410 core
    out vec2 v_uv;
    void main() {
        // Fullscreen oversized triangle (3 vertices, no VBO needed)
        vec2 pos = vec2((gl_VertexID == 1) ? 3.0 : -1.0, (gl_VertexID == 2) ? 3.0 : -1.0);
        v_uv = pos * 0.5 + 0.5;
        gl_Position = vec4(pos, 0.0, 1.0);
    }
    """

    public static func wrapFragmentSource(_ source: String) -> String {
        if source.contains("#version") {
            return source
        }
        return """
        #version 410 core
        in vec2 v_uv;
        out vec4 fragColor;

        uniform vec2  u_resolution;
        uniform float u_time;
        uniform float u_audioTime;
        uniform float u_bass;
        uniform float u_mid;
        uniform float u_treble;
        uniform float u_drum;
        uniform float u_beatCount;
        uniform float u_spectrum[24];
        uniform float u_opacity;
        uniform int   u_blendMode;

        \(source)

        void main() {
            vec3 col = clamp(renderScene(gl_FragCoord.xy), 0.0, 1.0);
            if (u_blendMode == 1) {
                // Luma-key alpha: dark backgrounds stay transparent while neon foregrounds stay crisp
                float peak = max(col.r, max(col.g, col.b));
                float alpha = smoothstep(0.08, 0.28, peak) * u_opacity;
                fragColor = vec4(col, alpha);
            } else if (u_blendMode == 2 || u_blendMode == 3) {
                // Screen / Additive: premultiply brightness by opacity so dark pixels leave base untouched
                fragColor = vec4(col * u_opacity, 1.0);
            } else {
                fragColor = vec4(col, 1.0);
            }
        }
        """
    }

    private var vao: GLuint = 0
    private var program: GLuint = 0
    public private(set) var loadedPath: String?

    // Cached uniform locations
    private var locResolution: GLint = -1
    private var locTime: GLint = -1
    private var locAudioTime: GLint = -1
    private var locBass: GLint = -1
    private var locMid: GLint = -1
    private var locTreble: GLint = -1
    private var locDrum: GLint = -1
    private var locBeatCount: GLint = -1
    private var locSpectrum: GLint = -1
    private var locOpacity: GLint = -1
    private var locBlendMode: GLint = -1

    public init() {}

    public var isLoaded: Bool { program != 0 }

    /// Compiles and activates a `.glsl` file. Requires an active OpenGL 4.1 Core context.
    public func loadShader(atPath path: String) -> Result<Void, ShaderError> {
        guard let source = try? String(contentsOfFile: path, encoding: .utf8) else {
            return .failure(ShaderError("Unable to read shader file: \(path)"))
        }
        let result = loadShader(source: source)
        if case .success = result {
            loadedPath = path
        }
        return result
    }

    public func loadShader(source: String) -> Result<Void, ShaderError> {
        if vao == 0 {
            glGenVertexArrays(1, &vao)
        }

        let fragWrapped = Self.wrapFragmentSource(source)
        let vertResult = Self.compileShader(type: GLenum(GL_VERTEX_SHADER), source: Self.vertexShaderSource)
        guard case .success(let vertID) = vertResult else {
            if case .failure(let err) = vertResult { return .failure(ShaderError("Vertex shader: \(err.description)")) }
            return .failure(ShaderError("Vertex shader failed"))
        }

        let fragResult = Self.compileShader(type: GLenum(GL_FRAGMENT_SHADER), source: fragWrapped)
        guard case .success(let fragID) = fragResult else {
            glDeleteShader(vertID)
            if case .failure(let err) = fragResult { return .failure(ShaderError("Fragment shader: \(err.description)")) }
            return .failure(ShaderError("Fragment shader failed"))
        }

        let newProgram = glCreateProgram()
        glAttachShader(newProgram, vertID)
        glAttachShader(newProgram, fragID)
        glLinkProgram(newProgram)
        glDeleteShader(vertID)
        glDeleteShader(fragID)

        var linkStatus: GLint = 0
        glGetProgramiv(newProgram, GLenum(GL_LINK_STATUS), &linkStatus)
        guard linkStatus == GL_TRUE else {
            let log = Self.programInfoLog(newProgram)
            glDeleteProgram(newProgram)
            return .failure(ShaderError("Link failed: \(log)"))
        }

        if program != 0 {
            glDeleteProgram(program)
        }
        program = newProgram

        locResolution = glGetUniformLocation(program, "u_resolution")
        locTime = glGetUniformLocation(program, "u_time")
        locAudioTime = glGetUniformLocation(program, "u_audioTime")
        locBass = glGetUniformLocation(program, "u_bass")
        locMid = glGetUniformLocation(program, "u_mid")
        locTreble = glGetUniformLocation(program, "u_treble")
        locDrum = glGetUniformLocation(program, "u_drum")
        locBeatCount = glGetUniformLocation(program, "u_beatCount")
        locSpectrum = glGetUniformLocation(program, "u_spectrum")
        locOpacity = glGetUniformLocation(program, "u_opacity")
        locBlendMode = glGetUniformLocation(program, "u_blendMode")

        return .success(())
    }

    public func clear() {
        if program != 0 {
            glDeleteProgram(program)
            program = 0
        }
        loadedPath = nil
    }

    public func render(
        uniforms: ShaderUniforms,
        viewportWidth: Int,
        viewportHeight: Int,
        overlayBlend: OverlayBlendMode? = nil,
        opacity: Float = 1.0
    ) {
        guard program != 0, vao != 0 else { return }

        glBindFramebuffer(GLenum(GL_FRAMEBUFFER), 0)
        glViewport(0, 0, GLsizei(viewportWidth), GLsizei(viewportHeight))
        glDisable(GLenum(GL_DEPTH_TEST))
        glDisable(GLenum(GL_CULL_FACE))
        glDisable(GLenum(GL_SCISSOR_TEST))

        let modeIndex: Int32
        if let overlayBlend {
            glEnable(GLenum(GL_BLEND))
            switch overlayBlend {
            case .lumaKey:
                glBlendFunc(GLenum(GL_SRC_ALPHA), GLenum(GL_ONE_MINUS_SRC_ALPHA))
            case .screen:
                glBlendFunc(GLenum(GL_ONE), GLenum(GL_ONE_MINUS_SRC_COLOR))
            case .additive:
                glBlendFunc(GLenum(GL_ONE), GLenum(GL_ONE))
            }
            modeIndex = overlayBlend.shaderModeIndex
        } else {
            glDisable(GLenum(GL_BLEND))
            modeIndex = 0
        }

        glUseProgram(program)
        if locResolution >= 0 { glUniform2f(locResolution, uniforms.resolution.0, uniforms.resolution.1) }
        if locTime >= 0 { glUniform1f(locTime, uniforms.time) }
        if locAudioTime >= 0 { glUniform1f(locAudioTime, uniforms.audioTime) }
        if locBass >= 0 { glUniform1f(locBass, uniforms.bass) }
        if locMid >= 0 { glUniform1f(locMid, uniforms.mid) }
        if locTreble >= 0 { glUniform1f(locTreble, uniforms.treble) }
        if locDrum >= 0 { glUniform1f(locDrum, uniforms.drum) }
        if locBeatCount >= 0 { glUniform1f(locBeatCount, uniforms.beatCount) }
        if locOpacity >= 0 { glUniform1f(locOpacity, max(0.0, min(1.0, opacity))) }
        if locBlendMode >= 0 { glUniform1i(locBlendMode, modeIndex) }
        if locSpectrum >= 0, uniforms.spectrum.count >= 24 {
            uniforms.spectrum.withUnsafeBufferPointer { ptr in
                glUniform1fv(locSpectrum, 24, ptr.baseAddress)
            }
        }

        glBindVertexArray(vao)
        glDrawArrays(GLenum(GL_TRIANGLES), 0, 3)

        // Restore clean GL state for libprojectM on the next frame
        glBindVertexArray(0)
        glUseProgram(0)
        glDisable(GLenum(GL_BLEND))
    }

    public func destroy() {
        clear()
        if vao != 0 {
            glDeleteVertexArrays(1, &vao)
            vao = 0
        }
    }

    private static func compileShader(type: GLenum, source: String) -> Result<GLuint, ShaderError> {
        let shader = glCreateShader(type)
        source.withCString { cStr in
            var ptr: UnsafePointer<GLchar>? = cStr
            glShaderSource(shader, 1, &ptr, nil)
        }
        glCompileShader(shader)

        var status: GLint = 0
        glGetShaderiv(shader, GLenum(GL_COMPILE_STATUS), &status)
        if status == GL_TRUE {
            return .success(shader)
        }
        let log = shaderInfoLog(shader)
        glDeleteShader(shader)
        return .failure(ShaderError(log))
    }

    private static func shaderInfoLog(_ shader: GLuint) -> String {
        var length: GLint = 0
        glGetShaderiv(shader, GLenum(GL_INFO_LOG_LENGTH), &length)
        guard length > 1 else { return "Unknown compile error" }
        var buf = [CChar](repeating: 0, count: Int(length))
        glGetShaderInfoLog(shader, length, nil, &buf)
        return String(cString: buf)
    }

    private static func programInfoLog(_ program: GLuint) -> String {
        var length: GLint = 0
        glGetProgramiv(program, GLenum(GL_INFO_LOG_LENGTH), &length)
        guard length > 1 else { return "Unknown link error" }
        var buf = [CChar](repeating: 0, count: Int(length))
        glGetProgramInfoLog(program, length, nil, &buf)
        return String(cString: buf)
    }
}
