// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation

/// Rewrites local image references in markdown to base64 `data:` URIs so an
/// exported HTML file is self-contained (works no matter where it's moved or
/// shared). Remote (`http(s)://`), protocol-relative (`//`), and existing
/// `data:` URLs are left untouched, as are paths that can't be read or whose
/// extension isn't a known image type.
enum ImageInliner {

    /// Inline both markdown images (`![alt](path)`) and raw `<img src="path">`.
    static func inlineImages(in markdown: String,
                             baseDirectory: URL,
                             fileSystem: FileSystemClient) -> String {
        var result = markdown
        // Markdown image: ![alt](url optional-title) — capture the url separately
        // from the trailing title/paren so only the url is replaced.
        result = rewrite(result,
                         pattern: #"(!\[[^\]]*\]\()([^)\s]+)([^)]*\))"#,
                         urlGroup: 2,
                         baseDirectory: baseDirectory,
                         fileSystem: fileSystem)
        // Raw HTML: <img ... src="url" ...>
        result = rewrite(result,
                         pattern: #"(<img[^>]*\bsrc=")([^"]+)(")"#,
                         urlGroup: 2,
                         baseDirectory: baseDirectory,
                         fileSystem: fileSystem)
        return result
    }

    private static func rewrite(_ text: String,
                                pattern: String,
                                urlGroup: Int,
                                baseDirectory: URL,
                                fileSystem: FileSystemClient) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return text
        }
        let mutable = NSMutableString(string: text)
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: mutable.length))
        // Replace from the end so earlier match ranges stay valid.
        for match in matches.reversed() {
            let urlRange = match.range(at: urlGroup)
            guard urlRange.location != NSNotFound else { continue }
            let rawURL = (text as NSString).substring(with: urlRange)
            guard let dataURI = dataURI(for: rawURL, baseDirectory: baseDirectory, fileSystem: fileSystem) else {
                continue
            }
            mutable.replaceCharacters(in: urlRange, with: dataURI)
        }
        return mutable as String
    }

    private static func dataURI(for rawURL: String,
                                baseDirectory: URL,
                                fileSystem: FileSystemClient) -> String? {
        var path = rawURL.trimmingCharacters(in: .whitespaces)
        if path.hasPrefix("<") && path.hasSuffix(">") {
            path = String(path.dropFirst().dropLast())
        }
        let lower = path.lowercased()
        guard !lower.hasPrefix("http://"),
              !lower.hasPrefix("https://"),
              !lower.hasPrefix("data:"),
              !lower.hasPrefix("//"),
              !path.hasPrefix("#") else { return nil }

        // Percent-decode for the filesystem lookup (e.g. "my%20image.png").
        let decoded = path.removingPercentEncoding ?? path
        let fileURL = decoded.hasPrefix("/")
            ? URL(fileURLWithPath: decoded)
            : baseDirectory.appendingPathComponent(decoded).standardized

        guard let mime = mimeType(forExtension: fileURL.pathExtension.lowercased()),
              let data = try? fileSystem.readData(fileURL) else { return nil }

        return "data:\(mime);base64,\(data.base64EncodedString())"
    }

    private static func mimeType(forExtension ext: String) -> String? {
        switch ext {
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif": return "image/gif"
        case "svg": return "image/svg+xml"
        case "webp": return "image/webp"
        case "bmp": return "image/bmp"
        case "heic": return "image/heic"
        case "avif": return "image/avif"
        default: return nil
        }
    }
}
