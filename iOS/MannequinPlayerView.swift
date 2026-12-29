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

        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        let schemeHandler = MannequinSchemeHandler { [weak coord] event, info in
            coord?.handleSchemeEvent(event, info: info)
        }
        // Coordinator 强引用 handler，防止 webview 配置层弱引用导致 handler 提前释放
        coord.schemeHandler = schemeHandler
        configuration.setURLSchemeHandler(schemeHandler, forURLScheme: mannequinScheme)
        configuration.userContentController.add(MannequinBridgeProxy(coord), name: mannequinHandlerName)
        configuration.userContentController.addUserScript(
            WKUserScript(source: Self.bridgeUserScript, injectionTime: .atDocumentEnd, forMainFrameOnly: true))

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0x0D / 255, green: 0x0D / 255, blue: 0x0F / 255, alpha: 1)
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

    // MARK: - 注入桥接脚本（不改 index.html / player.js，原包逐字节复用）

    private static let bridgeUserScript = """
    (function() {
      if (window.__mpBridgeInstalled) return;
      window.__mpBridgeInstalled = true;
      const style = document.createElement('style');
      style.textContent = [
        'html,body{height:100%;overflow:hidden;background:#0d0d0f}',
        'body{padding:8px 8px;gap:6px;min-height:0;justify-content:flex-start}',
        '.wrap{max-width:100%;height:100%;gap:7px;display:flex;flex-direction:column}',
        '.vcard{aspect-ratio:auto;flex:1 1 auto;min-height:0;max-height:none;width:100%}',
        '#angleSeg button{padding:9px 0;font-size:13px}',
        '#angleSeg button.on{background:#fd433a;color:#fff}',
        '#spdSeg button.on{background:#34343e;color:#fff}',
        '.scrub-row{flex:0 0 auto;padding:0 2px}',
        '.bar-row{flex:0 0 auto}'
      ].join('');
      (document.head || document.documentElement).appendChild(style);

      function post(obj) {
        try { window.webkit.messageHandlers.\(mannequinHandlerName).postMessage(obj); } catch (_) {}
      }
      const timer = setInterval(function() {
        if (window.__mpReady && window.MannequinPlayer) {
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
            });
          });
        } else if (window.__mpError) {
          clearInterval(timer);
          post({ type: 'error', message: String(window.__mpError) });
        }
      }, 20);
      setInterval(function() {
        if (window.__mpReady && window.MannequinPlayer) {
          post({ type: 'tick', state: window.MannequinPlayer.getState(), perfNowMs: performance.now() });
        }
      }, 500);
    })();
    """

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

        private func angle(_ a: Int, done: @escaping ([String: Any]?) -> Void) {
            evalJSON("document.querySelector('#angleSeg button[data-a=\"\(a)\"]').click(); return JSON.stringify({state: MannequinPlayer.getState(), pill: document.getElementById('vpill').textContent, tag: document.getElementById('vtag').textContent});", completion: done)
        }

        private func togglePlay(_ done: @escaping ([String: Any]?) -> Void) {
            evalJSON("document.getElementById('playBtn').click(); return JSON.stringify({state: MannequinPlayer.getState(), btn: document.getElementById('playBtn').textContent});", completion: done)
        }

        private func speed(_ s: String, done: @escaping ([String: Any]?) -> Void) {
            evalJSON("document.querySelector('#spdSeg button[data-s=\"\(s)\"]').click(); return JSON.stringify({state: MannequinPlayer.getState(), onSpeed: (document.querySelector('#spdSeg button.on') && document.querySelector('#spdSeg button.on').getAttribute('data-s'))});", completion: done)
        }

        private func scrub(_ perMille: Int, done: @escaping ([String: Any]?) -> Void) {
            evalJSON("const s=document.getElementById('scrub'); s.value='\(perMille)'; s.dispatchEvent(new Event('input',{bubbles:true})); return JSON.stringify({state: MannequinPlayer.getState(), pct: document.getElementById('pct').textContent, scrubVal: s.value});", completion: done)
        }

        private func readState(_ done: @escaping ([String: Any]) -> Void) {
            evalJSON("return JSON.stringify({state: MannequinPlayer.getState()});") { r in
                done(r?["state"] as? [String: Any] ?? [:])
            }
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
            case "error":
                recordError(body["message"] as? String ?? "unknown js error")
                writeReport(phase: "error")
            default:
                break
            }
        }

        private func writeReport(phase: String, extra: [String: Any] = [:]) {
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
            report["deviceModel"] = Self.hardwareModel()
            report["osVersion"] = UIDevice.current.systemVersion

            // 默认 45° 连续播放 3.2s 采样 FPS
            after(3.2) { [self] in
                report["fpsWindow45"] = Array(fpsSamples.suffix(6))
                writeReport(phase: "fps_window_done")
                after(2.5) { [self] in runInteractionTests() }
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

        private func runInteractionTests() {
            var checks: [String: Bool] = [:]
            var detail: [String: Any] = [:]
            // 串行执行各个交互测试步骤，每一步拿到真实 DOM/Player 回读结果后再走下一步
            runSteps([
                { done in
                    self.togglePlay { r1 in
                        self.after(0.25) {
                            self.readState { sA in
                                self.after(0.35) {
                                    self.readState { sB in
                                        let pA = sA["progress"] as? Double ?? -1
                                        let pB = sB["progress"] as? Double ?? -99
                                        let pausedOK = (sA["playing"] as? Bool == false) && (sB["playing"] as? Bool == false) && abs(pB - pA) < 0.002
                                        self.togglePlay { r2 in
                                            self.after(0.45) {
                                                self.readState { sC in
                                                    let pC = sC["progress"] as? Double ?? -99
                                                    let resumeOK = (sC["playing"] as? Bool == true) && pC != pB
                                                    checks["playPause"] = pausedOK && resumeOK
                                                    detail["playPause"] = ["pauseBtnText": r1?["btn"] ?? "", "resumeBtnText": r2?["btn"] ?? "", "pA": pA, "pB": pB, "pAfterResume": pC]
                                                    done()
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                },
                { done in
                    self.speed("1") { _ in
                        self.after(0.1) {
                            self.readState { s0 in
                                let p0 = s0["progress"] as? Double ?? 0
                                self.after(0.5) {
                                    self.readState { s1 in
                                        let p1 = s1["progress"] as? Double ?? 0
                                        let d1 = p1 >= p0 ? p1 - p0 : (1 - p0 + p1)
                                        self.speed("1.5") { rs in
                                            let spd = (rs?["state"] as? [String: Any])?["speed"] as? Double ?? 0
                                            let onAttr = rs?["onSpeed"] as? String ?? ""
                                            self.after(0.1) {
                                                self.readState { t0 in
                                                    let q0 = t0["progress"] as? Double ?? 0
                                                    self.after(0.5) {
                                                        self.readState { t1 in
                                                            let q1 = t1["progress"] as? Double ?? 0
                                                            let d15 = q1 >= q0 ? q1 - q0 : (1 - q0 + q1)
                                                            let ratio = d1 > 0 ? d15 / d1 : 0
                                                            checks["speed"] = abs(spd - 1.5) < 0.001 && onAttr == "1.5" && ratio > 1.2 && ratio < 1.9
                                                            detail["speed"] = ["speedState": spd, "onButtonDataS": onAttr, "delta1x": d1, "delta1_5x": d15, "ratio": ratio]
                                                            self.speed("1") { _ in done() }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                },
                { done in
                    self.scrub(650) { _ in
                        self.after(0.2) {
                            self.evalJSON("return JSON.stringify({state: MannequinPlayer.getState(), pct: document.getElementById('pct').textContent});") { chk in
                                let st = chk?["state"] as? [String: Any] ?? [:]
                                let prog = st["progress"] as? Double ?? -1
                                let playing = st["playing"] as? Bool ?? true
                                let pct = chk?["pct"] as? String ?? ""
                                checks["scrub"] = abs(prog - 0.65) < 0.02 && !playing && pct == "65%"
                                detail["scrub"] = ["progress": prog, "playing": playing, "pctText": pct]
                                self.scrub(280) { _ in
                                    self.after(0.2) {
                                        self.report["interactionChecks"] = checks
                                        self.report["interactionDetail"] = detail
                                        self.writeReport(phase: "tests_done")
                                        done()
                                    }
                                }
                            }
                        }
                    }
                },
                { done in
                    self.angle(1) { r in
                        checks["angle_front"] = (r?["state"] as? [String: Any])?["angleLabel"] as? String == "正面"
                            && (r?["pill"] as? String ?? "") == "正面"
                            && (r?["tag"] as? String ?? "") == "0°"
                        self.writeReport(phase: "angle_front")
                        self.after(3.0) { done() }
                    }
                },
                { done in
                    self.angle(2) { r in
                        checks["angle_back"] = (r?["state"] as? [String: Any])?["angleLabel"] as? String == "背面"
                            && (r?["pill"] as? String ?? "") == "背面"
                            && (r?["tag"] as? String ?? "") == "180°"
                        self.writeReport(phase: "angle_back")
                        self.after(3.0) { done() }
                    }
                },
                { done in
                    self.angle(0) { r in
                        checks["angle_45"] = (r?["state"] as? [String: Any])?["angleLabel"] as? String == "正面 45°"
                        self.togglePlay { _ in // scrub 后是暂停态，恢复播放
                            self.after(0.2) {
                                let allOK = checks.values.allSatisfy { $0 } && checks.count == 6
                                self.writeReport(phase: "complete", extra: ["interactionChecks": checks, "interactionDetail": detail, "allChecksPass": allOK])
                                done()
                            }
                        }
                    }
                }
            ])
        }

        private func runSteps(_ steps: [(@escaping () -> Void) -> Void], index: Int = 0) {
            guard index < steps.count else { return }
            let step = steps[index]
            step { [self] in runSteps(steps, index: index + 1) }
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
