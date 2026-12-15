使用中文回答
在每次回答前都输出本次会话使用了哪些技能和哪些mcp

项目规则：
- 本仓库基于 `SuperMonster003/AutoJs6` v6.8.1（`a78049fa`）终版派生，遵循 MPL-2.0 协议；仅维护最小必要定制（`BuildActivity` 无头自动打包与安全发布流水线），不引入重型内嵌原生库。
- 修改已有代码前必须先阅读相关实现，禁止基于猜测改动。
- 严禁将任何签名私钥、keystore（`*.jks` / `*.keystore`）或密码文件（`sign.properties` 等）提交进 Git 仓库；本地签名使用被忽略的根目录 `sign.properties`，CI 发布仅通过 GitHub Secrets（`AUTOJS6_KEYSTORE_BASE64`、`AUTOJS6_STORE_PASSWORD`、`AUTOJS6_KEY_ALIAS`、`AUTOJS6_KEY_PASSWORD`）临时注入。
- 本地构建产物 APK 最多保留 1 个；生成新 APK 后必须清理旧 APK，除非用户明确要求保留用于对比。
- 正常 AutoJs6 主应用安装包必须使用 `./gradlew :app:assembleAppRelease` 构建正式包；只有用户明确要求调试包时，才使用 `./gradlew :app:assembleAppDebug`。输出位于 `app/build/outputs/apk/app/release/`（调试包位于 `app/build/outputs/apk/app/debug/`），文件名以 `autojs6-v` 开头，包名必须为 `org.autojs.autojs6`。
- v6.8.1 主应用默认不内嵌 `template.apk`，也无需在常规发版时构建 `assembleInrtRelease`；App 内脚本打包由外置官方签名的 `APK Builder Template` 插件完成。
- 打包机（本地打包手机或 CI 模拟器）需安装：本仓主应用 APK + 官方 `APK Builder Template v6.8.1` + 官方 `Rapid-OCR-PP-OCRv6 v1.0.7` + 官方 `OpenCV v1.1.6`（可使用 `bash scripts/install_builder_bundle.sh --device <SERIAL> --app-apk <APK>` 一键安装）；最终打包产出的独立脚本 APK 安装到目标运行设备时无需安装任何外置插件。
- 涉及任何打包或构建时，助手必须先提示用户手动运行，并输出一条可直接复制的完整命令；用户未在当次明确授权助手执行前，禁止自动触发 Gradle 或原生库构建。
- 主应用构建可能同时生成多个 ABI APK。除非用户明确指定某个 ABI，默认仅保留并交付 `autojs6-v<版本>-universal*.apk`，其余 APK 必须删除，以满足本地构建产物最多保留 1 个的规则。
- 交付主应用 APK 前必须核验：文件位于 `apk/app/<buildType>/`、文件名以 `autojs6-v` 开头、applicationId 为 `org.autojs.autojs6`。任何位于 `apk/inrt/`、文件名以 `inrt-v` 开头或 applicationId 为 `org.autojs.autojs6.inrt` 的 APK 都只能作为模板中间产物，不得当作主应用交付。

MuMu 模拟器（ARM64-on-x86 Houdini）兼容留口子：
- 当前迁移至 v6.8.1 + `Rapid-OCR-PP-OCRv6`（ONNX Runtime）时不预先为 MuMu 做降级或魔改，保持真机多线程性能与官方插件零改动。
- 若后续实测打包产出的独立脚本 APK 在 MuMu 模拟器（如 5555/5565）出现 OCR 崩溃或识别异常，按以下顺序排查再决定是否优化：
  1. 收集 `logcat` 确认崩溃栈或异常是否落在 `libonnxruntime.so` / `libRapidOcr.so`；
  2. 先在脚本侧将 OCR 的 `cpuThreadNum` 设为 `1` 验证是否为 Houdini 多线程转译问题；
  3. 确认具体根因后再做定向兼容处理，不提前引入影响真机性能或破坏插件兼容的全局补丁。
