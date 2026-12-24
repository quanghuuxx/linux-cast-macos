import CastCore
import CoreVideo
import Metal
import QuartzCore

enum VideoRendererError: Error {
    case metalUnavailable
}

/// Vẽ khung mới nhất lên `layer` từ một luồng riêng. Khung cũ chưa kịp vẽ bị thay bằng khung mới hơn.
final class VideoRenderer {
    let layer = CAMetalLayer()

    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let textureCache: CVMetalTextureCache

    private let stats: StatsRecorder
    private let condition = NSCondition()
    // Các biến dưới đây chỉ dùng khi giữ `condition`.
    private var frame: CVPixelBuffer?
    private var receivedAt = 0.0
    private var hasNewFrame = false
    private var viewSize = CGSize.zero
    private var backingScale: CGFloat = 1
    private var mode = Viewport.Mode.fit
    private var needsRedraw = false

    init(stats: StatsRecorder) throws {
        self.stats = stats
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw VideoRendererError.metalUnavailable
        }
        self.queue = queue

        // Biên dịch lúc chạy vì Command Line Tools không có trình biên dịch `metal`.
        let library = try device.makeLibrary(source: Self.shader, options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "videoVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "videoFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)

        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(nil, nil, device, nil, &cache)
        guard let cache else { throw VideoRendererError.metalUnavailable }
        textureCache = cache

        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.maximumDrawableCount = 2
        layer.displaySyncEnabled = false
        layer.isOpaque = true

        let thread = Thread { [weak self] in
            while let self { self.drawNext() }
        }
        thread.name = "linuxcast.render"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    /// `receivedAt` là lúc nhận đủ khung, theo `StatsRecorder.now()`.
    func show(_ frame: CVPixelBuffer, receivedAt: Double) {
        var replaced = false
        update {
            replaced = hasNewFrame
            self.frame = frame
            self.receivedAt = receivedAt
            hasNewFrame = true
        }
        if replaced { stats.record { $0.frameReplaced() } }
    }

    func setLayout(viewSize: CGSize, backingScale: CGFloat, mode: Viewport.Mode) {
        update {
            self.mode = mode
            self.viewSize = viewSize
            self.backingScale = backingScale
            needsRedraw = true
        }
    }

    private func update(_ change: () -> Void) {
        condition.lock()
        change()
        condition.signal()
        condition.unlock()
    }

    private func drawNext() {
        condition.lock()
        // Có hạn chờ để luồng thoát được khi renderer không còn ai dùng.
        if !hasNewFrame, !needsRedraw { _ = condition.wait(until: Date(timeIntervalSinceNow: 1)) }
        let (shouldDraw, viewSize, scale, mode) = (hasNewFrame || needsRedraw, viewSize, backingScale, mode)
        needsRedraw = false
        condition.unlock()

        guard shouldDraw, viewSize.width > 0, viewSize.height > 0 else { return }
        autoreleasepool {
            let size = CGSize(width: viewSize.width * scale, height: viewSize.height * scale)
            if layer.drawableSize != size { layer.drawableSize = size }
            guard let drawable = layer.nextDrawable() else {
                // Hết hạn chờ (cửa sổ bị che): thử lại để không mất khung cuối khi màn hình đứng yên.
                update { needsRedraw = true }
                return
            }
            // Chờ drawable có thể lâu, nên lấy khung sau đó để luôn vẽ khung mới nhất.
            condition.lock()
            let (frame, isNew, receivedAt) = (self.frame, hasNewFrame, self.receivedAt)
            hasNewFrame = false
            condition.unlock()

            guard let commands = queue.makeCommandBuffer() else { return }
            encode(
                frame, to: drawable.texture, viewSize: viewSize, backingScale: scale, mode: mode, commands: commands)
            if isNew {
                drawable.addPresentedHandler { [stats] drawable in
                    // Bằng 0 nghĩa là khung không được đưa lên màn hình.
                    guard drawable.presentedTime > 0 else { return }
                    stats.record { $0.frameDisplayed(latency: drawable.presentedTime - receivedAt) }
                }
            }
            commands.present(drawable)
            commands.commit()
            if isNew { stats.record { $0.frameSubmitted(latency: StatsRecorder.now() - receivedAt) } }
        }
    }

    /// Vẽ khung vào `target`, viền đen quanh hình. Không có khung thì tô đen.
    func encode(
        _ frame: CVPixelBuffer?, to target: MTLTexture, viewSize: CGSize, backingScale: CGFloat,
        mode: Viewport.Mode, commands: MTLCommandBuffer
    ) {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        defer { encoder.endEncoding() }

        guard let frame,
              let luma = makeTexture(frame, plane: 0, format: .r8Unorm),
              let chroma = makeTexture(frame, plane: 1, format: .rg8Unorm),
              let viewport = Viewport(
                  viewSize: viewSize,
                  videoSize: CGSize(width: CVPixelBufferGetWidth(frame), height: CVPixelBufferGetHeight(frame)),
                  backingScale: backingScale, mode: mode
              )
        else { return }

        let rect = viewport.contentRect
        encoder.setViewport(MTLViewport(
            originX: rect.minX * backingScale, originY: (viewSize.height - rect.maxY) * backingScale,
            width: rect.width * backingScale, height: rect.height * backingScale, znear: 0, zfar: 1
        ))
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentTexture(CVMetalTextureGetTexture(luma), index: 0)
        encoder.setFragmentTexture(CVMetalTextureGetTexture(chroma), index: 1)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        // Giữ khung hình tới khi GPU đọc xong.
        commands.addCompletedHandler { _ in withExtendedLifetime((frame, luma, chroma)) {} }
    }

    private func makeTexture(_ frame: CVPixelBuffer, plane: Int, format: MTLPixelFormat) -> CVMetalTexture? {
        var texture: CVMetalTexture?
        CVMetalTextureCacheCreateTextureFromImage(
            nil, textureCache, frame, nil, format,
            CVPixelBufferGetWidthOfPlane(frame, plane), CVPixelBufferGetHeightOfPlane(frame, plane), plane, &texture
        )
        return texture
    }

    /// Luồng video là BT.601 dải hẹp nhưng không tự khai báo, nên đổi màu tại đây thay vì để macOS đoán.
    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;

    struct Varyings {
        float4 position [[position]];
        float2 uv;
    };

    vertex Varyings videoVertex(uint id [[vertex_id]]) {
        float2 uv = float2(id & 1, id >> 1);
        return { float4(uv.x * 2 - 1, 1 - uv.y * 2, 0, 1), uv };
    }

    fragment float4 videoFragment(Varyings in [[stage_in]],
                                  texture2d<float> luma [[texture(0)]],
                                  texture2d<float> chroma [[texture(1)]]) {
        constexpr sampler linearSampler(filter::linear, address::clamp_to_edge);
        float y = 1.164384 * (luma.sample(linearSampler, in.uv).r - 16.0 / 255.0);
        float2 c = chroma.sample(linearSampler, in.uv).rg - 128.0 / 255.0;
        return float4(y + 1.596027 * c.y,
                      y - 0.391762 * c.x - 0.812968 * c.y,
                      y + 2.017232 * c.x,
                      1);
    }
    """
}
