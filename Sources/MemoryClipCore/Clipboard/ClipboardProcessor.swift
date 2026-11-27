import Foundation
import CryptoKit
import NaturalLanguage

public struct ClipboardProcessor: Sendable {
    public static let shared = ClipboardProcessor()

    private let sensitiveDetector: SensitiveDataDetector

    public init(sensitiveDetector: SensitiveDataDetector = .shared) {
        self.sensitiveDetector = sensitiveDetector
    }

    public func processText(
        _ text: String,
        applicationName: String? = nil,
        applicationBundleId: String? = nil
    ) -> ClipboardItem {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let hash = sha256(text)
        let (type, subtype) = detectContentType(for: trimmed)
        let isSensitive = sensitiveDetector.isSensitive(text: text)
        let byteSize = text.utf8.count

        var sourceUrl: String? = nil
        if type == .url {
            sourceUrl = trimmed
        }

        return ClipboardItem(
            contentHash: hash,
            contentType: type,
            contentSubtype: subtype,
            textContent: text,
            applicationName: applicationName,
            applicationBundleId: applicationBundleId,
            sourceUrl: sourceUrl,
            createdAt: Date(),
            lastCopiedAt: Date(),
            copyCount: 1,
            isFavorite: false,
            isPinned: false,
            isSensitive: isSensitive,
            byteSize: byteSize
        )
    }

    public func sha256(_ input: String) -> String {
        let data = Data(input.utf8)
        return sha256(data: data)
    }

    public func sha256(data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public func detectContentType(for text: String) -> (ContentType, String?) {
        guard !text.isEmpty else {
            return (.text, nil)
        }

        // 1. URL Check
        if (text.hasPrefix("http://") || text.hasPrefix("https://") || text.hasPrefix("ftp://")) && !text.contains(" ") {
            if let url = URL(string: text), url.host != nil {
                return (.url, url.host)
            }
        }

        // 2. Email Check
        let emailPattern = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,64}$"#
        if text.range(of: emailPattern, options: .regularExpression) != nil {
            return (.email, nil)
        }

        // 3. IP Address Check
        let ipv4Pattern = #"^((25[0-5]|(2[0-4]|1\d|[1-9]|)\d)\.?\b){4}$"#
        if text.range(of: ipv4Pattern, options: .regularExpression) != nil {
            return (.ip, "IPv4")
        }

        // 4. JSON Check
        if (text.hasPrefix("{") && text.hasSuffix("}")) || (text.hasPrefix("[") && text.hasSuffix("]")) {
            if let data = text.data(using: .utf8),
               (try? JSONSerialization.jsonObject(with: data, options: [])) != nil {
                return (.json, "JSON")
            }
        }

        // 5. XML / HTML Check
        let lower = text.lowercased()
        if text.hasPrefix("<!DOCTYPE html") || lower.contains("<html") || lower.contains("<body") || lower.contains("<div") || lower.contains("<span") || lower.contains("<p>") || lower.contains("<button") || lower.contains("<form") || lower.contains("<table") {
            if text.contains("</") || text.contains("/>") || text.hasPrefix("<!DOCTYPE html") {
                return (.xml, "HTML")
            }
        }
        if text.hasPrefix("<") && (text.hasSuffix(">") || text.hasPrefix("<?xml")) {
            if text.contains("</") || text.contains("/>") {
                return (.xml, "XML")
            }
        }

        // 6. SQL Check
        let sqlKeywords = ["SELECT ", "INSERT INTO ", "UPDATE ", "DELETE FROM ", "CREATE TABLE ", "ALTER TABLE ", "DROP TABLE ", "TRUNCATE TABLE "]
        let upper = text.uppercased()
        for kw in sqlKeywords {
            if upper.hasPrefix(kw) || upper.contains("\n" + kw) {
                return (.sql, "SQL")
            }
        }

        // 7. Shell / Terminal Command Check
        let shellPrefixes = ["$ ", "#!/bin/", "sudo ", "npm ", "pnpm ", "yarn ", "bun ", "npx ", "brew ", "git ", "docker ", "docker-compose ", "cargo ", "pip ", "curl ", "ssh ", "chmod ", "cat ", "mkdir -p ", "export "]
        for prefix in shellPrefixes {
            if text.hasPrefix(prefix) || text.contains("\n$ ") || text.contains("\n#!/bin/") {
                return (.shell, "Shell")
            }
        }

        // 8. Markdown Check
        if text.hasPrefix("# ") || text.hasPrefix("## ") || text.hasPrefix("### ") || text.contains("```") || text.hasPrefix("- [ ] ") || text.hasPrefix("- [x] ") {
            return (.markdown, "Markdown")
        }

        // 9. CSS / SCSS Check
        let cssProperties = ["display:", "margin:", "padding:", "color:", "background:", "background-color:", "font-size:", "font-family:", "border:", "width:", "height:", "flex-direction:", "justify-content:", "align-items:", "box-shadow:", "border-radius:"]
        var cssPropHits = 0
        for prop in cssProperties {
            if lower.contains(prop) {
                cssPropHits += 1
            }
        }
        if cssPropHits >= 2 && (text.contains("{") && text.contains("}")) {
            return (.code, "CSS")
        }

        // 10. YAML Check
        if (lower.contains("version:") && (lower.contains("services:") || lower.contains("image:"))) ||
           (text.contains("\n  - ") && text.contains(":\n")) ||
           (text.hasPrefix("---\n") && text.contains(": ")) {
            return (.code, "YAML")
        }

        // 11. Multi-Language Code Detection Scoring
        let hasBraces = text.contains("{") && text.contains("}")
        let hasSemicolons = text.contains(";")

        var tsScore = 0
        var jsScore = 0
        var pyScore = 0
        var swiftScore = 0
        var javaScore = 0
        var kotlinScore = 0
        var cppScore = 0
        var cScore = 0
        var csharpScore = 0
        var goScore = 0
        var rustScore = 0
        var phpScore = 0
        var rubyScore = 0

        // TypeScript Specific
        if text.contains("interface ") { tsScore += 5 }
        if text.contains("type ") && (text.contains(" = ") || text.contains(" = {")) { tsScore += 5 }
        if text.contains(": string") || text.contains(": number") || text.contains(": boolean") || text.contains(": any") || text.contains(": void") { tsScore += 5 }
        if text.contains("as const") || text.contains("as string") { tsScore += 4 }
        if text.contains("import type ") { tsScore += 5 }
        if text.contains("readonly ") { tsScore += 3 }
        if text.contains("enum ") && (text.contains("{") && !text.contains("public enum")) { tsScore += 3 }
        if text.contains("Record<") || text.contains("Partial<") || text.contains("keyof ") || text.contains("satisfies ") { tsScore += 4 }
        if text.contains("<T>") || text.contains("Promise<") { tsScore += 3 }

        // JavaScript / Shared with TS
        if text.contains("console.log") || text.contains("console.error") || text.contains("console.warn") { jsScore += 5 }
        if text.contains("const ") { jsScore += 3 }
        if text.contains("let ") { jsScore += 3 }
        if text.contains("var ") && !text.contains("guard var") && !text.contains("if var") { jsScore += 2 }
        if text.contains("function ") || text.contains("function* ") { jsScore += 3 }
        if text.contains("=>") { jsScore += 3 }
        if text.contains("export default") || text.contains("export const") || text.contains("export function") { jsScore += 4 }
        if text.contains("module.exports") || text.contains("require('") || text.contains("require(\"") { jsScore += 5 }
        if text.contains("import React") || text.contains("from 'react'") || text.contains("from \"react\"") { jsScore += 5 }
        if text.contains("document.getElementById") || text.contains("document.querySelector") || text.contains("window.addEventListener") { jsScore += 4 }
        if text.contains("=== ") || text.contains("!== ") { jsScore += 3 }
        if text.contains("async ") && (text.contains("await ") || text.contains("function")) { jsScore += 3 }

        // Python
        if text.contains("def ") && text.contains(":") { pyScore += 5 }
        else if text.contains("def ") { pyScore += 3 }
        if text.contains("elif ") { pyScore += 5 }
        if text.contains("self.") { pyScore += 4 }
        if text.contains("__init__") { pyScore += 5 }
        if text.contains("from ") && text.contains(" import ") { pyScore += 5 }
        if text.contains("import os") || text.contains("import sys") || text.contains("import json") || text.contains("import requests") || text.contains("import numpy") || text.contains("import pandas") || text.contains("import torch") || text.contains("import math") || text.contains("import re") || text.contains("import time") { pyScore += 6 }
        if text.contains("__name__ == '__main__'") || text.contains("__name__ == \"__main__\"") { pyScore += 6 }
        if text.contains("with open(") || text.contains("with open (") { pyScore += 5 }
        if text.contains("except:") || text.contains("except ") { pyScore += 4 }
        if text.contains("lambda ") && text.contains(":") { pyScore += 4 }
        if (text.contains("f\"") || text.contains("f'")) && text.contains("{") { pyScore += 4 }
        if !hasBraces && (text.contains("print(") || text.contains("print (")) { pyScore += 3 }
        if text.contains("None") || text.contains("True") || text.contains("False") { pyScore += 1 }
        if hasBraces { pyScore -= 4 }

        // Swift
        if text.contains("func ") && (text.contains("->") || text.contains("{")) { swiftScore += 4 }
        if text.contains("guard let ") || text.contains("guard var ") || text.contains("guard ") { swiftScore += 5 }
        if text.contains("if let ") || text.contains("if var ") { swiftScore += 4 }
        if text.contains("struct ") && (text.contains(": View") || text.contains("some View") || text.contains("Identifiable") || text.contains("Codable") || text.contains("Sendable")) { swiftScore += 5 }
        if text.contains("extension ") { swiftScore += 3 }
        if text.contains("protocol ") { swiftScore += 4 }
        if text.contains("import SwiftUI") || text.contains("import Foundation") || text.contains("import AppKit") || text.contains("import UIKit") || text.contains("import Combine") { swiftScore += 7 }
        if text.contains("@State") || text.contains("@Binding") || text.contains("@Published") || text.contains("@MainActor") || text.contains("@ObservedObject") || text.contains("@StateObject") { swiftScore += 6 }
        if text.contains("some View") || text.contains(": View") { swiftScore += 5 }
        if text.contains("-> ") && (text.contains("func ") || text.contains("some ") || text.contains("Void")) { swiftScore += 4 }
        if text.contains("override func ") || text.contains("mutating func ") { swiftScore += 5 }

        // Java
        if text.contains("public static void main") || text.contains("String[] args") { javaScore += 7 }
        if text.contains("System.out.println") || text.contains("System.out.print") { javaScore += 6 }
        if text.contains("public class ") || text.contains("public interface ") || text.contains("public enum ") { javaScore += 4 }
        if text.contains("import java.") || text.contains("import javax.") || text.contains("package com.") || text.contains("package org.") { javaScore += 6 }
        if text.contains("@Override") { javaScore += 3; kotlinScore += 1 }
        if text.contains("throws Exception") || text.contains("throws IOException") { javaScore += 5 }
        if text.contains("new ArrayList<") || text.contains("new HashMap<") { javaScore += 4 }
        if text.contains("public void ") || text.contains("private void ") || text.contains("protected void ") { javaScore += 4 }

        // Kotlin
        if text.contains("fun ") && !text.contains("function") { kotlinScore += 4 }
        if text.contains("val ") && text.contains(":") { kotlinScore += 4 }
        if text.contains("data class ") || text.contains("companion object") { kotlinScore += 6 }
        if text.contains("println(") && !text.contains("System.out") { kotlinScore += 3 }
        if text.contains("suspend fun ") || text.contains("override fun ") { kotlinScore += 5 }
        if text.contains("import kotlin.") { kotlinScore += 6 }

        // C++ and C
        if text.contains("#include <iostream>") || text.contains("#include <vector>") || text.contains("#include <string>") || text.contains("#include <memory>") { cppScore += 8 }
        if text.contains("std::cout") || text.contains("std::cin") || text.contains("std::endl") || text.contains("std::string") || text.contains("std::vector") { cppScore += 7 }
        if text.contains("using namespace std;") { cppScore += 6 }
        if text.contains("template<") || text.contains("template <") { cppScore += 5 }
        if text.contains("nullptr") { cppScore += 4 }
        if text.contains("cout <<") || text.contains("cin >>") { cppScore += 6 }
        if text.contains("#include <stdio.h>") || text.contains("#include <stdlib.h>") || text.contains("#include <string.h>") { cScore += 7; cppScore += 3 }
        if text.contains("printf(") || text.contains("scanf(") || text.contains("malloc(") { cScore += 4; cppScore += 2 }

        // C#
        if text.contains("using System;") || text.contains("using System.") { csharpScore += 7 }
        if text.contains("Console.WriteLine") || text.contains("Console.Write") { csharpScore += 6 }
        if text.contains("public async Task") || text.contains("Task<") { csharpScore += 5 }
        if text.contains("{ get; set; }") || text.contains("{ get; private set; }") { csharpScore += 6 }

        // Go
        if text.contains("package ") && (text.contains("func ") || text.contains("import (")) { goScore += 7 }
        if text.contains("fmt.Println") || text.contains("fmt.Printf") || text.contains("fmt.Sprintf") { goScore += 6 }
        if text.contains("go func()") { goScore += 6 }
        if text.contains(":= ") { goScore += 3 }
        if text.contains("if err != nil") { goScore += 6 }
        if text.contains("make(chan ") || text.contains("make([]") { goScore += 5 }

        // Rust
        if text.contains("fn ") && (text.contains("->") || text.contains("{")) { rustScore += 4 }
        if text.contains("let mut ") { rustScore += 6 }
        if text.contains("impl ") && text.contains("{") { rustScore += 4 }
        if text.contains("println!") || text.contains("eprintln!") || text.contains("format!") || text.contains("vec!") { rustScore += 6 }
        if text.contains("pub fn ") { rustScore += 5 }
        if text.contains("use std::") { rustScore += 6 }
        if text.contains("&mut self") || text.contains("&self") { rustScore += 4 }
        if text.contains("#[derive(") { rustScore += 6 }

        // PHP
        if text.contains("<?php") { phpScore += 9 }
        if text.contains("echo $") || text.contains("return $this->") { phpScore += 5 }
        if text.contains("$_POST[") || text.contains("$_GET[") || text.contains("$_SERVER[") { phpScore += 6 }
        if text.contains("public function ") && text.contains("$") { phpScore += 5 }

        // Ruby
        if text.contains("def ") && text.contains("end") && !hasBraces && !hasSemicolons { rubyScore += 5 }
        if text.contains("attr_accessor") || text.contains("attr_reader") { rubyScore += 6 }
        if text.contains("require '") || text.contains("require \"") { rubyScore += 3 }

        // Handle TypeScript vs JavaScript distinction
        if tsScore >= 4 {
            // Strong TypeScript markers present
            jsScore = 0
        } else {
            tsScore = 0
        }

        let scores: [(String, Int)] = [
            ("TypeScript", tsScore),
            ("JavaScript", jsScore),
            ("Python", pyScore),
            ("Swift", swiftScore),
            ("Java", javaScore),
            ("Kotlin", kotlinScore),
            ("C++", cppScore),
            ("C", cScore),
            ("C#", csharpScore),
            ("Go", goScore),
            ("Rust", rustScore),
            ("PHP", phpScore),
            ("Ruby", rubyScore)
        ]

        if let best = scores.max(by: { $0.1 < $1.1 }), best.1 >= 3 {
            return (.code, best.0)
        }

        // Generic code fallback heuristics
        let codeIndicators = [
            "func ", "def ", "class ", "import ", "const ", "let ", "var ",
            "public ", "private ", "interface ", "struct ", "return ",
            "protocol ", "extension ", "fn ", "val ", "package "
        ]
        var indicatorHits = 0
        for ind in codeIndicators {
            if text.contains(ind) {
                indicatorHits += 1
            }
        }

        if hasBraces || (hasSemicolons && indicatorHits >= 1) || indicatorHits >= 2 {
            if let best = scores.max(by: { $0.1 < $1.1 }), best.1 >= 2 {
                return (.code, best.0)
            }
            return (.code, "Code")
        }

        // 12. Natural Language Recognition (for prose/text snippets)
        if text.count >= 20 {
            let recognizer = NLLanguageRecognizer()
            recognizer.processString(text)
            if let dominant = recognizer.dominantLanguage {
                if let langName = naturalLanguageName(for: dominant) {
                    return (.text, langName)
                }
            }
        }

        return (.text, nil)
    }

    private func naturalLanguageName(for language: NLLanguage) -> String? {
        switch language {
        case .english: return "English"
        case .spanish: return "Spanish"
        case .french: return "French"
        case .german: return "German"
        case .italian: return "Italian"
        case .portuguese: return "Portuguese"
        case .russian: return "Russian"
        case .japanese: return "Japanese"
        case .simplifiedChinese, .traditionalChinese: return "Chinese"
        case .korean: return "Korean"
        case .hindi: return "Hindi"
        case .arabic: return "Arabic"
        case .dutch: return "Dutch"
        case .swedish: return "Swedish"
        case .turkish: return "Turkish"
        case .polish: return "Polish"
        default:
            let code = language.rawValue
            return Locale.current.localizedString(forLanguageCode: code)?.capitalized
        }
    }
}
