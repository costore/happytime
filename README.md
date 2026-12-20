# 再玩亿分钟

把自己的 iPhone 暂时借给孩子前，家长可以约定一段使用时间。默认「整机计时」无需选择任何应用。倒计时内照常用手机，到时通过 iOS 的「屏幕使用时间」限制可管控的应用和网站。普通 iOS 应用无法直接熄屏或调出系统密码锁屏，本应用和系统豁免的功能会保留。

项目使用 SwiftUI，无第三方库，最低部署版本为 iOS 17。用 Xcode 27 打开 `HappyTime.xcodeproj`，选择 `HappyTime` 方案。

中文名为「再玩亿分钟」，英文名为 One More Minute。应用标识、共享组和 Xcode 方案名保持不变。首次打开默认简体中文。点左上角 **EN** 切换到英文，点 **中文** 切回来。应用会记住选择，计时中和到时后也能切换，不改变截止时间、限时范围或家长密码。系统拦截页通过共享组读取同一语言。iOS 自带的授权弹窗、应用选择器和主屏幕名称由系统控制。

参阅 [TestFlight 首次发布、四个权限申请和双语测试文案](TESTFLIGHT.md)与[品牌图标和源图](Art/Brand.md)。

## 隐私与支持

首页「开始计时」下方和「家长设置」中都有「隐私与支持」入口。首页入口无需家长密码。页面显示安装包里的版本号和构建号，联系邮箱可长按复制。选择「隐私政策」或「技术支持」后由浏览器打开对应语言的页面。计时中和到时后的孩子界面不提供外部链接。

| App Store Connect 字段 | GitHub Pages 地址 | 源文件 |
| --- | --- | --- |
| 技术支持网址 | https://costore.github.io/happytime/ | [index.html](docs/index.html) |
| 隐私政策网址 | https://costore.github.io/happytime/privacy.html | [privacy.html](docs/privacy.html) |

在 [GitHub Pages 设置](https://github.com/costore/happytime/settings/pages)中选 **Deploy from a branch → main → /docs**。两个页面均为静态文件，英文入口在网址末尾加 `#en`。首次上架前，请用未登录的浏览器核对两个页面的内容、语言切换和支持邮箱。

## 把手机借给孩子

1. 打开「再玩亿分钟」，选 30 分钟或其他时长，点「开始计时」。首次使用需由家长设置并确认一个独立的 6 位数字密码。以后输入原密码，没有出厂密码。
2. 在确认页保留「整机计时」。真机首次使用选「我的手机」，授权「屏幕使用时间」。如果只想给几款应用限时，可改用「指定应用」，其余应用始终可用。
3. 选择「我的手机」时，「防止卸载」默认开启。从计时开始到家长解除限制，「再玩亿分钟」会请求系统暂时禁止删除手机上的**所有 App**，即使只给指定应用计时也是如此。家长可在确认页关闭，保存后会记住选择。升级不会改变正在执行的限制。
4. 确认时长和范围，点下方「开始计时」。首次启动计时会询问是否允许通知。由家长选择后再交出手机。切换应用、锁屏或退出「再玩亿分钟」均不暂停计时。计时中只有家长验证密码后才能修改范围、重新计时或结束。
5. 到时后显示「今日快乐额度已用完。请自觉上交手机，争取明日宽大处理。」点「【召唤家长】」进入本机密码验证，不打电话或发送消息。家长可重新计时或解除限制。时间到后不会自动清除防卸载，家长结束计时或解除限制时会撤销本应用设置的删除限制。

已有计时或从旧版升级时，原密码和选择会保留。点「家长管理」或「【召唤家长】」，输入原密码，打开「限时范围」，选择「整机计时」并保存。选择时长后点「重新计时」。升级不会擅自把已有的指定应用限制扩大到全机。

## 时长和五分钟提醒

- 首页可选 30、60、90、120 分钟。自定义范围为 **10 至 720 分钟**，可直接输入分钟数，也可点 10、15、20 或 45 分钟。升级前已开始的短计时按原截止时间结束。
- 每轮剩余 5 分钟时提醒一次「只有5分钟了。」。在本应用中会显示可关闭的黄色横幅。允许通知后，切换到其他应用或退出本应用时由 iOS 发送[本地通知](https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app)。后台提醒的显示和声音受系统通知设置影响。
- 不允许通知也能计时。如果在其他应用中进入最后 5 分钟，回到本应用时会补一次提醒。已到时不会补发。可在 iPhone「设置 → 通知」中[调整权限](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications)。
- 改变范围或语言沿用同一截止时间，不会增加提醒次数。提前结束会取消待发提醒，重新计时会按新截止时间安排一次。

## 两种范围

| 范围 | 计时中 | 时间到 | 解除后 |
| --- | --- | --- | --- |
| 整机计时 | 应用和网站照常使用 | 限制所有可管控的应用和网站 | 清除本轮限制 |
| 指定应用 | 所选应用与其他应用均可使用 | 只限制所选应用 | 清除本轮限制 |

- 例如 14:00 选微信和抖音，开始 30 分钟计时。14:30 两款同时到时，无论分别使用了多久，地图不受影响。只对系统返回的应用令牌计时，指定模式可选 1 至 50 个应用。
- 到时后修改范围会立即更新限制，不会按日自动重置。
- 限制使用 [ShieldSettings 的类别策略](https://developer.apple.com/documentation/managedsettings/shieldsettings/activitycategorypolicy) 和 [应用令牌](https://developer.apple.com/documentation/managedsettings/shieldsettings/applications-swift.property)。本应用保留家长入口。[Device Lock](https://developer.apple.com/documentation/devicemanagement/device-lock-command) 是设备管理命令，个人手机上的普通 App 不能据此强制系统锁屏。

## 家长密码和防卸载

- 家长的个人手机使用 [个人授权](https://developer.apple.com/documentation/familycontrols/authorizationcenter/requestauthorization(for:))。开启防卸载后，通过 [denyAppRemoval](https://developer.apple.com/documentation/managedsettings/applicationsettings/denyappremoval-swift.property) 申请限制删除所有 App。系统未提供个人授权下仅保护本应用的开关。机主仍可在系统设置中撤销授权。请勿把手机解锁密码告诉孩子。
- 如果是加入「家人共享」的儿童账户，在授权时选「孩子的手机」，由家长或监护人批准。此时 [iOS 对授权应用的删除保护](https://developer.apple.com/videos/play/wwdc2021/10123/) 随家庭授权生效，删除「再玩亿分钟」需家长批准。无需再禁止删除所有其他 App。
- 首次设置请由家长完成。密码在钥匙串内保存为独立随机盐的 PBKDF2 校验值。连续输错 5 次需等 60 秒。冷却跨重启生效，切到后台关闭家长面板。可在「家长设置」验证后改密，请妥善保存密码。
- 主应用和扩展通过 App Group 读写同一轮计时和系统选择令牌。计时按截止日期恢复，已锁定的状态会持久保存。重新计时先注册新监控，再提交状态并注销旧监控。旧轮次的回调不会锁住新一轮。
- `TimeMonitor` 负责核对截止时间并应用限制，`TimeShield` 定制拦截画面，`TimeAction` 只请求主应用显示密码入口。iOS 26.5 起可直接打开家长应用。较早版本需要手动打开「再玩亿分钟」。

## 关机和重启

**借出自己的 iPhone 时，先保护好锁屏密码。** 家长先解锁手机，再交给孩子。[重启后首次解锁必须输入设备密码](https://support.apple.com/zh-cn/119586)，孩子不知道密码就无法自行回到桌面。这个办法也适用于关机期间已经到时的情况。请给「再玩亿分钟」设置另一个家长密码，用来管理计时和解除限制。

如果孩子知道旧锁屏密码，在「设置 → 面容 ID 与密码（或触控 ID 与密码）→ 更改密码」里换一个。改完后点「[立即使旧密码过期](https://support.apple.com/zh-cn/127950)」，避免旧密码在接下来的 72 小时内仍可用于重设新密码。

例如 14:00 开始 30 分钟计时，14:20 关机。14:25 开机还剩 5 分钟，14:35 开机已经到时。关机不暂停，重启和跨午夜都不会赠送时间。整机和指定应用两种模式遵守同一条规则。

- 普通个人 iPhone 没有让本应用在开机时强制打开的入口。系统的[单 App 模式](https://support.apple.com/zh-cn/guide/apple-configurator-mac/cadbf9c172/mac)要求设备受监督，且会阻止使用其他应用。
- 开始计时时注册原有的到时监控，另加两段每天重复、相隔 12 小时的监控，每段覆盖 12 小时零 1 分钟。第一段从原截止时间开始，另一段在截止时间后 1 分钟结束。这样即使关机跨过截止时间，重新使用时也有机会触发新的检查。[系统在设备使用时交付回调](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter)，回调可能推迟或缺失。这里的 1 分钟是第二个检查时点，不能保证最多只延迟 1 分钟。
- 系统唤起扩展时，扩展先核对本轮编号和原截止时间。到时即按原范围施加限制，已锁定则重新应用限制。家长结束本轮后会停止这些监控。回到主应用时会立即核对时间、修复缺失的监控。旧版升级后请先打开一次应用补齐监控。
- 首次解锁前共享计时文件可能还不可读。iOS 没有保证开机首屏就拦截。如果系统未交付回调、授权已撤销或出现监控异常，请家长打开「再玩亿分钟」检查状态。撤销授权后需重新授权。
- 独立家长密码保护本应用内的操作，无法阻止机主从系统设置[撤销个人授权](https://developer.apple.com/videos/play/wwdc2022/110336/)。

## 真机签名与验证

1. 在 `Config/Local.xcconfig` 填入自己的 `DEVELOPMENT_TEAM`。主应用标识由 `Config/Project.xcconfig` 的 `APP_BUNDLE_ID` 统一管理，三个扩展自动追加各自的后缀，共享组默认使用 `group.$(APP_BUNDLE_ID)`。如需其他标识，可在本地配置中覆盖 `APP_BUNDLE_ID` 和 `APP_GROUP_ID`。本地配置不纳入版本控制。
2. 为主应用及三个扩展设置同一个开发团队，在开发者账户中为四个标识启用 Family Controls 和相同的 App Group。项目中的 `Config/Family.entitlements` 已包含对应声明。参见 [Apple 的配置说明](https://developer.apple.com/documentation/xcode/configuring-family-controls)。TestFlight 和 App Store 分发另需为主应用及各扩展申请 [Family Controls 分发权限](https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement)。
3. 在 iPhone 上完成系统授权。首次选择「我的手机」和「整机计时」时，确认防卸载已默认开启。计时 10 分钟，允许通知。切到其他应用，检查剩余 5 分钟时是否收到一次提醒，返回后确认没有重复提醒。检查应用和网站能否照常使用，以及删除入口是否受限，无需实际删除。到时后在浅色和深色模式下检查应用和网站的拦截画面，确认浅色背景、深色文字和黄色「【召唤家长】」按钮清晰可见。用正确密码解除限制后，检查使用和删除权限是否恢复。再手动关闭防卸载并保存，确认下次仍显示关闭。
4. 「指定应用」测试时勾选微信和抖音，保留地图未选。开始 10 分钟计时，确认三款均可打开。切到微信，保持前台直至到时，再打开抖音，两者都应出现到时提示，地图仍应正常打开。改选地图、取消微信并重新计时，再次到时应仅限制地图和抖音。
5. 另测锁屏到时、主应用退出、跨午夜、撤销授权与重新选择。[Device Activity](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter) 在设备使用时交付回调。系统调度可能有延迟。短时长把监控窗口起点向前移，满足 [至少 15 分钟的监控区间](https://developer.apple.com/documentation/deviceactivity/deviceactivitycenter/monitoringerror/intervaltooshort)，用户实际获得的时长不变。
6. 真机重启测试要先在其他应用观察，再打开「再玩亿分钟」。分别测试计时中重启、关机期间到时、锁定后重启。记录首次解锁、首次打开受限应用和拦截出现的时间。核对截止时间没变、未选应用仍可用、错误密码不能解除。最后用家长密码结束本轮，再次重启，确认旧监控没有重新锁定。

## 在 Mac 上复测

从项目根目录运行，建议选空闲的测试模拟器。

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcrun simctl list devices available
# 先将 SIMULATOR_UDID 设为上一步列出的目标模拟器标识
Scripts/test.sh "$SIMULATOR_UDID"
```

脚本依次执行 Swift 核心测试、集成与界面测试、未签名真机 Release 编译。每次运行使用独立的测试应用标识，只清理当次创建的测试应用。界面测试会在两种范围中各运行一轮真实的 10 分钟倒计时，验证拒绝通知后的应用内提醒、重开去重和到时锁定，并将截图写入 `build/DerivedData/Logs/Test/` 的结果包。只运行核心测试可用 `swift test`。

在 Device Hub 中打开「再玩亿分钟」，用「自定义时间」里的「10 分」预览。点「限时范围」或「已锁定范围」可试点示例应用。模拟器能验证倒计时、密码、范围、防卸载开关状态、系统时间表和到时文案。`RecoveryTests` 直接调用扩展入口，验证漏掉到时通知、提前或过期的回调、重新计时失败和缺失监控的修复。真实的应用选择、授权、跨应用拦截、禁止删除、重启后系统是否及时唤起扩展和从拦截画面唤起主应用须在已签名的真机上验证。
