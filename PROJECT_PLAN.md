# 拍学巴葡（FotoPtBR）v1.0 — 软件详细设计与全流程追踪文档

> **文档定位**：本文档是 `FotoPtBR`（拍学巴葡）iOS 原生应用的唯一真实来源（Single Source of Truth），包含软件功能规格、巴西葡萄牙语 (`pt-BR`) 语言规范、技术架构、数据契约、GitHub 云端 Xcode 编译流水线、**编译前强制预检规范**以及**全流程实时推进日志**。后续每完成一个步骤、每次修改代码或执行预检/编译，均须同步更新本文档第六节日志并提交 Git。

---

## 一、软件概述与定位

| 项目属性 | 详细说明 |
| :--- | :--- |
| **中文名称** | 拍学巴葡 |
| **英文工程名** | `FotoPtBR` |
| **Bundle ID** | `com.kw.fotoptbr` |
| **当前版本** | `v1.1`（基于用户真机测试反馈完成 Apple Gallery 极简美学重构与 16 Pro Max 全屏适配） |
| **目标平台** | Apple iPhone（**iOS 17.0+** 原生应用） |
| **核心用户** | 正在学习**巴西葡萄牙语 (`pt-BR`)** 的中文母语用户 |
| **核心价值** | 通过拍照或上传日常照片（商品包装、菜单、路牌、日常物品等），实现**「拍照识物学巴葡词」**与**「拍照识字逐词翻译精解」**；**所有单词与句子均支持翻译、解析及巴葡 (`pt-BR`) 双速发音**；并将生词和句子收藏至本地笔记本与**点按翻面单词卡片**中反复背诵复习。 |
| **开源/仓库可见性** | **Public（GitHub 公开仓库）**，享免费不限时长云端 Xcode 编译 |

### 技术栈选型（零第三方依赖策略）

为保证在 GitHub Actions 云端 macOS 环境下编译高速、稳定、无外部包管理器断链风险，v1.0 全部采用苹果官方原生框架：

- **UI 框架**：`Swift 5.9+` & `SwiftUI`（全面适配 iOS 17+ 原生交互与深浅色模式）
- **本地数据库**：`SwiftData`（持久化存储用户收藏的单词、句子、语法拆解、卡片掌握状态与个人备注）
- **文件存储**：本地沙盒 `Documents/NoteImages/`（保存压缩后的笔记关联照片缩略图）
- **安全存储**：`Security` (`Keychain`)（加密存储用户的 DeepSeek API Key，绝不硬编码在源码中）
- **语音朗读引擎**：`AVFoundation` (`AVSpeechSynthesizer` + `AVAudioSession` `.playback` 模式，静音开关下仍可正常发声)，强制指定语音区域为 `pt-BR`（巴西葡萄牙语），支持标准语速（`0.48`）与慢速跟读（`0.34`）
- **相机、相册与端侧视觉**：`PhotosUI` (`PhotosPicker`) + `UIKit` (`UIImagePickerController` 桥接原生相机) + 苹果原生 `Vision` 框架（`VNRecognizeTextRequest` 端侧 `pt-BR` 文字提取与 `VNClassifyImageRequest` 物体特征辅助）
- **AI 引擎（DeepSeek 专属接入）**：`URLSession` (`async/await`) 直接对接 **DeepSeek 官方接口**（`https://api.deepseek.com/chat/completions`）：
  - 默认启用 **`deepseek-flash`** 多模态视觉模型（支持图片 `image_url` Base64 + `json_object` 结构化输出）；
  - 同时兼容 **`deepseek-chat`** 及自定义 DeepSeek 兼容网关（自动协同端侧 `Vision` 提取的文字与物体标签，确保任意模型配置下均可稳定产出完整巴葡解析）。
- **工程生成与云端构建**：`XcodeGen` (`project.yml`) + `GitHub Actions` (`macos-15` / Xcode 16)

---

## 二、v1.0 功能模块详细设计

### 1. 巴西葡语 (`pt-BR`) 专项语言规则

由于巴西葡萄牙语（`pt-BR`）与欧洲葡萄牙语（`pt-PT`）在高频词汇、语法习惯及发音上差异显著，AI 提示词（Prompt）与界面展示层将强制执行以下规则：

1. **地道巴葡用词锁定**：识别物体与生成例句时，强制使用巴西日常标准表达而非葡葡用词（例如：手机用 *o celular* 而非 *o telemóvel*，果汁用 *o suco* 而非 *o sumo*，公交车用 *o ônibus* 而非 *o autocarro*，火车用 *o trem* 而非 *o comboio*，冰箱用 *a geladeira* 而非 *o frigorífico*）。
2. **巴西进行时习惯**：讲解正在进行的动作时，优先采用巴西标准结构 `estar + 动名词 (-ndo)`（如 *estou aprendendo*），而非葡葡的 `estar a + 不定式`。
3. **名词强制携带定冠词**：所有识别出的名词均展示完整带冠词形式（`o / a / os / as`），帮助中文母语者从第一眼就记住单词的阴阳性（如 *a xícara* 阴性、*o café* 阳性）。
4. **动词原形与变位还原**：在逐词拆解中，凡遇到变位动词，必须同时给出**词典不定式原形 (`lemma`)**、**当前人称/时态标签**以及在句子中的具体作用。
5. **纯正 `pt-BR` 全场景语音合成**：无论是识别出的物体单词、示例句子、OCR 整句、逐词拆解中的单个单词，还是笔记本与单词卡片中的正面词句及背面例句，**全部提供「标准」与「慢速」`AVSpeechSynthesisVoice(language: "pt-BR")` 发音按钮**，且在播放前自动激活 `AVAudioSession` `.playback` 模式。

---

### 2. 模块一：拍照 / 上传与智能识别 (`Scan`)

#### 2.1 图像采集与端侧预处理
- **入口选择**：
  - 「拍照识葡语」：调用系统原生相机现场拍摄；
  - 「从相册上传」：通过 `PhotosPicker` 选择本地照片。
- **识别模式切换**：提供三档模式供用户按场景选择：
  - **智能全识（默认）**：同时识别图片中的核心物体与图中文字；
  - **仅识物体**：专注提取画面主要物品（适合拍桌面、水果、日用品）；
  - **仅识文字**：专注识别文字并逐词精解（适合拍菜单、包装说明、书页、路牌）。
- **图像预处理**：端侧自动修正方向并等比缩放至最大边长 `1280px`、JPEG 质量 `0.80`，在保证小字清晰度的同时大幅降低流量消耗与识别等待时间。

#### 2.2 同图双识结果页 (`AnalysisResultView`)
识别完成后，顶部保留照片预览，下方提供清晰的双标签切换（若仅识别出物体或仅识别出文字，自动默认选中存在内容的标签页）：

- **标签 A：「识物学词」(`ObjectCardView`)**
  识别画面中 1～5 个主要物体，每个物体以独立学习卡片展示：
  - **巴葡词条**：带定冠词的巴葡名称（如 *o copo*）、阴阳性标记（阳性 `m.` / 阴性 `f.`）、复数形式（如 *os copos*）；
  - **中文释义与拼读提示**：清晰准确的中文意思 + 适合中文母语者的巴西发音提示（如鼻元音、词尾 `-l` 发 `u` 音、`-te/-de` 腭化等提醒）；
  - **双速 `pt-BR` 语音朗读**：支持一键「标准朗读」与「慢速跟读」；
  - **巴葡本土用法小贴士**：例如巴西不同地区叫法差异或常见搭配；
  - **地道日常例句**：1 句紧密贴合该物体的巴葡例句 + 中文翻译 + 例句朗读按钮；
  - **「加入笔记本」按钮**：点击后连同来源照片缩略图一并存入本地笔记本；若该词已存在则显示「已收藏」防重复提示。

- **标签 B：「识字精解」(`TextBreakdownView`)**
  提取照片中物体包装、路牌、海报或菜单上的葡语文字，按自然句或独立短语分段展示：
  - **巴葡原句区**：展示识别出的完整巴葡文本，提供「标准朗读 / 慢速朗读」按钮及**「整句加入笔记」**按钮；
  - **中文整句翻译与句意简析**：提供流畅的中文翻译，并简要说明该句的句型结构或巴西本土表达特点（如常见缩写、口语习惯、命令式祈使语气等）；
  - **交互式逐词翻译与解释（核心亮点）**：
    - 句子下方提供**可点击的流式词块（Token Chips）**，点击任意一个词即可高亮并定位/展开该词的深度解析；同时支持展开完整的**逐词对照列表**；
    - 每个词展示字段：
      - `surface`：句中实际出现的词形（如 *estão*、*geladas*、*no*）；
      - `lemma`：词典原形（如 *estar*、*gelado*、*em + o* 缩合）；
      - `partOfSpeech`：词性及阴阳性/数/时态人称标注（如 `动词 · 现在时第三人称复数`、`介词+冠词缩合`）；
      - `meaningZh`：在该句语境下的精确中文释义；
      - `explanationZh`：中文语法解释（说明为什么这里要变位、阴阳性配合原因或缩合规则）；
      - **单字 `pt-BR` 朗读按钮** + **「将该词加入笔记」按钮**。

---

### 3. 模块二：单词卡片背诵 (`Flashcards` — 点一下看意思翻译解析)

专门用于高效记忆生词与句子的轻量翻卡复习模式（底部导航独立标签页）：
- **一触翻卡交互 (`FlashcardStudyView`)**：
  - **卡片正面**：展示大号巴葡词条/句子、词性/类型徽章、已掌握状态标记、关联照片缩略图提示，以及**独立触发的「标准发音 / 慢速发音」按钮**（点击发音不会误翻卡片），底部提示「点一下卡片查看意思、翻译与解析」；
  - **点击卡片一下（翻面/展开背面）**：丝滑切换展示**中文核心意思 / 整句翻译**、**词典原形 (`lemma`) 与阴阳性/变位标注**、**详细语法与拼读解析**、**地道巴葡例句（附独立例句发音按钮）+ 例句中文翻译**以及个人备注；再次点击即可翻回正面。
- **范围筛选与学习控制**：
  - 支持按 **全部 / 单词·物品 / 句子 / 待掌握** 筛选复习卡组；
  - 支持「随机打乱顺序」、进度条统计（当前第几张 / 已掌握数量）；
  - 底部提供 **「上一张」**、**「还需复习」**、**「已掌握」**、**「下一张」** 操作，自动持久化复习次数与掌握状态到 `SwiftData`。
- **零门槛体验**：当笔记本尚为空时，提供一键**「导入 6 张精选巴葡入门卡片」**按钮（涵盖日常高频词汇与句子，如 *o celular*、*o suco de laranja*、*o pão de queijo*、*Quanto custa isso, por favor?* 等），安装即可直接测试发音与翻卡背诵。

---

### 4. 模块三：生词与句子笔记本 (`Notebook`)

- **分类与检索 (`NotebookListView`)**：
  - 顶部分类胶囊筛选：**全部** / **单词·物品** / **句子**；
  - 实时搜索框：支持按**巴葡原文、词典原形或中文释义**双向搜索。
- **列表卡片**：
  - 显示来源照片缩略图、巴葡词句（带定冠词或原句）、词性/类型徽章、掌握状态图标、中文释义、以及列表中直接触发的快捷 `pt-BR` 朗读按钮（不用点进详情也能听发音）。
- **笔记详情页 (`NoteDetailView`)**：
  - 展示关联照片大图、巴葡内容（标准/慢速朗读）、词典原形与阴阳性/变位拆解、关联例句（附例句朗读）与中文翻译、收录日期与复习统计；
  - 支持随时标记「已掌握 / 待复习」、编辑并保存**「个人学习备注」**；
  - 支持滑动或详情页删除笔记（同步清理无引用的本地缩略图）。

---

### 5. 模块四：设置与 DeepSeek 诊断 (`SettingsView`)

- **DeepSeek AI 配置**：
  - 一键切换模型：`deepseek-flash`（推荐：原生支持拍照识图 + 文本 JSON 解析）、`deepseek-chat`（自动配合端侧 Apple Vision 提取图片文字与物体标签后再交由 DeepSeek 深度解析）或自定义模型名；
  - 默认接口地址 `https://api.deepseek.com`（支持修改自定义代理/中转 Base URL）；
  - 安全输入 **DeepSeek API Key**（保存至系统 `Keychain`，界面掩码显示）；
  - 开关「启用端侧 Apple Vision 辅助提取」（提升小字 OCR 与复杂画面识别准确率）。
- **「测试 DeepSeek 连接」按钮**：发送轻量级 JSON 校验请求，实时返回成功状态或具体 HTTP/配置错误原因，方便排查网络与密钥问题。
- **语音偏好**：设置默认巴葡朗读语速（标准 / 慢速），并支持一键试听巴葡欢迎语（*"Olá! Vamos aprender português do Brasil!"*）。

---

## 三、系统架构、目录结构与数据契约

### 1. 数据流与模块交互图

```mermaid
flowchart TD
    A["拍照 / 相册选图 (ScanHomeView)"] --> B["图像缩放与端侧 Vision 辅助 (ImageStorageService & LocalVisionExtractor)"]
    B --> C["DeepSeek 识图与巴葡解析 (DeepSeekService: deepseek-flash / deepseek-chat)"]
    C --> D["结构化 JSON 解码 (PhotoAnalysisResult)"]
    D --> E1["识物学词标签 (ObjectCardView)"]
    D --> E2["识字精解标签 (TextBreakdownView)"]
    E1 --> F["pt-BR 全场景双速朗读 (SpeechService / AVSpeechSynthesizer)"]
    E2 --> F
    E1 --> G["一键收藏至本地库 (SwiftData: NoteItem)"]
    E2 --> G
    G --> H1["单词卡片翻面背诵 (FlashcardStudyView)"]
    G --> H2["笔记本搜索 / 详情备注 (NotebookListView & NoteDetailView)"]
    H1 --> F
    H2 --> F
    I["Keychain & DeepSeek 设置 (KeychainService & SettingsView)"] --> C
```

### 2. 计划工程目录结构

```text
Pt/
├── PROJECT_PLAN.md                  # 软件详细设计与全流程追踪文档（每步实时更新）
├── .gitignore                       # Git 忽略规则（构建产物与本地环境文件）
├── project.yml                      # XcodeGen 工程定义文件（自动生成标准 .xcodeproj）
├── scripts/
│   └── prebuild_check.py            # 编译前强制执行的本地静态预检脚本
├── .github/
│   └── workflows/
│       └── ios-build.yml            # GitHub Actions macOS Xcode 自动编译与测试流水线
├── FotoPtBR/
│   ├── App/
│   │   ├── FotoPtBRApp.swift        # App 入口与 SwiftData 容器配置
│   │   └── MainTabView.swift        # 底部四栏导航（拍学识图 / 单词卡片 / 笔记本 / 设置）
│   ├── Models/
│   │   ├── AnalysisModels.swift     # AI 识物与识字逐词解析 Codable 数据结构
│   │   ├── NoteItem.swift           # SwiftData 持久化笔记与卡片复习模型（含入门体验词库）
│   │   └── AISettings.swift         # DeepSeek 接口与朗读偏好配置模型
│   ├── Services/
│   │   ├── DeepSeekService.swift    # DeepSeek 多模态识图、巴葡 Prompt / JSON 解析与降级服务
│   │   ├── LocalVisionExtractor.swift # 苹果原生 Vision 端侧 pt-BR OCR 与图像特征辅助提取
│   │   ├── SpeechService.swift      # pt-BR 巴葡全场景双速语音合成朗读服务
│   │   ├── KeychainService.swift    # DeepSeek API Key 安全存储服务
│   │   └── ImageStorageService.swift# 图片压缩与笔记缩略图本地存取服务
│   ├── Views/
│   │   ├── Components/
│   │   │   ├── AppleDesignSystem.swift  # Apple Gallery 设计规范 Token 与基础组件（DESIGN.md）
│   │   │   └── FlowLayout.swift         # 逐词流式布局与通用 pt-BR 发音按钮组件
│   │   ├── Scan/
│   │   │   ├── ScanHomeView.swift       # 上传/拍照主界面与模式选择
│   │   │   ├── CameraPicker.swift       # iOS 原生相机桥接组件
│   │   │   ├── AnalysisResultView.swift # 同图双识结果总览页
│   │   │   ├── ObjectCardView.swift     # 识物巴葡词汇卡片组件
│   │   │   └── TextBreakdownView.swift  # 识字整句翻译与逐词点击精解组件
│   │   ├── Flashcards/
│   │   │   └── FlashcardStudyView.swift # 单词卡片背诵（点击翻看中文意思、翻译与解析）
│   │   ├── Notebook/
│   │   │   ├── NotebookListView.swift   # 笔记本分类、搜索与列表页
│   │   │   └── NoteDetailView.swift     # 笔记详情与备注编辑页
│   │   └── Settings/
│   │       └── SettingsView.swift       # DeepSeek API Key、模型与巴葡语速设置页
│   └── Resources/
│       ├── Info.plist               # 相机/相册权限说明与基础配置
│       └── Assets.xcassets/         # App 图标与主题配色资源
└── FotoPtBRTests/
    └── AnalysisDecodingTests.swift  # JSON 解析、DeepSeek URL 拼接与词卡数据单元测试
```

### 3. 核心数据契约

#### 3.1 AI 返回结构化 JSON 契约 (`PhotoAnalysisResult`)

```json
{
  "sceneSummaryZh": "桌面上的咖啡杯与巴西咖啡包装袋",
  "objects": [
    {
      "namePtBr": "a xícara de café",
      "lemma": "xícara",
      "gender": "阴性 (f.)",
      "pluralPtBr": "as xícaras de café",
      "meaningZh": "咖啡杯",
      "pronunciationTipZh": "x 发类似英文 sh 的音，重音在倒数第三个音节 xí",
      "usageNoteZh": "在巴西日常点咖啡常用 uma xícara de café",
      "examplePtBr": "Eu tomo uma xícara de café todas as manhãs.",
      "exampleZh": "我每天早上喝一杯咖啡。"
    }
  ],
  "textSegments": [
    {
      "sentencePtBr": "Café torrado e moído.",
      "translationZh": "烘焙并研磨好的咖啡。",
      "grammarSummaryZh": "过去分词作定语修饰阳性单数名词 café，因此 torrado 与 moído 均保持阳性单数。",
      "words": [
        {
          "surface": "Café",
          "lemma": "café",
          "partOfSpeech": "阳性名词",
          "meaningZh": "咖啡",
          "explanationZh": "在巴西是极其高频的阳性名词，前面常搭配定冠词 o。"
        },
        {
          "surface": "torrado",
          "lemma": "torrar",
          "partOfSpeech": "形容词 / 过去分词",
          "meaningZh": "烘焙过的",
          "explanationZh": "由动词 torrar 变化而来，与前面的阳性名词 café 保持性数一致。"
        },
        {
          "surface": "e",
          "lemma": "e",
          "partOfSpeech": "并列连词",
          "meaningZh": "和、并且",
          "explanationZh": "在巴葡口语中常轻读为接近 /i/ 的音。"
        },
        {
          "surface": "moído",
          "lemma": "moer",
          "partOfSpeech": "形容词 / 过去分词",
          "meaningZh": "磨碎的、研磨好的",
          "explanationZh": "来自不规则/带重音符号的分词 moído，修饰阳性单数名词 café。"
        }
      ]
    }
  ]
}
```

#### 3.2 SwiftData 本地笔记模型 (`NoteItem`)

| 字段名 | 类型 | 说明 |
| :--- | :--- | :--- |
| `id` | `UUID` | 唯一标识 |
| `kindRaw` | `String` | 笔记类型：`word`（识物词/逐词词条）或 `sentence`（整句） |
| `ptBrText` | `String` | 巴葡主词条或原句（用于防重与朗读） |
| `lemma` | `String` | 词典原形（句子可为空） |
| `partOfSpeechOrGender` | `String` | 词性或阴阳性标记（如 `阳性名词`、`动词`、`整句`） |
| `meaningZh` | `String` | 中文核心释义或整句翻译 |
| `explanationZh` | `String` | 语法拆解、发音或用法说明 |
| `examplePtBr` | `String` | 关联例句（或原句上下文） |
| `exampleZh` | `String` | 例句中文翻译 |
| `userMemo` | `String` | 用户个人学习备注（可编辑） |
| `imageFileName` | `String?` | 关联照片缩略图文件名（存于沙盒 `NoteImages/`） |
| `reviewCount` | `Int` | 单词卡片累计复习次数 |
| `isMastered` | `Bool` | 单词卡片是否已标记为「已掌握」 |
| `lastReviewedAt` | `Date?` | 最近一次卡片复习时间 |
| `createdAt` | `Date` | 收藏时间 |

---

## 四、GitHub 云端 Xcode 编译与「编译前必检」铁律

### 1. 为什么采用 XcodeGen + GitHub Actions
- 当前工作环境为 Windows (WSL2 / Linux)，本地无法运行 macOS 与 Xcode。
- 使用 `XcodeGen` (`project.yml`) 描述 iOS 工程，在 GitHub Actions 官方 `macos-15`（内置 Xcode 16）托管环境中动态生成 `.xcodeproj` 并执行测试与构建，可彻底避免手写 `.pbxproj` 文件结构出错，保证每次构建环境纯净可复现。

### 2. 编译前强制本地预检规范 (`scripts/prebuild_check.py`)
**铁律：任何一次代码新建或修改后、推送至 GitHub 触发编译前，必须先运行 `python3 scripts/prebuild_check.py` 且全部项 100% 通过（退出码 `0`），并将本次检查结果记录至本文档第六节。**

预检脚本覆盖以下 5 项硬性检查：
1. **工程配置与权限校验**：检查 `project.yml` 引用的所有目录和文件真实存在；校验 `Info.plist` 中必须包含 `NSCameraUsageDescription`（相机权限）和 `NSPhotoLibraryUsageDescription`（相册权限）；核对 `IPHONEOS_DEPLOYMENT_TARGET` (`17.0`) 与 Bundle ID 一致性。
2. **Swift 源码静态语法与依赖完整性检查**：遍历 `FotoPtBR/` 与 `FotoPtBRTests/` 下所有 `.swift` 文件，检查花括号 `{}`、圆括号 `()`、方括号 `[]` 及字符串引号闭合（正确跳过注释与多行字符串），检查核心系统框架 `import` 声明完整性（`SwiftUI`, `SwiftData`, `AVFoundation`, `PhotosUI`, `UIKit`, `Security`），扫描是否存在跨文件重名结构体/类导致编译冲突。
3. **密钥与敏感信息零泄漏扫描**：扫描全部源码与配置文件，确保不存在任何硬编码的 `AIza...`、`sk-...`、`ghp_...` 等真实密钥或 Token。
4. **AI JSON 结构化解码与边界用例本地仿真**：使用 Python 验证模拟的多种 AI 返回样本（图文混合、纯物体、纯文字、带 ```json 代码块包裹的响应、空数组及可选字段缺失）与 `AnalysisModels.swift` 字段契约完全对齐。
5. **GitHub Actions Workflow 语法与产物链路检查**：校验 `.github/workflows/ios-build.yml` 存在且包含 `xcodegen`、`xcodebuild test`、`xcodebuild build` 及产物上传配置。

### 3. GitHub Actions 云端编译流水线产出
每次 `git push` 或手动触发 `workflow_dispatch` 后，云端 `macos-15` Runner 将依次执行：
1. 安装 `xcodegen` 并运行 `xcodegen generate` 生成标准 `FotoPtBR.xcodeproj`；
2. 在 iOS Simulator（如 iPhone 16 / iOS 18.x）上执行 `xcodebuild test` 运行全部单元测试；
3. 执行无签名真机 Release 构建（`CODE_SIGNING_ALLOWED=NO`），打包生成两份 Artifacts 供下载：
   - **`FotoPtBR-v1-unsigned.ipa`**：标准 IPA 结构压缩包（可在 Windows/Mac 上配合 Sideloadly、AltStore 等工具自签装入真机测试）；
   - **`FotoPtBR-XcodeProject.zip`**：完整生成好的 Xcode 工程包（随时可在任意 Mac 上双击 `.xcodeproj` 打开调试或上架）。

---

### 4. v1.1 界面审美与全屏适配规范（严格遵循 `DESIGN.md`）

1. **色彩体系（严禁绿色/橙色/黄色及装饰性渐变）**：
   - 全局昼间画廊底色：`#FFFFFF` (`canvas`) 与 `#F5F5F7` (`canvas-parchment`)，次级胶囊 `#FAFAFC` (`surface-pearl`)，深色对比块 `#272729` (`surface-tile-1`)；
   - 文字层级：主墨黑 `#1D1D1F` (`ink`)、次级 `#333333` (`ink-muted-80`)、辅助说明 `#7A7A7A` (`ink-muted-48`)；
   - 分隔线与细边框：`#F0F0F0` (`divider-soft`)、1px 细线 `#E0E0E0` (`hairline`)；
   - **唯一交互主色**：Action Blue **`#0066CC`**（聚焦态 `#0071E3`），全应用禁止引入第二强调色或任何渐变背景。
2. **排版与字重层级（SF Pro Tight）**：
   - 严格限定字重为 **`300` (`.light`) / `400` (`.regular`) / `600` (`.semibold`)**，禁用 `500` (`.medium`)；
   - 标题采用紧凑负字距（`-0.374pt` ~ `-0.12pt`），正文锁定 `17pt` (`lineSpacing(6)`)。
3. **形状、阴影与去提示词极简原则**：
   - 主/次按钮及选项胶囊统一采用全圆角 `Capsule()`，功能卡片采用 `18pt` 圆角 + `1pt` `#E0E0E0` 细边框（`24pt` 内边距）；
   - **卡片与按钮零阴影**，全系统仅允许**唯一一种阴影**（`rgba(0,0,0,0.22)`, radius `15`, offset `(1.5, 2.5)`）专门用于衬托用户拍摄/上传的照片主体；
   - **彻底删除冗余引导语、教程文案、字段前缀提示词与虚线框**，让界面内容自身说话。
4. **极简线条 App 图标（1024×1024）**：
   - 纯净 `#F5F5F7` 底色，由抗锯齿矢量细线取景框角标（`#1D1D1F`）、中心极细圆环（`#1D1D1F`）与一枚极简 Action Blue（`#0066CC`）焦点圆点构成。
5. **iPhone 16 Pro Max 全屏适配根因修复**：
   - 修复 `project.yml` 中 `targets.FotoPtBR.info.properties` 遗漏 `UILaunchScreen: {}` 导致 `xcodegen` 覆盖后丢失全屏声明的问题，同时将版本号升至 `1.1.0` (`CURRENT_PROJECT_VERSION: "2"`) 并在 CI 中加入 `PlistBuddy` 编译后强制断言校验。

---

## 五、全流程开发与交付步骤

| 阶段 | 步骤名称 | 核心交付物与行动内容 | 完成标准 / 验证方式 | 当前状态 |
| :--- | :--- | :--- | :--- | :--- |
| **Step 0** | 需求对齐与详设建档 | 对齐 v1 范围，编写并迭代 `PROJECT_PLAN.md` 文档 | 用户审阅确认并纳入卡片背诵与 DeepSeek 接入 | **已完成** |
| **Step 1** | 工程骨架与预检脚本 | 初始化 `.gitignore`、`project.yml`、`Info.plist`、`Assets.xcassets` 及 `scripts/prebuild_check.py` | 预检脚本可执行并通过基础工程校验 | **已完成** |
| **Step 2** | 数据模型与本地服务 | 编写 `AnalysisModels.swift`、`NoteItem.swift`、`AISettings.swift`、`KeychainService.swift`、`ImageStorageService.swift` | 通过静态语法、框架引入与字段契约检查 | **已完成** |
| **Step 3** | DeepSeek AI 与巴葡语音引擎 | 编写 `LocalVisionExtractor.swift`、`DeepSeekService.swift` 和 `SpeechService.swift`（全场景 `pt-BR` 双速朗读） | 模拟 JSON 清洗与解码边界用例全通过 | **已完成** |
| **Step 4** | SwiftUI 界面与单元测试 | 编写 `FotoPtBRApp`、`MainTabView`、`Scan`、`FlashcardStudyView`（点按翻卡）、`Notebook`、`SettingsView` 及 `AnalysisDecodingTests.swift` | 全量代码文件与视图引用关系自洽无缺失 | **已完成** |
| **Step 5** | CI 配置与首次全量预检 | 编写 `.github/workflows/ios-build.yml`，执行 `python3 scripts/prebuild_check.py` 修复所有潜在隐患并提交 Git | 预检脚本全部绿灯通过（0 Error） | **已完成** |
| **Step 6** | GitHub 登录与云端编译 | 安装并登录 `gh`，创建 **Public** 仓库并推送代码，触发 GitHub Actions 云端 Xcode 编译与测试 | 云端 `xcodebuild test` 与 `xcodebuild build` 全部成功并产出 `.ipa` / `.zip` | **已完成** |
| **Step 7** | 交付审查与问题迭代 | 请用户检查编译结果与界面功能；针对用户提出的任何问题按「改文档 -> 预检 -> 云端编译 -> 再检查」闭环修复 | 用户确认 v1 功能全部达标 | **迭代中（v1.1 适配与美学升级）** |

---

## 六、项目执行与编译过程实时日志

> 本节用于忠实记录项目从立项到每一次修改、预检和云端编译的完整过程。

| 序号 | 日期时间 | 所属步骤 | 执行内容 | 预检 / 编译结果 | 备注与后续动作 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **#1** | 2026-12-13 | Step 0 | 完成 v1 需求讨论：确定目标为中文母语者学习巴西葡萄牙语 (`pt-BR`)，核心功能包含拍照识物、拍照识字并逐词翻译解释、加入笔记本、设置页管理，以及确定采用原生 SwiftUI + GitHub Actions 云端 Xcode 编译路线与编译前必检机制。 | 已对齐 | 转入详设文档编写 |
| **#2** | 2026-12-13 | Step 0 | 创建并写入软件详细设计与全流程追踪文档 `PROJECT_PLAN.md`。 | 文档已落盘 | 等待用户审阅确认 |
| **#3** | 2026-12-13 | Step 0 -> Step 1 | 用户确认开始开发，并新增需求：① 单词与句子全部支持翻译及 `pt-BR` 发音；② 新增「单词卡片」功能（点击卡片一下查看意思、翻译与解析）；③ AI 接入使用 **DeepSeek**；④ GitHub 仓库设为 **Public**。同步更新 `PROJECT_PLAN.md`。 | 需求已更新锁定 | 进入 Step 1 构建 |
| **#4** | 2026-12-13 | Step 1 ~ Step 4 | 完成工程骨架（`project.yml`、`Info.plist`、1024x1024 `AppIcon.png`、`prebuild_check.py`）、全部 Swift 数据模型/本地存储与 Keychain 服务、DeepSeek 多模态+Vision 辅助解析服务、`pt-BR` 双速朗读引擎、全部 SwiftUI 四大模块页面（含点按翻面单词卡片与 6 张精选巴葡入门卡）以及单元测试。 | 21 个 Swift 文件创建完毕 | 进入 CI 配置与全量预检 |
| **#5** | 2026-12-13 | Step 5 | 编写 `.github/workflows/ios-build.yml`，并执行第一次全量强制预检 `python3 scripts/prebuild_check.py`。 | **预检通过：10 项通过 / 0 警告 / 0 错误** | 初始化 Git 提交，进入 Step 6 GitHub 登录与云端编译 |
| **#6** | 2026-12-13 | Step 6 | 安装 GitHub CLI (`gh v2.107.0`) 并发起 GitHub 设备授权登录（含 `repo,workflow` 权限），准备创建 **Public** 仓库并触发 Xcode 云端编译。 | 等待浏览器设备码授权 | 授权完成后立即建库推送并监测 Actions 编译 |
| **#7** | 2026-12-13 | Step 6 前复核 | 在推送前复核 Xcode 16 / Swift 5.9 细节：移除 `project.yml` 中冗余的测试 `TEST_HOST`/`BUNDLE_LOADER` 手动变量（由 XcodeGen 自动注入）、为 `FotoPtBRApp` 添加 `@MainActor`、优化 `FlowLayout.sizeThatFits` 无限宽度边界并重跑预检。 | **预检通过：10 项通过 / 0 警告 / 0 错误** | 已提交，获取 GitHub 授权码 |
| **#8** | 2026-12-13 | Step 6 | 完成 GitHub 授权（账号 `Kwiu`），创建 Public 仓库 `https://github.com/Kwiu/FotoPtBR` 并推送代码，触发 Actions Run `#49022106399`（`macos-15-arm64` / `Xcode 16.4`）。 | **云端编译与测试全部成功**（`TEST SUCCEEDED` 4/4 tests, 0 failures；`BUILD SUCCEEDED`；耗时 4m3s） | 已生成 `FotoPtBR-v1-unsigned-ipa` (462,656 bytes) 与 `FotoPtBR-XcodeProject` (74,146 bytes)，交付用户检查 |
| **#9** | 2026-12-13 | Step 7 (v1.1) | 收到用户真机（iPhone 16 Pro Max）测试反馈：① 设计极简线条 App 图标；② 去除绿色等杂色；③ 修复 16 Pro Max 上下黑边未全屏问题（定位根因：`project.yml` 覆盖 `Info.plist` 时遗漏 `UILaunchScreen`）；④ 删除冗余提示词使界面更简约；⑤ 严格按 `DESIGN.md`（Apple Gallery `#0066CC` + `#F5F5F7` + `#FFFFFF` + `#1D1D1F`）重构全套界面并升级预检与 CI 校验。 | 规范已更新 | 完成 v1.1 重构与图标重绘 |
| **#10** | 2026-12-13 | Step 7 (v1.1) | 完成 `AppleDesignSystem.swift`、极简矢量线条 `AppIcon.png`（1024×1024）、全套 `DESIGN.md` 视图重构、`project.yml` `UILaunchScreen` 修复，并运行升级版强制预检 `python3 scripts/prebuild_check.py`。 | **预检通过：13 项通过 / 0 警告 / 0 错误**（含 `DESIGN.md` 合规扫描） | 提交并推送 GitHub 触发 Xcode 16.4 云端编译 |
| **#11** | 2026-12-13 | Step 7 (v1.1) | GitHub Actions Run `#49025047583`（`macos-15-arm64` / `Xcode 16.4`）执行完成：预检 13/13、`PlistBuddy` 校验编译产物内含 `UILaunchScreen`、单元测试 4/4 通过、Release 构建成功（耗时 5m39s）。 | **云端编译与测试全部成功**（`TEST SUCCEEDED` 4/4；`BUILD SUCCEEDED`） | 产出 `FotoPtBR-v1.1-unsigned-ipa` (461,808 bytes) 与 `FotoPtBR-XcodeProject` (84,875 bytes)，交付用户真机复测 |
