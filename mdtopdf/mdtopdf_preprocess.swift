import Foundation

func isListItem(_ line: String) -> Bool {
    let pattern = #"^\s*([-*+]|[0-9]+[\.\)])(\s+|$)"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
    let range = NSRange(location: 0, length: line.utf16.count)
    return regex.firstMatch(in: line, options: [], range: range) != nil
}

func isHeader(_ line: String) -> Bool {
    let pattern = #"^\s*#{1,6}\s"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
    let range = NSRange(location: 0, length: line.utf16.count)
    return regex.firstMatch(in: line, options: [], range: range) != nil
}

func mapCalloutType(_ type: String) -> String {
    let lower = type.lowercased()
    switch lower {
    case "note", "info", "todo", "abstract", "summary", "tldr":
        return "note"
    case "tip", "hint", "success", "check", "done":
        return "tip"
    case "important":
        return "important"
    case "warning", "attention", "caution":
        return "warning"
    case "failure", "danger", "error", "bug":
        return "caution"
    default:
        return "note"
    }
}

func formatQuartoCallout(type: String, lines: [String]) -> [String] {
    var result: [String] = []
    result.append("::: {.callout-\(type)}")
    for line in lines {
        result.append(line)
    }
    result.append(":::")
    return result
}

func replaceWikiLinks(in text: String) -> String {
    let pattern = #"(!)?\Q[[\E([^\]|]+)(?:\|([^\]]+))?\Q]]\E"#
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }

    let nsString = text as NSString
    var result = text
    var offset = 0

    let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: text.utf16.count))
    for match in matches {
        let isEmbed = match.range(at: 1).location != NSNotFound
        let targetRange = match.range(at: 2)
        let displayRange = match.range(at: 3)

        let targetStr = nsString.substring(with: targetRange).trimmingCharacters(in: .whitespacesAndNewlines)
        let displayStr = displayRange.location != NSNotFound ? nsString.substring(with: displayRange).trimmingCharacters(in: .whitespacesAndNewlines) : ""

        let parts = targetStr.components(separatedBy: "#")
        let filePart = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
        let sectionPart = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespacesAndNewlines) : ""

        let mediaExtensions = ["png", "jpg", "jpeg", "gif", "svg", "pdf", "webp", "mp4", "mov"]
        let ext = (filePart as NSString).pathExtension.lowercased()

        var linkUrl = ""
        let isMedia = mediaExtensions.contains(ext) || isEmbed

        if !filePart.isEmpty {
            let encodedFile = filePart.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? filePart
            if isMedia {
                linkUrl = encodedFile
            } else {
                linkUrl = encodedFile + ".pdf"
            }
        }

        if !sectionPart.isEmpty && !isMedia {
            let encodedSection = sectionPart.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? sectionPart
            linkUrl += "#" + encodedSection
        }

        let replacement: String
        if isEmbed {
            let caption = (!displayStr.isEmpty && Int(displayStr) == nil) ? displayStr : ""
            let widthAttr: String
            if !displayStr.isEmpty, let width = Int(displayStr) {
                widthAttr = "{width=\(width)px}"
            } else if !displayStr.isEmpty, displayStr.hasSuffix("px") || displayStr.hasSuffix("%") {
                widthAttr = "{width=\(displayStr)}"
            } else {
                widthAttr = ""
            }
            replacement = "![\(caption)](\(linkUrl))\(widthAttr)"
        } else {
            let textToShow = !displayStr.isEmpty ? displayStr : targetStr
            replacement = "[\(textToShow)](\(linkUrl))"
        }

        let rangeInResult = NSRange(location: match.range.location + offset, length: match.range.length)
        result = (result as NSString).replacingCharacters(in: rangeInResult, with: replacement)
        offset += replacement.count - match.range.length
    }

    return result
}

func preprocessMarkdown(_ content: String) -> String {
    let contentWithLinks = replaceWikiLinks(in: content)
    let lines = contentWithLinks.components(separatedBy: .newlines)

    var processedLines: [String] = []

    var inFrontmatter = false
    var inCodeBlock = false
    var inMathBlock = false

    var inObsidianCallout = false
    var calloutType = ""
    var calloutLines: [String] = []

    let calloutStartPattern = #"^>\s*\[!([a-zA-Z_-]+)\](?:\s+(.*))?$"#
    let calloutRegex = try! NSRegularExpression(pattern: calloutStartPattern, options: .caseInsensitive)

    for i in 0..<lines.count {
        let currentLine = lines[i]
        let trimmedCurrent = currentLine.trimmingCharacters(in: .whitespacesAndNewlines)

        // Handle YAML frontmatter
        if i == 0 && trimmedCurrent == "---" {
            inFrontmatter = true
            processedLines.append(currentLine)
            continue
        } else if inFrontmatter && trimmedCurrent == "---" {
            inFrontmatter = false
            processedLines.append(currentLine)
            continue
        }

        if inFrontmatter {
            processedLines.append(currentLine)
            continue
        }

        // Handle code blocks
        if trimmedCurrent.hasPrefix("```") || trimmedCurrent.hasPrefix("~~~") {
            inCodeBlock.toggle()
            processedLines.append(currentLine)
            continue
        }

        if inCodeBlock {
            processedLines.append(currentLine)
            continue
        }

        // Handle math blocks
        if trimmedCurrent.hasPrefix("$$") {
            let isSingleLineMath = trimmedCurrent.hasSuffix("$$") && trimmedCurrent.count > 2

            if isSingleLineMath {
                if let last = processedLines.last, !last.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    processedLines.append("")
                }
                processedLines.append(currentLine)
                if i + 1 < lines.count {
                    let nextLine = lines[i + 1]
                    if !nextLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        processedLines.append("")
                    }
                }
                continue
            } else {
                inMathBlock.toggle()
                if inMathBlock {
                    if let last = processedLines.last, !last.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        processedLines.append("")
                    }
                }
            }
        }

        // Handle Obsidian Callouts
        if !inMathBlock {
            if trimmedCurrent.hasPrefix(">") {
                let range = NSRange(location: 0, length: trimmedCurrent.utf16.count)
                if let match = calloutRegex.firstMatch(in: trimmedCurrent, options: [], range: range) {
                    if inObsidianCallout {
                        processedLines.append(contentsOf: formatQuartoCallout(type: calloutType, lines: calloutLines))
                        calloutLines.removeAll()
                    }
                    inObsidianCallout = true
                    let typeRange = match.range(at: 1)
                    let titleRange = match.range(at: 2)

                    let typeStr = (trimmedCurrent as NSString).substring(with: typeRange)
                    calloutType = mapCalloutType(typeStr)

                    if titleRange.location != NSNotFound {
                        let titleStr = (trimmedCurrent as NSString).substring(with: titleRange).trimmingCharacters(in: .whitespacesAndNewlines)
                        if !titleStr.isEmpty {
                            calloutLines.append("## " + titleStr)
                        }
                    }
                    continue
                } else if inObsidianCallout {
                    var rest = currentLine.trimmingCharacters(in: .whitespaces)
                    rest = String(rest.dropFirst())
                    if rest.hasPrefix(" ") {
                        rest = String(rest.dropFirst())
                    }
                    calloutLines.append(rest)
                    continue
                }
            } else if inObsidianCallout {
                processedLines.append(contentsOf: formatQuartoCallout(type: calloutType, lines: calloutLines))
                calloutLines.removeAll()
                inObsidianCallout = false
            }
        }

        // Spacing nuances
        if !inMathBlock && !inObsidianCallout {
            let isList = isListItem(currentLine)
            let isHead = isHeader(currentLine)
            if isList || isHead {
                if let last = processedLines.last {
                    let trimmedLast = last.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmedLast.isEmpty && !isListItem(last) {
                        processedLines.append("")
                    }
                }
            }
        }

        processedLines.append(currentLine)

        // Math close spacing
        if !inMathBlock && trimmedCurrent == "$$" {
            if i + 1 < lines.count {
                let nextLine = lines[i + 1]
                if !nextLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    processedLines.append("")
                }
            }
        }
    }

    if inObsidianCallout {
        processedLines.append(contentsOf: formatQuartoCallout(type: calloutType, lines: calloutLines))
    }

    return processedLines.joined(separator: "\n")
}

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    print("Usage: \(arguments[0]) <input_file> <output_file>")
    exit(1)
}

let inputFile = arguments[1]
let outputFile = arguments[2]

do {
    let content = try String(contentsOfFile: inputFile, encoding: .utf8)
    let processed = preprocessMarkdown(content)
    try processed.write(toFile: outputFile, atomically: true, encoding: .utf8)
} catch {
    fputs("Error processing file: \(error.localizedDescription)\n", stderr)
    exit(1)
}
