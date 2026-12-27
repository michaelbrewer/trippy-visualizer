import Foundation
import OpenGL.GL3
import XCTest

/// Verifies every custom `.glsl` shader in `Resources/Presets/Custom` compiles and links cleanly
/// on macOS's real OpenGL 4.1 Core driver so no broken shader ever ships.
final class CustomShaderCompileTests: XCTestCase {
    private static let vertexSource = """
    #version 410 core
    out vec2 v_uv;
    void main() {
        vec2 pos = vec2((gl_VertexID == 1) ? 3.0 : -1.0, (gl_VertexID == 2) ? 3.0 : -1.0);
        v_uv = pos * 0.5 + 0.5;
        gl_Position = vec4(pos, 0.0, 1.0);
    }
    """

    private static func wrapFragment(_ source: String) -> String {
        if source.contains("#version") { return source }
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
                float peak = max(col.r, max(col.g, col.b));
                float alpha = smoothstep(0.08, 0.28, peak) * u_opacity;
                fragColor = vec4(col, alpha);
            } else if (u_blendMode == 2 || u_blendMode == 3) {
                fragColor = vec4(col * u_opacity, 1.0);
            } else {
                fragColor = vec4(col, 1.0);
            }
        }
        """
    }

    func testAllBundledCustomGLSLShadersCompileAndLink() throws {
        // Locate Resources/Presets/Custom relative to this test file
        let testFileURL = URL(fileURLWithPath: #filePath)
        let repoRoot = testFileURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let customDir = repoRoot.appendingPathComponent("Resources/Presets/Custom")
        let localDir = repoRoot.appendingPathComponent("Resources/Presets/Local")

        let customFiles = try FileManager.default.contentsOfDirectory(at: customDir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension.lowercased() == "glsl" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        XCTAssertGreaterThanOrEqual(customFiles.count, 5, "Expected at least 5 custom .glsl visualizations in Resources/Presets/Custom")

        let localFiles = ((try? FileManager.default.contentsOfDirectory(at: localDir, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension.lowercased() == "glsl" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        let files = customFiles + localFiles

        // Create headless OpenGL 4.1 Core CGL context (fall back to Apple software renderer on headless CI VMs)
        let acceleratedAttrs: [CGLPixelFormatAttribute] = [
            kCGLPFAOpenGLProfile, CGLPixelFormatAttribute(kCGLOGLPVersion_GL4_Core.rawValue),
            kCGLPFAAccelerated,
            kCGLPFAAllowOfflineRenderers,
            CGLPixelFormatAttribute(0)
        ]
        let softwareAttrs: [CGLPixelFormatAttribute] = [
            kCGLPFAOpenGLProfile, CGLPixelFormatAttribute(kCGLOGLPVersion_GL4_Core.rawValue),
            kCGLPFARendererID, CGLPixelFormatAttribute(UInt32(kCGLRendererGenericFloatID)),
            CGLPixelFormatAttribute(0)
        ]

        var pixelFormat: CGLPixelFormatObj?
        var numFormats: GLint = 0
        var pfErr = CGLChoosePixelFormat(acceleratedAttrs, &pixelFormat, &numFormats)
        if pfErr != kCGLNoError || pixelFormat == nil {
            pfErr = CGLChoosePixelFormat(softwareAttrs, &pixelFormat, &numFormats)
        }
        if (pfErr != kCGLNoError || pixelFormat == nil), ProcessInfo.processInfo.environment["CI"] != nil {
            throw XCTSkip("Headless CI runner has no OpenGL 4.1 Core renderer available")
        }
        XCTAssertEqual(pfErr, kCGLNoError, "Failed to choose OpenGL 4.1 Core pixel format")
        guard let pixelFormat else { return }
        defer { CGLDestroyPixelFormat(pixelFormat) }

        var context: CGLContextObj?
        let ctxErr = CGLCreateContext(pixelFormat, nil, &context)
        XCTAssertEqual(ctxErr, kCGLNoError, "Failed to create OpenGL 4.1 Core context")
        guard let context else { return }
        defer {
            CGLSetCurrentContext(nil)
            CGLDestroyContext(context)
        }
        CGLSetCurrentContext(context)

        for file in files {
            let source = try String(contentsOf: file, encoding: .utf8)
            let wrapped = Self.wrapFragment(source)

            let vert = compile(type: GLenum(GL_VERTEX_SHADER), source: Self.vertexSource)
            XCTAssertNil(vert.error, "Vertex shader failed for \(file.lastPathComponent): \(vert.error ?? "")")

            let frag = compile(type: GLenum(GL_FRAGMENT_SHADER), source: wrapped)
            XCTAssertNil(frag.error, "Fragment shader failed for \(file.lastPathComponent):\n\(frag.error ?? "")")

            if vert.id != 0 && frag.id != 0 {
                let prog = glCreateProgram()
                glAttachShader(prog, vert.id)
                glAttachShader(prog, frag.id)
                glLinkProgram(prog)
                var linked: GLint = 0
                glGetProgramiv(prog, GLenum(GL_LINK_STATUS), &linked)
                if linked != GL_TRUE {
                    var len: GLint = 0
                    glGetProgramiv(prog, GLenum(GL_INFO_LOG_LENGTH), &len)
                    var buf = [CChar](repeating: 0, count: max(1, Int(len)))
                    glGetProgramInfoLog(prog, len, nil, &buf)
                    XCTFail("Link failed for \(file.lastPathComponent): \(String(cString: buf))")
                }
                glDeleteProgram(prog)
            }
            if vert.id != 0 { glDeleteShader(vert.id) }
            if frag.id != 0 { glDeleteShader(frag.id) }
        }
    }

    private func compile(type: GLenum, source: String) -> (id: GLuint, error: String?) {
        let shader = glCreateShader(type)
        source.withCString { cStr in
            var ptr: UnsafePointer<GLchar>? = cStr
            glShaderSource(shader, 1, &ptr, nil)
        }
        glCompileShader(shader)
        var ok: GLint = 0
        glGetShaderiv(shader, GLenum(GL_COMPILE_STATUS), &ok)
        if ok == GL_TRUE { return (shader, nil) }

        var len: GLint = 0
        glGetShaderiv(shader, GLenum(GL_INFO_LOG_LENGTH), &len)
        var buf = [CChar](repeating: 0, count: max(1, Int(len)))
        glGetShaderInfoLog(shader, len, nil, &buf)
        return (shader, String(cString: buf))
    }
}
