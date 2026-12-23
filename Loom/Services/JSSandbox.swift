import Foundation
import JavaScriptCore

struct SandboxResult {
    let output: String
    let isError: Bool
    let durationMs: Int
}

/// Clean, zero-dependency, on-device JavaScript execution engine built on Apple's JavaScriptCore.
enum JSSandbox {
    static func run(_ code: String) -> SandboxResult {
        let start = Date()
        guard let context = JSContext() else {
            return SandboxResult(output: "无法初始化 JS 沙盒", isError: true, durationMs: 0)
        }

        var logs: [String] = []
        var capturedError: String?

        context.exceptionHandler = { _, exception in
            capturedError = exception?.toString() ?? "未知脚本错误"
        }

        let logBlock: @convention(block) (String) -> Void = { message in
            logs.append(message)
        }
        context.setObject(logBlock, forKeyedSubscript: "__loomLog" as NSString)
        context.evaluateScript("""
            const console = {
                log: (...args) => __loomLog(args.map(a => typeof a === 'object' ? JSON.stringify(a, null, 2) : String(a)).join(' ')),
                warn: (...args) => __loomLog('[WARN] ' + args.map(String).join(' ')),
                error: (...args) => __loomLog('[ERR] ' + args.map(String).join(' '))
            };
        """)

        let evaluated = context.evaluateScript(code)
        let ms = Int(Date().timeIntervalSince(start) * 1000)

        if let err = capturedError {
            return SandboxResult(output: err, isError: true, durationMs: ms)
        }

        var parts = logs
        if let val = evaluated, !val.isUndefined {
            parts.append("→ \(val.toString() ?? "")")
        }
        let text = parts.isEmpty ? "（执行完成，无输出）" : parts.joined(separator: "\n")
        return SandboxResult(output: text, isError: false, durationMs: ms)
    }
}
