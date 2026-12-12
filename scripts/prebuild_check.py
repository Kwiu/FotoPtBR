#!/usr/bin/env python3
"""
Mandatory pre-build verification script for FotoPtBR (拍学巴葡).
Run this before every commit / GitHub Actions Xcode compilation:
    python3 scripts/prebuild_check.py
"""

from __future__ import annotations

import json
import pathlib
import plistlib
import re
import struct
import sys
from typing import List, Tuple

ROOT = pathlib.Path(__file__).resolve().parent.parent

REQUIRED_INFO_KEYS = [
    "NSCameraUsageDescription",
    "NSPhotoLibraryUsageDescription",
    "CFBundleDisplayName",
]

REQUIRED_SWIFT_FILES = [
    "FotoPtBR/App/FotoPtBRApp.swift",
    "FotoPtBR/App/MainTabView.swift",
    "FotoPtBR/Models/AnalysisModels.swift",
    "FotoPtBR/Models/NoteItem.swift",
    "FotoPtBR/Models/AISettings.swift",
    "FotoPtBR/Services/DeepSeekService.swift",
    "FotoPtBR/Services/LocalVisionExtractor.swift",
    "FotoPtBR/Services/SpeechService.swift",
    "FotoPtBR/Services/KeychainService.swift",
    "FotoPtBR/Services/ImageStorageService.swift",
    "FotoPtBR/Views/Components/AppleDesignSystem.swift",
    "FotoPtBR/Views/Components/FlowLayout.swift",
    "FotoPtBR/Views/Scan/ScanHomeView.swift",
    "FotoPtBR/Views/Scan/CameraPicker.swift",
    "FotoPtBR/Views/Scan/AnalysisResultView.swift",
    "FotoPtBR/Views/Scan/ObjectCardView.swift",
    "FotoPtBR/Views/Scan/TextBreakdownView.swift",
    "FotoPtBR/Views/Flashcards/FlashcardStudyView.swift",
    "FotoPtBR/Views/Notebook/NotebookListView.swift",
    "FotoPtBR/Views/Notebook/NoteDetailView.swift",
    "FotoPtBR/Views/Settings/SettingsView.swift",
    "FotoPtBRTests/AnalysisDecodingTests.swift",
]

SECRET_PATTERNS = [
    (r"sk-[A-Za-z0-9]{20,}", "Possible DeepSeek/OpenAI API key"),
    (r"ghp_[A-Za-z0-9]{20,}", "Possible GitHub classic token"),
    (r"github_pat_[A-Za-z0-9_]{20,}", "Possible GitHub fine-grained PAT"),
    (r"AIza[0-9A-Za-z\-_]{25,}", "Possible Google API key"),
]

FORBIDDEN_COLORS = [
    r"\.green\b",
    r"\.orange\b",
    r"\.yellow\b",
    r"\.mint\b",
    r"\.teal\b",
    r"\.purple\b",
    r"\.pink\b",
]


class CheckRunner:
    def __init__(self) -> None:
        self.errors: List[str] = []
        self.warnings: List[str] = []
        self.passed: List[str] = []

    def ok(self, msg: str) -> None:
        self.passed.append(msg)
        print(f"  [PASS] {msg}")

    def warn(self, msg: str) -> None:
        self.warnings.append(msg)
        print(f"  [WARN] {msg}")

    def fail(self, msg: str) -> None:
        self.errors.append(msg)
        print(f"  [FAIL] {msg}")


def check_project_and_assets(runner: CheckRunner) -> None:
    print("\n1) 工程配置、16 Pro Max 全屏适配与图标资产校验")
    project_yml = ROOT / "project.yml"
    if not project_yml.is_file():
        runner.fail("缺少 project.yml")
        return

    yml_text = project_yml.read_text(encoding="utf-8")
    if "Resources/Info.plist" in yml_text and "excludes:" in yml_text:
        runner.ok("project.yml 已配置 excludes: Resources/Info.plist，避免重复打包冲突")
    else:
        runner.fail("project.yml 未正确排除 Resources/Info.plist，可能触发 Xcode Copy Bundle Resources 冲突")

    if "UILaunchScreen:" in yml_text and "UIApplicationSceneManifest:" in yml_text:
        runner.ok("project.yml 已在 info.properties 中声明 UILaunchScreen（确保 16 Pro Max 全屏显示）")
    else:
        runner.fail("project.yml info.properties 缺少 UILaunchScreen，XcodeGen 覆盖 Info.plist 后会导致全面屏上下黑边！")

    if "com.kw.fotoptbr" in yml_text and 'iOS: "17.0"' in yml_text:
        runner.ok("project.yml Bundle ID (com.kw.fotoptbr) 与 iOS 17.0 部署目标一致")
    else:
        runner.fail("project.yml Bundle ID 或 iOS 17.0 配置异常")

    info_plist = ROOT / "FotoPtBR/Resources/Info.plist"
    if not info_plist.is_file():
        runner.fail("缺少 FotoPtBR/Resources/Info.plist")
    else:
        try:
            with info_plist.open("rb") as f:
                plist_data = plistlib.load(f)
            missing_keys = [k for k in REQUIRED_INFO_KEYS if not str(plist_data.get(k, "")).strip()]
            if missing_keys:
                runner.fail(f"Info.plist 缺少必要字段: {', '.join(missing_keys)}")
            elif "UILaunchScreen" not in plist_data:
                runner.fail("Info.plist 缺少 UILaunchScreen")
            else:
                runner.ok("Info.plist 格式有效，包含 UILaunchScreen、相机与相册权限说明")
        except Exception as exc:
            runner.fail(f"Info.plist 解析失败: {exc}")

    icon_path = ROOT / "FotoPtBR/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
    if not icon_path.is_file():
        runner.fail("缺少 AppIcon.png (1024x1024)")
    else:
        raw = icon_path.read_bytes()
        if raw[:8] == b"\x89PNG\r\n\x1a\n" and len(raw) >= 24:
            w, h = struct.unpack("!II", raw[16:24])
            if w == 1024 and h == 1024:
                runner.ok("AppIcon.png 为合法 PNG 且尺寸为 1024x1024")
            else:
                runner.fail(f"AppIcon.png 尺寸应为 1024x1024，当前为 {w}x{h}")
        else:
            runner.fail("AppIcon.png 不是合法的 PNG 文件")


def check_swift_syntax_and_imports(runner: CheckRunner) -> None:
    print("\n2) Swift 源码完整性、语法括号/引号平衡与符号唯一性检查")
    missing_files = [rel for rel in REQUIRED_SWIFT_FILES if not (ROOT / rel).is_file()]
    if missing_files:
        for rel in missing_files:
            runner.fail(f"缺少预期源码文件: {rel}")
    else:
        runner.ok(f"全部 {len(REQUIRED_SWIFT_FILES)} 个核心 Swift 源码与单测文件齐全")

    swift_files = sorted(
        list((ROOT / "FotoPtBR").rglob("*.swift")) + list((ROOT / "FotoPtBRTests").rglob("*.swift"))
    )
    if not swift_files:
        runner.fail("未找到任何 .swift 文件")
        return

    top_level_types: dict[str, str] = {}
    type_decl_re = re.compile(r"^(?:public|internal|private|fileprivate|final|@MainActor|\s)*\b(class|struct|enum|protocol|actor)\s+([A-Za-z_][A-Za-z0-9_]*)")

    for path in swift_files:
        rel = path.relative_to(ROOT).as_posix()
        text = path.read_text(encoding="utf-8")
        ok, err_msg = verify_swift_delimiters(text)
        if not ok:
            runner.fail(f"{rel}: {err_msg}")

        for line in text.splitlines():
            m = type_decl_re.match(line)
            if m and not line.startswith("    "):
                tname = m.group(2)
                if tname in top_level_types and not rel.startswith("FotoPtBRTests/"):
                    runner.fail(f"发现跨文件重复顶层类型名 '{tname}': {top_level_types[tname]} 与 {rel}")
                elif not rel.startswith("FotoPtBRTests/"):
                    top_level_types[tname] = rel

    framework_expectations = {
        "FotoPtBR/Models/NoteItem.swift": ["SwiftData"],
        "FotoPtBR/Services/KeychainService.swift": ["Security"],
        "FotoPtBR/Services/SpeechService.swift": ["AVFoundation"],
        "FotoPtBR/Services/LocalVisionExtractor.swift": ["Vision", "UIKit"],
        "FotoPtBR/Views/Scan/ScanHomeView.swift": ["PhotosUI", "SwiftUI"],
        "FotoPtBR/Views/Scan/CameraPicker.swift": ["UIKit", "SwiftUI"],
        "FotoPtBRTests/AnalysisDecodingTests.swift": ["XCTest"],
    }
    for rel, required_imports in framework_expectations.items():
        fpath = ROOT / rel
        if fpath.is_file():
            content = fpath.read_text(encoding="utf-8")
            for fw in required_imports:
                if not re.search(rf"^\s*import\s+{re.escape(fw)}\b", content, re.MULTILINE):
                    runner.fail(f"{rel} 缺少必要的 `import {fw}`")

    if not any("缺少必要的 `import" in e or "括号" in e or "引号" in e or "重复顶层类型名" in e for e in runner.errors):
        runner.ok(f"已完成 {len(swift_files)} 个 Swift 文件的括号/引号平衡、框架 import 及无重名类型校验")


def check_design_compliance(runner: CheckRunner) -> None:
    print("\n3) DESIGN.md 视觉规范合规检查（禁止绿色/杂色、渐变与 weight 500）")
    accent_path = ROOT / "FotoPtBR/Resources/Assets.xcassets/AccentColor.colorset/Contents.json"
    if not accent_path.is_file():
        runner.fail("缺少 AccentColor.colorset/Contents.json")
    else:
        accent_data = json.loads(accent_path.read_text(encoding="utf-8"))
        comps = accent_data["colors"][0]["color"]["components"]
        if comps.get("red") == "0.000" and comps.get("green") == "0.400" and comps.get("blue") == "0.800":
            runner.ok("AccentColor 已设定为 DESIGN.md Action Blue (#0066CC)")
        else:
            runner.fail(f"AccentColor 不是 #0066CC: {comps}")

    app_swift_files = sorted((ROOT / "FotoPtBR").rglob("*.swift"))
    violations = 0
    for path in app_swift_files:
        rel = path.relative_to(ROOT).as_posix()
        text = path.read_text(encoding="utf-8")
        for pat in FORBIDDEN_COLORS:
            if re.search(pat, text):
                runner.fail(f"{rel} 包含禁用杂色 {pat}（仅允许 DESIGN.md 中性色与 #0066CC）")
                violations += 1
        if re.search(r"\b(LinearGradient|RadialGradient|AngularGradient)\b", text):
            runner.fail(f"{rel} 包含禁止的渐变控件（DESIGN.md 禁止装饰性渐变）")
            violations += 1
        if re.search(r"(\.weight\(\s*\.medium\s*\)|weight:\s*\.medium\b)", text):
            runner.fail(f"{rel} 包含禁止的 .medium 字重（DESIGN.md 仅允许 300/400/600）")
            violations += 1

    if violations == 0:
        runner.ok("全量 UI 源码严格符合 DESIGN.md（零绿色/杂色、零渐变、字重 300/400/600）")


def verify_swift_delimiters(code: str) -> Tuple[bool, str]:
    """Comment- and string-aware Swift brace/paren/bracket balance check."""
    return verify_swift_delimiters_with_interpolation(code)


def verify_swift_delimiters_with_interpolation(code: str) -> Tuple[bool, str]:
    stack: List[Tuple[str, int]] = []
    modes: List[Tuple[str, int]] = [("code", 0)]
    pairs = {"(": ")", "[": "]", "{": "}"}
    closing = {")": "(", "]": "[", "}": "{"}

    i = 0
    n = len(code)
    line = 1
    in_line_comment = False
    block_comment_depth = 0

    while i < n:
        ch = code[i]
        nxt = code[i + 1] if i + 1 < n else ""

        if ch == "\n":
            line += 1
            in_line_comment = False
            i += 1
            continue

        if in_line_comment:
            i += 1
            continue

        if block_comment_depth > 0:
            if ch == "/" and nxt == "*":
                block_comment_depth += 1
                i += 2
                continue
            if ch == "*" and nxt == "/":
                block_comment_depth -= 1
                i += 2
                continue
            i += 1
            continue

        mode, depth = modes[-1]

        if mode == "str":
            if ch == "\\" and nxt == "(":
                modes.append(("interp", 1))
                stack.append(("(", line))
                i += 2
                continue
            if ch == "\\" and nxt:
                i += 2
                continue
            if ch == '"':
                modes.pop()
                i += 1
                continue
            i += 1
            continue

        if mode == "mstr":
            if ch == "\\" and nxt == "(":
                modes.append(("interp", 1))
                stack.append(("(", line))
                i += 2
                continue
            if ch == "\\" and nxt:
                i += 2
                continue
            if code[i : i + 3] == '"""':
                modes.pop()
                i += 3
                continue
            i += 1
            continue

        if ch == "/" and nxt == "/":
            in_line_comment = True
            i += 2
            continue
        if ch == "/" and nxt == "*":
            block_comment_depth = 1
            i += 2
            continue
        if code[i : i + 3] == '"""':
            modes.append(("mstr", 0))
            i += 3
            continue
        if ch == '"':
            modes.append(("str", 0))
            i += 1
            continue

        if ch in pairs:
            stack.append((ch, line))
            if mode == "interp" and ch == "(":
                modes[-1] = ("interp", depth + 1)
        elif ch in closing:
            if not stack or stack[-1][0] != closing[ch]:
                return False, f"第 {line} 行出现不匹配的闭合括号 '{ch}'"
            stack.pop()
            if mode == "interp" and ch == ")":
                new_depth = depth - 1
                if new_depth == 0:
                    modes.pop()
                else:
                    modes[-1] = ("interp", new_depth)

        i += 1

    if block_comment_depth > 0:
        return False, "存在未闭合的块注释 /* ... */"
    if modes[-1][0] in ("str", "mstr"):
        return False, "存在未闭合的字符串引号"
    if stack:
        open_ch, open_line = stack[-1]
        return False, f"第 {open_line} 行的 '{open_ch}' 未闭合"
    return True, ""


def check_secrets(runner: CheckRunner) -> None:
    print("\n4) 密钥与敏感信息零泄漏扫描")
    checked_count = 0
    for path in ROOT.rglob("*"):
        if not path.is_file():
            continue
        rel = path.relative_to(ROOT).as_posix()
        if rel.startswith(".git/") or rel == "scripts/prebuild_check.py":
            continue
        if path.suffix.lower() in {".png", ".jpg", ".jpeg", ".ipa", ".zip"}:
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        checked_count += 1
        for pattern, label in SECRET_PATTERNS:
            if re.search(pattern, text):
                runner.fail(f"{rel} 检测到疑似真实密钥 ({label})，Public 仓库严禁提交任何密钥！")
    if not any("疑似真实密钥" in e for e in runner.errors):
        runner.ok(f"已扫描 {checked_count} 个文本文件，零密钥泄漏")


def check_json_contract_and_cases(runner: CheckRunner) -> None:
    print("\n5) DeepSeek JSON 契约与边界用例仿真检查")
    models_path = ROOT / "FotoPtBR/Models/AnalysisModels.swift"
    if not models_path.is_file():
        runner.fail("缺少 AnalysisModels.swift，无法校验 JSON 契约")
        return

    models_code = models_path.read_text(encoding="utf-8")
    expected_keys = [
        "sceneSummaryZh",
        "objects",
        "textSegments",
        "namePtBr",
        "lemma",
        "gender",
        "pluralPtBr",
        "meaningZh",
        "pronunciationTipZh",
        "usageNoteZh",
        "examplePtBr",
        "exampleZh",
        "sentencePtBr",
        "translationZh",
        "grammarSummaryZh",
        "words",
        "surface",
        "partOfSpeech",
        "explanationZh",
    ]
    missing_keys = [k for k in expected_keys if k not in models_code]
    if missing_keys:
        runner.fail(f"AnalysisModels.swift 缺少契约字段: {', '.join(missing_keys)}")
        return

    sample_payloads = [
        '{"sceneSummaryZh":"咖啡桌","objects":[{"namePtBr":"o café","lemma":"café","gender":"阳性 (m.)","pluralPtBr":"os cafés","meaningZh":"咖啡","pronunciationTipZh":"重音在 fé","usageNoteZh":"巴西常见饮品","examplePtBr":"Quero um café.","exampleZh":"我想要一杯咖啡。"}],"textSegments":[]}',
        '```json\n{"sceneSummaryZh":"路牌","objects":[],"textSegments":[{"sentencePtBr":"Entrada proibida.","translationZh":"禁止入内。","grammarSummaryZh":"阴性单数配合","words":[{"surface":"Entrada","lemma":"entrada","partOfSpeech":"阴性名词","meaningZh":"入口","explanationZh":"阴性名词"},{"surface":"proibida","lemma":"proibir","partOfSpeech":"形容词","meaningZh":"被禁止的","explanationZh":"修饰阴性名词 Entrada"}]}]}\n```',
    ]

    for idx, raw in enumerate(sample_payloads, start=1):
        cleaned = raw.strip()
        if "```" in cleaned:
            start = cleaned.find("{")
            end = cleaned.rfind("}")
            cleaned = cleaned[start : end + 1]
        parsed = json.loads(cleaned)
        assert "objects" in parsed and "textSegments" in parsed, f"样本 {idx} 缺少主字段"

    runner.ok("DeepSeek JSON 字段契约与 2 组仿真清洗/解码边界用例校验通过")


def check_ci_and_plan(runner: CheckRunner, skip_ci: bool) -> None:
    print("\n6) GitHub Actions 工作流与项目文档检查")
    ci_path = ROOT / ".github/workflows/ios-build.yml"
    if skip_ci:
        runner.warn("已传入 --skip-ci，暂跳过 GitHub Actions 工作流检查")
    elif not ci_path.is_file():
        runner.fail("缺少 .github/workflows/ios-build.yml")
    else:
        ci_text = ci_path.read_text(encoding="utf-8")
        required_ci_tokens = [
            "macos-15",
            "prebuild_check.py",
            "xcodegen generate",
            "xcodebuild test",
            "xcodebuild build",
            "UILaunchScreen",
            "FotoPtBR-v1.1-unsigned.ipa",
        ]
        missing = [t for t in required_ci_tokens if t not in ci_text]
        if missing:
            runner.fail(f".github/workflows/ios-build.yml 缺少必要配置: {', '.join(missing)}")
        else:
            runner.ok(".github/workflows/ios-build.yml 包含预检、XcodeGen、UILaunchScreen 断言、单测与 v1.1 IPA 打包配置")

    plan_path = ROOT / "PROJECT_PLAN.md"
    if not plan_path.is_file():
        runner.fail("缺少 PROJECT_PLAN.md")
    else:
        plan_text = plan_path.read_text(encoding="utf-8")
        if "## 六、项目执行与编译过程实时日志" in plan_text and "| **#9**" in plan_text:
            runner.ok("PROJECT_PLAN.md 详设与全流程日志结构完整")
        else:
            runner.fail("PROJECT_PLAN.md 缺少第六节实时日志或 v1.1 记录")


def main() -> int:
    skip_ci = "--skip-ci" in sys.argv[1:]
    print("=== FotoPtBR (拍学巴葡) v1.1 编译前强制静态预检 ===")
    runner = CheckRunner()

    check_project_and_assets(runner)
    check_swift_syntax_and_imports(runner)
    check_design_compliance(runner)
    check_secrets(runner)
    check_json_contract_and_cases(runner)
    check_ci_and_plan(runner, skip_ci=skip_ci)

    print("\n=== 预检汇总 ===")
    print(f"通过: {len(runner.passed)} 项 | 警告: {len(runner.warnings)} 项 | 错误: {len(runner.errors)} 项")
    if runner.errors:
        print("预检未通过，禁止触发 GitHub 编译！请先修复以上错误。")
        return 1
    print("全部预检项通过，允许提交并触发 GitHub Xcode 编译。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
