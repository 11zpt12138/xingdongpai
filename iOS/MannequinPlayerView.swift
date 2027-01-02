import SwiftUI
import UIKit
import WebKit

/// 本地自定义协议名：通过 WKURLSchemeHandler 从 App Bundle 读取 Mannequin3D 目录。
/// 不使用 file://（避免 ES Module / fetch 被 CORS 拦截），也不联网。
private let mannequinScheme = "mannequin"
private let mannequinHandlerName = "mannequinBridge"

// MARK: - Bundle 内静态资源协议处理

final class MannequinSchemeHandler: NSObject, WKURLSchemeHandler {
    static let rootFolder = "Mannequin3D"
    private let rootPath: String?
    private let ioQueue = DispatchQueue(label: "com.fitduo.mannequin.scheme", qos: .userInitiated)
    private let lock = NSLock()
    private var stoppedIDs = Set<ObjectIdentifier>()
    private let onEvent: ((String, [String: Any]) -> Void)?

    init(onEvent: ((String, [String: Any]) -> Void)? = nil) {
        rootPath = Bundle.main.resourceURL?
            .appendingPathComponent(Self.rootFolder, isDirectory: true)
            .standardizedFileURL.path
        self.onEvent = onEvent
        super.init()
    }

    private func isStopped(_ id: ObjectIdentifier) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return stoppedIDs.contains(id)
    }

    private func clearStopped(_ id: ObjectIdentifier) {
        lock.lock(); defer { lock.unlock() }
        stoppedIDs.remove(id)
    }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else {
            finishError(task, code: 400, message: "bad request")
            return
        }
        let tid = ObjectIdentifier(task as AnyObject)
        let decodedPath = (url.path.removingPercentEncoding ?? url.path)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let relPath = decodedPath.isEmpty ? "index.html" : decodedPath
        let now = CFAbsoluteTimeGetCurrent()
        onEvent?("schemeRequest", ["path": relPath, "wall": now])

        guard relPath.hasPrefix("..") == false, !relPath.contains("/../"),
              let basePath = rootPath else {
            finishError(task, code: 403, message: "forbidden")
            return
        }
        let fileURL = URL(fileURLWithPath: basePath, isDirectory: true)
            .appendingPathComponent(relPath).standardizedFileURL
        guard fileURL.path.hasPrefix(basePath + "/") else {
            finishError(task, code: 403, message: "forbidden")
            return
        }

        let mime = Self.mimeType(forPathExtension: fileURL.pathExtension.lowercased())
        ioQueue.async { [self] in
            defer { self.clearStopped(tid) }
            if self.isStopped(tid) { return }
            do {
                let tRead0 = CFAbsoluteTimeGetCurrent()
                let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
                let readMs = (CFAbsoluteTimeGetCurrent() - tRead0) * 1000
                if self.isStopped(tid) { return }
                let headers = [
                    "Content-Type": mime,
                    "Content-Length": "\(data.count)",
                    "Access-Control-Allow-Origin": "*",
                    "Cache-Control": "public, max-age=31536000",
                    "Cross-Origin-Resource-Policy": "cross-origin"
                ]
                guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers) else {
                    DispatchQueue.main.async { self.finishError(task, code: 500, message: "no response") }
                    return
                }
                self.onEvent?("schemeServed", ["path": relPath, "bytes": data.count, "readMs": readMs])
                DispatchQueue.main.async {
                    if self.isStopped(tid) { return }
                    task.didReceive(response)
                    task.didReceive(data)
                    task.didFinish()
                }
            } catch {
                DispatchQueue.main.async { self.finishError(task, code: 404, message: "not found: \(relPath)") }
            }
        }
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {
        lock.lock()
        stoppedIDs.insert(ObjectIdentifier(task as AnyObject))
        lock.unlock()
    }

    private func finishError(_ task: WKURLSchemeTask, code: Int, message: String) {
        let fallbackURL = URL(string: "mannequin://local/")!
        let headers = ["Content-Type": "text/plain; charset=utf-8", "Access-Control-Allow-Origin": "*"]
        if let resp = HTTPURLResponse(url: task.request.url ?? fallbackURL, statusCode: code, httpVersion: "HTTP/1.1", headerFields: headers) {
            task.didReceive(resp)
            task.didReceive(Data(message.utf8))
            task.didFinish()
        } else {
            task.didFailWithError(URLError(.fileDoesNotExist))
        }
    }

    private static func mimeType(forPathExtension ext: String) -> String {
        switch ext {
        case "html", "htm": return "text/html; charset=utf-8"
        case "js", "mjs": return "text/javascript; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "glb": return "model/gltf-binary"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "svg": return "image/svg+xml"
        default: return "application/octet-stream"
        }
    }
}

// MARK: - SwiftUI 封装（单画布 3D 主卡）

struct MannequinPlayerView: UIViewRepresentable {
    let exerciseID: String

    func makeCoordinator() -> Coordinator {
        Coordinator(exerciseID: exerciseID)
    }

    func makeUIView(context: Context) -> WKWebView {
        let coord = context.coordinator
        coord.tInitView = CFAbsoluteTimeGetCurrent()
        // 诊断基线：证明 Swift 侧存活且能写 probe 文件（无 -mannequinProbe 时跳过）
        if ProcessInfo.processInfo.arguments.contains("-mannequinProbe") {
            coord.writeReport(phase: "swift_init")
        }

        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        let schemeHandler = MannequinSchemeHandler { [weak coord] event, info in
            coord?.handleSchemeEvent(event, info: info)
        }
        // Coordinator 强引用 handler，防止 webview 配置层弱引用导致 handler 提前释放
        coord.schemeHandler = schemeHandler
        configuration.setURLSchemeHandler(schemeHandler, forURLScheme: mannequinScheme)
        configuration.userContentController.add(MannequinBridgeProxy(coord), name: mannequinHandlerName)
        // 在 WebGL 上下文创建前强制 alpha / premultipliedAlpha，保证画布可透出后面的环境光
        configuration.userContentController.addUserScript(
            WKUserScript(source: Self.webGLTransparencyScript, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        configuration.userContentController.addUserScript(
            WKUserScript(source: Self.bridgeUserScript, injectionTime: .atDocumentEnd, forMainFrameOnly: true))

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isOpaque = false
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.navigationDelegate = coord
        webView.uiDelegate = coord
        coord.webView = webView

        guard let base = Bundle.main.resourceURL?.appendingPathComponent(MannequinSchemeHandler.rootFolder, isDirectory: true) else {
            coord.recordError("Bundle 内缺少 Mannequin3D 目录")
            return webView
        }
        let entry = base.appendingPathComponent("index.html")
        guard FileManager.default.fileExists(atPath: entry.path) else {
            coord.recordError("Bundle 内缺少 Mannequin3D/index.html（检查 Xcode 是否使用 Folder Reference 打包）")
            return webView
        }
        var comps = URLComponents(string: "\(mannequinScheme)://local/index.html")!
        comps.queryItems = [
            URLQueryItem(name: "bare", value: "1"),
            URLQueryItem(name: "ex", value: exerciseID),
            URLQueryItem(name: "angle", value: "45")
        ]
        if let url = comps.url {
            webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData))
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        let coord = context.coordinator
        guard coord.loadedExerciseID != exerciseID else { return }
        coord.loadedExerciseID = exerciseID
        coord.setExercise(exerciseID)
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.evaluateJavaScript("window.MannequinPlayer && window.MannequinPlayer.pause()", completionHandler: nil)
        uiView.stopLoading()
        uiView.navigationDelegate = nil
        uiView.uiDelegate = nil
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: mannequinHandlerName)
    }

    // MARK: - 注入桥接脚本（不改 index.html / player.js，684 动作原包逐字节复用）

    /// WebGL 上下文创建前注入：强制 alpha: true + premultipliedAlpha: true
    private static var webGLTransparencyScript: String {
        """
    (function() {
      if (window.__frWebGLAlphaPatched) return;
      window.__frWebGLAlphaPatched = true;
      const origGetContext = HTMLCanvasElement.prototype.getContext;
      HTMLCanvasElement.prototype.getContext = function(type, attrs) {
        if (type === 'webgl' || type === 'webgl2' || type === 'experimental-webgl') {
          attrs = Object.assign({}, attrs || {}, { alpha: true, premultipliedAlpha: true });
        }
        return origGetContext.call(this, type, attrs);
      };
    })();
    """
    }

    private static var bridgeUserScript: String {
        let probeFlag = ProcessInfo.processInfo.arguments.contains("-mannequinProbe") ? "true" : "false"
        return """
    (function() {
      if (window.__mpBridgeInstalled) return;
      window.__mpBridgeInstalled = true;
      const PROBE = \(probeFlag);
      const style = document.createElement('style');
      style.textContent = [
        'html,body{height:100%;overflow:hidden;background:transparent}',
        'body{padding:0;gap:0;min-height:0;justify-content:flex-start}',
        '.wrap{max-width:100%;height:100%;gap:0;padding:0;display:flex;flex-direction:column}',
        '.vcard{aspect-ratio:auto;flex:1 1 auto;min-height:0;max-height:none;width:100%;background:transparent;border-radius:0}',
        'canvas{background:transparent}',
        '.controls,.vpill,.vtag,.vname,.vmsg{display:none!important}'
      ].join('');
      (document.head || document.documentElement).appendChild(style);

      // 透明清屏：setClearColor(0x000000, 0) + scene.background = null，让 3D 融进环境光
      function applyTransparentWebGL() {
        const P = window.MannequinPlayer;
        if (!P || !P._internal) return false;
        const r = P._internal.renderer;
        const viewer = P._internal.player;
        if (r) {
          r.setClearColor(0x000000, 0);
          r.setClearAlpha(0);
        }
        if (viewer) {
          if (viewer.scene) viewer.scene.background = null;
          if (typeof viewer.setColors === 'function' && !viewer.__frSetColorsPatched) {
            viewer.__frSetColorsPatched = true;
            const origSetColors = viewer.setColors;
            viewer.setColors = function(accent) { return origSetColors.call(this, accent, null); };
          }
        }
        return true;
      }
      const glTimer = setInterval(function() {
        if (applyTransparentWebGL()) {
          applyTransparentWebGL();
          clearInterval(glTimer);
        }
      }, 40);
      setTimeout(function() { clearInterval(glTimer); }, 15000);

      function post(obj) {
        try { window.webkit.messageHandlers.\(mannequinHandlerName).postMessage(obj); } catch (e) {
          try {
            var t = document.getElementById('bridgePostFail') || document.createElement('div');
            t.id = 'bridgePostFail';
            t.style.cssText = 'position:fixed;top:2px;left:2px;background:#f00;color:#fff;font-size:11px;padding:2px;z-index:9999';
            t.textContent = 'POST_FAIL ' + String(e).slice(0, 120);
            document.body && document.body.appendChild(t);
          } catch (_) {}
        }
      }
      // 诊断标记：userScript 已注入并成功 post（证明桥接前半段通路）
      post({ type: 'probe', phase: 'script_injected' });
      const sleep = function(ms) { return new Promise(function(r) { setTimeout(r, ms); }); };
      const nextFrame = function() { return new Promise(function(r) { requestAnimationFrame(function() { r(); }); }); };
      const $ = function(sel) { return document.querySelector(sel); };
      const st = function() { return window.MannequinPlayer.getState(); };
      const wrapDelta = function(a, b) { return b >= a ? b - a : (1 - a + b); };
      let probeStarted = false;

      // 采集 n 个真实渲染帧内 progress 的累计推进量：
      // 与墙钟时间解耦，低帧率下（单帧 dt 被 clamp 到 0.05s）也能稳定比较 1x 与 1.5x 的速度比。
      async function deltaOverFrames(n) {
        let prev = st().progress, sum = 0;
        for (let i = 0; i < n; i++) {
          await nextFrame();
          const p = st().progress;
          sum += wrapDelta(prev, p);
          prev = p;
        }
        return sum;
      }

      async function waitProgressChange(from, maxMs) {
        const t0 = performance.now();
        while (performance.now() - t0 < maxMs) {
          await sleep(80);
          const p = st().progress;
          if (Math.abs(p - from) > 1e-6) return p;
        }
        return null;
      }

      // 交互自动化：全部在页面内完成（真实点击 DOM 按钮 / 触发 input），结果经 messageHandler 回传。
      // 不依赖 evaluateJavaScript 回调，避免 WKWebView 回调偶发不返回导致探针挂死。
      async function runProbeTests() {
        const checks = {}, detail = {};
        const postStep = function(phase, extra) {
          const payload = Object.assign({ type: 'probe', phase: phase, checks: checks, detail: detail }, extra || {});
          post(payload);
        };
        try {
          // 1) 播放/暂停
          $('#playBtn').click();
          await sleep(250);
          const sA = st();
          await sleep(400);
          const sB = st();
          const pA = sA.progress, pB = sB.progress;
          const pausedOK = sA.playing === false && sB.playing === false && Math.abs(pB - pA) < 1e-6;
          const btnPaused = $('#playBtn').textContent;
          $('#playBtn').click();
          const pResume = await waitProgressChange(pB, 10000);
          const sC = st();
          const resumeOK = sC.playing === true && pResume !== null;
          checks.playPause = pausedOK && resumeOK && btnPaused === '播放' && $('#playBtn').textContent === '暂停';
          detail.playPause = { pauseBtnText: btnPaused, resumeBtnText: $('#playBtn').textContent, pA: pA, pB: pB, pAfterResume: sC.progress, pausedOK: pausedOK, resumeOK: resumeOK };
          postStep('step_playPause');

          // 2) 调速：1x vs 1.5x，在相同帧数窗口内比较 progress 推进量
          const fp = st().fps || 10;
          const nFrames = Math.max(8, Math.min(40, Math.round(fp * 0.5)));
          $('#spdSeg button[data-s="1"]').click();
          await nextFrame();
          const d1 = await deltaOverFrames(nFrames);
          $('#spdSeg button[data-s="1.5"]').click();
          const rs = st();
          const onBtn = $('#spdSeg button.on');
          const onAttr = onBtn ? onBtn.getAttribute('data-s') : '';
          await nextFrame();
          const d15 = await deltaOverFrames(nFrames);
          const ratio = d1 > 0 ? d15 / d1 : 0;
          checks.speed = Math.abs(rs.speed - 1.5) < 0.001 && onAttr === '1.5' && ratio > 1.2 && ratio < 1.9;
          detail.speed = { speedState: rs.speed, onButtonDataS: onAttr, framesPerWindow: nFrames, fpsAtTest: fp, delta1x: d1, delta1_5x: d15, ratio: ratio };
          $('#spdSeg button[data-s="1"]').click();
          postStep('step_speed');

          // 3) 拖进度：650‰ → 期望 65%、暂停、progress≈0.65；再拖到 280‰
          const sc = $('#scrub');
          sc.value = '650';
          sc.dispatchEvent(new Event('input', { bubbles: true }));
          await sleep(300);
          const ss = st();
          const pct1 = $('#pct').textContent;
          checks.scrub = Math.abs(ss.progress - 0.65) < 0.02 && ss.playing === false && pct1 === '65%';
          detail.scrub = { progress: ss.progress, playing: ss.playing, pctText: pct1 };
          sc.value = '280';
          sc.dispatchEvent(new Event('input', { bubbles: true }));
          await sleep(300);
          const ss2 = st();
          detail.scrub2 = { progress: ss2.progress, pctText: $('#pct').textContent };
          postStep('tests_done');

          // 4) 三角度切换
          $('#angleSeg button[data-a="1"]').click();
          await sleep(150);
          const f = st();
          checks.angle_front = f.angleLabel === '正面' && $('#vpill').textContent === '正面' && $('#vtag').textContent === '0°';
          postStep('angle_front');
          await sleep(3000);

          $('#angleSeg button[data-a="2"]').click();
          await sleep(150);
          const b = st();
          checks.angle_back = b.angleLabel === '背面' && $('#vpill').textContent === '背面' && $('#vtag').textContent === '180°';
          postStep('angle_back');
          await sleep(3000);

          $('#angleSeg button[data-a="0"]').click();
          await sleep(150);
          const c45 = st();
          checks.angle_45 = c45.angleLabel === '正面 45°' && $('#vpill').textContent === '正面 45°' && $('#vtag').textContent === '45°';
          $('#playBtn').click(); // scrub 后为暂停态，恢复播放
          await sleep(300);
          const keys = Object.keys(checks);
          const allOK = keys.length === 6 && keys.every(function(k) { return checks[k] === true; });
          postStep('complete', { allChecksPass: allOK });
        } catch (e) {
          post({ type: 'probe', phase: 'probe_error', message: String(e && e.stack || e), checks: checks, detail: detail });
        }
      }

      function startProbe() {
        if (!PROBE || probeStarted) return;
        probeStarted = true;
        setTimeout(function() {
          post({ type: 'probe', phase: 'fps_window_done', fpsWindow45: fpsSamples.slice(-6) });
          setTimeout(function() { runProbeTests(); }, 2500);
        }, 3200);
      }

      const fpsSamples = [];
      // 开源版播放器（TalktoFit player.js + adapter）不设置 __mpReady，
      // 以 MannequinPlayer.getState().ready / .error 作为就绪与失败信号。
      const snap = function() {
        try {
          if (!window.MannequinPlayer || !window.MannequinPlayer.getState) return null;
          return window.MannequinPlayer.getState();
        } catch (_) { return null; }
      };
      const timer = setInterval(function() {
        const s0 = snap();
        if (s0 && s0.ready) {
          clearInterval(timer);
          requestAnimationFrame(function() {
            requestAnimationFrame(function() {
              let glbDur = 0, glbBytes = 0;
              try {
                const entries = performance.getEntriesByType('resource');
                for (const e of entries) {
                  if (e.name && e.name.indexOf('.glb') >= 0) { glbDur = e.duration; glbBytes = e.transferSize || e.encodedBodySize || 0; }
                }
              } catch (_) {}
              const r = window.MannequinPlayer._internal.renderer;
              const gl = r.getContext();
              let gpu = 'unknown';
              try {
                const ext = gl.getExtension('WEBGL_debug_renderer_info');
                gpu = ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
              } catch (_) {}
              post({
                type: 'ready',
                perfNowMs: performance.now(),
                glbFetchMs: glbDur,
                glbTransferBytes: glbBytes,
                gpuRenderer: String(gpu),
                state: window.MannequinPlayer.getState()
              });
              startProbe();
            });
          });
        } else if (s0 && s0.error) {
          clearInterval(timer);
          post({ type: 'error', message: String(s0.error) });
        }
      }, 20);
      setInterval(function() {
        const s0 = snap();
        if (s0 && s0.ready) {
          const s = s0;
          if (fpsSamples.length > 60) fpsSamples.shift();
          fpsSamples.push(s.fps || 0);
          post({ type: 'tick', state: s, perfNowMs: performance.now() });
        }
      }, 500);
    })();
    """
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        weak var webView: WKWebView?
        var schemeHandler: WKURLSchemeHandler?
        var loadedExerciseID: String
        private(set) var isReady = false
        var tInitView: CFAbsoluteTime = 0
        var tFirstHTMLReq: CFAbsoluteTime = 0
        var tFirstGLBReq: CFAbsoluteTime = 0
        var schemeReadMsGLB: Double = 0
        var didStartProbe = false
        var probeDone = false
        private var report: [String: Any] = [:]
        private var fpsSamples: [Int] = []

        init(exerciseID: String) {
            self.loadedExerciseID = exerciseID
            super.init()
        }

        func handleSchemeEvent(_ event: String, info: [String: Any]) {
            let now = CFAbsoluteTimeGetCurrent()
            if event == "schemeRequest", let path = info["path"] as? String {
                if path == "index.html" && tFirstHTMLReq == 0 { tFirstHTMLReq = now }
                if path.hasSuffix(".glb") && tFirstGLBReq == 0 { tFirstGLBReq = now }
            } else if event == "schemeServed", let path = info["path"] as? String, path.hasSuffix(".glb") {
                schemeReadMsGLB = info["readMs"] as? Double ?? 0
            }
        }

        func recordError(_ message: String) {
            report["fatalError"] = message
            NSLog("MPROBE_ERROR %@", message)
        }

        // MARK: JS 调用辅助（直接点击页面内真实按钮/触发 input，确保按钮高亮与状态同步）

        private func evalJSON(_ bodyJS: String, completion: @escaping ([String: Any]?) -> Void) {
            guard let wv = webView else { completion(nil); return }
            let js = "(function(){try{\(bodyJS)}catch(e){return JSON.stringify({__error:String(e)});}})()"
            wv.evaluateJavaScript(js) { result, error in
                if let s = result as? String, let data = s.data(using: .utf8),
                   let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    completion(obj)
                } else {
                    if let e = error { self.report["lastJSError"] = String(describing: e) }
                    completion(nil)
                }
            }
        }

        func setExercise(_ id: String) {
            let safe = id.replacingOccurrences(of: "'", with: "")
            evalJSON("return JSON.stringify({ok: window.MannequinPlayer ? MannequinPlayer.setExercise('\(safe)') : false, state: window.MannequinPlayer ? MannequinPlayer.getState() : null});") { _ in }
        }

        private func after(_ seconds: TimeInterval, _ work: @escaping () -> Void) {
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
        }

        // MARK: 消息接收与首屏耗时记录

        func receive(_ message: WKScriptMessage) {
            guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
            let now = CFAbsoluteTimeGetCurrent()
            switch type {
            case "ready":
                guard !isReady else { return }
                isReady = true
                let wallMs = (now - tInitView) * 1000
                let htmlReqMs = tFirstHTMLReq > 0 ? (tFirstHTMLReq - tInitView) * 1000 : -1
                let glbReqMs = tFirstGLBReq > 0 ? (tFirstGLBReq - tInitView) * 1000 : -1
                report["timing"] = [
                    "initViewToReadyWallMs": round(wallMs * 10) / 10,
                    "initViewToHTMLRequestMs": round(htmlReqMs * 10) / 10,
                    "initViewToGLBRequestMs": round(glbReqMs * 10) / 10,
                    "schemeGLBReadMs": round(schemeReadMsGLB * 100) / 100,
                    "jsPerfNowAtReadyMs": body["perfNowMs"] as? Double ?? 0,
                    "glbFetchDurationMs": round((body["glbFetchMs"] as? Double ?? 0) * 10) / 10,
                    "glbTransferBytes": body["glbTransferBytes"] as? Int ?? 0
                ]
                report["gpuRenderer"] = body["gpuRenderer"] ?? ""
                report["initialState"] = body["state"] ?? [:]
                report["readyAtWallClock"] = Date().timeIntervalSince1970
                NSLog("MPROBE_READY wallMs=%.1f", wallMs)
                writeReport(phase: "ready")
                startProbeIfNeeded()
            case "tick":
                if isReady, let st = body["state"] as? [String: Any] {
                    fpsSamples.append(st["fps"] as? Int ?? 0)
                }
            case "probe":
                let phase = body["phase"] as? String ?? "unknown"
                var extra: [String: Any] = [:]
                if let fw = body["fpsWindow45"] { extra["fpsWindow45"] = fw }
                if let msg = body["message"] { extra["probeError"] = msg }
                if let ck = body["checks"] as? [String: Any] {
                    var merged = report["interactionChecks"] as? [String: Bool] ?? [:]
                    for (k, v) in ck { merged[k] = (v as? Bool) ?? false }
                    extra["interactionChecks"] = merged
                }
                if let dt = body["detail"] as? [String: Any] {
                    var merged = report["interactionDetail"] as? [String: Any] ?? [:]
                    for (k, v) in dt { merged[k] = v }
                    extra["interactionDetail"] = merged
                }
                if let ok = body["allChecksPass"] as? Bool { extra["allChecksPass"] = ok }
                if phase == "complete" || phase == "probe_error" { probeDone = true }
                NSLog("MPROBE_PHASE %@", phase)
                writeReport(phase: phase, extra: extra)
            case "error":
                recordError(body["message"] as? String ?? "unknown js error")
                writeReport(phase: "error")
            default:
                break
            }
        }

        func writeReport(phase: String, extra: [String: Any] = [:]) {
            report["phase"] = phase
            report["seq"] = (report["seq"] as? Int ?? 0) + 1
            for (k, v) in extra { report[k] = v }
            guard let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]),
                  let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
            try? data.write(to: dir.appendingPathComponent("mannequin_probe.json"), options: .atomic)
            if phase == "complete" || phase == "error", let s = String(data: data, encoding: .utf8) {
                NSLog("MPROBE_FINAL %@", s)
            }
        }

        // MARK: - 模拟器自动化验证（仅 -mannequinProbe 启动参数触发，正常用户无感知）

        private func startProbeIfNeeded() {
            guard ProcessInfo.processInfo.arguments.contains("-mannequinProbe"), !didStartProbe else { return }
            didStartProbe = true
            probeDone = false
            report["deviceModel"] = Self.hardwareModel()
            report["osVersion"] = UIDevice.current.systemVersion
            // 交互测试由页面内 JS 驱动并逐阶段回传；此处仅设兜底看门狗，若页面无进展则落盘当前读数
            after(75) { [self] in
                guard !probeDone else { return }
                NSLog("MPROBE_WATCHDOG lastPhase=%@", report["phase"] as? String ?? "?")
                writeReport(phase: "probe_watchdog")
            }
        }

        private static func hardwareModel() -> String {
            var sysinfo = utsname()
            uname(&sysinfo)
            let machineSize = MemoryLayout.size(ofValue: sysinfo.machine)
            return withUnsafePointer(to: &sysinfo.machine) { ptr in
                ptr.withMemoryRebound(to: CChar.self, capacity: machineSize) {
                    String(cString: $0)
                }
            }
        }

        // MARK: WKNavigationDelegate

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            recordError("navigation failed: \(error.localizedDescription)")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            recordError("provisional navigation failed: \(error.localizedDescription)")
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            isReady = false
            loadedExerciseID = ""
            webView.reload()
        }
    }
}

/// 弱引用消息代理，避免 WKUserContentController 强引用 Coordinator 造成循环引用
private final class MannequinBridgeProxy: NSObject, WKScriptMessageHandler {
    private weak var target: MannequinPlayerView.Coordinator?
    init(_ target: MannequinPlayerView.Coordinator) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.receive(message)
    }
}
