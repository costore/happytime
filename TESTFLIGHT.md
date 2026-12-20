# 再玩亿分钟 · TestFlight 首次发布

先申请 Family Controls 分发权限。等待 Apple 审批时就可以创建 App Store Connect 记录。签名页显示 Apple Development 和 Xcode Managed Profile 时，说明开发签名已配置。能否分发要看 Apple 的审批状态。

## 1. 检查四个标识的分发权限

**如果已经有 Request ID，先查状态，避免重复提交。** 回执代表 Apple 已收到申请。登录 [Apple Developer → Identifiers](https://developer.apple.com/account/resources/identifiers/list)，选下表中的主应用，点 **Capability Requests**，找到 **Family Controls (Distribution)**，点 **Status** 看详情。三个扩展也要逐个核对。[Apple 提供了查看申请状态的步骤](https://developer.apple.com/help/account/capabilities/capability-requests/)。

| Xcode 目标 | Bundle ID | 类型 |
| --- | --- | --- |
| HappyTime | `cc.costore.happytime.ios` | iOS App |
| TimeMonitor | `cc.costore.happytime.ios.TimeMonitor` | Device Activity Monitor |
| TimeShield | `cc.costore.happytime.ios.TimeShield` | Shield Configuration |
| TimeAction | `cc.costore.happytime.ios.TimeAction` | Shield Action |

四个目标共用 [App Group](https://developer.apple.com/help/account/identifiers/register-an-app-group/) `group.cc.costore.happytime.ios`。四个 App ID 已注册和分发权限已批准是两个不同的状态。

- **已收件或审核中**　保留回执编号，等 Apple 的状态更新。如果申请页只显示 Team ID 和条款，不要把同一个团队表单重复提交四次。
- **Assigned**　Apple 已分配权限。点信息按钮查看 Provisioning Support 是否覆盖 App Store 分发。再到各目标的 **Capabilities** 检查分发权限是否启用，更新签名描述文件。已勾选的 **Family Controls (Development)** 只说明能做开发测试。
- **确认某项未申请**　由开发者团队的 **Account Holder（账户持有人）** 从对应标识的 **Capability Requests** 进入申请页，或打开 [Family Controls 分发申请页](https://developer.apple.com/contact/request/family-controls-distribution)，选择 Xcode 使用的团队。[Apple 的说明](https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement)要求屏幕使用时间扩展也申请权限。表单要求 Bundle ID 时，填对应行的标识，不要填共享组、Team ID 或 UI 测试目标。

### 可以复制的英文用途说明

**HappyTime**

> One More Minute helps a parent lend an iPhone to a child for a fixed period. The parent grants Screen Time access, sets a separate six-digit parent PIN, and selects a duration. The timer can cover specific apps or all supported apps and websites. When the timer expires, Managed Settings applies shields. A parent can change the limit or end the session by entering the PIN. On the parent's phone, Prevent App Deletion is on by default. The parent can turn it off. While enabled, it restricts deletion of all apps until the parent ends the session. App selection tokens and timer settings stay on the device.

**TimeMonitor**

> This Device Activity Monitor extension checks the deadline saved by One More Minute. When a session expires, it applies the parent's selected restrictions using Managed Settings, including when the main app is in the background. It checks the session identifier to avoid applying restrictions from a previous timer.

**TimeShield**

> This Shield Configuration extension displays a child-friendly time-up message in Chinese or English when a restricted app or website is opened. It directs the child to return the phone to a parent.

**TimeAction**

> This Shield Action extension handles the Ask a Parent button. It requests the parent PIN screen in One More Minute and opens the app on supported iOS versions. The extension cannot verify the PIN or remove restrictions.

## 2. 创建一条 App Store Connect 记录

打开 [App Store Connect → 我的 App](https://appstoreconnect.apple.com/apps)，点 **＋ → 新建 App**。如已为下列主标识建过 App，直接打开原记录。参见 [新建 App 的操作说明](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/)。

| 字段 | 建议值 |
| --- | --- |
| 平台 | iOS |
| 名称 | 再玩亿分钟（如已被使用，另选可用的商店名称） |
| 主要语言 | 简体中文 |
| 套装 ID | `cc.costore.happytime.ios` |
| SKU | `happytime-ios-001`（示例，在团队内保持唯一） |

三个扩展随主应用一起上传。App 内默认简体中文，左上角点 **EN** 或 **中文** 可立即切换语言。App Store Connect 的主要语言用于商店资料。

## 3. 归档和上传

1. 在 Xcode 按 **⌘1**，点蓝色 **HappyTime** 工程，逐个查看上述四个目标的 **Signing & Capabilities**。保留自动签名、同一 Team 和同一共享组。批准后若还提示仅限开发，先确认四个 App ID 的分发权限和签名描述文件都已更新，保留 Family Controls 能力。
2. 顶部方案选 **HappyTime**，运行目标选 **Any iOS Device (arm64)**。用 **Product → Archive** 创建归档。以后同一版本再次上传时使用未上传过的构建号，四个目标的版本和构建号保持一致。
3. 打开 **Window → Organizer → Archives**，选最新的 HappyTime，点 **Distribute App → App Store Connect → Distribute**。根据向导核对团队、标识和签名后点 **Upload**。如计划邀请外部用户，保留 App Store Connect 分发方式。选择 TestFlight Internal Only 的构建只能用于内部测试。参见 [Xcode 分发指南](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases/)。
4. 到 App Store Connect 的 **TestFlight** 等待构建处理完成。如提示 Missing Compliance，请按实际加密用途完成[出口合规问卷](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/)。本项目用系统 CommonCrypto 的 PBKDF2 校验家长密码。

## 4. 在 iPhone 上安装

先给自己测试。在 **TestFlight → 内部测试** 点击 **＋**，创建一个组，添加构建版本，再添加有此 App 访问权限的团队账号。在 iPhone 安装 TestFlight 并接受邀请。详见 [添加内部测试员](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/add-internal-testers/)。

给团队外的亲友测试时，创建外部测试组，填写 Beta 版资料、联系邮箱和审核说明，按提示提交 Beta App 审核。通过后再邀请测试员。参考 [TestFlight 概述](https://developer.apple.com/cn/help/app-store-connect/test-a-beta-version/testflight-overview/)和[测试信息说明](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information/)。

从 1.0（4）开始，在首次设置家长密码之前就能点首页底部「隐私与支持」。检查版本和构建号与 TestFlight 一致，并确认两条链接分别在浏览器中显示隐私政策和技术支持内容。回到首页切换英文再检查一次。确认计时中和到时后不会从孩子界面打开网页。

### Beta 版描述

**中文**　把自己的 iPhone 借给孩子前，先约定玩多久。可以给指定应用设置一个共同的倒计时，也可以到时限制所有可管控的应用和网站。家长凭独立密码调整时间或解除限制。剩余 5 分钟时会提醒一次。支持中英文切换。

**English**　Set a playtime limit before lending your iPhone to a child. Choose specific apps to share a timer, or cover all supported apps and websites. A separate parent PIN lets you change or end the session. Get a reminder when 5 minutes remain. Switch between Chinese and English in the app.

### 测试内容 · What to Test

**中文**　首次打开应显示中文。点左上角 EN 切到英文，重新打开确认选择已保存。自定义 10 分钟，设置一个与锁屏密码不同的家长密码，授权屏幕使用时间。首次选择「我的手机」时确认防卸载默认开启，计时期间会限制删除所有 App。选两个应用并开始计时。允许通知后切换到其他应用，确认剩余 5 分钟时只提醒一次。到时检查两者是否同时受限，未选应用是否可用。切换系统浅色和深色模式，检查到时提示和黄色按钮是否清晰。回到「再玩亿分钟」，测试错误密码和正确密码，解除限制并检查删除权限是否恢复。关闭防卸载后再试整机计时，确认可管控的应用和网站显示到时提示。测试后请解除限制。

**English**　Tap EN and reopen the app to check that English stays selected. Set a 10-minute timer, create a parent PIN distinct from your device passcode and allow Screen Time access. On your own phone, check that Prevent App Deletion starts on. It restricts deletion of all apps until you end the session. Select two apps and start the timer. Allow notifications and switch to another app. Check for a single reminder when 5 minutes remain. Check that both are shielded at expiry while an unselected app stays available. Check the message and yellow button in Light and Dark Mode. Return to One More Minute, try an incorrect PIN, then use the correct PIN to remove limits and verify that deletion is available again. Turn off Prevent App Deletion and try Whole Device with apps and websites. End the session after testing.

### Beta 审核备注 · Review Notes

> No app account or preconfigured PIN is required. On first launch, tap EN at the top left for English. On a physical iPhone, select Custom Time, choose 10 min, and tap Start Timer. Create and confirm a six-digit test PIN, choose My iPhone, and grant Screen Time access. Leave Prevent App Deletion off for the first run. Select a test app under Selected Apps and confirm Start Timer. Allow notifications to get a reminder when 5 minutes remain. Open the selected app. After expiry, return to One More Minute, tap Ask a Parent, enter the PIN you created, and remove the limits. Whole Device uses Screen Time shields for supported apps and websites. The iPhone itself remains unlocked.
